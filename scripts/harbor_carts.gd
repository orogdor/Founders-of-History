extends RefCounted

## One visible dray serves the common quay. Its position comes from the
## landing time in the save. It never amends cargo, duties or city stock.
const Models=preload("res://scripts/merchant_models.gd")
const Humans=preload("res://scripts/human_factory.gd")
const AnimalMotion=preload("res://scripts/animal_motion.gd")
const Motion=preload("res://scripts/human_motion.gd")
const SPEED:=[1.,1.62,1.8,2.1,2.3,3.8,4.4]
var track:=Curve2D.new()
var stamp:=0
var convoy:Node3D
var vehicle:Node3D
var animal:Node3D
var driver:Node3D
var motion:RefCounted
var model_key:=0
var dispatched:=-INF

func clear()->void:
	if is_instance_valid(convoy):convoy.queue_free()
	convoy=null
	vehicle=null
	driver=null
	animal=null
	motion=null
	dispatched=-INF

func build_track(access:Array)->void:
	track.clear_points()
	for j in access.size():
		var p:=Vector2.ZERO
		for k in range(-2,3):
			var step:Dictionary=access[clampi(j+k,0,access.size()-1)]
			p+=Vector2(step.x,step.z)
		track.add_point(p*.2)

func make(view:Node3D,city:Dictionary,era:int)->void:
	convoy=Node3D.new()
	convoy.name="HarborDray"
	view.add_child(convoy)
	vehicle=Models.make(false,era,int(city.team),false)
	convoy.add_child(vehicle)
	if era>=5:return
	animal=preload("res://scripts/beasts.gd").make("ox" if era<=2 else "horse",int(city.c)+int(city.r))
	animal.name="DraughtAnimal"
	animal.position.z=2.67 if era==4 else 2.25
	convoy.add_child(animal)
	var key:="dray/%s/%s"%[city.c,city.r]
	driver=Humans.create(Humans.pick_body(key,"merchant"),era,"merchant",Humans.stable_hash(key),city.team)
	driver.scale=Vector3.ONE*1.6
	driver.position=Vector3(1.,0.,1.7)
	convoy.add_child(driver)
	motion=Motion.new()

func update(view:Node3D,city:Dictionary,time:float,age:int,last_load:float,kind:String)->void:
	var link:Dictionary=city.get("harborRoad",{})
	var access:Array=link.get("access",[])
	if age<1 or last_load<0. or link.get("stage",0)<1 or link.get("closed",false) or access.size()<8:
		clear()
		return
	var route_key:=hash([city.c,city.r,link.get("accessRev",0)])
	if stamp!=route_key:
		build_track(access)
		stamp=route_key
		clear()
	var era:=clampi(age,1,6)
	var length:=track.get_baked_length()
	var speed:float=SPEED[era]
	var key:=hash([city.team,era])
	if is_instance_valid(convoy) and (model_key!=key or convoy.get_parent()!=view):clear()
	# Don't teleport a departing dray back to the gate on a second delivery.
	if dispatched+length/speed+4.<time or dispatched>time:dispatched=last_load
	var t:=time-dispatched
	var distance:=clampf((t-2.5)*speed,0.,length)
	if t<0. or length<7. or t>length/speed+4.:
		clear()
		return
	if not is_instance_valid(convoy):
		make(view,city,era)
		model_key=key
	var point:=track.sample_baked(distance)
	var axis:=track.sample_baked(minf(length,distance+2.))-track.sample_baked(maxf(0.,distance-2.))
	var y:=float(view.display_height(point.x,point.y))
	convoy.visible=y>0.
	if not convoy.visible:return
	# A paused view must hold the exact gait and wheel/suspension pose.
	if time==float(convoy.get_meta("last_update",-INF)):return
	var dt:=time-float(convoy.get_meta("last_update",-INF))
	convoy.set_meta("last_update",time)
	convoy.position=Vector3(point.x,y+.045,point.y)
	var heading:=atan2(axis.x,axis.y)
	convoy.rotation.y=lerp_angle(convoy.rotation.y,heading,1.-exp(-dt*12.)) if dt>0. and dt<.4 else heading
	var stepping:=distance>0. and distance<length
	var moved:=absf(distance-float(convoy.get_meta("progress",distance)))
	convoy.set_meta("progress",distance)
	Models.update(vehicle,{kind:1.} if distance<length else {},time,moved,false,stepping)
	if is_instance_valid(animal):
		AnimalMotion.pose(animal,"pull" if stepping else "idle",time,float(posmod(stamp,37))*.13)
	if is_instance_valid(driver):motion.apply(driver,time,stepping,"lead" if stepping else "",1.,motion.distance_at(point))
