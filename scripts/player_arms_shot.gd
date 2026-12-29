extends Node3D
## Short-lived, world-space feedback for a resolved strike. This follows
## the actual point of impact, never deals damage and never makes a target.
const Arsenal=preload("res://scripts/weapon_arsenal.gd")
const BURST_TIME:=.235
var _arrow: Node3D
var _dust: MultiMeshInstance3D
var _a: Vector3
var _b: Vector3
var _axis: Basis
var _clock:=0.
var _flight:=0.
var _length:=.65
var _hit:=false

func _init() -> void:
	top_level=true
	name="StrikeEffects"
	hide()

func _setup_arrow() -> void:
	_arrow=Node3D.new()
	_arrow.name="Flight"
	add_child(_arrow)
	var shaft:=MeshInstance3D.new()
	shaft.name="Shaft"
	shaft.mesh=Arsenal.static_mesh("arrow","R")
	shaft.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.transform=Arsenal.grip_transform(1.,"R").affine_inverse()
	_arrow.add_child(shaft)

func _setup_dust() -> void:
	# A handful of chips and glints, independent of the frame rate.
	_dust=MultiMeshInstance3D.new()
	_dust.name="Impact"
	_dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dust)
	var flecks:=MultiMesh.new()
	flecks.transform_format=MultiMesh.TRANSFORM_3D
	flecks.use_colors=true
	var pebble:=BoxMesh.new()
	var tint:=StandardMaterial3D.new()
	tint.vertex_color_use_as_albedo=true
	tint.emission_enabled=true
	tint.emission=Color("633413")
	tint.emission_energy_multiplier=.58
	pebble.material=tint
	flecks.mesh=pebble
	flecks.instance_count=9
	for i in flecks.instance_count:
		flecks.set_instance_color(i,Color("ffcc72") if i%3==0 else Color("ad7947"))
	flecks.custom_aabb=AABB(-Vector3.ONE,Vector3.ONE*2.)
	_dust.multimesh=flecks

func fire(a: Vector3,b: Vector3,style: String,hit: bool) -> void:
	clear()
	if not a.is_finite() or not b.is_finite():return
	var gap:=a.distance_to(b)
	if gap<.07:return
	_a=a
	_b=b
	_hit=hit
	_clock=0.
	_flight=0.
	var direction:=(b-a)/gap
	_axis=Basis.looking_at(direction,Vector3.UP if absf(direction.y)<.96 else Vector3.RIGHT,true)
	if style in ["bow","crossbow"] and gap>.5:
		if _arrow==null:_setup_arrow()
		_length=minf(.66 if style=="bow" else .36,gap*.38)
		# A miss is visible only as it leaves the weapon.
		if not hit and gap>7.:_b=a+direction*7.
		_flight=clampf(a.distance_to(_b)/62.,.054,.185)
		_arrow.visible=true
	if hit:
		if _dust==null:_setup_dust()
		_dust.position=b
	if hit or _flight>0.:
		show()
		advance(0.)

func advance(dt: float) -> void:
	if not visible:return
	_clock+=dt
	if _clock<_flight:
		var t:=_clock/_flight
		var point:=_a.lerp(_b,t)
		point.y+=t*(1.-t)*_flight*.4
		var length:=minf(_length,.055+point.distance_to(_a))
		var scale_along:=Vector3(1.,1.,length/.77)
		_arrow.transform=Transform3D(_axis.scaled_local(scale_along),point-_axis.z*length)
		return
	if _arrow!=null:_arrow.hide()
	var phase:=(_clock-_flight)/BURST_TIME
	if not _hit or phase>=1.:
		clear()
		return
	_dust.show()
	var spread:=(1.-pow(1.-phase,2.))*.28
	for i in _dust.multimesh.instance_count:
		var angle:=i*2.39996
		var dir:=(_axis*Vector3(cos(angle),sin(angle),-.64-.18*(i%3))).normalized()
		var look:=Basis.looking_at(dir,Vector3.RIGHT if absf(dir.y)>.96 else Vector3.UP)
		var offset:=dir*spread*(.64+.16*(i%3))+Vector3.DOWN*phase*phase*.142
		var shard:=Vector3(.013,.012,.056 if i%3==0 else .024)*(1.-phase)
		_dust.multimesh.set_instance_transform(i,Transform3D(look.scaled_local(shard),offset))

func clear() -> void:
	hide()
	if _arrow!=null:_arrow.hide()
	if _dust!=null:_dust.hide()
