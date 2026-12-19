class_name MythicRules
extends RefCounted

const Water=preload("res://scripts/mythic_water.gd")
const Tribes=preload("res://scripts/mythic_tribes.gd")
const VillageLife=preload("res://scripts/mythic_village_life.gd")
const Catalog=preload("res://scripts/mythic_catalog.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Geo=preload("res://scripts/world_geography.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const Policy=preload("res://scripts/city_policy.gd")
const CartThefts=preload("res://scripts/cart_thefts.gd")
const STEP:=2.0
const MAX_HERD:=6
# Saved worlds without this marker keep their original sites and cadence.
const FRONTIER_VERSION:=1
const GOBLIN_FRONTIER_RANGE:=14.
const GOBLIN_FRONTIER_ROUTE:=30

static func site_budget(kind:String,scale:float)->int:
	var density:=1.8 if kind=="goblin" else 1.75 if kind=="orc" else 1.33
	return maxi(1,roundi(float(Catalog.entry(kind).count)*scale*density))

static func expedition_interval(data:Dictionary,kind:String)->float:
	var original:=float(Catalog.entry(kind).interval)
	if int(data.get("frontierVersion",0))<FRONTIER_VERSION:return original
	if kind=="goblin":return original*.75
	if kind in ["wolf","griffin","harpy"]:return original*.85
	return original

static func tile(value: Dictionary) -> Vector2i:
	return Vector2i(int(value.c),int(value.r))

static func distance(a: Dictionary,b: Dictionary) -> float:
	return Vector2(float(a.c)-float(b.c),float(a.r)-float(b.r)).length()

static func strength_scale(kind: String,now: float) -> float:
	if kind!="troll":return 1.0
	var hour:=fposmod(8.0+now/60.0,24.0)
	return 1.35 if hour>=18.0 or hour<6.0 else 0.65

static func ensure(state: Dictionary,grid: Array,starts: Array) -> void:
	Water.classify_lakes(grid)
	if state.has("mythicWorld"):
		for site: Dictionary in state.mythicWorld.sites:Water.sync_site(site,grid)
		return
	var data:={"version":Catalog.VERSION,"frontierVersion":FRONTIER_VERSION,"sites":[],"raids":[],"clock":0.0,"time":float(state.get("time",0)),"revision":0}
	state.mythicWorld=data
	if grid.is_empty():return
	var rng:=RandomNumberGenerator.new();rng.seed=int(state.get("seed",1))+487123
	var candidates: Array=[]
	for cell: Dictionary in grid:
		if not cell.get("land",false) or not Geo.traversable(cell):continue
		var safe:=true
		for start: Dictionary in starts:
			if distance(cell,start)<5.0:safe=false;break
		if not safe:continue
		for city: Dictionary in state.get("cities",[]):
			if distance(cell,city)<4.0:safe=false;break
		if not safe:continue
		candidates.append(cell)
	var banks:=candidates.filter(func(cell):return not cell.get("river",false) and not Water.bank(grid,tile(cell)).is_empty())
	var wet_banks:=banks.filter(func(cell):return Water.wet_bank(cell))
	var occupied: Array=state.get("landmarks",[]).duplicate()
	occupied.append_array(state.get("fantasySites",[]))
	var scale:=clampf(float(candidates.size())/18000.0,0.25,1.3)
	for kind: String in Catalog.KINDS:
		var spec: Dictionary=Catalog.entry(kind)
		var available: Array=banks if Water.tribe(kind) else candidates
		if available.is_empty():continue
		for j in site_budget(kind,scale):
			var pool:=available
			if kind=="goblin" and j%3==1 and not wet_banks.is_empty():pool=wet_banks
			var neighbour: Dictionary={}
			if kind=="orc":
				# Some clans start near another clan, or a goblin village. The
				# common start and occupied-tile exclusions still apply.
				var neighbours: Array=data.sites.filter(func(other):return other.kind==("goblin" if j%3==0 else "orc"))
				if not neighbours.is_empty():
					neighbour=neighbours[posmod(j+int(state.get("seed",1)),neighbours.size())]
					var local:=available.filter(func(cell):
						var d:=distance(cell,neighbour)
						return d>=3. and d<=4.)
					if not local.is_empty():pool=local
			# Reserve a frontier slot around each faction's start where a safe
			# bank and a practical land route coexist. No teleportation and no
			# settlement inside the existing start/city exclusion rings.
			var frontier_start:Dictionary={}
			var frontier:Array=[]
			if Water.tribe(kind) and j<starts.size():
				frontier_start=starts[j]
				var reach:=GOBLIN_FRONTIER_RANGE if kind=="goblin" else 12.
				frontier=available.filter(func(cell):
					var d:=distance(cell,frontier_start)
					return d>=5. and d<=reach)
			var best: Dictionary={};var score:=-INF;var frontier_score:=-INF;var frontier_best:Dictionary={}
			# Retain a global fallback for islands or a packed neighbourhood.
			var attempts:=mini(300,maxi(40,available.size()))
			for attempt in attempts:
				var try_frontier:=not frontier.is_empty() and attempt*3<attempts
				var source:=frontier if try_frontier else pool if attempt*2<attempts else available
				var cell: Dictionary=source[rng.randi_range(0,source.size()-1)]
				var near:=false
				for other: Dictionary in occupied:
					if distance(cell,other)<2.5:near=true;break
				if near:continue
				var suitability:=rng.randf()*3.0
				match str(spec.habitat):
					"forest":suitability+=7.0 if cell.get("biome","")=="forest" else 0.0
					"hills":suitability+=minf(8.0,float(cell.get("h",0))*0.25)
					"marsh":suitability+=5.0 if cell.get("river",false) else 0.0;suitability-=float(cell.get("h",0))*0.15
					"plains":suitability+=5.0 if cell.get("biome","")=="plains" else 0.0
				if kind=="orc" and Water.forest_edge(grid,tile(cell)):suitability+=7.
				if not neighbour.is_empty() and distance(cell,neighbour)<=4.:
					if suitability+6.>score:
						var link:=route(grid,cell,neighbour)
						if not link.is_empty() and link.size()<=8:suitability+=6.
				if kind=="goblin" and j%3==1 and Water.wet_bank(cell):suitability+=9.
				if try_frontier:
					var d:=distance(cell,frontier_start)
					var frontier_value:=suitability-d*.5
					if frontier_value>frontier_score:
						var link:=route(grid,cell,frontier_start)
						if not link.is_empty() and link.size()<=(GOBLIN_FRONTIER_ROUTE if kind=="goblin" else 24):
							frontier_best=cell;frontier_score=frontier_value
				elif suitability>score:best=cell;score=suitability
			if not frontier_best.is_empty():best=frontier_best
			if best.is_empty():continue
			var id: int=data.sites.size()+1
			var site:=new_site(kind,id,tile(best),int(state.get("seed",1)),int(state.get("ages",[0])[0]))
			if kind=="goblin" and not frontier_best.is_empty():site.frontierRoutesV1=true
			site.clock=rng.randf()*expedition_interval(data,kind)*0.45
			site.x=rng.randf_range(-32.0,32.0);site.z=rng.randf_range(-28.0,28.0)
			Water.sync_site(site,grid,true)
			data.sites.append(site);occupied.append(site)

static func new_site(kind: String,id: int,p: Vector2i,seed: int,player_age: int) -> Dictionary:
	var spec: Dictionary=Catalog.entry(kind)
	var site:={"id":id,"kind":kind,"c":p.x,"r":p.y,"x":0.0,"z":0.0,"homeC":p.x,"homeR":p.y,"age":maxi(0,player_age-1),"settled":kind=="orc" and player_age>0,"clock":0.0,"cooldown":0.0,"pacifiedUntil":0.0,"angerTeam":-1,"discovered":false,"cleared":false,"members":[],"loot":{},"phase":"idle","moves":0}
	var count:=5 if kind=="orc" else 3 if kind in ["goblin","wolf","harpy"] else 1
	for i in count:
		var stats: Dictionary=Catalog.orc_stats(site.age,i==count-1) if kind=="orc" else {"hp":spec.hp,"damage":spec.damage,"role":"melee"}
		site.members.append({"variant":Catalog.appearance(seed,id,i),"hp":stats.hp,"maxHp":stats.hp,"damage":stats.damage,"role":stats.role})
	if kind=="dragon":site.loot={"gold":120,"iron":20}
	elif kind=="stone_golem":site.loot={"stone":80,"gold":25}
	return site

static func alive(site: Dictionary) -> bool:
	if site.get("cleared",false):return false
	for member: Dictionary in site.get("members",[]):
		if float(member.hp)>0:return true
	return false

static func health(site: Dictionary) -> float:
	var total:=0.0
	for member: Dictionary in site.get("members",[]):total+=maxf(0,float(member.hp))
	return total

static func home_members(state: Dictionary,site: Dictionary) -> Array:
	var travelling: Array=[]
	for raid: Dictionary in state.mythicWorld.raids:
		if int(raid.site)==int(site.id):travelling.append(int(raid.get("member",0)))
	var result: Array=[]
	for i in site.members.size():
		if i not in travelling and float(site.members[i].hp)>0:result.append(site.members[i])
	return result

static func hurt_members(site: Dictionary,members: Array,amount: float) -> void:
	for member: Dictionary in members:
		var dealt:=minf(maxf(0,float(member.hp)),amount);member.hp=maxf(0,float(member.hp)-dealt);amount-=dealt
		if amount<=0:break
	if health(site)<=0:site.cleared=true;site.phase="defeated"

static func hurt(site: Dictionary,amount: float) -> void:
	hurt_members(site,site.members,amount)

static func event(state: Dictionary,site: Dictionary,message: String,team:=0) -> void:
	if team!=0:return
	if not state.has("events"):state.events=[]
	state.events.append({"time":state.get("time",0),"text":message,"creature":site.kind,"c":site.c,"r":site.r})
	while state.events.size()>40:state.events.pop_front()
	if not state.has("mythicMessages"):state.mythicMessages=[]
	state.mythicMessages.append(message)
	while state.mythicMessages.size()>8:state.mythicMessages.pop_front()

static func city_stock(city: Dictionary) -> Dictionary:
	var realms: Array=city.get("economy",{}).get("realms",[])
	var team:=int(city.get("team",0))
	return realms[team].get("resources",{}) if team>=0 and team<realms.size() else {}

static func buildings(city: Dictionary) -> Array:
	var result: Array=city.get("economy",{}).get("buildings",[]).duplicate()
	for district: Dictionary in city.get("districts",{}).values():result.append_array(district.get("economy",{}).get("buildings",[]))
	return result

static func active(building: Dictionary) -> bool:
	return bool(building.get("ready",false)) and float(building.get("hp",0))>0 and not building.get("disabled",false) and not building.get("virtual",false)

static func guards(state: Dictionary,city: Dictionary,flying:=false) -> float:
	var power:=0.0
	for b: Dictionary in buildings(city):
		if not active(b):continue
		if b.type in ["watchtower","stonetower","keep"]:power+=20.0 if float(b.get("assigned",0))>0 else 8.0
		elif not flying and b.type in ["palisade","woodgate","stonewall","gatehouse","reinforced_wall"]:power+=1.2
	for army: Dictionary in state.get("armies",[]):
		if int(army.team)!=int(city.team) or distance(army,city)>1.5:continue
		for unit: Dictionary in army_units(state,army):
			var def: Dictionary=Economy.DATA.data.troops.get(unit.kind,{})
			if not flying or float(def.get("range",0))>=8:power+=float(def.get("dmg",3))
	for unit: Dictionary in state.get("units",[]):
		var post: Variant=unit.get("garrison")
		if not post is Dictionary or int(unit.get("team",-1))!=int(city.team) or float(unit.get("hp",0))<=0:continue
		if distance(post,city)>0.1:continue
		var def: Dictionary=Economy.DATA.data.troops.get(unit.kind,{})
		if not flying or float(def.get("range",0))>=8:power+=float(def.get("dmg",3))
	return minf(power,160.0)

static func army_units(state: Dictionary,army: Dictionary) -> Array:
	var result: Array=[]
	for unit: Dictionary in state.get("units",[]):
		if int(unit.get("team",-1))!=int(army.team) or int(unit.get("armyId",0))!=int(army.get("id",0)) or float(unit.get("hp",0))<=0:continue
		if unit.get("garrison")!=null:continue
		result.append(unit)
	return result

static func route(grid: Array,a: Dictionary,b: Dictionary,flying:=false) -> Array:
	if flying:
		var result: Array=[];var p:=tile(a);var target:=tile(b)
		while p!=target:
			p+=Vector2i(signi(target.x-p.x),signi(target.y-p.y));result.append({"c":p.x,"r":p.y})
		return result
	if grid.is_empty():return []
	var path: Variant=Grid.find_path(grid,tile(a),tile(b),func(cell,_p):return Geo.traversable(cell))
	var result: Array=[]
	if path!=null:
		for p: Vector2i in path:result.append({"c":p.x,"r":p.y})
	return result

static func tick(state: Dictionary,grid: Array,dt: float) -> void:
	if not state.has("mythicWorld") or dt<=0 or not is_finite(dt):return
	var data: Dictionary=state.mythicWorld
	data.clock=float(data.get("clock",0))+dt
	# Preserve excess credit for accelerated tests without an unbounded frame spike.
	var iterations:=mini(32,floori(float(data.clock)/STEP))
	for i in iterations:
		data.clock-=STEP;data.time=float(data.get("time",state.get("time",0)))+STEP
		step(state,grid,STEP,float(data.time))

static func step(state: Dictionary,grid: Array,dt: float,now: float) -> void:
	var data: Dictionary=state.mythicWorld
	for city: Dictionary in state.get("cities",[]):
		for b: Dictionary in buildings(city):
			if b.type!="pasture" or not active(b):continue
			if not b.has("mythicHerd"):b.mythicHerd=MAX_HERD
			if Policy.sheltering(city):continue
			if float(b.get("assigned",0))>0 and int(b.mythicHerd)>=2 and int(b.mythicHerd)<MAX_HERD:
				b.mythicBirth=float(b.get("mythicBirth",0))+dt
				if float(b.mythicBirth)>=300:b.mythicBirth-=300;b.mythicHerd+=1
	for site: Dictionary in data.sites:
		if not alive(site):continue
		if not site.discovered and Campaign.visible_now(state,0,site):
			site.discovered=true;event(state,site,"Discovered: "+Catalog.title(site)+". Creature atlas · B")
		site.cooldown=maxf(0,float(site.get("cooldown",0))-dt)
		Water.supply(site,grid,now)
		if site.kind=="orc":
			advance_orcs(state,grid,site,dt)
			var sample_due:=now>=float(site.get("natureSampleAt",0))
			for team: int in Tribes.sample_nature(state,site,now):
				event(state,site,"The orcs now defend a larger area: felling or hunting has exhausted their surroundings.",team)
			if sample_due:
				var at:=int(site.r)*Grid.COLS+int(site.c)
				Tribes.sustain_orcs(site,at>=0 and at<grid.size() and grid[at].get("biome","")=="forest",now,not Water.dry(site))
				if site.settled and now>=float(site.get("barterUntil",0)):
					for other: Dictionary in data.sites:
						if other.kind!="orc" or int(other.id)==int(site.id) or not other.settled or not alive(other) or distance(site,other)>4.:continue
						if now<float(other.get("barterUntil",0)):continue
						var path:=route(grid,site,other)
						if path.is_empty() or path.size()>8:continue
						if Tribes.barter_orcs(site,other,now):break
		if site.kind=="goblin" and site.has("waterStore") and now>=float(site.get("nextGatherAt",0.)):
			site.nextGatherAt=now+30.
			var stores: Dictionary=site.get("campStores",{"food":4.,"wood":4.})
			stores.food=clampf(float(stores.food)+(1. if Water.dry(site) else 2.)-1.,0.,24.)
			stores.wood=minf(24.,float(stores.wood)+1.)
			site.campStores=stores
		VillageLife.update_duties(site,now,data.raids)
		if site.has("workshopTools") and now>=float(site.nextWorkAt):
			var working: bool=site.members.any(func(member):return member.get("duty","")=="craft")
			Water.workshop(site,now,not working)
		if float(site.get("pacifiedUntil",0))>now:continue
		if site.kind in ["forest_spirit","stone_golem"]:check_extraction(state,site)
		var radius: float=Catalog.entry(site.kind).radius
		if int(site.get("angerTeam",-1))>=0:radius=maxf(radius,1.25)
		if radius>0 and float(site.cooldown)<=0:territorial_encounter(state,site,radius,now)
		if site.kind in ["goblin","wolf","griffin","harpy"] and now>=float(state.get("peaceUntilV276",1200)):
			site.clock+=dt
			var interval:=expedition_interval(data,str(site.kind))
			if float(site.clock)>=interval and (site.kind!="goblin" or (VillageLife.period(now)=="night" and not Water.dry(site))):
				site.clock=0.0
				dispatch(state,grid,site,now)
				if site.kind=="goblin" and site.phase!="away":site.clock=maxf(0.,interval-60.)
		elif site.kind=="dragon" and int(site.get("angerTeam",-1))>=0:
			site.clock+=dt
			if float(site.clock)>=30.0 and float(site.get("retaliatedUntil",0))<=now:
				site.clock=0.0;dispatch(state,grid,site,now)
	for raid: Dictionary in data.raids.duplicate():advance_raid(state,grid,raid,dt,now)

static func advance_orcs(state: Dictionary,grid: Array,site: Dictionary,dt: float) -> void:
	var player_age:=int(state.get("ages",[0])[0]);var age:=maxi(0,player_age-1)
	if age!=int(site.age):
		for member: Dictionary in site.members:
			var stats:=Catalog.orc_stats(age,member.role=="stone_thrower")
			member.hp=float(stats.hp)*clampf(float(member.hp)/maxf(1,float(member.maxHp)),0,1)
			member.maxHp=stats.hp;member.damage=stats.damage
		site.age=age
	if player_age>=1 and not site.settled and (not site.has("waterStore") or not Water.bank(grid,tile(site)).is_empty()) and (not site.has("waterStore") or not site.has("migration")):
		if site.has("migration"):site.c=site.homeC;site.r=site.homeR
		site.settled=true;site.phase="idle";site.erase("migration");site.homeC=site.c;site.homeR=site.r
		state.mythicWorld.revision+=1
		if site.discovered:event(state,site,"The orc nomad camp has become a settled village.")
	if site.settled:return
	if site.has("migration"):
		site.travel=float(site.get("travel",0))+dt
		if float(site.travel)>=12.0 and not site.migration.is_empty():
			site.travel-=12.0;var next: Dictionary=site.migration.pop_front();site.c=next.c;site.r=next.r
			state.mythicWorld.revision+=1
		if site.migration.is_empty():site.erase("migration");site.phase="idle";site.homeC=site.c;site.homeR=site.r
		return
	if float(site.cooldown)>0:return
	site.clock+=dt
	if float(site.clock)<180.0:return
	site.clock=0.0;site.moves+=1
	var rng:=RandomNumberGenerator.new();rng.seed=int(state.get("seed",1))+int(site.id)*113+int(site.moves)*19
	for attempt in 12:
		var target:={"c":clampi(int(site.c)+rng.randi_range(-4,4),0,Grid.COLS-1),"r":clampi(int(site.r)+rng.randi_range(-4,4),0,Grid.ROWS-1)}
		if distance(site,target)<2:continue
		var cell:=Water.at(grid,tile(target))
		if site.has("waterStore") and (cell.get("river",false) or Water.bank(grid,tile(target)).is_empty()):continue
		var occupied:=false
		for city: Dictionary in state.get("cities",[]):
			if distance(city,target)<4:occupied=true;break
		for other: Dictionary in state.mythicWorld.sites:
			if other.id!=site.id and distance(other,target)<2:occupied=true;break
		if occupied:continue
		var path:=route(grid,site,target)
		if path.is_empty() or path.size()>10:continue
		site.migration=path;site.travel=0.0;site.phase="migrate";break

static func check_extraction(state: Dictionary,site: Dictionary) -> void:
	if int(site.get("angerTeam",-1))>=0:return
	var types: Array=["lumber"] if site.kind=="forest_spirit" else ["quarry","mine","coppermine","tinmine","gem_mine"]
	for city: Dictionary in state.get("cities",[]):
		var contexts: Array=[city];contexts.append_array(city.get("districts",{}).values())
		for context: Dictionary in contexts:
			if distance(context,site)>1.5:continue
			for b: Dictionary in context.get("economy",{}).get("buildings",[]):
				if b.type in types and active(b) and float(b.get("assigned",0))>0:
					site.angerTeam=int(city.team);site.phase="alert"
					event(state,site,Catalog.title(site)+": the guardian woke because of the work. Bring an offering to make peace.",int(city.team));return

static func territorial_encounter(state: Dictionary,site: Dictionary,radius: float,now: float) -> void:
	if site.kind=="unicorn":return
	var defenders:=home_members(state,site)
	if defenders.is_empty():return
	for army: Dictionary in state.get("armies",[]):
		if army.get("embarked")!=null or army.get("hiddenInBandV274",false) or distance(site,army)>Tribes.range_for(site,int(army.team),radius):continue
		if state.get("battle")!=null:continue
		var units:=army_units(state,army)
		if units.is_empty():continue
		if site.kind in ["dragon","forest_spirit","stone_golem"] and int(army.team)!=int(site.get("angerTeam",-1)):continue
		if float(site.get("warningUntil",0))>now:return
		if site.get("warnedArmy","")!="%s:%s"%[army.team,army.get("id",0)]:
			site.warnedArmy="%s:%s"%[army.team,army.get("id",0)];site.warningUntil=now+8.0;site.phase="alert"
			event(state,site,Catalog.title(site)+": back away from the nest! Attack in 8 seconds.",int(army.team));return
		var attack:=0.0;var counter:=0.0
		for member: Dictionary in defenders:
			if float(member.hp)>0:attack+=float(member.damage)
		for unit: Dictionary in units:
			counter+=float(Economy.DATA.data.troops.get(unit.kind,{}).get("dmg",3))
		attack*=strength_scale(site.kind,now)
		# One exchange every six seconds. Leaving the radius immediately ends combat.
		hurt_members(site,defenders,counter*1.5)
		var each:=attack*1.5/float(units.size())
		for unit: Dictionary in units:unit.hp=maxf(0,float(unit.hp)-each)
		site.phase="attack";site.cooldown=6.0;site.combatUntil=now+6.0
		if not alive(site):event(state,site,Catalog.title(site)+": the guardians are defeated. The spoils can be taken from the nest.",int(army.team))
		return
	if territorial_civilians(state,site,radius,now):return
	if float(site.get("combatUntil",0))<=now:
		site.erase("warnedArmy");site.erase("warningUntil")
		if site.phase=="attack" or site.phase=="alert":site.phase="idle"

static func territorial_civilians(state: Dictionary,site: Dictionary,radius: float,now: float) -> bool:
	if state.get("battle")!=null:return false
	var migration:Dictionary=state.get("migrationV274",{})
	for category: String in ["settlers","shipments"]:
		# Founding bands travel together with their hidden escort. This tick
		# runs before end_migration, including the frame that founds towns.
		if category=="settlers" and not migration.is_empty() and not migration.get("done",false):continue
		for actor: Dictionary in state.get(category,[]).duplicate():
			if not actor.has("c") or not actor.has("r") or actor.get("embarked")!=null or actor.get("mode","")=="sea" or distance(site,actor)>Tribes.range_for(site,int(actor.get("team",0)),radius):continue
			var team:=int(actor.get("team",0))
			if site.kind in ["dragon","forest_spirit","stone_golem"] and team!=int(site.get("angerTeam",-1)):continue
			var identity:="%s:%s:%s"%[category,team,actor.get("id",0)]
			if float(site.get("warningUntil",0))>now:return true
			if site.get("warnedArmy","")!=identity:
				site.warnedArmy=identity;site.warningUntil=now+8.0;site.phase="alert"
				event(state,site,Catalog.title(site)+": a settler or caravan came close to a nest. Back away!",team);return true
			var attack:=0.0
			for member: Dictionary in home_members(state,site):
				if float(member.hp)>0:attack+=float(member.damage)
			attack*=strength_scale(site.kind,now)
			actor.mythicHp=maxf(0,float(actor.get("mythicHp",60))-attack*.5)
			site.phase="attack";site.cooldown=6.0;site.combatUntil=now+6
			if float(actor.mythicHp)<=0:
				actor.mythicDefeated=true
				for key: String in actor.get("goods",actor.get("cargo",{})):
					site.loot[key]=float(site.loot.get(key,0))+float(actor.get("goods",actor.get("cargo",{}))[key])
				state[category].erase(actor)
				event(state,site,Catalog.title(site)+": "+("kaubavoor" if category=="shipments" else "asunik")+" fell victim to the nest's guardians.",team)
			return true
	return false

## A lone goblin lies in wait on a trade road near its hideout.
static func ambush_cart(state: Dictionary,grid: Array,site: Dictionary,now: float) -> bool:
	var step_time:=12. if "carpentry" in site.get("crafts",[]) else 14.0
	var plan:=CartThefts.plan_ambush(state,site,now,step_time,func(a,b):return route(grid,a,b))
	if plan.is_empty():return false
	var raid:={"id":"%s-%d"%[site.id,int(now)],"site":site.id,"kind":site.kind,"c":site.c,"r":site.r,"fromC":site.c,"fromR":site.r,"path":[],"travel":0.0,"stepTime":step_time,"phase":"outbound","target":-1,"team":0,"cargo":{},"variant":site.members[0].variant,"started":now}
	for i in site.members.size():
		var goblin: Dictionary=site.members[i]
		if float(goblin.hp)>0 and goblin.get("duty","") in ["loot","sneak","patrol","carry","trap","salvage"]:
			raid.member=i;raid.variant=goblin.variant;break
	if not raid.has("member"):
		for i in site.members.size():
			if float(site.members[i].hp)>0:raid.member=i;raid.variant=site.members[i].variant;break
	if not raid.has("member"):return false
	CartThefts.ambush_raid(raid,plan,now)
	state.mythicWorld.raids.append(raid)
	site.phase="away"
	return true

static func goblin_frontier_busy(data:Dictionary,city_id:int)->bool:
	if int(data.get("frontierVersion",0))<FRONTIER_VERSION:return false
	for raid:Dictionary in data.raids:
		# Multiple settlements may share a frontier; prevent simultaneous
		# raids against one city (including all of its outlying districts).
		if raid.kind=="goblin" and int(raid.get("target",-1))==city_id and raid.phase in ["outbound","strike"]:return true
	return false

static func goblin_target(state: Dictionary,grid: Array,site: Dictionary) -> Dictionary:
	var candidates:=[]
	var tribal_range:float=Catalog.entry("goblin").range
	var frontier:bool=site.get("frontierRoutesV1",false)
	var range_:float=GOBLIN_FRONTIER_RANGE if frontier else tribal_range
	var known:Array=site.get("crafts",[])
	for city: Dictionary in state.get("cities",[]):
		if city.get("districtOf")!=null or goblin_frontier_busy(state.mythicWorld,int(city.id)):continue
		var stock:=city_stock(city)
		var carryable:=0.
		for key: String in ["gold","bread","wood","iron","bronze"]:carryable+=minf(8.,floorf(float(stock.get(key,0))*.08))
		if carryable<=0.:continue
		for context: Dictionary in [city]+city.get("districts",{}).values():
			var d:=distance(site,context)
			if d>range_:continue
			var storage: Dictionary={}
			for b: Dictionary in context.get("economy",{}).get("buildings",[]):
				if b.type in ["warehouse","hall","cellar"] and active(b):
					if storage.is_empty() or (b.type=="warehouse" and storage.type!="warehouse"):storage=b
			if storage.is_empty():continue
			var at:={"team":city.team,"c":context.c,"r":context.r,"economy":context.economy}
			var penalty:=12. if guards(state,at)>=18. else 0.
			candidates.append({"id":city.id,"team":city.team,"name":city.name,"c":context.c,"r":context.r,"building":storage,"rank":d+penalty-carryable*.06})
	if not "orc_tools" in known:
		for camp: Dictionary in state.mythicWorld.sites:
			if camp.kind!="orc" or not camp.settled or not alive(camp) or camp.has("migration"):continue
			var d:=distance(site,camp)
			if d>tribal_range:continue
			candidates.append({"id":-1,"team":-1,"c":camp.c,"r":camp.r,"tribeTarget":camp.id,"rank":d+2.})
	candidates.sort_custom(func(a,b):
		if not is_equal_approx(float(a.rank),float(b.rank)):return a.rank<b.rank
		return "%d:%d:%d:%d"%[a.team,a.id,a.c,a.r] < "%d:%d:%d:%d"%[b.team,b.id,b.c,b.r])
	for target: Dictionary in candidates.slice(0,8):
		var path:=route(grid,site,target)
		if path.is_empty() and tile(site)!=tile(target):continue
		var route_limit:=GOBLIN_FRONTIER_ROUTE if frontier and not target.has("tribeTarget") else int(tribal_range)*3
		if path.size()>route_limit:continue
		target.route=path
		return target
	return {}

static func dispatch(state: Dictionary,grid: Array,site: Dictionary,now: float) -> void:
	for active_raid: Dictionary in state.mythicWorld.raids:
		if active_raid.site==site.id:return
	if site.kind=="goblin" and ambush_cart(state,grid,site,now):return
	var best:=float(Catalog.entry(site.kind).range)+1.0;var target: Dictionary=goblin_target(state,grid,site) if site.kind=="goblin" else {}
	for city: Dictionary in ([] if site.kind=="goblin" else state.get("cities",[])):
		if city.get("districtOf")!=null:continue
		if site.kind=="dragon" and int(city.team)!=int(site.angerTeam):continue
		if site.kind=="harpy":continue
		if site.kind in ["wolf","griffin"] and Policy.sheltering(city):continue
		var contexts: Array=[city]
		if site.kind!="dragon":contexts.append_array(city.get("districts",{}).values())
		for context: Dictionary in contexts:
			var d:=distance(site,context)
			if d>=best:continue
			var eligible: bool=site.kind=="dragon";var destination: Dictionary={}
			for b: Dictionary in context.get("economy",{}).get("buildings",[]):
				if not active(b):continue
				if (site.kind in ["wolf","griffin"] and b.type=="pasture" and int(b.get("mythicHerd",MAX_HERD))>0) or (site.kind=="goblin" and b.type in ["warehouse","hall","cellar"]) or (site.kind=="dragon" and b.type=="hall"):
					eligible=true;destination=b;break
			if eligible:
				target={"id":city.id,"team":city.team,"name":city.name,"c":context.c,"r":context.r,"building":destination};best=d
	if site.kind=="harpy":
		for shipment: Dictionary in state.get("shipments",[]):
			if not shipment.has("c") or not shipment.has("r"):continue
			var d:=distance(site,shipment)
			if d<best and not shipment.get("goods",{}).is_empty():target=shipment;best=d
	if target.is_empty():return
	var path:Array=target.route if target.has("route") else route(grid,site,target,Catalog.flying(site.kind))
	if path.is_empty() and not (site.kind=="goblin" and tile(site)==tile(target)):return
	var raid:={"id":"%s-%d"%[site.id,int(now)],"site":site.id,"kind":site.kind,"c":site.c,"r":site.r,"fromC":site.c,"fromR":site.r,"path":path,"travel":0.0,"stepTime":1.6 if site.kind=="harpy" else 8.0 if Catalog.flying(site.kind) else 14.0,"phase":"outbound","target":target.get("id",-1),"team":int(target.get("team",0)),"cargo":{},"variant":site.members[0].variant,"started":now,"targetC":target.c,"targetR":target.r}
	if target.has("tribeTarget"):
		raid.tribeTarget=target.tribeTarget
		var camp:=site_by_id(state,int(target.tribeTarget))
		var material_door: Vector2=VillageLife.layout(camp).wood
		raid.targetX=float(camp.get("x",0))+material_door.x;raid.targetZ=float(camp.get("z",0))+material_door.y
	if site.kind=="goblin" and "carpentry" in site.get("crafts",[]):raid.stepTime=12.
	if target.has("building"):
		var building: Dictionary=target.building
		if site.kind=="goblin":
			raid.storeType=building.type;raid.storeX=float(building.get("x",0));raid.storeZ=float(building.get("z",0))
		raid.buildingId=building.get("id",-1);raid.targetX=float(building.get("x",0));raid.targetZ=float(building.get("z",0))+5.0
	for i in site.members.size():
		if float(site.members[i].hp)>0:raid.member=i;raid.variant=site.members[i].variant;break
	if site.kind=="goblin":
		for i in site.members.size():
			var goblin: Dictionary=site.members[i]
			if float(goblin.hp)>0 and goblin.get("duty","") in ["loot","sneak","patrol","carry","trap","salvage"]:
				raid.member=i;raid.variant=goblin.variant;break
	if raid.team==0 and site.kind!="harpy":
		raid.strikeNotBefore=now+28.
		var marker := {"kind":site.kind,"c":target.c,"r":target.r}
		event(state,marker,str(target.name)+" · "+raid_advice(site.kind),0)
	state.mythicWorld.raids.append(raid)
	site.phase="away"
	if site.kind=="dragon":site.retaliatedUntil=now+600.0
	if site.kind=="harpy" and site.discovered:event(state,site,Catalog.entry(site.kind).name+" is moving towards a caravan.",raid.team)

static func raid_advice(kind: String) -> String:
	match kind:
		"wolf": return "Wolf tracks on the pasture. Put the herd under cover or bring guards."
		"griffin": return "A griffin is circling over the pasture. Put the herd under cover or bring archers."
		"goblin": return "Goblin tracks were spotted in the store. Assign workers to guard duty or bring defenders."
		"dragon": return "A dragon is approaching. Man the towers and gather your ranged fighters."
	return ""

static func incoming_warning(state: Dictionary,city: Dictionary) -> String:
	for raid: Dictionary in state.get("mythicWorld",{}).get("raids",[]):
		if int(raid.get("target",-1))!=int(city.id) or int(raid.get("team",-1))!=int(city.team):continue
		if raid.get("phase","") not in ["outbound","strike"]:continue
		var advice:=raid_advice(str(raid.kind))
		if not advice.is_empty():return advice
	return ""

static func site_by_id(state: Dictionary,id: int) -> Dictionary:
	for site: Dictionary in state.get("mythicWorld",{}).get("sites",[]):
		if int(site.id)==id:return site
	return {}

static func advance_raid(state: Dictionary,grid: Array,raid: Dictionary,dt: float,now: float) -> void:
	var site:=site_by_id(state,int(raid.site))
	if site.is_empty() or not alive(site) or float(site.members[int(raid.get("member",0))].hp)<=0:
		if not site.is_empty() and alive(site):site.phase="idle"
		return_cargo(state,raid);state.mythicWorld.raids.erase(raid);return
	if raid.kind=="harpy" and raid.phase=="outbound":
		var quarry: Dictionary={}
		for cargo: Dictionary in state.get("shipments",[]):
			if str(cargo.get("id",""))==str(raid.target):quarry=cargo;break
		if quarry.is_empty():
			raid.phase="returning";raid.path=route(grid,raid,site,true)
		elif distance(raid,quarry)<=1.0:
			raid.c=quarry.c;raid.r=quarry.r;raid.phase="strike";raid.travel=0;raid.path=[]
		else:raid.path=route(grid,raid,quarry,true)
	# A defending army can intercept either leg, recovering stolen goods.
	for army: Dictionary in state.get("armies",[]):
		if army.get("embarked")!=null or distance(army,raid)>0.6:continue
		var men:=army_units(state,army)
		var attack:=0.0
		for unit: Dictionary in men:
			var def: Dictionary=Economy.DATA.data.troops.get(unit.kind,{})
			if not Catalog.flying(site.kind) or float(def.get("range",0))>=8.0:attack+=float(def.get("dmg",3))
		if attack<=0:continue
		var raider: Dictionary=site.members[int(raid.get("member",0))]
		var counter:=float(raider.damage)*dt*.25/maxi(1,men.size())
		for unit: Dictionary in men:unit.hp=maxf(0,float(unit.hp)-counter)
		raider.hp=maxf(0,float(raider.hp)-attack*dt*.25)
		if float(raider.hp)<=0:
			site.phase="idle" if alive(site) else "defeated"
			return_cargo(state,raid);event(state,site,Catalog.entry(site.kind).name+" was stopped on the way. The stolen goods were returned.",int(army.team));state.mythicWorld.raids.erase(raid);return
	if raid.has("cartTarget"):
		if CartThefts.advance(state,raid,site,dt,now,func(a,b):return route(grid,a,b))=="home":
			finish_raid(state,raid,site)
		return
	if raid.phase=="strike":
		raid.travel+=dt
		if now<float(raid.get("strikeNotBefore",0.)) or float(raid.travel)<(2.0 if raid.kind=="harpy" else 8.0):return
		resolve_raid(state,raid,site,now);raid.phase="returning";raid.travel=0.0
		raid.path=route(grid,raid,site,Catalog.flying(site.kind))
		if raid.path.is_empty():finish_raid(state,raid,site)
		return
	raid.travel+=dt
	while float(raid.travel)>=float(raid.stepTime) and not raid.path.is_empty():
		raid.travel-=float(raid.stepTime);raid.fromC=raid.c;raid.fromR=raid.r
		var next: Dictionary=raid.path.pop_front();raid.c=next.c;raid.r=next.r
	if not raid.path.is_empty():return
	if raid.phase=="outbound":raid.phase="strike";raid.travel=0.0
	else:finish_raid(state,raid,site)

static func finish_raid(state: Dictionary,raid: Dictionary,site: Dictionary) -> void:
	if tile(raid)!=tile(site):
		return_cargo(state,raid);site.phase="idle";state.mythicWorld.raids.erase(raid);return
	if raid.kind=="goblin" and Tribes.adapt(site,str(raid.get("craftSample",""))) and site.get("discovered",false):
		event(state,site,"The goblins adapted a stolen technique: "+Tribes.CRAFT_NAMES[raid.craftSample]+".")
	if raid.has("theftId"):
		CartThefts.hidden(state,raid)
		if CartThefts.grown_public(state,site):
			var near: Dictionary={}
			for city: Dictionary in state.get("cities",[]):
				if near.is_empty() or distance(city,site)<distance(near,site):near=city
			if not near.is_empty():event(state,site,str(near.name)+": goblins have hoarded many stolen goods in their village nearby.",int(near.team))
	for key: String in raid.cargo:site.loot[key]=float(site.loot.get(key,0))+float(raid.cargo[key])
	site.phase="idle";state.mythicWorld.raids.erase(raid)

static func return_cargo(state: Dictionary,raid: Dictionary) -> void:
	if raid.has("cartTarget") or raid.has("theftId"):
		CartThefts.give_back(state,raid);return
	if raid.kind=="goblin" and raid.has("tribeTarget"):
		var origin:=site_by_id(state,int(raid.tribeTarget))
		if not origin.is_empty() and origin.has("campStores"):
			origin.campStores.wood=minf(24.,float(origin.campStores.wood)+float(raid.cargo.get("wood",0.)))
		return
	if raid.kind=="harpy":
		for shipment: Dictionary in state.get("shipments",[]):
			if str(shipment.get("id",""))!=str(raid.target):continue
			for key: String in raid.cargo:shipment.goods[key]=float(shipment.goods.get(key,0))+float(raid.cargo[key])
			return
		return
	for city: Dictionary in state.get("cities",[]):
		if int(city.id)!=int(raid.target):continue
		var stock:=city_stock(city)
		for key: String in raid.cargo:stock[key]=float(stock.get(key,0))+float(raid.cargo[key])
		return

static func resolve_raid(state: Dictionary,raid: Dictionary,site: Dictionary,now: float) -> void:
	if raid.kind=="goblin" and raid.has("tribeTarget"):
		var camp:=site_by_id(state,int(raid.tribeTarget))
		if not camp.is_empty() and camp.kind=="orc" and alive(camp) and camp.settled and tile(raid)==tile(camp):
			var stores: Dictionary=camp.get("campStores",{})
			if float(stores.get("wood",0.))>=1.:
				stores.wood-=1.
				raid.cargo.wood=1.
				raid.craftSample="orc_tools"
		return
	var city: Dictionary={}
	for candidate: Dictionary in state.get("cities",[]):
		if int(candidate.id)==int(raid.target):city=candidate;break
	if site.kind=="harpy":
		for shipment: Dictionary in state.get("shipments",[]):
			if str(shipment.get("id",""))!=str(raid.target) or not shipment.has("c") or distance(shipment,raid)>1.5:continue
			for food: String in ["bread","grain","meat"]:
				var amount:=minf(5.0,float(shipment.get("goods",{}).get(food,0)))
				if amount>0:shipment.goods[food]-=amount;raid.cargo[food]=amount;break
		return
	if city.is_empty() or int(city.team)!=int(raid.team):return
	var context: Dictionary=city
	for district: Dictionary in city.get("districts",{}).values():
		if int(district.c)==int(raid.get("targetC",raid.c)) and int(district.r)==int(raid.get("targetR",raid.r)):context=district;break
	var at: Dictionary={"team":city.team,"c":context.c,"r":context.r,"economy":context.economy}
	var defence:=guards(state,at,Catalog.flying(site.kind))
	var threshold:=18.0 if site.kind=="goblin" else 14.0 if site.kind=="wolf" else 28.0 if site.kind=="griffin" else 90.0
	if defence>=threshold:
		var raider: Dictionary=site.members[int(raid.get("member",0))]
		raider.hp=maxf(0,float(raider.hp)-defence*.6)
		if health(site)<=0:site.cleared=true;site.phase="defeated"
		event(state,site,str(city.name)+": the defenders drove the creature back.",int(city.team));return
	var stock:=city_stock(city)
	match str(site.kind):
		"goblin":
			if tile(context)!=Vector2i(int(raid.get("targetC",raid.c)),int(raid.get("targetR",raid.r))):return
			var storage_exists:=false
			for storage: Dictionary in context.economy.buildings:
				if storage.type not in ["warehouse","hall","cellar"] or not active(storage):continue
				# Old saves lack the target footprint and keep their original fallback.
				if raid.has("storeType") and (storage.type!=raid.storeType or absf(float(storage.get("x",0))-float(raid.storeX))>.1 or absf(float(storage.get("z",0))-float(raid.storeZ))>.1):continue
				if int(raid.get("buildingId",-1))>=0 and int(storage.get("id",-1))!=int(raid.buildingId):continue
				storage_exists=true;break
			if not storage_exists:return
			if CartThefts.steal_private(state,raid,city,now):return
			for key: String in ["gold","bread","wood","iron","bronze"]:
				var amount:=minf(8.0,floorf(float(stock.get(key,0))*.08))
				if amount>0:stock[key]-=amount;raid.cargo[key]=amount
			var sample:=Tribes.craft_for_storage(context,raid.cargo,site)
			if not sample.is_empty():raid.craftSample=sample
			if not raid.cargo.is_empty():event(state,site,str(city.name)+": a goblin stole goods from the store. It is fleeing to its village!",int(city.team))
		"wolf","griffin":
			if Policy.sheltering(city):
				event(state,site,str(city.name)+": the herd taken under cover is unharmed.",int(city.team))
				return
			for pasture: Dictionary in context.economy.buildings:
				if pasture.type!="pasture" or not active(pasture) or int(pasture.get("mythicHerd",MAX_HERD))<=0:continue
				if site.kind=="wolf" and float(pasture.get("assigned",0))>=1.0 and defence>=5.0:return
				pasture.mythicHerd=maxi(0,int(pasture.get("mythicHerd",MAX_HERD))-1)
				pasture.mythicAttackAt=now;raid.cargo.meat=1
				event(state,site,str(city.name)+": "+Catalog.entry(site.kind).name.to_lower()+" killed one head of livestock.",int(city.team));break
		"dragon":
			var hits:=0
			for b: Dictionary in context.economy.buildings:
				if not active(b) or b.type in ["road","field"]:continue
				b.hp=maxf(1,float(b.hp)-maxf(20,120-defence));b.mythicScorchedUntil=now+90;hits+=1
				if hits>=3:break
			site.angerTeam=-1
			state.mythicWorld.fireRevision=int(state.mythicWorld.get("fireRevision",0))+1
			event(state,site,str(city.name)+": the dragon scorched buildings and returned to its treasure cave.",int(city.team))

static func nearby_party(state: Dictionary,site: Dictionary,team:=0) -> Dictionary:
	for army: Dictionary in state.get("armies",[]):
		if int(army.team)==team and army.get("embarked")==null and distance(army,site)<=1.5 and not army_units(state,army).is_empty():return army
	for person: Dictionary in state.get("settlers",[]):
		if int(person.team)==team and person.get("embarked")==null and distance(person,site)<=1.5:return person
	return {}

static func nearest_stock(state: Dictionary,site: Dictionary,team:=0) -> Dictionary:
	var closest:=INF;var result: Dictionary={}
	for city: Dictionary in state.get("cities",[]):
		if int(city.team)!=team:continue
		var d:=distance(city,site)
		if d<closest:closest=d;result=city_stock(city)
	if not result.is_empty():return result
	var actor:=nearby_party(state,site,team)
	if not actor.is_empty():
		if not actor.has("cargo"):actor.cargo={}
		return actor.cargo
	return {}

static func act(state: Dictionary,id: int,action: String,team:=0) -> Dictionary:
	var site:=site_by_id(state,id)
	if site.is_empty() or nearby_party(state,site,team).is_empty():return {"error":"Bring a settler or an army next to the nest."}
	var now:=float(state.get("time",0));var stock:=nearest_stock(state,site,team)
	match action:
		"offer":
			if site.kind not in ["troll","forest_spirit","bog_beast","stone_golem","unicorn","dragon"] or not alive(site):return {"error":"This creature does not accept offerings."}
			if float(site.get("giftCooldown",0))>now:return {"error":"The creature has already accepted an offering."}
			var kind: String="wood" if site.kind=="forest_spirit" else "stone" if site.kind=="stone_golem" else "gold" if site.kind=="dragon" else "bread"
			var cost:=20.0 if kind in ["wood","stone","gold"] else 10.0
			if not Economy.can_afford(stock,{kind:cost}):return {"error":"Not enough stores for an offering."}
			Economy.spend_resources(stock,{kind:cost});site.pacifiedUntil=now+300.0;site.giftCooldown=now+180.0;site.angerTeam=-1;site.phase="idle"
			for raid: Dictionary in state.mythicWorld.raids:
				if int(raid.site)==id and Catalog.flying(site.kind):
					raid.phase="returning";raid.travel=0;raid.path=route([],raid,site,true)
			if site.kind=="unicorn":
				for army: Dictionary in state.get("armies",[]):
					if int(army.team)!=team or distance(army,site)>1.5:continue
					for unit: Dictionary in army_units(state,army):unit.hp=minf(float(Economy.DATA.data.troops.get(unit.kind,{}).get("hp",unit.hp)),float(unit.hp)+80.0)
			if site.kind=="forest_spirit":
				for city: Dictionary in state.get("cities",[]):
					if int(city.team)==team and distance(city,site)<=4:city.mythicBlessingUntil=now+300.0
			return {"ok":true,"text":"Offering accepted. The peace lasts five game minutes."}
		"loot":
			if site.loot.is_empty():return {"error":"There are no spoils here right now."}
			if alive(site) and site.kind!="dragon":return {"error":"The spoils are guarded."}
			if site.kind=="dragon" and alive(site):site.angerTeam=team;site.clock=0.0;site.phase="alert";site.pacifiedUntil=0.0
			for key: String in site.loot:stock[key]=float(stock.get(key,0))+float(site.loot[key])
			site.loot={}
			return {"ok":true,"text":"Treasure taken. The dragon is preparing its revenge!" if alive(site) and site.kind=="dragon" else "Spoils collected."}
		"attack":
			if not alive(site):return {"error":"The nest has already been defeated."}
			var party:=nearby_party(state,site,team)
			if not state.get("armies",[]).has(party):return {"error":"You need an army to attack."}
			site.angerTeam=team;site.pacifiedUntil=0.0;site.warningUntil=0.0;site.warnedArmy="%s:%s"%[team,party.get("id",0)];site.phase="alert"
			if site.kind=="unicorn":site.cleared=true;site.phase="flee";return {"ok":true,"text":"The unicorn fled. This grove's healing is no longer available."}
			return {"ok":true,"text":"The creature is agitated. A fight begins near the nest."}
	return {"error":"Unknown action."}

static func restock(city: Dictionary,pasture: Dictionary) -> bool:
	if pasture.get("type","")!="pasture" or not active(pasture) or int(pasture.get("mythicHerd",MAX_HERD))>=MAX_HERD:return false
	var stock:=city_stock(city)
	if not Economy.can_afford(stock,{"gold":12,"bread":5}):return false
	Economy.spend_resources(stock,{"gold":12,"bread":5});pasture.mythicHerd=mini(MAX_HERD,int(pasture.get("mythicHerd",0))+2)
	return true
