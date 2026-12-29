extends RefCounted
const Aside=preload("res://scripts/aside.gd")

var animals: Dictionary={}

static func hash_value(n: int) -> float:
	var h: int=(n*2654435761)&0xffffffff
	h=h^(h>>15)
	return float(h&0xffffffff)/4294967296.0

static func move(state: Dictionary,goal: Vector2,speed: float,dt: float,nav: Variant) -> bool:
	var p:=Vector2(float(state.x),float(state.z));var distance:=p.distance_to(goal)
	if distance<0.08:return false
	var next:=p.lerp(goal,minf(1.0,speed*dt/distance))
	if nav!=null and not nav.is_open(next.x,next.y):return false
	state.x=next.x;state.z=next.y;state.heading=atan2(goal.x-p.x,goal.y-p.y)
	return next.distance_squared_to(p)>0.000001

## Ground of a tile that nobody has mapped yet: animals only keep out of the water.
class DryGround:
	var view:Node
	func _init(of:Node)->void:view=of
	func is_open(x:float,z:float)->bool:return absf(x)<112.0 and absf(z)<97.0 and float(view.display_height(x,z))>.2
	func herd_open(x:float,z:float)->bool:return is_open(x,z)

const HERO_FALL_SECONDS:=1.55
const CORRIDOR_STEP:=3.0
const MARK_INTERVAL:=3.6
const MARK_LIFE:=110.0

static func tick_corridors(world: Dictionary,time: float,nav: LocalNavigation,river: Variant) -> void:
	Aside.breathe()
	if nav==null or world.get("wildlifeAbsent",false) or time<float(world.get("wildlifeNextStep",30.0)):return
	world.wildlifeNextStep=time+CORRIDOR_STEP
	var active:=false
	for resource: Dictionary in world.resources:
		if resource.kind!="game":continue
		active=true
		if resource.get("cleared",false) or resource.get("removed",false) or float(resource.amount)<=0:continue
		if not resource.has("corridor"):
			resource.corridor={"home":{"x":resource.x,"z":resource.z},"marks":[],"route":[],"phase":-1,"retry":0.0}
		tick_herd(world,resource,time,nav,river)
	if not active:world.wildlifeAbsent=true

static func tick_herd(world: Dictionary,resource: Dictionary,time: float,nav: LocalNavigation,river: Variant) -> void:
	Aside.breathe()
	var corridor: Dictionary=resource.corridor
	while not corridor.marks.is_empty() and time-float(corridor.marks[0].at)>MARK_LIFE:corridor.marks.pop_front()
	var phase:=floori((time+hash_value(int(resource.id))*200.0)/360.0)
	var season:=posmod(floori(time/4320.0),4)
	var watering: bool=phase%4==1 or (phase%4==3 and season==1)
	if phase!=int(corridor.phase):
		corridor.phase=phase
		corridor.route=[]
		corridor.retry=time
		corridor.arrived=false
	var point:=Vector2(float(resource.x),float(resource.z))
	if not nav.herd_open(point.x,point.y):
		var escape: Variant=herd_escape(point,nav)
		if escape==null:return
		resource.x=escape.x;resource.z=escape.y
		point=escape
		corridor.route=[];corridor.arrived=false;corridor.retry=time
	for worker: Dictionary in world.get("workers",{}).values():
		if worker.get("resourceId")==resource.id and worker.get("kind")=="hunter" and worker.get("phase")=="work":return
	if not corridor.route.is_empty():
		var next: Dictionary=corridor.route[0]
		if not nav.herd_open(next.x,next.z) or (nav.road_strength(nav.index(next.x,next.z))>=13.0 and time>=float(corridor.retry)):
			corridor.route=[];corridor.arrived=false;corridor.retry=time
	if corridor.route.is_empty() and not corridor.get("arrived",false) and time>=float(corridor.retry):
		corridor.retry=time+81.0
		var goal:=herd_destination(world,resource,nav,river,season,watering)
		if not goal.is_empty():
			var path: Variant=nav.route(resource,goal,false,true)
			if path!=null:
				corridor.route=path
				corridor.goal=goal
				corridor.watering=watering
	if corridor.route.is_empty():return
	var distance_left:=2.45
	while distance_left>0.0 and not corridor.route.is_empty():
		var step: Dictionary=corridor.route[0]
		if not nav.herd_open(step.x,step.z):
			corridor.route=[];corridor.arrived=false;corridor.retry=time+CORRIDOR_STEP
			break
		var next:=Vector2(step.x,step.z)
		var distance:=point.distance_to(next)
		if distance>distance_left:
			point=point.move_toward(next,distance_left);break
		point=next
		distance_left-=distance
		corridor.route.pop_front()
		if corridor.route.is_empty():corridor.arrived=true
	var offset:=point-Vector2(float(resource.x),float(resource.z))
	if offset.length_squared()<0.01:return
	var from:=Vector2(float(resource.x),float(resource.z))
	var last: Dictionary=corridor.marks.back() if not corridor.marks.is_empty() else {}
	if last.is_empty() or from.distance_to(Vector2(last.x,last.z))>=MARK_INTERVAL:
		corridor.marks.append({"species":resource.get("species","deer"),"x":from.x,"z":from.y,"angle":atan2(offset.x,offset.y),"at":time})
		if corridor.marks.size()>12:corridor.marks.pop_front()
	corridor.heading=atan2(offset.x,offset.y)
	resource.x=point.x;resource.z=point.y

static func herd_escape(point: Vector2,nav: LocalNavigation) -> Variant:
	for radius in range(1,13):
		for step in 16:
			var angle:=float(step)*TAU/16.0
			var candidate: Vector2=point+Vector2(cos(angle),sin(angle))*float(radius)
			if nav.herd_open(candidate.x,candidate.y):return candidate
	return null

static func herd_destination(world: Dictionary,resource: Dictionary,nav: LocalNavigation,river: Variant,season: int,watering: bool) -> Dictionary:
	Aside.breathe()
	var home: Dictionary=resource.corridor.home
	var origin:=Vector2(home.x,home.z)
	var start:=Vector2(resource.x,resource.z)
	var angle:=hash_value(int(resource.id))*TAU+season*PI*0.5
	var preferred:=origin+Vector2(cos(angle),sin(angle))*(17.0+season*6.0)
	var water: Array[Vector2]=[]
	if watering:
		for item: Dictionary in world.resources:
			if item.kind in ["water","fish"] and not item.get("removed",false):water.append(Vector2(item.x,item.z))
	var best:=INF
	var found: Dictionary={}
	for ring in range(0,7):
		for step in (1 if ring==0 else 14):
			var heading:=angle+step*TAU/14.0
			var p:=preferred+Vector2(cos(heading),sin(heading))*float(ring)*10.0
			if not nav.herd_open(p.x,p.y) or not nav.reachable(resource,{"x":p.x,"z":p.y}):continue
			var road:=nav.road_strength(nav.index(p.x,p.y))
			var score:=preferred.distance_to(p)*0.46+start.distance_to(p)*0.16+minf(road,20.0)*2.1
			if watering:
				var dry_distance:=INF
				for at in water:dry_distance=minf(dry_distance,at.distance_to(p))
				if river!=null:
					var river_edge: Dictionary=river.nearest(p.x,p.y)
					dry_distance=minf(dry_distance,maxf(0.0,float(river_edge.distance)-float(river_edge.width))*4.2)
				if dry_distance<INF:score+=absf(dry_distance-5.0)*1.5
				elif not water.is_empty() or (river!=null and not river.buckets.is_empty()):score+=120.0
			elif start.distance_to(p)<8.0:score+=12.0
			if score<best:
				best=score;found={"x":p.x,"z":p.y}
	return found

func update(resource: Dictionary,time: float,dt: float,people: Array,hunters: Dictionary,nav: Variant) -> Dictionary:
	Aside.breathe()
	var id:=int(resource.id)
	if not animals.has(id):animals[id]={"x":resource.x,"z":resource.z,"heading":hash_value(id)*6.28,"mode":"graze","until":0.0,"shot":-1.0}
	var a: Dictionary=animals[id];var hunter: Variant=hunters.get(id);var moving:=false;var running:=false;var lying:=false
	if hunter is Dictionary and hunter.get("phase","")=="work":
		if float(a.shot)<0:a.shot=time
		lying=time-float(a.shot)>1.1
	elif hunter is Dictionary and hunter.get("phase","")=="return":lying=true
	# These two short-lived cues belong to the rendered herd, never the
	# saved resource. Ordinary hunters keep priority and a vanished player
	# cannot leave an animal stuck at the edge of a map.
	elif time<float(a.get("fallUntil",0.)):
		lying=true
	elif time<float(a.get("pursueUntil",0.)):
		var origin:=Vector2(a.x,a.z)
		var goal:Vector2=a.heroGoal
		var distance:=origin.distance_to(goal)
		if distance>.001:a.heading=atan2(goal.x-origin.x,goal.y-origin.y)
		if distance>float(a.stopAt):
			var stop:=goal.move_toward(origin,float(a.stopAt))
			moving=move(a,stop,4.4,minf(dt,.10),nav)
			running=moving
		a.mode="return"
		return {"x":a.x,"z":a.z,"heading":a.heading,"moving":moving,"running":running,"lying":false,"grazing":false}
	else:
		if float(a.shot)>=0 and hunter==null:a.x=float(resource.x)+1.5;a.z=float(resource.z)-1;a.mode="graze"
		a.shot=-1.0
		var threat: Variant=null;var nearest:=INF
		for person in people:
			if hunter!=null and int(person.get("hunterOf",-1))==id:continue
			var d:=Vector2(float(person.x)-float(a.x),float(person.z)-float(a.z)).length()
			if d<nearest:nearest=d;threat=person
		if threat!=null and nearest<(13.0 if preload("res://scripts/habitat_fauna.gd").is_hare(resource) else 9.0):
			a.mode="flee";a.from=Vector2(float(threat.x),float(threat.z));a.until=time+3
		if a.mode=="flee":
			var direction: Vector2=Vector2(float(a.x),float(a.z))-a.from;var distance:=direction.length()
			if distance<0.000001:direction=Vector2(sin(float(a.heading)),cos(float(a.heading)))
			else:direction/=distance
			var p:=Vector2(float(a.x),float(a.z))
			running=move(a,p+direction*3,6.5,dt,nav)
			if not running:running=move(a,p+Vector2(-direction.y,direction.x)*3,6.5,dt,nav)
			moving=running
			if distance>17 or time>float(a.until)+4:a.mode="return"
		elif not resource.get("corridor",{}).get("route",[]).is_empty():
			var p:=Vector2(float(a.x),float(a.z))
			var goal:=Vector2(resource.x,resource.z)
			moving=move(a,goal,3.0 if p.distance_squared_to(goal)>25.0 else 1.9,dt,nav)
		elif a.mode=="return":
			moving=move(a,Vector2(resource.x,resource.z),1.1,dt,nav)
			if not moving:a.mode="graze"
		else:
			var k:=floori(time/7.0+id*3.1);var angle:=hash_value(k*7+id)*TAU;var distance:=hash_value(k*13+id*5)*3.2
			moving=move(a,Vector2(resource.x,resource.z)+Vector2(cos(angle),sin(angle))*distance,0.55,dt,nav)
	return {"x":a.x,"z":a.z,"heading":a.heading,"moving":moving,"running":running,"lying":lying,"grazing":not moving and not lying}
