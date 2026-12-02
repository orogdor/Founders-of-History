extends Node3D

const Terrain=preload("res://scripts/detail_terrain.gd")
const Motion=preload("res://scripts/human_motion.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Equipment=preload("res://scripts/human_equipment.gd")
const MarkerModels=preload("res://scripts/world_marker_models.gd")
const HUMAN=preload("res://assets/people/human_far.glb")
const GUARD=preload("res://assets/people/spearman_v262.glb")
const Humans=preload("res://scripts/human_factory.gd")
const HOMES:=[Vector2(-15,-15),Vector2(14,-16),Vector2(0,16),Vector2(-17,13),Vector2(17,12),Vector2(-9,18),Vector2(19,-3),Vector2(-21,0),Vector2(9,-17),Vector2(5,19)]
const ACTIONS:={"chat":"talk","work":"build","carry":"carry","sit":"sit","rest":"sit","eat":"eat","play":"play","celebrate":"play","guard":"guard","idle":"sit","hungry":"sit","waiting":"sit"}
const Residents = preload("res://scripts/settlement_residents.gd")
const Diplomacy = preload("res://scripts/diplomacy_rules.gd")
var site: Dictionary = {}
var host: Node
var heights: Array=[]
var visual_heights:=PackedVector4Array()
var site_id: String=""
var site_tile:=Vector2i.ZERO
var team: int=-1
var actors: Array=[]
var spacing := preload("res://scripts/person_spacing.gd").new()
var cursor:=0

func setup(owner: Node,id: String,tile: Vector2i,tile_heights: Array,owner_team: int,nearby:=false,visual:=PackedVector4Array()) -> void:
	host=owner;site_id=id;site_tile=tile;heights=tile_heights;visual_heights=visual;team=owner_team
	if "game" in host and host.game is Dictionary:
		var places: Array = host.game.get("cities", []) if id.begins_with("city:") else host.game.get("landmarks", [])
		for candidate in places:
			var candidate_id: String=("city:" if id.begins_with("city:") else "landmark:")+str(candidate.id)
			if candidate_id==id and int(candidate.c)==tile.x and int(candidate.r)==tile.y:
				site=candidate
				Residents.prepare(site,float(host.game.get("time",0)))
				break
	if site.is_empty():return
	var era:=0
	if team>=0 and host!=null and "game" in host and host.game is Dictionary and host.game.has("ages") and team<host.game.ages.size():era=int(host.game.ages[team])
	for i in (2 if nearby else 6):
		var root:=Node3D.new();add_child(root)
		var figure: Node3D
		if i==0:
			figure=GUARD.instantiate();MarkerModels.apply_colors(figure)
			preload("res://scripts/character_paint.gd").paint_marker(figure)
		else:
			var key:="%s:%d" % [id,i]
			figure=Humans.create(Humans.pick_body(key,"",i==3),era,"",Humans.stable_hash(key))
		var size:=1.03 if i==0 else (0.69 if i==3 and not Humans.is_real(figure) else 0.94)
		figure.scale=Vector3.ONE*(1.66*size);root.add_child(figure)
		var basket:=Equipment.attach(figure,"hand_L","load_basket",Vector3(0,-0.04,0.04))
		if basket!=null:basket.visible=false
		var p: Vector2=HOMES[i%HOMES.size()]
		if not site.is_empty():
			var people: Array=site.residentLife.people
			root.visible=i<people.size()
			if root.visible:p=Vector2(people[i].x,people[i].z)
		var y:=Terrain.visual_rendered_height(heights,visual_heights,p.x,p.y)
		root.position=Vector3(p.x,y,p.y)
		root.visible=root.visible and Terrain.contains_local(p) and y>0.05
		var motion:=Motion.new();motion.phase=float(i)*0.17
		actors.append({"index":i,"root":root,"figure":figure,"basket":basket,"motion":motion,"position":p,"path":[],"pathKey":"","activity":"home"})

## Ajastu vahetus jõuab ka elanike riietesse (set_era muudab midagi ainult siis, kui ajastu muutus).
func sync_era() -> void:
	if team<0 or not ("game" in host) or not host.game is Dictionary or not host.game.has("ages") or team>=host.game.ages.size():return
	var era:=int(host.game.ages[team])
	for actor in actors:
		if Humans.is_real(actor.figure):Humans.set_era(actor.figure,era)

static func time_period(time: float) -> String:
	var hour:=fposmod(8.0+time/60.0,24.0)
	return "night" if hour>=21 or hour<6 else "morning" if hour<9 else "day" if hour<17 else "evening"

static func activity(id: String,index: int,time: float,threat:=false) -> String:
	if threat:return "panic"
	var period:=time_period(time)
	if index==0:return "guard" if period=="night" else "patrol"
	if period=="night":return "guard" if index==1 else "sleep"
	if index==3:return "eat" if period=="evening" else "rest" if floori((time+index*13)/17.0)%4==0 else "play"
	var hash:=floori(Discoveries.text_hash(id)*4294967296.0)
	var slot:=floori((time+index*8+hash%19)/34.0)
	if period=="evening":
		if index in [1,2]:return "chat"
		return ["sit","eat","chat","rest","visit"][(slot+index)%5]
	if period=="morning":
		if index in [1,2]:return "visit"
		return ["carry","stroll","eat","rest"][(slot+index)%4]
	if index in [1,2] and slot%3!=1:return "chat"
	return ["stroll","rest","carry","visit","work","eat","sit","chat"][(slot+index+hash%7)%8]

static func destination(id: String,index: int,action: String,time: float) -> Vector2:
	var seed:=floori(Discoveries.text_hash(id)*4294967296.0);var home: Vector2=HOMES[index%HOMES.size()]
	var phase: float=(time+index*7)/11.0
	match action:
		"sleep","home":return home
		"chat":return Vector2(26+(-0.9 if index%2 else 0.9),-5+(-0.8 if index%2 else 0.8))
		"sit","rest":return Vector2(-7+(index%3)*7,25)
		"eat":return Vector2(3+(index%4-1.5)*2.2,25)
		"carry":return Vector2(-31 if index%2 else 31,10+(index%3)*5)
		"work":return Vector2(-29+(index%3)*3,-11)
		"visit":return Vector2(-22 if index%2 else 22,-6+(index%4)*4)
		"play":return Vector2(-20+9*sin(phase),31+5*cos(phase*0.75))
		"patrol","guard":return Vector2(32*cos(phase*0.25),27*sin(phase*0.25))
		"panic":return Vector2(clampf(home.x*1.8,-49,49),clampf(home.y*1.8,-46,46))
		"celebrate":return Vector2((index-3)*2.7,24)
	return Vector2(28*cos(seed%11+phase*0.35),24*sin(seed%11+phase*0.35))

func _process(delta: float) -> void:
	if not is_visible_in_tree() or host==null or host.paused or host.simulation_paused or host.menu_open or not host.detail_mode:return
	sync_era()
	var time:=float(host.game.time);var threat:=false
	for army in host.game.get("armies",[]):
		if int(army.team)!=0 and int(army.team)!=team and int(army.c)==site_tile.x and int(army.r)==site_tile.y and float(army.get("hp",1))!=0:threat=true;break
	var nav: Variant=null
	if team==0 and host.city_created and host.player==site_tile and not host.settler_mode:nav=host.city_nav
	elif site_id.begins_with("city:"):
		var runtime: Dictionary=host.city_runtimes.get(site_id.trim_prefix("city:"),{})
		nav=runtime.get("nav")
	var local_trails:Node=get_parent().get_node_or_null("DetailTrails")
	if local_trails!=null and local_trails.center==site_tile:
		var local_nav:Variant=local_trails.find_nav()
		if local_nav!=null:nav=local_nav
	var tracks := []
	if not site.is_empty() and not Diplomacy.peace(host.game):
		tracks = Residents.local_tracks(host.game,site,time-delta-0.25,time)
	var neighbors = get_parent().get("people_spacing")
	spacing.cells.clear()
	for actor in actors:
		var i:=int(actor.index)
		var person: Dictionary = {}
		var act: String
		var goal: Vector2
		if not site.is_empty():
			if i>=site.residentLife.people.size():
				actor.root.visible=false
				continue
			person=site.residentLife.people[i]
			var plan:=Residents.routine(person,site.residentLife,time)
			act="panic" if threat else str(plan.activity)
			goal=Residents.home_for(person,site.residentLife) if threat else Vector2(plan.goal)
			actor.position=Vector2(person.x,person.z)
		else:
			act=activity(site_id,i,time,threat)
			goal=destination(site_id,i,act,time)
		var p: Vector2=actor.position;var key:=str(roundi(goal.x*2))+":"+str(roundi(goal.y*2))
		if actor.pathKey!=key and (nav==null or cursor==i):
			actor.pathKey=key;var target:=goal
			if nav!=null:
				var nearest: Variant=nav.nearest({"x":goal.x,"z":goal.y})
				if nearest!=null:target=Vector2(nearest.x,nearest.z)
				var path: Variant=nav.route({"x":p.x,"z":p.y},{"x":target.x,"z":target.y})
				actor.path=path if path!=null else []
			else:actor.path=[{"x":target.x,"z":target.y}]
			actor.goal=target
		var path: Array=actor.path
		while path.size()>1 and p.distance_to(Vector2(path[0].x,path[0].z))<0.35:path.pop_front()
		var target: Vector2=Vector2(path[0].x,path[0].z) if not path.is_empty() else p
		var distance:=p.distance_to(target);var speed:=5.5 if act=="panic" else 3.0 if act=="play" else 1.8 if act=="patrol" else 2.1
		var dt:=delta if person.is_empty() else maxf(0.0,time-float(person.at))
		if distance>0.05:p=p.move_toward(target,minf(0.2,dt)*speed)
		if not person.is_empty():
			var walking:=p.distance_squared_to(actor.get("goal",goal))>1.0 and act!="panic"
			Residents.travel(host.game,site,person,p,time,tracks,"walk" if walking else act)
			person.detailAt=time
			person.erase("route")
			p=Vector2(person.x,person.z)
			if person.activity=="panic":act="panic"
		actor.position=p;actor.activity=act
		var remaining:=p.distance_to(actor.get("goal",goal));var moving:=remaining>0.35 and not path.is_empty()
		var root: Node3D=actor.root
		if distance>0.1:root.rotation.y=atan2(target.x-p.x,target.y-p.y)
		root.visible=not (act=="sleep" and remaining<0.8)
		if root.visible:
			var offset: Vector2=actor.get("standingOffset",Vector2.ZERO)
			var shown := spacing.claim(p,str(i),p+offset,nav,neighbors)
			actor.standingOffset=shown-p
			var y:=Terrain.visual_rendered_height(heights,visual_heights,shown.x,shown.y)
			root.position=Vector3(shown.x,y,shown.y)
			root.visible=Terrain.contains_local(shown) and y>0.05
		if actor.basket!=null:actor.basket.visible=act=="carry"
		var motion: HumanMotion=actor.motion
		var metres:=motion.distance_at(p)
		motion.apply(actor.figure,time,moving,"panic" if act=="panic" else str(ACTIONS.get(act,"")),1.0,metres)
	cursor=(cursor+1)%maxi(1,actors.size())
