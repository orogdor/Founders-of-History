class_name BuilderSim
extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const ResearchEffects=preload("res://scripts/research_effects.gd")
const Shifts=preload("res://scripts/resident_shifts.gd")
const Nav = preload("res://scripts/local_navigation.gd")
const Econ = preload("res://scripts/economy_rules.gd")
const Bonuses = preload("res://scripts/production_bonuses.gd")
const Operations=preload("res://scripts/building_operations.gd")
const HouseSites=preload("res://scripts/house_site_plans.gd")
const FortProfileTypes=preload("res://scripts/fortification_profile.gd")

# Deliveries and labour on a paid section also advance the Bronze project
# when the standing stone wall is being converted into a stone gate.
static func record_masonry_work(city:Dictionary,job:Dictionary,owner:Dictionary,now:float)->void:
	if city.get("masonrySupplyWork",false) and not owner.get("outerRingV184",job.get("outerRingV184",false)) and job.get("targetType",job.get("type","")) in ["stonewall","gatehouse","stonetower"]:
		city.bronzeMasonryProgressAt=now

static func site_key(context:Dictionary,index:int,upgrade:bool)->String:
	return "%d:%d:%d%s"%[int(context.c),int(context.r),index,":upgrade" if upgrade else ""]

# Construction is paid once, and materialsRemaining falls only on delivery.
# Account for carts already en route before dispatching more. Older saves
# can have several carts claiming the same units. Drop only the duplicate
# claims, without refunding or consuming any of the original reservation.
static func unladen_materials(city:Dictionary,jobs:Array,workers:Array,count:int)->Dictionary:
	Aside.breathe()
	var available:Dictionary={}
	for task:Dictionary in jobs:
		var key:=site_key(task.get("ctx",city),int(task.index),task.has("owner"))
		available[key]=maxf(0.,float(task.building.get("materialsRemaining",0)))
	for i in mini(count,workers.size()):
		var worker:Dictionary=workers[i]
		var key:=str(worker.get("materialJob",""))
		var load_size:=float(worker.get("materialLoad",0))
		if load_size<=0. or not available.has(key) or worker.get("recallLoad",false) or worker.has("returnForMasonry"):continue
		var carried:=minf(load_size,float(available[key]))
		available[key]-=carried
		if carried==load_size:continue
		worker.materialLoad=carried
		worker.carried=carried
		if carried==0.:
			worker.materialJob=null
			worker.materialDepot=null
			worker.job=null
	return available

static func load_cart(worker:Dictionary,key:String,available:Dictionary,capacity:=24.)->void:
	var amount:=minf(capacity,float(available[key]))
	available[key]-=amount
	worker.materialLoad=amount
	worker.carried=amount
	worker.status=TranslationServer.translate("Collected building materials")

# Reserve existing assignments before giving newly free builders a site. A
# loaded cart completes its delivery even when another district places an order.
static func assign_sites(city:Dictionary,jobs:Array,workers:Array,active:int)->Array:
	Aside.breathe()
	var count:=mini(active,workers.size())
	var assignments:Array=[]
	if jobs.is_empty() or count<=0:return assignments
	if jobs.size()==1:
		var task:Dictionary=jobs[0]
		var key:=site_key(task.get("ctx",city),int(task.index),task.has("owner"))
		for i in count:
			workers[i].job=key
			assignments.append(0)
		return assignments
	assignments.resize(count)
	assignments.fill(-1)
	var by_key:Dictionary={};var replacement:=-1;var starter:=-1
	var loads:Array[int]=[]
	loads.resize(jobs.size())
	loads.fill(0)
	var own_roster:bool=int(city.get("team",-1))==0 and not city.get("builderManual",false) and city.get("laborPriority","balanced") in ["balanced","building"]
	var realms:Array=city.get("economy",{}).get("realms",[])
	var urgent_home:=false
	var timber_job:=-1
	var short_of_wood:=false
	if own_roster and not realms.is_empty():
		var realm:Dictionary=realms[0]
		var pop:=float(realm.get("pop",0))
		short_of_wood=pop>=7. and pop<=16. and float(realm.get("resources",{}).get("wood",INF))<40. and not realm.get("foodShortage",false) and not realm.get("waterShortage",false)
		urgent_home=pop>=7. and pop<=24. and float(realm.get("housingCapacity",INF))<=pop+2. and not realm.get("needsShortage",false)
	for j in jobs.size():
		var task:Dictionary=jobs[j]
		task.key=site_key(task.get("ctx",city),int(task.index),task.has("owner"))
		by_key[task.key]=j
		if short_of_wood and is_same(task.get("ctx",city),city) and task.building.get("type","")=="lumber" and not task.building.has("deliveryRetryAfter"):timber_job=j
		if task.get("building",{}).get("starterCoreJobV1",false):starter=j
		elif starter<0 and urgent_home and is_same(task.get("ctx",city),city) and task.building.get("type","")=="house":starter=j
		if task.get("building",{}).get("civicReplacement",false):replacement=j
		elif replacement<0 and city.get("masonrySupplyWork",false) and task.building.get("type","")=="mason":replacement=j
	# Reserve one builder per founding site, leaving at least one in town.
	# Loaded carts, starter works and urgent civic works have first claim.
	var rural_jobs:={}
	var plan:Dictionary=city.get("villageOrderV1",{}) if own_roster else {}
	if count>=2 and (not plan.is_empty() or (city.get("villagePlan",false) and int(city.get("team",0))>0)):
		for j in jobs.size():
			var ctx:Dictionary=jobs[j].get("ctx",city)
			if maxi(absi(ctx.c-city.c),absi(ctx.r-city.r))<2:continue
			var b:Dictionary=jobs[j].building
			if not plan.is_empty() and (int(ctx.c)!=int(plan.c) or int(ctx.r)!=int(plan.r) or b.type not in ["house",plan.type]):continue
			if b.has("deliveryRetryAfter") or (b.type!="house" and not ctx.get("villageWork",false)):continue
			var tile:=Vector2i(ctx.c,ctx.r)
			if not rural_jobs.has(tile) or b.type!="house":rural_jobs[tile]=j
	# Keep the first paid logging job staffed when the rural order and
	# town houses compete for timber. Occupied carts still unload first.
	if starter<0 and replacement<0 and count>=2:starter=timber_job
	if starter>=0:replacement=starter
	var share_limit:=ceili(float(count)/jobs.size())
	# Give carried materials priority over older, empty-handed reservations.
	for loaded in [true,false]:
		if not loaded and replacement>=0 and loads[replacement]==0:
			var chosen:=-1;var distance:=INF
			var target:Dictionary=jobs[replacement];var ctx:Dictionary=target.get("ctx",city)
			for i in count:
				if int(assignments[i])>=0 or float(workers[i].get("materialLoad",0))>0.:continue
				var current:=int(by_key.get(str(workers[i].get("job","")),-1))
				if current>=0 and current!=replacement and jobs[current].get("building",{}).get("type","") in ["house","well","hunter","fisher","farm"]:
					var old_ctx:Dictionary=jobs[current].get("ctx",city)
					if starter<0 or (int(old_ctx.c)==int(city.c) and int(old_ctx.r)==int(city.r)):continue
				var w:Dictionary=workers[i]
				var dx:=float(w.get("x",0))-float(target.building.x)+(float(w.get("c",ctx.c))-float(ctx.c))*225.
				var dz:=float(w.get("z",0))-float(target.building.z)+(float(w.get("r",ctx.r))-float(ctx.r))*195.
				var d:=dx*dx+dz*dz
				if d<distance:distance=d;chosen=i
			if chosen>=0:assignments[chosen]=replacement;loads[replacement]+=1
		if not loaded and not rural_jobs.is_empty():
			var quota:=mini(2,count/3 if count>=3 else 1)
			for j:int in rural_jobs.values():
				if quota<=0:break
				if loads[j]>0:
					quota-=1
					continue
				var pick:=-1
				for i in count:
					if assignments[i]>=0 or float(workers[i].get("materialLoad",0))>0.:continue
					var previous:=int(by_key.get(str(workers[i].get("job","")),-1))
					if previous==j:
						pick=i
						break
					if previous>=0 and (previous==replacement or previous==timber_job or jobs[previous].building.type in ["well","hunter","fisher","farm"]):continue
					if pick<0 or previous<0:pick=i
				if pick>=0:
					assignments[pick]=j
					loads[j]+=1
					quota-=1
		for i in count:
			if assignments[i]>=0:continue
			var worker:Dictionary=workers[i]
			var carrying:=float(worker.get("materialLoad",0))>0.
			if carrying!=loaded:continue
			var key:=str(worker.get("materialJob","")) if carrying else str(worker.get("job",worker.get("materialJob","")))
			var j:=int(by_key.get(key,-1))
			if j>=0 and (carrying or loads[j]<share_limit):
				assignments[i]=j
				loads[j]+=1
	for i in count:
		if int(assignments[i])<0:
			var j:=loads.find(loads.min())
			assignments[i]=j
			loads[j]+=1
		workers[i].job=jobs[int(assignments[i])].key
	return assignments

# Multiple same-tile builders use independent route caches. Cross-tile travel
# and traffic reservations remain separate work.
static func tick(state: Dictionary,city: Dictionary,nav: LocalNavigation,dt: float,nav_cache: Dictionary={}) -> Dictionary:
	Aside.breathe()
	dt=Shifts.construction_time(city,float(state.get("time",0)),dt)
	if dt<=0:return {}
	var economy: Dictionary=city.economy;var jobs: Array=[];var hall: Dictionary={}
	for i in economy.buildings.size():
		var b: Dictionary=economy.buildings[i]
		if b.type=="hall" and b.get("ready",false) and float(b.get("hp",0))>0:hall=b
		if not b.get("ready",false):b.assigned=0.0;b.efficiency=0.0;b.workThisTick=0.0
		if b.get("wallUpgradeV184") is Dictionary and not b.get("virtual",false) and float(b.get("hp",0))>0:
			var upgrade:Dictionary=b.wallUpgradeV184;upgrade.assigned=0.0;upgrade.efficiency=0.0;upgrade.workThisTick=0.0
			jobs.append({"building":upgrade,"owner":b,"index":i})
		elif not b.get("ready",false) and not b.get("virtual",false) and not b.get("disabled",false) and float(b.get("hp",0))>0 and float(b.get("workerLimit",1))!=0:jobs.append({"building":b,"index":i})
	if not city.has("builderAgents"):city.builderAgents=[]
	var assigned:=maxf(0.0,float(city.get("buildersAssigned",0)))
	var count:=ceili(assigned) if not jobs.is_empty() else 0
	if hall.is_empty():count=0
	var initial: Variant=nav.nearest(Nav.door(hall)) if count>city.builderAgents.size() else null
	while city.builderAgents.size()<count and initial!=null:
		var index: int=city.builderAgents.size()
		city.builderAgents.append({"x":initial.x,"z":initial.z,"c":city.c,"r":city.r,"team":city.team,"kind":"builder","workerKey":"builder:%d:%d" % [city.id,index],"working":false,"moving":false,"visible":true})
	if int(nav_cache.get("revision",-1))!=nav.revision:
		nav_cache.clear();nav_cache.revision=nav.revision;nav_cache.agents={}
	var navigators: Dictionary=nav_cache.agents
	var completed: Array=[]
	var available:=unladen_materials(city,jobs,city.builderAgents,count)
	var assignments:=assign_sites(city,jobs,city.builderAgents,count)
	for i in city.builderAgents.size():
		var worker: Dictionary=city.builderAgents[i]
		worker.working=false;worker.moving=false;worker.action=null
		var share:=clampf(assigned-float(i),0.0,1.0) if i<count else 0.0
		if share<=0.0 or jobs.is_empty():worker.visible=false;continue
		var task: Dictionary=jobs[assignments[i]];var job: Dictionary=task.building
		if job.get("ready",false) or (task.has("owner") and not task.owner.has("wallUpgradeV184")):worker.visible=false;continue
		worker.visible=true;job.assigned=float(job.assigned)+share;job.efficiency=float(job.efficiency)+share
		if not navigators.has(i):navigators[i]=nav.clone_for_agent()
		var worker_nav: LocalNavigation=navigators[i];worker_nav.trail_time=nav.trail_time
		if tick_worker(state,city,worker,job,int(task.index),hall,worker_nav,dt,share,task.get("owner",{}),available):completed.append(int(task.index))
	if not completed.is_empty():nav.rebuild(city.economy.buildings,city.world.resources)
	return {"completed":completed[0],"completed_all":completed} if not completed.is_empty() else {}

static func tick_worker(state: Dictionary,city: Dictionary,worker: Dictionary,job: Dictionary,job_index: int,_hall: Dictionary,nav: LocalNavigation,dt: float,share: float,owner: Dictionary={},available:Dictionary={}) -> bool:
	Aside.breathe()
	var job_key:=site_key(city,job_index,not owner.is_empty())
	if float(job.get("materialsRemaining",0))>0:
		if worker.get("materialJob")!=job_key:
			worker.materialLoad=0.0;worker.carried=0.0;worker.materialJob=job_key;worker.materialDepot=null
		if float(worker.get("materialLoad",0))<=0:
			if not available.has(job_key):available[job_key]=job.materialsRemaining
			if float(available[job_key])<=0.:
				worker.status=TranslationServer.translate("Materials in transit")
				return false
			var depot: Variant=usable_depot(city,worker,job,nav)
			if depot==null:worker.status="No reachable store";return false
			worker.status="Going to the material store"
			var loading:Variant=nav.loading_bay(depot,worker)
			if loading!=null and nav.move(worker,loading,dt,3.0,true):
				load_cart(worker,job_key,available)
			return false
		worker.status="Taking material to the building site"
		if nav.move(worker,Nav.door(job),dt,3.0,true):
			record_masonry_work(city,job,owner,float(state.get("time",0)))
			job.materialsRemaining=maxf(0,float(job.materialsRemaining)-float(worker.materialLoad))
			worker.materialLoad=0.0;worker.carried=0.0
			worker.status="Fetching the next load" if job.materialsRemaining>0 else "Materials on site, starting construction"
		return false
	worker.materialLoad=0.0;worker.carried=0.0;worker.status="Going to the building site"
	if not nav.move(worker,work_spot(job,worker,nav),dt,3.0,true):return false
	worker.status="Building";worker.working=true;worker.action="build";worker.builderArrived=true
	face_site(worker,job)
	var age: int=clampi(int(state.ages[city.team]),0,6);var strength: float=[1.0,1.2,1.4,1.7,1.95,2.25,2.6][age]
	var rate:=Shifts.RECIPE_RATE if city.get("residentLife",{}).has("workPhases") else 1.
	var work:=dt*share*rate*Bonuses.national(state,city.team)*strength*preload("res://scripts/extra_hands.gd").speed(job)
	work*=ResearchEffects.building_rate(state.research[city.team].known,job)
	if work>0.:record_masonry_work(city,job,owner,float(state.get("time",0)))
	job.workThisTick=float(job.workThisTick)+work;job.progress=float(job.get("progress",0))+work
	if not owner.is_empty():
		if job.progress+0.00000001<float(job.total):return false
		Operations.finish_wall_upgrade(owner);city.world.revision=int(city.world.get("revision",0))+1;return true
	var definition: Dictionary=Econ.DATA.data.buildings[job.type]
	if job.progress+0.00000001<float(job.get("buildTimeV1757",definition.time))*Econ.tempo_factor(state):return false
	job.ready=true;job.status="Finished";city.economy.realms[city.team].log.append({"time":floori(city.economy.time),"text":"Finished: "+definition.name})
	return true

## The displayed worker can be a few steps behind the simulation.
## Keep the actual target so a turn ends facing the work, also across districts.
static func face_site(worker: Dictionary,job: Dictionary) -> void:
	var site: Dictionary=worker.get("buildSite",{})
	if site.get("x")!=job.x or site.get("z")!=job.z:
		worker.buildSite={"x":float(job.x),"z":float(job.z)}
	worker.heading=atan2(float(job.x)-float(worker.x),float(job.z)-float(worker.z))

## Iga ehitaja oma koht ehitusplatsi ümber (ees keskel, eesnurgad, küljed, taga), et nad ei seisaks
## kõik ukse ees üksteise sees. Kui kohta ei leidu, jääb uks.
const WORK_SPOTS:=[Vector2(0,1),Vector2(-.6,1),Vector2(.6,1),Vector2(-1,0),Vector2(1,0),Vector2(0,-1),Vector2(-1,-.6),Vector2(1,-.6)]
static func work_spot(job: Dictionary,worker: Dictionary,nav: LocalNavigation) -> Dictionary:
	Aside.breathe()
	var door:=Nav.door(job)
	var size: Variant=Nav.clearance(job)
	if size==null or str(job.get("type","")) in FortProfileTypes.WALLS+FortProfileTypes.GATES or job.has("landEntry") or job.has("accessEntry"):return door
	var key:=str(worker.get("workerKey","builder:0:0"));var index:=int(key.get_slice(":",key.get_slice_count(":")-1))
	var cached: Variant=worker.get("workSpot")
	if cached is Dictionary and str(cached.get("job",""))==str(job.x)+":"+str(job.z):return cached
	var angle:=float(job.get("buildingRotationV228",0.0))
	var local: Vector2=WORK_SPOTS[posmod(index,WORK_SPOTS.size())]
	var lx:=local.x*(float(size.rx)+.4);var lz:=local.y*(float(size.rz)+.4)
	var spot:={"x":float(job.x)+lx*cos(angle)+lz*sin(angle),"z":float(job.z)-lx*sin(angle)+lz*cos(angle)}
	var open: Variant=nav.nearest(spot,3)
	var from: Variant=nav.nearest(door,9)
	if open==null or from==null or not nav.reachable(from,open):open=door
	else:open={"x":float(open.x),"z":float(open.z)}
	open.job=str(job.x)+":"+str(job.z);worker.workSpot=open
	return open

static func usable_depot(city: Dictionary,worker: Dictionary,job: Dictionary,nav: LocalNavigation) -> Variant:
	Aside.breathe()
	var buildings: Array=city.economy.buildings
	var from: Variant=nav.nearest(worker,9);var destination: Variant=nav.nearest(Nav.door(job),9)
	if from==null or destination==null:return null
	var saved: Variant=worker.get("materialDepot")
	if saved is Dictionary and int(saved.get("index",-1))>=0 and int(saved.index)<buildings.size():
		var candidate: Dictionary=buildings[int(saved.index)]
		if depot_reachable(candidate,from,destination,nav):return candidate
	var best: Variant=null;var best_score:=INF;var best_index:=-1
	for i in buildings.size():
		var candidate: Dictionary=buildings[i]
		if not depot_reachable(candidate,from,destination,nav):continue
		var door: Dictionary=Nav.door(candidate)
		var score:=absf(float(worker.x)-float(door.x))+absf(float(worker.z)-float(door.z))+absf(float(job.x)-float(door.x))+absf(float(job.z)-float(door.z))
		if score<best_score-0.00001 or (absf(score-best_score)<0.00001 and candidate.type=="warehouse" and (best==null or best.type!="warehouse")):
			best=candidate;best_score=score;best_index=i
	if best!=null:worker.materialDepot={"c":city.c,"r":city.r,"index":best_index}
	return best

static func depot_reachable(building: Dictionary,from: Dictionary,destination: Dictionary,nav: LocalNavigation) -> bool:
	if building.get("virtual",false) or not building.get("ready",false) or float(building.get("hp",0))<=0 or building.type not in ["hall","warehouse"]:return false
	var door: Variant=nav.loading_bay(building,from)
	return door!=null and nav.reachable(from,door) and nav.reachable(door,destination)

static func clear_footprint(world: Dictionary, building: Dictionary) -> void:
	Aside.breathe()
	var size: Variant = Nav.clearance(building)
	var rx := maxf(3.6,size.rx if size!=null else 0)+0.5
	var rz := maxf(3.5,size.rz if size!=null else 0)+0.5
	if building.type=="field":
		rx=float(building.get("width",48))*.5+.5;rz=float(building.get("depth",32))*.5+.5
	var yard:=PackedVector2Array()
	var design:Dictionary=building.get("houseDesignV354",{})
	if building.type=="house" and design.has("siteShape"):
		yard=HouseSites.saved_parcel(building)
	var changed := false
	for r in world.get("resources",[]):
		var inside:=absf(r.x-building.x)<rx and absf(r.z-building.z)<rz
		if not yard.is_empty() and Geometry2D.is_point_in_polygon(Vector2(r.x,r.z),yard):inside=true
		if r.kind in ["tree","berry"] and inside:
			# An already felled tree is still a potential regrowth site. Reserve
			# the entire plot, including stumps and pending berry/tree respawns.
			if not r.get("removed",false) or not r.get("cleared",false) or float(r.get("amount",0))>0 or r.has("respawnAt"):changed=true
			r.removed=true;r.cleared=true;r.amount=0;r.erase("respawnAt")
	if changed:world.revision=int(world.get("revision",0))+1
