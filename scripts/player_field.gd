extends RefCounted
## Physical queries are only made at entry, after a tile handover or when looking
## for a new practice stand. Never store scene nodes in the campaign snapshot.
const Journey=preload("res://scripts/player_journey.gd")
const Joinery=preload("res://scripts/harbor_kit.gd")

static func on_land(w:Node,point:Vector2,last_y:Variant=null)->Variant:
	if absf(point.x)>118.5 or absf(point.y)>103.5:return null
	var floor_y:float=w.host.detail_rendered_height(point.x,point.y)
	var original:Vector3=w.pos
	# Collision against a tree allows walking back out, so test entry from
	# outside the trunk. Testing a zero length move would accept its centre.
	w.pos=Vector3(point.x+2.5,floor_y if last_y==null else float(last_y),point.y)
	var clear:bool=not w.blocked(point.x,point.y)
	var ground:float=w.ground_height(point.x,point.y) if clear else 0.
	w.pos=original
	if not clear or not is_finite(ground):return null
	return Vector3(point.x,ground,point.y)

static func suitable(w:Node,point:Vector2,radius:float)->Variant:
	if absf(point.x)>111. or absf(point.y)>96.:return null
	var surface:Variant=on_land(w,point)
	if surface==null:return null
	for side:Vector2 in [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP]:
		var neighbor:Variant=on_land(w,point+side*radius)
		if neighbor==null or absf(surface.y-neighbor.y)>.68:return null
	return surface

static func spawn(w:Node,p:Dictionary,hall:Dictionary)->Dictionary:
	var at:Vector2i=w.current_tile()
	var remembered:Variant=Journey.wanted_position(p,at)
	if remembered!=null:
		var landed:Variant=on_land(w,Vector2(remembered.x,remembered.z),remembered.y)
		if landed!=null:
			return {"foot":landed,"yaw":float(p.location.get("yaw",0.)),"pitch":clampf(float(p.location.get("pitch",0.)),-1.35,1.2)}
	var center:=Journey.foot_of(hall)
	var door:=Journey.door(hall)
	var origin:=door if remembered==null else Vector2(remembered.x,remembered.z)
	var front:=(door-center).normalized() if door.distance_to(center)>.1 else Vector2.DOWN
	for radius:float in [3.6,2.,.9,5.,7.,10.,14.,18.,26.,36.,50.,68.]:
		var n:=12 if radius<8. else 18
		for i in n:
			var v:=front.rotated((1. if i%2 else -1.)*float((i+1)/2)*TAU/n)
			var point:=origin+v*radius
			var found:Variant=suitable(w,point,.52)
			if found==null:continue
			return {"foot":found,"yaw":atan2(point.x-center.x,point.y-center.y),"pitch":-.025}
	return {}

static func practice_spot(w:Node,hall:Dictionary)->Variant:
	var center:=Journey.foot_of(hall)
	var door:=Journey.door(hall)
	var front:=(door-center).normalized() if door.distance_to(center)>.1 else Vector2.DOWN
	for distance:float in [5.1,3.8,7.8,10.,13.]:
		for angle:float in [1.32,-1.32,.92,-.92,.58,-.58,1.75,-1.75]:
			var point:=door+front.rotated(angle)*distance
			if point.distance_squared_to(Vector2(w.pos.x,w.pos.z))<2.25:continue
			var found:Variant=suitable(w,point,.82)
			if found!=null:return found
	return null

static func make_stand(w:Node,hall:Dictionary,age:int)->Node3D:
	if hall.is_empty():return null
	var at:Variant=practice_spot(w,hall)
	if at==null:return null
	var dummy:=Node3D.new()
	dummy.name="StrawGuard"
	dummy.set_meta("dummy",true)
	var toward:=Vector2(w.pos.x,w.pos.z)-Vector2(at.x,at.z)
	dummy.rotation.y=atan2(toward.x,toward.y)
	dummy.position=at
	var frame:=Node3D.new()
	frame.name="Spar"
	dummy.add_child(frame)
	var k:=Joinery.new(age,472)
	var m:=k.m
	var oak:=Color("d4b68a")
	var linen:=Color("eed7a1")
	var rust:=Color("963723")
	m.pole(Vector3.DOWN*.34,Vector3.UP*2.15,.122,.094,"timber",oak,10)
	for side:float in [-1.,1.]:
		m.beam(Vector3(side*.5,-.10,.04),Vector3(0,.68,0),Vector3.BACK,.123,.16,"timber",oak)
		m.beam(Vector3(.0,1.97,.0),Vector3(side*.87,1.92,.0),Vector3.UP,.115,.115,"timber",oak)
		for y:float in [1.75,2.1]:
			m.pole(Vector3(side*.40,y,0),Vector3(side*.40,1.94,.04),.085,.095,"oldreed",linen)
		m.pole(Vector3(side*.52,1.948,0),Vector3(side*.55,1.94,0),.108,.104,"hide",rust,10)
		m.pole(Vector3(side*.76,1.93,0),Vector3(side*.80,1.92,0),.107,.11,"hide",rust,10)
	m.turned(Vector3.ZERO,[[.09,1.15],[.29,1.09],[.23,1.30],[.38,1.84],[.41,2.01],[.13,2.18],[.24,2.32],[.225,2.55],[.13,2.67],[0.,2.69]],"thatch",linen,14)
	k.rope(Vector3.UP*1.22,.25,3)
	k.rope(Vector3.UP*2.14,.167,2)
	m.turned(Vector3.ZERO,[[.23,2.45],[.25,2.48],[.237,2.56],[.22,2.57]],"cloth",rust,14)
	for i in 28:
		var a:=TAU*i/28.
		var edge:=Vector3(cos(a),0,sin(a))
		m.pole(edge*.23+Vector3.UP*1.25,edge*k.r.randf_range(.27,.34)+Vector3.UP*k.r.randf_range(1.0,1.14),.025,.013,"oldreed",k.tint(linen,.22),4)
	var target:=Vector3(0,1.76,.385)
	m.pole(target-Vector3.BACK*.09,target,.40,.39,"boards",oak,20)
	for i in 5:
		var r:=.354-i*.069
		var point:=target+Vector3.BACK*i*.008
		m.pole(point,point+Vector3.BACK*.009,r,r,"paint",rust if i%2==0 else linen,28)
	k.install(frame,"TrainingPost")
	w.host.detail_root.add_child(dummy)
	return dummy

static func recoil(dummy:Node3D,broken:bool)->void:
	if not is_instance_valid(dummy):return
	var post:Node3D=dummy.get_node("Spar")
	if post.has_meta("jolt"):
		var old:Tween=post.get_meta("jolt")
		if old!=null and old.is_valid():old.kill()
	var tween:=post.create_tween()
	post.set_meta("jolt",tween)
	tween.tween_property(post,"rotation:x",-.88 if broken else -.18,.13)
	tween.tween_property(post,"rotation:x",0.,.85 if broken else .32).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
