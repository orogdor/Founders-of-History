class_name GatherRules
extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const Nav=preload("res://scripts/local_navigation.gd")

const TIMBER_RECOVERY:=1.10

static func distance(a: Dictionary,b: Dictionary) -> float:
	return sqrt(pow(float(a.x)-b.x,2)+pow(float(a.z)-b.z,2))

# Tree and game gathering from navigation.js. Mining and fishing have separate rules.
static func gather_tree(economy: Dictionary,world: Dictionary,building: Dictionary,dt: float,nav: LocalNavigation,multiplier := 1.0/4.5,travel_dt := -1.0,definition: Dictionary={}) -> float:
	Aside.breathe()
	var kind: String=building.get("resourceKind","game" if building.type=="hunter" else "tree")
	if travel_dt<0:travel_dt=dt
	var resource_definition: Dictionary=definition if not definition.is_empty() else EconDefinition(building)
	if not world.has("workers"):world.workers={}
	# Array.find compares dictionaries by value; look up the index only without a key.
	var id := str(building.workerKey if building.has("workerKey") else economy.buildings.find(building))
	if not world.workers.has(id):
		var p: Variant=nav.nearest(Nav.door(building))
		if p==null:return 0.0
		world.workers[id]={"x":p.x,"z":p.z,"phase":"seek","team":building.team,"kind":building.type,"building":economy.buildings.find(building),"work":0.0}
	var worker: Dictionary=world.workers[id]
	worker.moving=false;worker.working=false;worker.workRate=dt/travel_dt if travel_dt>0 else 1.0
	var home:=Nav.door(building)
	if worker.phase=="return":
		building.status="Bringing in the catch"
		if nav.move(worker,home,travel_dt,3.0,true):
			worker.phase="seek"
			var amount: float=worker.get("carried",0)
			worker.carried=0.0
			# Recover more usable timber from the same raw logs at delivery.
			# Tree depletion, forest credits and travel remain in raw units.
			return amount*TIMBER_RECOVERY if kind=="tree" else amount
		return 0.0
	var target: Variant=null
	if worker.phase!="seek" and worker.has("resourceId"):
		var index:=int(worker.get("resourceIndexV140", -1))
		if index>=0 and index<world.resources.size():
			var known:Dictionary=world.resources[index]
			if known.id==worker.resourceId and known.kind==kind:target=known
		if target==null:
			for i in world.resources.size():
				var r:Dictionary=world.resources[i]
				if r.id==worker.resourceId and r.kind==kind:
					worker.resourceIndexV140=i;target=r;break
	if target==null or target.get("removed",false) or target.amount<=0:
		target=null
		worker.phase="seek";worker.erase("resourceId");worker.erase("resourceIndexV140")
		worker.retry=maxf(0,float(worker.get("retry",0))-dt)
		if worker.retry>0:return 0.0
		var claimed:Dictionary={}
		for key in world.workers:
			var other: Dictionary=world.workers[key]
			if key!=id and other.get("phase") in ["out","work"] and other.has("resourceId"):claimed[other.resourceId]=true
		if kind=="tree":
			var chosen:=seek_timber(world.resources,worker,building,float(economy.time),nav,claimed)
			if not chosen.done:return 0.0
			if chosen.index>=0:
				target=world.resources[chosen.index]
				worker.resourceIndexV140=chosen.index;worker.resourceId=target.id;worker.goal=chosen.goal;worker.phase="out";worker.work=0.0
			else:
				building.timberExhausted=bool(worker.get("timberSearchExpandedV140",false))
				worker.timberSearchExpandedV140=true
				building.timberSearchExpanded=true
		else:
			var candidates: Array=[]
			for i in world.resources.size():
				var r:Dictionary=world.resources[i]
				if r.kind==kind and not r.get("removed",false) and r.amount>0 and not claimed.has(r.id) and float(r.get("matureAt",0))<=float(economy.time) and distance(r,building)<float(building.get("reach",55.)):
					candidates.append({"resource":r,"index":i,"distance":distance(r,worker)})
			candidates.sort_custom(func(a,b):return a.index<b.index if a.distance==b.distance else a.distance<b.distance)
			for i in mini(14,candidates.size()):
				var r:Dictionary=candidates[i].resource
				var p:Variant=nav.nearest({"x":r.x+1.8,"z":r.z},4)
				if p!=null and nav.route(worker,p)!=null:
					target=r;worker.resourceIndexV140=candidates[i].index;worker.resourceId=r.id;worker.goal=p;worker.phase="out";worker.work=0.0;break
		if target==null:
			# The first timber search covers only the closest trees.
			worker.empty=kind!="tree" or bool(building.timberExhausted)
			building.status="No accessible raw materials nearby";worker.retry=4.0;return 0.0
		worker.erase("empty")
		if kind=="tree":building.erase("timberExhausted")
	if kind=="game" and worker.phase in ["out","work"] and worker.has("goal") and distance(target,worker.goal)>4.8:
		var next: Variant=nav.nearest({"x":target.x+1.8,"z":target.z},4)
		if next==null or distance(target,building)>float(building.get("reach",55.))+10.0 or not nav.reachable(worker,next):
			worker.phase="seek";worker.erase("resourceId");return 0.0
		worker.goal=next;worker.phase="out";worker.work=0.0
	if worker.phase=="out":
		building.status="Going to the forest" if kind=="tree" else ("Going berry picking" if kind=="berry" else ("Going to the deposit" if kind in ["stone","clay"] else "Going hunting"))
		if nav.move(worker,worker.goal,travel_dt,3.0,true):worker.phase="work";worker.stuck=0.0
		elif not worker.moving:
			worker.stuck=float(worker.get("stuck",0))+dt
			if worker.stuck>8:worker.phase="seek";worker.stuck=0.0
		return 0.0
	if worker.phase=="work":
		worker.action="chop" if kind=="tree" else ("gather" if kind=="berry" else ("mine" if kind in ["stone","clay"] else "hunt"));building.status="Felling trees" if kind=="tree" else ("Picking berries" if kind=="berry" else ("Mining" if kind=="stone" else "Hunting game"));worker.working=true
		worker.heading=atan2(target.x-worker.x,target.z-worker.z)
		worker.work=float(worker.work)+dt*multiplier*(0.5 if kind in ["tree","stone","clay"] else 1.0)
		var small_game:=kind=="game" and preload("res://scripts/habitat_fauna.gd").is_hare(target)
		if small_game:building.status="Chasing a hare"
		if worker.work>=float(resource_definition.cycle)*(.64 if small_game else 1.0):
			if not target.has("capacity"):target.capacity=target.amount
			worker.carried=minf(float(resource_definition.rate)*(.60 if small_game else 1.0),float(target.amount))
			if kind=="tree":
				if not world.has("forestCredits"):world.forestCredits={"0":0.0,"1":0.0}
				if not world.has("forestryStats"):world.forestryStats={"cut":{"0":0.0,"1":0.0},"planted":{"0":0.0,"1":0.0}}
				var team:=str(int(building.team))
				world.forestCredits[team]=float(world.forestCredits.get(team,0))+worker.carried
				world.forestryStats.cut[team]=float(world.forestryStats.cut.get(team,0))+worker.carried
			target.amount-=worker.carried
			if target.amount<=0:
				target.removed=true
				if kind in ["game","berry"]:target.respawnAt=economy.time+90
				elif kind=="tree" and not target.get("cleared",false):target.respawnAt=economy.time+720
				world.revision=int(world.get("revision",0))+1
			worker.phase="return";worker.work=0.0
	return 0.0

const TIMBER_SCAN_LIMIT:=128
const TIMBER_ACCESS_LIMIT:=8

static func timber_eligible(resource:Dictionary, now:float, claimed:Dictionary)->bool:
	return resource.kind=="tree" and not resource.get("removed",false) and not resource.get("cleared",false) and float(resource.amount)>0.0 and float(resource.get("matureAt",0))<=now and not claimed.has(resource.id)

# Examine a bounded slice and retain only the nearest reachable candidate.
# Component labels replace repeated full routes to the closest blocked trees.
# Keep the radius and cursor on the worker, including informal camp crews.
static func seek_timber(resources:Array,worker:Dictionary,building:Dictionary,now:float,nav:LocalNavigation,claimed:Dictionary)->Dictionary:
	Aside.breathe()
	var expanded:=bool(worker.get("timberSearchExpandedV140",building.get("timberSearchExpanded",false)))
	worker.timberSearchExpandedV140=expanded
	var radius:=maxf(135.,float(building.get("reach",0.))) if expanded else 55.
	var progress:Dictionary=worker.get("timberSearchV140",{})
	if int(progress.get("size",-1))!=resources.size() or int(progress.get("navigation",-1))!=nav.revision:
		progress={"size":resources.size(),"navigation":nav.revision,"cursor":0,"index":-1}
	var start:=Vector2(float(worker.x),float(worker.z))
	var home:=Vector2(float(building.x),float(building.z))
	var i:=int(progress.cursor)
	var best:=int(progress.index)
	var best_distance:=INF
	if best>=0:
		var old:Dictionary=resources[best]
		if old.id==progress.get("id") and timber_eligible(old,now,claimed):
			best_distance=start.distance_squared_to(Vector2(float(old.x),float(old.z)))
		else:
			# A live claim or depletion can make an already scanned choice invalid.
			# Rescan rather than skipping earlier alternatives.
			i=0;best=-1
	var remaining:=TIMBER_ACCESS_LIMIT
	var stop:=mini(i+TIMBER_SCAN_LIMIT,resources.size())
	while i<stop and remaining>0:
		var r:Dictionary=resources[i]
		if timber_eligible(r,now,claimed):
			var at:=Vector2(float(r.x),float(r.z))
			var d:=start.distance_squared_to(at)
			if d<best_distance and home.distance_squared_to(at)<radius*radius:
				remaining-=1
				var goal:Variant=nav.nearest_reachable(worker,{"x":r.x+1.8,"z":r.z},4)
				if goal!=null:
					best=i;best_distance=d;progress.id=r.id;progress.goal=goal
		i+=1
	if i<resources.size():
		progress.cursor=i;progress.index=best;worker.timberSearchV140=progress
		return {"done":false}
	worker.erase("timberSearchV140")
	return {"done":true,"index":best,"goal":progress.get("goal",{})}

static func EconDefinition(building: Dictionary) -> Dictionary:
	return EconomyRules.DATA.data.buildings[building.type]
