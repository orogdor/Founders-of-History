extends RefCounted
const Boats=preload("res://scripts/period_ship_visuals.gd")
var stamp:=""
var frame:Node3D

func update(view:Node3D,city:Dictionary,age:int)->void:
	var queue:Array=city.get("training",[])
	var job:Dictionary=queue[0] if not queue.is_empty() else {}
	var yard:Dictionary=job.get("harbor",{})
	var next:=""
	var stage:=0
	if job.get("ship",false) and yard.has("x") and int(yard.c)==int(city.c) and int(yard.r)==int(city.r):
		stage=clampi(floori(3.*float(job.progress)/maxf(1.,float(job.total))),0,2)
		next="%s/%s/%s/%s" % [job.kind,yard.x,yard.z,stage]
	if stamp==next:return
	stamp=next
	if is_instance_valid(frame):frame.queue_free();frame=null
	if next.is_empty():return
	var origin:=Vector2(yard.x,yard.z)
	var berth:=Vector2.INF
	var outward:=Vector2.ZERO
	for radius in range(8,43,2):
		for i in 24:
			var direction:=Vector2.RIGHT.rotated(TAU*float(i)/24.)
			var at:=origin+direction*float(radius)
			if absf(at.x)>108. or absf(at.y)>93.:continue
			# Leave the whole hull afloat, including its bow and stern.
			if view.display_height(at.x,at.y)>-.32:continue
			if view.display_height(at.x-direction.x*3.,at.y-direction.y*3.)>-.12:continue
			berth=at;outward=direction;break
		if berth!=Vector2.INF:break
	if berth==Vector2.INF:return
	frame=Node3D.new();frame.name="ShipOnStocks";view.add_child(frame)
	frame.position=Vector3(berth.x,.20,berth.y);frame.rotation.y=atan2(outward.x,outward.y)
	var length:=6.2 if job.kind=="fishing_boat" else 9.2
	if stage==2:
		frame.scale=Vector3.ONE*(length/14.0)
		Boats.hull(frame,14.,2.5,1.45,clampi(age,1,6),1)
		return
	var beam:=length*.17
	var timber:=Boats.material(Color("907252"),"period_navalPlank",1)
	Boats.block(frame,Vector3.ZERO,Vector3(.14,.16,length),timber)
	for i in range(-3,4):
		var z:=i*length*.124
		var span:=beam*(1.-.061*i*i)
		for side:float in [-1.,1.]:
			Boats.spar(frame,Vector3(0,.04,z),Vector3(side*span,.64,z),.085,"8f6d46")
	if stage>=1:
		for side:float in [-1.,1.]:
			for i in range(-3,3):
				var a:=Vector3(side*beam*(1.-.061*i*i),.64,i*length*.124)
				var b:=Vector3(side*beam*(1.-.061*(i+1)*(i+1)),.64,(i+1)*length*.124)
				Boats.spar(frame,a,b,.12,"76573d")
