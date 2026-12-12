extends RefCounted

const Ports=preload("res://scripts/port_operations.gd")
const Models=preload("res://scripts/period_ship_visuals.gd")
const Humans=preload("res://scripts/human_factory.gd")
const Motion=preload("res://scripts/human_motion.gd")
var booths:Dictionary={}
var porters:Dictionary={}

func office(view:Node3D,origin:Vector3,yaw:float)->Node3D:
	var post:=Node3D.new()
	post.name="HarborOffice"
	view.add_child(post)
	post.position=origin
	post.rotation.y=yaw
	var wood:=Models.material(Color("754526"),"period_navalPlank",1)
	var clay:=Models.material(Color("b8623d"))
	var cloth:=Models.material(Color("315677"))
	Models.block(post,Vector3(0,.15,0),Vector3(3.2,.3,2.4),wood)
	Models.block(post,Vector3(0,1.25,1.),Vector3(3,2.2,.14),wood)
	for x:float in [-1.4,1.4]:
		for z:float in [-1.,1.]:Models.block(post,Vector3(x,1.25,z),Vector3(.16,2.5,.16),wood)
		var roof:=Models.block(post,Vector3(x*.61,2.8,0),Vector3(1.95,.16,2.9),clay)
		roof.rotation.z=-signf(x)*.45
	Models.block(post,Vector3(0,.75,-.78),Vector3(2.9,1.,.44),wood)
	Models.block(post,Vector3(-.84,1.74,-1.12),Vector3(.58,.93,.06),cloth)
	return post

func update(view:Node3D,city:Dictionary,time:float,age:int)->void:
	var used:={}
	for dock:Dictionary in city.economy.get("buildings",[]):
		if not dock.get("harborOffice",false) or not Ports.active(dock):continue
		var place:=Vector2(dock.x,dock.z)
		var yaw:=float(dock.get("shoreAngle",0))
		var inland:=Vector2(sin(yaw),cos(yaw))
		var side:=Vector2(inland.y,-inland.x)
		var slot:="%s/%s/%s"%[city.c,city.r,place]
		used[slot]=true
		if not booths.has(slot) or not is_instance_valid(booths[slot]):
			var at:=place+inland*4.+side*2.7
			booths[slot]=office(view,Vector3(at.x,maxf(.24,view.display_height(at.x,at.y)),at.y),yaw)
		if float(dock.get("unloadUntil",0))<=time:continue
		for i in ceili(Ports.staff(dock)):
			var key:=slot+"/%d/%d"%[i,age]
			used[key]=true
			if not porters.has(key) or not is_instance_valid(porters[key].model):
				var model:Node3D=Humans.resident(Humans.pick_body(key,"market_woman"),age,"market_woman",Humans.stable_hash(key),city)
				view.add_child(model)
				model.scale=Vector3.ONE*1.52
				var crate:=Models.block(model,Vector3(0,.83,.4),Vector3(.6,.44,.49),Models.material(Color("b8844c"),"period_navalPlank",1))
				porters[key]={"model":model,"motion":Motion.new(),"crate":crate}
			var worker:Dictionary=porters[key]
			var phase:=fposmod(time-float(dock.unloadStart)+i*2.5,8.)/8.
			var carrying:=phase<.5
			var distance:=1.-absf(phase*2.-1.)
			var pos:=place+inland*lerpf(-2.2,6.,distance)+side*(float(i-1)*.52+(.18 if carrying else -.18))
			worker.model.position=Vector3(pos.x,maxf(float(dock.get("baseY",.22))+.1,view.display_height(pos.x,pos.y)),pos.y)
			worker.model.rotation.y=yaw if carrying else yaw+PI
			worker.crate.visible=carrying
			worker.motion.apply(worker.model,time,true,"carry" if carrying else "",1.,worker.motion.distance_at(pos))
	for storage:Dictionary in [booths,porters]:
		for key:String in storage.keys():
			if used.has(key):continue
			var node:Node3D=storage[key].model if is_same(storage,porters) else storage[key]
			if is_instance_valid(node):node.queue_free()
			storage.erase(key)
