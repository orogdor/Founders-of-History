extends RefCounted

const Works=preload("res://scripts/quay_works.gd")
const Ports=preload("res://scripts/port_operations.gd")
const Models=preload("res://scripts/period_ship_visuals.gd")
const Humans=preload("res://scripts/human_factory.gd")
const Motion=preload("res://scripts/human_motion.gd")
const Equipment=preload("res://scripts/human_equipment.gd")
const Pier=preload("res://scripts/shore_dock.gd")
const Waterfront=preload("res://scripts/waterfront.gd")
const CYCLE:=12.
var booths:Dictionary={}
var waterfront:Node3D
var frontage_key:=0
var dray:=preload("res://scripts/harbor_carts.gd").new()
var checkpoint:=preload("res://scripts/harbor_walls.gd").new()

func update_frontage(view:Node3D,city:Dictionary,buildings:Array,age:int)->void:
	var points:Array[Vector2]=[]
	for dock:Dictionary in buildings:
		if dock.get("type","")!="dock" or not Ports.active(dock):continue
		points.append(Vector2(dock.x,dock.z)+Vector2(0,7.15).rotated(-float(dock.get("shoreAngle",0))))
	var link:Dictionary=city.get("harborRoad",{})
	var connector:bool=link.has("access") and not link.get("closed",false)
	if age<1 or points.is_empty() or (points.size()<2 and not connector):
		if is_instance_valid(waterfront):waterfront.queue_free()
		waterfront=null
		checkpoint.blocked.clear()
		return
	var key:=hash([city.c,city.r,points,age,buildings.size(),connector,link.get("stage",0),link.get("accessRev",0)])
	if key==frontage_key and is_instance_valid(waterfront) and waterfront.get_parent()==view:return
	frontage_key=key
	if is_instance_valid(waterfront):waterfront.queue_free()
	waterfront=Node3D.new()
	waterfront.name="Waterfront"
	view.add_child(waterfront)
	checkpoint.blocked.clear()
	if connector:
		checkpoint.terminal(view,waterfront,link,buildings)
		if not link.access.is_empty():connect_landing(view,link,points,buildings,age)
	for i in points.size():
		var a:=points[i]
		for j in i:
			var b:=points[j]
			if a.distance_to(b)>42.:continue
			var clear:=true
			for site:Dictionary in buildings:
				if site.get("virtual",false) or site.get("type","")=="dock" or site.get("hp",0)<=0:continue
				var p:=Vector2(site.x,site.z)
				if Geometry2D.get_closest_point_to_segment(p,a,b).distance_to(p)<5.:clear=false;break
			for other:Vector2 in points:
				if other!=a and other!=b and other.distance_to((a+b)*.5)<a.distance_to(b)*.5:clear=false;break
			for quay:Dictionary in buildings:
				if clear and quay.get("type","")=="quay" and quay.has("edge") and Waterfront.alive(quay) and Geometry2D.get_closest_point_to_segment(Waterfront.centre(quay),a,b).distance_to(Waterfront.centre(quay))<9.:clear=false
			if clear:Works.new().promenade(view,waterfront,a,b,age)

# Bridge the last few metres from the end of the district road to the
# nearest pier. The scales sit to one side, away from the oxen and doors.
func connect_landing(view:Node3D,link:Dictionary,points:Array[Vector2],buildings:Array,age:int)->void:
	var end:Dictionary=link.access[0]
	var p:=Vector2(end.x,end.z)
	var shore:=points[0]
	for candidate:Vector2 in points:
		if p.distance_squared_to(candidate)<p.distance_squared_to(shore):shore=candidate
	var distance:=p.distance_to(shore)
	if distance<1. or distance>10.:return
	Works.new().promenade(view,waterfront,shore,p,age)
	if link.get("stage",0)<1 or age>=5:return
	var axis:=(p-shore)/distance
	var side:=Vector2(axis.y,-axis.x)
	for s:float in [1.,-1.]:
		var pos:=p+side*4.44*s
		if absf(pos.x)>109. or absf(pos.y)>94.:continue
		var y:=float(view.display_height(pos.x,pos.y))
		if y<.05:continue
		var free:=true
		for b:Dictionary in buildings:
			if b.get("virtual",false) or b.get("hp",0)<=0:continue
			var prev:=Vector2(b.x,b.z)
			if pos.distance_squared_to(prev)<63.:free=false;break
			if b.get("cargoYard",false):
				var shed:=prev+Vector2(-6.1,2.5).rotated(-float(b.get("shoreAngle",0.)))
				if pos.distance_squared_to(shed)<36.:free=false;break
		if not free:continue
		for u:float in [-1.6,1.6]:
			for v:float in [-1.,1.]:
				var foot:=pos+axis*u+side*v
				var level:=float(view.display_height(foot.x,foot.y))
				if level<.05 or absf(level-y)>.3 or checkpoint.obstructs(foot):free=false
		if not free:continue
		for step:Dictionary in link.access:
			if pos.distance_squared_to(Vector2(step.x,step.z))<14.:free=false;break
		if not free:continue
		Works.new().weigh_table(waterfront,Vector3(pos.x,y,pos.y),atan2(side.x*s,side.y*s),age)
		checkpoint.remember(pos-axis*1.4,pos+axis*1.4,.84)
		break

var porters:Dictionary={}
var street:Node3D

func office(view:Node3D,origin:Vector3,yaw:float)->Node3D:
	var post:=Node3D.new()
	post.name="HarborOffice"
	view.add_child(post)
	post.position=origin
	post.rotation.y=yaw
	return post

static func load_kind(resource:String)->String:
	if resource in ["wood","plank","timber"]:return "lumber"
	if resource in ["fruit","berries","vegetables","fish","apple"]:return "berries"
	return "builder"

# Stop at both ends, turn in place and walk back empty-handed. Keep the
# central part of the walk at constant speed to match the stride animation.
static func stride(t:float)->float:
	var x:=clampf(t,0.,1.)
	if x<.1:return 5.*x*x/.9
	if x>.9:return 1.-5.*(1.-x)*(1.-x)/.9
	return (x-.05)/.9

static func porter_pose(phase:float)->Dictionary:
	var distance:=stride((phase-.07)/.36)-stride((phase-.57)/.36)
	var turn:=PI*(smoothstep(.50,.57,phase)+smoothstep(.93,1.,phase))
	var walking:=(phase>.07 and phase<.43) or (phase>.57 and phase<.93)
	var carrying:=phase>=.047 and phase<.467
	return {"distance":distance,"turn":turn,"moving":walking,"loaded":carrying,
		"action":"carry" if carrying else "gather" if phase<.047 or (phase>=.467 and phase<.5) else ""}

## The people who carry a cargo ashore. `path` gives the place on deck for a share of the
## way inland and a lane beside the middle.
func crew(view:Node3D,city:Dictionary,dock:Dictionary,slot:String,count:int,time:float,age:int,used:Dictionary,path:Callable,yaw:float)->void:
	var kind:=load_kind(dock.get("unloadKind",""))
	for i in count:
		var key:=slot+"/%d/%d/%s"%[i,age,kind]
		used[key]=true
		if not porters.has(key) or not is_instance_valid(porters[key].model):
			var model:Node3D=Humans.resident(Humans.pick_body(key,"market_woman"),age,"market_woman",Humans.stable_hash(key),city)
			view.add_child(model)
			model.scale=Vector3.ONE*1.52
			model.set_meta("motion_no_turn",true)
			var pack:=Equipment.load_for(model,kind)
			if pack==null:
				pack=Models.block(model,Vector3(0,.63,.3),Vector3(.44,.34,.36),Models.material(Color("b8844c"),"period_navalPlank",1))
			else:model.set_meta("job_load",pack)
			porters[key]={"model":model,"motion":Motion.new(),"pack":pack}
		var worker:Dictionary=porters[key]
		# Berths staff up to three lanes. Changing the shift size must not
		# reset anyone else's stride, lane, or carried load midway across.
		var phase:=fposmod((time-float(dock.get("unloadStart",time)))/CYCLE+float(i)/3.,1.)
		var pose:=porter_pose(phase)
		var lane:=ceilf(i*.5)*(.94 if i%2==0 else -.94)
		var at:Vector3=path.call(pose.distance,lane)
		worker.model.position=at
		worker.model.rotation.y=yaw+pose.turn
		worker.pack.visible=pose.loaded
		worker.motion.apply(worker.model,time,pose.moving,pose.action,1.,worker.motion.distance_at(Vector2(at.x,at.z)))

static func unloading(b:Dictionary,time:float)->bool:
	return b.get("ready",false) and float(b.get("unloadUntil",0))>time and time>=float(b.get("unloadStart",0))

## Cranes swing and porters walk where a ship lies along a quay.
func quayside(view:Node3D,city:Dictionary,buildings:Array,time:float,age:int,used:Dictionary)->void:
	var nodes:Node=view.building_root if "building_root" in view and is_instance_valid(view.building_root) else null
	for index in buildings.size():
		var b:Dictionary=buildings[index]
		match b.get("type",""):
			"quay":
				if not b.get("berth",false) or not unloading(b,time):continue
				var count:=ceili(Ports.staff(b))
				if count<1:continue
				var yaw:=float(b.shoreAngle)
				crew(view,city,b,"%s/%s/quay%.1f/%.1f"%[city.c,city.r,b.x,b.z],count,time,age,used,func(way:float,lane:float)->Vector3:
					var pos:=Waterfront.centre(b)+Waterfront.inland(yaw)*lerpf(-2.7,6.4,way)+Waterfront.along(yaw)*lane
					var level:Variant=Waterfront.deck(b,pos)
					var y:=float(view.display_height(pos.x,pos.y))
					return Vector3(pos.x,y if level==null else maxf(y,Waterfront.BASE+float(level)),pos.y),yaw)
			"harborcrane":
				if nodes==null or not Waterfront.active(b):continue
				var model:Node3D=nodes.get_node_or_null("Building_%d"%index)
				if model==null:continue
				var ship:={}
				for other:Dictionary in buildings:
					if Ports.is_berth(other) and unloading(other,time) and Waterfront.centre(other).distance_to(Waterfront.centre(b))<Waterfront.CRANE_REACH:ship=other;break
				Works.animate(model,time-float(ship.get("unloadStart",time)),not ship.is_empty())
			"lighthouse":
				if nodes==null or not Waterfront.active(b):continue
				var fire:Node3D=nodes.get_node_or_null("Building_%d/Fire"%index)
				if fire!=null and age<4:
					fire.scale.y=.94+.09*sin(time*6.6)+.06*sin(time*11.31)
					fire.rotation.y=time*1.21

func update(view:Node3D,city:Dictionary,time:float,age:int,nav=null)->void:
	if view.has_method("main_scene") and view.is_inside_tree():
		var host:Node=view.main_scene()
		if host!=null and host.detail_root==view:
			if not is_instance_valid(street):
				street=preload("res://scripts/street_scene.gd").new()
				street.name="TownLife"
				street.host=host
				view.add_child(street)
			street.refresh(city,age,nav)
	var used:={}
	var buildings:Array=city.economy.get("buildings",[])
	update_frontage(view,city,buildings,age)
	var last_load:=-1.
	var manifest:=""
	for index in buildings.size():
		var dock:Dictionary=buildings[index]
		if not dock.get("harborOffice",false) or not Ports.active(dock):continue
		if dock.type=="dock" and float(dock.get("lastLandedAt",-1.))>last_load:
			last_load=float(dock.lastLandedAt)
			manifest=dock.get("lastLandedKind","")
		var place:=Vector2(dock.x,dock.z)
		var yaw:=float(dock.get("shoreAngle",0))
		var inland:=Vector2(sin(yaw),cos(yaw))
		var side:=Vector2(inland.y,-inland.x)
		var slot:="%s/%s/%s/%s/%s/%s"%[city.c,city.r,place,age,yaw,hash([dock.get("fittings",{}),dock.get("onQuay",false),dock.get("team",0),Works.district_key(dock)])]
		used[slot]=true
		var deck_y:=float(dock.get("baseY",.22))+Pier.DECK_HEIGHT
		if "building_root" in view and is_instance_valid(view.building_root):
			var pier:Node3D=view.building_root.get_node_or_null("Building_%d"%index)
			if pier!=null:deck_y=pier.position.y+Pier.DECK_HEIGHT
		if not booths.has(slot) or not is_instance_valid(booths[slot]):
			var at:=place+inland*4.+side*2.7
			var post:=office(view,Vector3(at.x,maxf(.24,view.display_height(at.x,at.y)),at.y),yaw)
			Works.new().build(post,Vector3(place.x,deck_y,place.y),yaw,dock,age)
			booths[slot]=post
		var count:=ceili(Ports.staff(dock))
		var working:=float(dock.get("unloadUntil",0))>time and time>=float(dock.get("unloadStart",0)) and count>0
		if dock.get("fittings",{}).has("hoist"):Works.animate(booths[slot].get_node("Quayside"),time-float(dock.get("unloadStart",time)),working)
		if dock.get("fittings",{}).has("beacon"):
			var fire:Node3D=booths[slot].get_node("Quayside/Beacon/Fire")
			fire.scale.y=.94+.09*sin(time*6.6)+.06*sin(time*11.31)
			fire.rotation.y=time*1.21
		if not working:continue
		crew(view,city,dock,slot,count,time,age,used,func(way:float,lane:float)->Vector3:
			var pos:=place+inland*lerpf(-4.65,4.75,way)+side*lane
			return Vector3(pos.x,maxf(deck_y,view.display_height(pos.x,pos.y)),pos.y),yaw)
	quayside(view,city,buildings,time,age,used)
	dray.update(view,city,time,age,last_load,manifest)
	for storage:Dictionary in [booths,porters]:
		for key:String in storage.keys():
			if used.has(key):continue
			var node:Node3D=storage[key].model if is_same(storage,porters) else storage[key]
			if is_instance_valid(node):node.queue_free()
			storage.erase(key)
