extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Movement = preload("res://scripts/resident_movement.gd")
var movement := Movement.new()

const Leisure=preload("res://scripts/civic_life.gd")
const Attendance = preload("res://scripts/culture_attendance.gd")
const Commutes=preload("res://scripts/resident_commutes.gd")
const Shifts=preload("res://scripts/resident_shifts.gd")
const Families=preload("res://scripts/resident_families.gd")
const Discoveries = preload("res://scripts/world_discoveries.gd")
const Raids = preload("res://scripts/world_raids.gd")
const Navigation = preload("res://scripts/local_navigation.gd")
const Economy = preload("res://scripts/economy_rules.gd")
const District = preload("res://scripts/district_context.gd")
const TILE = Vector2(225, 195)
const INTERVAL = 2.0
const WALK_SPEED = 2.1
const CONTACT_RADIUS = 3.0
var cursor := 0
var credit := 0.0
## Per-frame budget for walking residents, counted in people moved. Zero updates every
## due site at once, as headless tools expect. The game sets a budget so one large town
## does not stall a frame; unfinished people keep their own clock and catch up later.
## A count, not a clock, so a faster or slower computer gives the same simulation.
var frame_move_budget := 0
var moves_left := 0
## Work units: one per walking step of a resident, more for a new route search
## and for preparing a site. The per-frame budget counts these units.
const SITE_MOVE_COST := 8
## A route across town tiles takes about as long as 250 walking steps; a
## route inside one tile about 40.
const TOWN_ROUTE_COST := 250
const TILE_ROUTE_COST := 40
static var work_units := 0
var pending: Dictionary = {}

static func point(value: Array) -> Vector2:
	return Vector2(value[0], value[1])

static func coords(p: Vector2) -> Array:
	return [p.x, p.y]

static func population(site: Dictionary) -> int:
	if site.has("economy"):
		return maxi(0, floori(site.economy.realms[int(site.team)].pop))
	return int(site.get("residentPopulation", 0))

static func home_for(person:Dictionary,life:Dictionary)->Vector2:
	return point(person.get("home",life.homes[int(person.id)%life.homes.size()]))

static func job_for(person:Dictionary,life:Dictionary)->Array:
	return person.get("job",life.jobs[int(person.id)%life.jobs.size()] if not life.get("jobs",[]).is_empty() else [])

static func physical_worker(kind:String,building_index:int,number:int)->String:
	if kind=="farm":return "farm:%d:%d"%[building_index,number]
	if number!=0:return ""
	if kind.begins_with("gather_"):return "basic:"+kind.trim_prefix("gather_")
	if kind=="fisher":return "fishery:"+str(building_index)
	if kind in ["hunter","lumber","forester"]:return str(building_index)
	return "job:"+str(building_index)

static func bind_workers(site:Dictionary,life:Dictionary)->void:
	Aside.breathe()
	var locations:Dictionary={}
	for ctx:Dictionary in District.contexts(site):
		var dx:=(int(ctx.c)-int(site.c))*225
		var dz:=(int(ctx.r)-int(site.r))*195
		for i in ctx.economy.buildings.size():
			var building:Dictionary=ctx.economy.buildings[i]
			if building.get("virtual",false) or not building.get("ready",false) or float(building.get("assigned",0))<=0:continue
			var door:=Navigation.door(building)
			locations[[str(building.type),roundi(door.x)+dx,roundi(door.z)+dz]]=[int(ctx.c),int(ctx.r),i]
	var used:Dictionary={}
	var builder_index:=0
	for person:Dictionary in life.people:
		person.workerKey="";person.erase("builderIndex")
		if person.jobKind=="builder":
			person.builderIndex=builder_index;builder_index+=1
			continue
		if person.job.is_empty():continue
		var kind:=str(person.jobKind)
		var place:=[kind,roundi(person.job[0]),roundi(person.job[1])]
		var location:Array=[int(site.c),int(site.r),0] if kind.begins_with("gather_") else locations.get(place,[])
		if location.is_empty():continue
		var lane:=int(used.get(place,0))
		person.workerKey=physical_worker(kind,int(location[2]),lane)
		person.workTile=[location[0],location[1]]
		used[place]=lane+1

# Anchors are outside building entrances. Persist only plain JSON values.
static func prepare(site: Dictionary, now: float, age:=0) -> Dictionary:
	Aside.breathe()
	var life: Dictionary = site.get("residentLife", {})
	if life.is_empty():
		life = {"people": [], "nextId": 0, "layoutAt": -1.0, "encounters": 0}
		site.residentLife = life
	var rebuilt:bool=now>=float(life.layoutAt) or not life.has("homes") or int(life.get("assignmentVersion",0))!=3 or life.people.size()!=population(site)
	if site.has("economy") and (int(life.get("publicRevision",-1))!=int(site.get("publicRevision",0)) or int(life.get("publicAge",-1))!=age):rebuilt=true
	var buildings:Array=[]
	if rebuilt:
		var city := site.has("economy")
		buildings = District.physical_buildings(site,site) if city else Discoveries.village_layout(site)
		var homes := []
		var family_homes := {}
		var unit_limits:= {}
		var shared_homes:=[]
		var village_houses:=0
		var jobs := [];var work_sites:=[];var work_total:=0.
		var square := [0, 7]
		var secondary:Array=[]
		var public_school:Array=[]
		var front:=Vector2.DOWN
		var school: Array=[];var leisure: Array=[];var well_door:Array=[]
		var meal_site:=square;var supplied:bool=not site.economy.realms[int(site.team)].get("needsShortage",false) if city else true
		for b in buildings:
			if not b.get("ready", false) or b.get("virtual", false) or float(b.get("hp", 1)) <= 0:
				continue
			var entrance := Navigation.door(b)
			var door := [roundi(entrance.x), roundi(entrance.z)]
			match str(b.type):
				"hall":
					square=door
					var outside:=Vector2(entrance.x-b.x,entrance.z-b.z)
					if outside.length_squared()>.01:front=outside.normalized()
				"house":
					if city and int(b.get("housingUnitsV1",1))>1 and b.get("houseDesignV354",{}).get("upper") is Dictionary:
						unit_limits[Families.address_key(Vector2i(door[0],door[1]))]=int(b.housingUnitsV1)
						shared_homes.append({"door":door,"beds":int(Economy.house_capacity(b))})
					if city and b.get("tenure","")=="private" and Economy.house_capacity(b)>0:
						family_homes[str(b.get("ownerFamily",""))]={"door":door,"beds":int(Economy.house_capacity(b))}
					if not city:
						# Average two inhabitants per dwelling, including family homes.
						for bed in [3,2,1][village_houses%3]:homes.append(door)
						village_houses+=1
				_:
					var job_capacity:=float(Economy.DATA.data.buildings.get(str(b.type),{}).get("workers",0))
					# Completed walls can retain construction assignment fields in
					# old saves. Only a real staffed workplace supplies resident jobs.
					var assigned:=clampf(float(b.get("assigned",0)),0,job_capacity) if city else 2. if b.type in ["barracks","archery","farm","well","pottery_kiln","cellar"] else 0.
					if not b.get("disabled",false) and assigned>0:
						work_sites.append({"point":door,"amount":assigned,"kind":str(b.type)});work_total+=assigned
			if b.type=="well" and not b.get("disabled",false):well_door=door
			if b.type in ["school","public_school","academy","high_school"] and not b.get("disabled",false):
				if age<3 and b.type=="academy":school=door
				elif age>=int(preload("res://data/build_rules.json").data.age[b.type]) and float(b.get("assigned",0))>=.25:
					if b.type=="high_school":secondary=door
					elif b.type=="public_school":public_school=door
					else:school=door
			if b.type in ["inn","taberna","trading_post","market","chapel","well","story_circle","theater"] and not b.get("disabled",false):leisure.append(door)
			if b.type in ["market","trading_post","merchant_house"] and not b.get("disabled",false):meal_site=door
		if not city and not site.has("residentPopulation"):
			site.residentPopulation = village_houses*2
		if city:
			for household:Dictionary in Economy.household_occupancy(buildings,float(site.economy.realms[int(site.team)].pop)):
				var door:Dictionary=Navigation.door(household.building) if not household.building.is_empty() else {"x":square[0],"z":square[1]}
				for i in ceili(float(household.occupants)):homes.append([roundi(door.x),roundi(door.z)])
			# Vacant rental units must be available to new residents even when
			# older houses already accommodate the current population.
			var bed_counts:Dictionary={}
			if not shared_homes.is_empty():
				for home:Array in homes:
					var key:=Vector2i(home[0],home[1])
					bed_counts[key]=int(bed_counts.get(key,0))+1
			for shared:Dictionary in shared_homes:
				var key:=Vector2i(shared.door[0],shared.door[1])
				var present:=int(bed_counts.get(key,0))
				for i in maxi(0,int(shared.beds)-present):homes.append(shared.door.duplicate())
			for key:String in site.get("basicAssigned",{}):
				var assigned:=float(site.basicAssigned[key])
				if assigned>0:work_sites.append({"point":square,"amount":assigned,"kind":"gather_"+key});work_total+=assigned
			var builders:=float(site.get("buildersAssigned",0))
			if builders>0:
				var destination:=square
				for b:Dictionary in buildings:
					if not b.get("ready",false) and float(b.get("hp",0))>0:
						var entry:=Navigation.door(b);destination=[roundi(entry.x),roundi(entry.z)];break
				work_sites.append({"point":destination,"amount":builders,"kind":"builder"});work_total+=builders
		var count:=mini(population(site),roundi(work_total));var job_kinds:=[]
		# The target ranks increase and all workplace weights are positive.
		# Walk the same cumulative sums once rather than restarting per person.
		var workplace_index:=0
		var cumulative:=0.0
		for i in count:
			var target:=(float(i)+.5)*work_total/maxi(1,count)
			while workplace_index<work_sites.size() and cumulative<target:
				cumulative+=float(work_sites[workplace_index].amount)
				workplace_index+=1
			if workplace_index>0 and cumulative>=target:
				var workplace:Dictionary=work_sites[workplace_index-1]
				jobs.append(workplace.point);job_kinds.append(workplace.kind)
		life.homes = homes if not homes.is_empty() else [square]
		life.familyHomes=family_homes
		life.unitLimits=unit_limits
		life.jobs = jobs;life.jobKinds=job_kinds;life.supplied=supplied;life.mealSite=meal_site
		if not public_school.is_empty():school=public_school
		life.square = square;life.school=school;life.leisure=leisure
		life.secondarySchool=secondary
		life.publicSchool=public_school
		life.squareFront=[front.x,front.y]
		life.drawWater=city and site.get("waterFetchSource","")=="well";life.wellDoor=well_door
		life.layoutAt = now + (20.0 if city else 60.0)
		life.assignmentVersion=3
	var people: Array = life.people
	var count := population(site)
	var previous:=people.size()
	if people.size() > count:
		people.resize(count)
	while people.size() < count:
		var id := int(life.nextId)
		life.nextId = id + 1
		var home := point(life.homes[id % life.homes.size()])
		people.append({"id": id, "x": home.x, "z": home.y, "at": now,
			"phase": posmod(hash(str(site.id)) + id * 17, 47), "activity": "home"})
	if rebuilt:
		Families.assign_homes(life)
		Families.settle(site,life,now)
		if site.has("economy") and previous>0 and people.size()==previous+1 and Families.child(people.back(),now):
			var events:Array=site.economy.realms[int(site.team)].get("log",[])
			if not events.is_empty() and events.back().get("text","")=="A new resident came to the town":
				events.back().text="A child was born to the family: "+str(people.back().givenName)
		# Keep real workplace assignments when a new building opens or closes.
		var openings: Dictionary={}
		for i in life.jobs.size():
			var key:=str([life.jobKinds[i],life.jobs[i]])
			if not openings.has(key):openings[key]=[]
			openings[key].append(i)
		var taken: Dictionary={}
		var unassigned: Array=[]
		var play_index:=0
		for person: Dictionary in people:
			var key:=str([person.get("jobKind",""),person.get("job",[])])
			if Families.child(person,now):
				person.job=[];person.jobKind="child"
				person.publicIndex=play_index
				play_index+=1
			elif openings.has(key) and not openings[key].is_empty():
				taken[openings[key].pop_back()]=true
			else:unassigned.append(person)
		unassigned=preload("res://scripts/household_life.gd").match_crafts(unassigned,life,taken)
		var index:=0
		for person: Dictionary in unassigned:
			while taken.has(index):index+=1
			person.job=life.jobs[index] if index<life.jobs.size() else []
			person.jobKind=life.jobKinds[index] if index<life.jobs.size() else "unemployed"
			index+=1
		var work_phases:Dictionary={}
		for person:Dictionary in people:
			if person.job.is_empty():continue
			var kind:=str(person.jobKind)
			if not work_phases.has(kind):work_phases[kind]=[]
			work_phases[kind].append(float(person.phase)+Shifts.offset(kind,int(person.id)))
		life.workPhases=work_phases
		if site.has("economy"):
			bind_workers(site,life)
			Leisure.collect(life,site,buildings,now,age)
			preload("res://scripts/daily_town.gd").collect(life,site,buildings,age)
	if site.has("economy"): Attendance.refresh(site,life,now,baseline_routine,age)
	return life

static func routine(person: Dictionary, life: Dictionary, now: float) -> Dictionary:
	var base := baseline_routine(person, life, now)
	if life.has("cultureGuestsV1") or life.has("cultureReturnV1"):
		base=Attendance.plan(person,life,now,base,home_for(person,life))
	if life.has("localDay") and not life.has("cultureGuestsV1") and not life.has("cultureReturnV1"):
		var errand:=preload("res://scripts/daily_town.gd").errand(person,life,now,base)
		if not errand.is_empty():return errand
	var plan:=Leisure.plan(person,life,now,base)
	if life.has("places") and not life.has("cultureGuestsV1") and not life.has("cultureReturnV1"):
		plan=preload("res://scripts/daily_town.gd").plan(person,life,now,plan,home_for(person,life))
	if plan.activity=="play":Leisure.chase(person,life,now,plan)
	return plan

static func baseline_routine(person: Dictionary, life: Dictionary, now: float) -> Dictionary:
	Aside.breathe()
	var id := int(person.id)
	var home := home_for(person,life)
	var square := point(life.square)
	if now < float(person.get("until", -1.0)):
		return {"activity": "panic", "goal": home}
	var hour := fposmod(480.0 + now - float(person.phase) - Shifts.offset(str(person.get("jobKind","")),id), 1440.0) / 60.0
	if hour < 6.0 or hour >= 21.0:
		return {"activity": "sleep", "goal": home}
	if life.get("drawWater",false) and not life.get("wellDoor",[]).is_empty() and id==int(person.get("familyId",-1)) and not Families.child(person,now):
		if (hour>=6. and hour<6.2) or (hour>=12. and hour<12.2):return {"activity":"fetch_water","goal":point(life.wellDoor)}
	# After breakfast, shoppers can visit the market before their shift.
	if 7.0 <= hour and hour < 8.0 and life.has("commons") and life.get("supplied",true) and not Families.child(person,now):
		return {"activity":"eat","goal":home,"beforeShift":true}
	if hour < 8.0 or (hour >= 12.0 and hour < 13.0):
		return {"activity":"eat","goal":home} if life.get("supplied",true) else {"activity":"hungry","goal":point(life.get("mealSite",life.square))}
	if hour>=18.0 and hour<19.0:
		return {"activity":"eat","goal":home} if life.get("supplied",true) else {"activity":"hungry","goal":point(life.get("mealSite",life.square))}
	if hour>=19.0:return {"activity":"family","goal":home}
	if Families.child(person,now):
		var school:Array=life.get("school",[])
		var older:=float(person.get("adultAt",0))-now<=Families.DAY*2.
		if older and not life.get("secondarySchool",[]).is_empty():school=life.secondarySchool
		var full_day:bool=not school.is_empty() and (school==life.get("secondarySchool",[]) or school==life.get("publicSchool",[]))
		if not school.is_empty() and (hour<12. or (full_day and hour<15.)):return {"activity":"learn","goal":point(school)}
		return {"activity":"play","goal":square+Vector2(id%4-2,2+id%3)}
	if hour < 17.0:
		var workplace:=job_for(person,life)
		return {"activity":"work","goal":point(workplace)} if not workplace.is_empty() else {"activity":"idle","goal":square+Vector2(id%5-2,id%3+1)}
	var venues: Array=life.get("leisure",[])
	var venue:=square if venues.is_empty() else point(venues[posmod(int(person.get("familyId",id))+floori(now/Families.DAY),venues.size())])
	return {"activity":"chat","goal":venue+Vector2(id%3-1,1+id%2)}

static func local_tracks(state: Dictionary, site: Dictionary, start: float, end: float) -> Array:
	Aside.breathe()
	var result := []
	var raids: Array = state.get("raidsV276", [])
	var tail: Array = state.get("residentRaidTail", [])
	if raids.is_empty() and tail.is_empty(): return result
	for raid in raids + tail:
		if not site.has("economy") and raid.from == site.id: continue
		var born := float(raid.start)
		var duration := float(raid.eta)
		var lo := maxf(start, born)
		var hi := minf(end, born + duration)
		if hi <= lo or duration <= 0: continue
		var dest := Vector2.ZERO
		if raid.has("tc"):
			dest = Vector2(raid.tc, raid.tr)
		else:
			var found := false
			for city in state.cities:
				if city.id == raid.to:
					dest = Vector2(raid.get("target_c",city.c), raid.get("target_r",city.r))
					found = true
					break
			if not found: continue
		var src := Vector2(raid.fc, raid.fr)
		var center := Vector2(site.c, site.r)
		var velocity := (dest - src) * TILE / duration
		var origin := (src - center) * TILE
		var a := origin + velocity * (lo - born)
		var b := origin + velocity * (hi - born)
		if minf(a.x, b.x) > 117 or maxf(a.x, b.x) < -117 or minf(a.y, b.y) > 103 or maxf(a.y, b.y) < -103: continue
		result.append({"id": str(raid.id), "born": born, "end": born + duration,
			"origin": origin, "velocity": velocity, "men": int(raid.get("men", 3)), "age": int(raid.get("age", 0)), "fc": raid.fc, "fr": raid.fr, "pressure": int(raid.get("pressure", raid.get("men", 3))), "capital_assault": raid.get("capital_assault",false)})
	return result

# Look for the first contact in relative coordinates during simultaneous motion.
static func contact(a: Vector2, b: Vector2, start: float, end: float, track: Dictionary) -> float:
	Aside.breathe()
	var lo := maxf(start, track.born)
	var hi := minf(end, track.end)
	if hi < lo or end <= start: return -1
	var speed := (b - a) / (end - start)
	var offset: Vector2 = a + speed * (lo - start) - (track.origin + track.velocity * (lo - float(track.born)))
	var relative: Vector2 = speed - track.velocity
	var c := offset.length_squared() - CONTACT_RADIUS * CONTACT_RADIUS
	if c <= 0: return lo
	var v2 := relative.length_squared()
	if v2 < 0.000001: return -1
	var dot := offset.dot(relative)
	var disc := dot * dot - v2 * c
	if dot >= 0 or disc < 0: return -1
	var t := c / (-dot + sqrt(disc))
	return lo + t if lo + t <= hi else -1.0

static func travel(state: Dictionary, site: Dictionary, person: Dictionary, target: Vector2, end: float, tracks: Array, activity: String) -> void:
	Aside.breathe()
	var start := float(person.at)
	if end <= start: return
	var origin := Vector2(person.x, person.z)
	var first := INF
	var threat: Dictionary = {}
	if activity != "sleep" and activity != "panic":
		for track in tracks:
			if person.get("met", {}).has(str(track.id)): continue
			var t := contact(origin, target, start, end, track)
			if t >= 0 and t < first:
				first = t
				threat = track
	person.activity = activity
	if not threat.is_empty():
		var life: Dictionary = site.residentLife
		target = origin.lerp(target, clampf((first - start) / (end - start), 0, 1))
		var guard := {"full": false, "some": false}
		if site.has("economy"): guard = Raids.defence(state, site, int(threat.age),threat)
		var result := "the guard sent a resident to shelter" if guard.full else "a resident escaped to safety" if guard.some or origin.distance_to(home_for(person,life)) < 10 else "a resident hid from the bandits"
		var delay := 3.0 if guard.full else 8.0 if guard.some else clampf(8 + int(threat.men) * 2, 10, 30)
		if site.has("economy") and not guard.full and not guard.some and activity=="walk" and result=="a resident hid from the bandits":
			var stock: Dictionary = site.economy.realms[int(site.team)].resources
			if float(stock.get("bread", 0)) >= 1:
				stock.bread = float(stock.bread) - 1
				result = "the bandits took one loaf of bread"
		person.until = first + delay
		person.activity = "panic"
		var met: Dictionary = person.get("met", {})
		for key in met.keys():
			if float(met[key]) < start: met.erase(key)
		met[str(threat.id)] = threat.end
		person.met = met
		life.encounters = int(life.encounters) + 1
		if first >= float(life.get("lastEncounter", {}).get("time", -1)):
			life.lastEncounter = {"time": first, "resident": int(person.id), "x": roundi(target.x), "z": roundi(target.y), "result": result}
	person.x = target.x
	person.z = target.y
	person.at = end if threat.is_empty() else first

# Use a mapped street when it connects the two entrances. Villages use their
# common square as the junction. Waypoints survive a save during the walk.
static func route_to(p: Vector2, goal: Vector2, life: Dictionary, runtime: Dictionary) -> Array:
	Aside.breathe()
	if runtime.has("districtNavs") and (Commutes.tile(p)!=Vector2i.ZERO or Commutes.tile(goal)!=Vector2i.ZERO):
		var memo:Dictionary=runtime.get("commutePaths",{})
		if memo.get("revision")!=runtime.get("districtRevision"):
			memo.clear()
			memo.revision=runtime.get("districtRevision")
		if not memo.has("entries"):
			memo.entries={}
			memo.disconnected={}
		var routes:Dictionary=memo.entries
		var key:=Vector4(p.x,p.y,goal.x,goal.y)
		var now:=float(runtime.nav.trail_time)
		if routes.has(key):
			var saved:Dictionary=routes[key]
			if saved.steps.is_empty() or now-float(saved.at)<90.:
				return saved.steps.duplicate()
		work_units+=TOWN_ROUTE_COST
		var steps:=Commutes.route(p,goal,runtime.districtNavs,memo.disconnected)
		if routes.size()>=192:routes.erase(routes.keys()[0])
		routes[key]={"at":now,"steps":steps}
		return steps.duplicate()
	for link in runtime.get("streetMemo", {}).get("links", []):
		var path: Array = link.get("route", [])
		if path.size() < 2 or int(link.get("navRevision", -1)) != int(runtime.nav.revision): continue
		var a := Vector2(path.front().x, path.front().z)
		var b := Vector2(path.back().x, path.back().z)
		var reverse := p.distance_squared_to(b) <= 16 and goal.distance_squared_to(a) <= 16
		if not reverse and (p.distance_squared_to(a) > 16 or goal.distance_squared_to(b) > 16): continue
		var steps := []
		var direction := Vector2.ZERO
		for i in path.size():
			var n := path.size()-1-i if reverse else i
			var pos := Vector2(path[n].x, path[n].z)
			if not steps.is_empty():
				var last := point(steps.back())
				var heading := (pos-last).normalized()
				if heading.is_equal_approx(direction): steps.pop_back()
				direction = heading
			steps.append(coords(pos))
		steps.append(coords(goal))
		return steps
	var square := point(life.square)
	if runtime.has("nav"):
		work_units+=TILE_ROUTE_COST
		var path:Variant=runtime.nav.walk_route({"x":p.x,"z":p.y},{"x":goal.x,"z":goal.y})
		if path==null:return []
		var steps:=[]
		for waypoint:Dictionary in path:steps.append([float(waypoint.x),float(waypoint.z)])
		return steps
	if runtime.is_empty() and p.distance_squared_to(square)>9 and goal.distance_squared_to(square)>9:
		return [coords(square), coords(goal)]
	return [coords(goal)]

static func move_resident(state: Dictionary, site: Dictionary, person: Dictionary, now: float, tracks: Array, runtime: Dictionary, batch: Movement = null) -> void:
	Aside.breathe()
	var life: Dictionary = site.residentLife
	# Positions are Vector2 float32 while timestamps are float64. A stale route
	# or sub-millimeter displacement must never leave the simulation in an
	# unbounded zero-time loop. Resident travel is a background approximation;
	# meals and production are accounted for separately by the city economy.
	var budget:=mini(512,64+ceili(maxf(0,now-float(person.at))*8.))
	var last_at:=-INF;var last_position:=Vector2(INF,INF);var stalled:=0
	while float(person.at) < now:
		budget-=1
		work_units+=1
		var current:=Vector2(person.x,person.z)
		if float(person.at)<=last_at+.0000001 and current.distance_squared_to(last_position)<.000001:stalled+=1
		else:stalled=0
		if budget<=0 or stalled>=8:
			person.at=now;person.activity="waiting";person.erase("route")
			life.routeWaits=int(life.get("routeWaits",0))+1
			break
		last_at=float(person.at);last_position=current
		var start := float(person.at)
		var plan := routine(person, life, start)
		var p := Vector2(person.x, person.z)
		var goal: Vector2 = plan.goal
		var until := minf(now,float(plan.get("nextPlayTurn",now)))
		if life.has("cultureGuestsV1") or life.has("cultureReturnV1"): until=Attendance.next_boundary(person,life,start,until)
		if plan.activity == "panic":
			until = minf(until, float(person.until))
		else:
			if life.has("commons") or life.has("localDay") or int(life.get("places",{}).get("age",0))>=3:
				var actual:=fposmod(480.+start,1440.)
				for edge in [420.,480.,540.,660.,720.,780.,900.,1020.,1080.,1140.,1200.,1440.]:
					if actual+.00001<edge:
						until=minf(until,start+edge-actual)
						break
			var minute := fposmod(480.0 + start - float(person.phase) - Shifts.offset(str(person.get("jobKind","")),int(person.id)), 1440)
			for boundary in [360,372,420,480,720,732,780,900,1020,1080,1140,1260,1800]:
				if boundary > minute + 0.00001:
					until = minf(until, start + boundary - minute)
					break
		if runtime.has("districtNavs") and (Commutes.tile(p)!=Vector2i.ZERO or Commutes.tile(goal)!=Vector2i.ZERO):
			var landing:Variant=Commutes.endpoint(goal,runtime.districtNavs)
			if landing==null:person.at=until;person.activity="waiting";continue
			goal=landing
			if int(person.get("routeNavRevision",-1))!=int(runtime.districtRevision):
				person.erase("route");person.routeNavRevision=runtime.districtRevision
		elif runtime.has("nav"):
			var nearest:Variant=runtime.nav.nearest({"x":goal.x,"z":goal.y})
			if nearest==null:person.at=until;person.activity="waiting";continue
			goal=Vector2(nearest.x,nearest.z)
			if int(person.get("routeNavRevision",-1))!=int(runtime.nav.revision):person.erase("route");person.routeNavRevision=int(runtime.nav.revision)
		if p.distance_squared_to(goal) < 0.001:
			person.erase("route")
			travel(state, site, person, goal, until, tracks, str(plan.activity))
			continue
		var route: Array = person.get("route", [])
		if route.is_empty() or point(route.back()) != goal:
			route = route_to(p,goal,life,runtime) if runtime.has("nav") or plan.activity!="panic" else [coords(goal)]
			person.route = route
		if route.is_empty():person.at=until;person.activity="waiting";continue
		# Batch only uninterrupted trips. Swept raid contacts, schedule changes
		# and panic must still be resolved in chronological order.
		var pace:=3. if plan.get("chasing",false) else WALK_SPEED
		if batch != null and tracks.is_empty() and until == now and plan.activity != "panic" and now - start >= 0.01:
			batch.enqueue(person, str(plan.activity), (now - start) * pace)
			return
		var next := point(route.front())
		var speed := 5.5 if plan.activity == "panic" else pace
		var distance := p.distance_to(next)
		if distance < 0.001:
			person.x = next.x
			person.z = next.y
			route.pop_front()
			continue
		var arrival := minf(until, start + distance / speed)
		travel(state, site, person, p.move_toward(next, (arrival - start)*speed), arrival, tracks, "panic" if plan.activity=="panic" else "walk")

## Settle the entire slice before yielding, saving or rendering. A truncated
## prefix that ran out of waypoints is replayed by the original walker.
func finish_walks(job: Dictionary) -> void:
	Aside.breathe()
	var count := movement.walkers.size()
	if count == 0: return
	var results := movement.solve(count)
	for i in count:
		var person: Dictionary = movement.walkers[i]
		var route: Array = person.route
		var reached := results[4*i+2]
		var left := results[4*i+3]
		if reached < 0 or reached > route.size() or (left > 0 and reached < route.size()):
			var before := work_units
			move_resident(job.state, job.site, person, job.now, job.tracks, job.runtime)
			moves_left -= work_units - before
			continue
		person.at = job.now
		if reached == route.size():
			# Restore the precise doorway from the route, including sub-grid offsets.
			var door := point(route.back())
			person.x = door.x
			person.z = door.y
			person.erase("route")
			person.activity = movement.activities[i] if left > 0 else "walk"
		else:
			person.x = float(results[4*i]) / Movement.SCALE
			person.z = float(results[4*i+1]) / Movement.SCALE
			person.activity = "walk"
			for j in reached: route.pop_front()
	movement.walkers.clear()
	movement.activities.clear()

func update_site(state: Dictionary, site: Dictionary, now: float, peace: bool, runtime: Dictionary={}) -> void:
	var job:=begin_site(state,site,now,peace,runtime)
	continue_site(job,false)

func begin_site(state: Dictionary, site: Dictionary, now: float, peace: bool, runtime: Dictionary={}) -> Dictionary:
	Aside.breathe()
	var ages:Array=state.get("ages",[])
	var team:=int(site.get("team",-1))
	var life := prepare(site, now, int(ages[team]) if team>=0 and team<ages.size() else 0)
	var since := float(life.get("updated", now))
	var tracks := []
	var raids:bool=not peace and (not state.get("raidsV276", []).is_empty() or not state.get("residentRaidTail", []).is_empty())
	if raids:
		for person in life.people:
			since = minf(since, float(person.at))
		tracks = local_tracks(state, site, since, now)
	return {"state":state,"site":site,"life":life,"now":now,"tracks":tracks,"runtime":runtime,"index":0,"raids":raids}

## Moves people of one site until this frame's move budget is spent (no limit when
## frame_move_budget is zero). Returns true when done.
func continue_site(job:Dictionary,limited:=true)->bool:
	Aside.breathe()
	var life:Dictionary=job.life
	var people:Array=life.people
	var now:float=job.now
	var i:int=job.index
	while i<people.size():
		var person:Dictionary=people[i]
		i+=1
		var start := float(person.at)
		if now <= start or now - float(person.get("detailAt", -10)) < 0.25: continue
		var before:=work_units
		move_resident(job.state, job.site, person, now, job.tracks, job.runtime, movement)
		moves_left-=maxi(1,work_units-before)
		if movement.walkers.size() == Movement.CAPACITY: finish_walks(job)
		if limited and frame_move_budget>0 and moves_left<=0 and i<people.size():
			finish_walks(job)
			job.index=i
			return false
	finish_walks(job)
	job.index=i
	life.updated = now
	return true

func tick(state: Dictionary, delta: float, peace: bool, runtimes: Dictionary={}) -> void:
	Aside.breathe()
	var cities: Array = state.get("cities", [])
	var landmarks: Array = state.get("landmarks", [])
	var count := cities.size() + landmarks.size()
	if count == 0: return
	credit = minf(count, credit + delta * count / INTERVAL)
	var quota := floori(credit)
	credit -= quota
	moves_left=frame_move_budget
	if not pending.is_empty():
		# A site left half-done last frame continues first; people catch up to the new time.
		var resumed:=float(state.time)
		if pending.raids and resumed>float(pending.now):
			pending.tracks.append_array(local_tracks(state,pending.site,float(pending.now),resumed))
		pending.now=resumed
		if not continue_site(pending):
			credit=minf(credit+quota,float(count))
			return
		pending={}
	for i in quota:
		if frame_move_budget>0 and moves_left<=0:
			credit+=quota-i
			break
		cursor %= count
		var site: Dictionary = cities[cursor] if cursor < cities.size() else landmarks[cursor - cities.size()]
		cursor += 1
		if site.has("economy") or (site.get("kind") == "village" and not site.get("destroyedV276", false)):
			var runtime: Dictionary = runtimes.get(str(int(site.id)), {}) if site.has("economy") else {}
			if not site.get("districts",{}).is_empty() and runtime.has("nav"):
				var navs:Dictionary={Vector2i.ZERO:runtime.nav};var revisions:=[]
				for district:Dictionary in site.districts.values():
					var cell:=Vector2i(int(district.c)-int(site.c),int(district.r)-int(site.r))
					var key:="%d:%d:%d"%[int(site.id),int(district.c),int(district.r)]
					if runtimes.has(key):navs[cell]=runtimes[key].nav
				for cell:Vector2i in navs:revisions.append([cell,int(navs[cell].revision)])
				if not runtime.has("commutePaths"):runtime.commutePaths={}
				runtime=runtime.duplicate();runtime.districtNavs=navs;runtime.districtRevision=hash(revisions)
			var job:=begin_site(state, site, float(state.time), peace, runtime)
			# Preparing a site costs about as much as moving several people.
			moves_left-=SITE_MOVE_COST
			if not continue_site(job):
				pending=job
				credit=minf(credit+quota-i-1,float(count))
				return
