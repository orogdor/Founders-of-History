extends Node3D
## A camera child, driven only by the player controller's simulation clock.
## Changing the view, pose or weapon mesh never decides a hit or spends gear.
const BodyMotion=preload("res://scripts/first_person_motion.gd")
const Arsenal=preload("res://scripts/weapon_arsenal.gd")
const Heritage=preload("res://scripts/heritage_arms.gd")
const Shot=preload("res://scripts/player_arms_shot.gd")
const Parts=preload("res://scripts/player_arms_mesh.gd")
const SHIELDS:={"hide_shield":"hide","round_shield":"bronze","boss_shield":"round","heater_shield":"heater"}
const MUZZLE:={"musket":1.02,"rifle":.86,"carbine":.56}
# Arsenal weapons point along +Z, axes cut towards -Y. Our gripping hand
# holds a vertical Y handle with the thumb towards the blade.
const MELEE:=Basis(Vector3.LEFT,Vector3.BACK,Vector3.UP)
# Distances from each grip to the point of its arsenal mesh, in metres.
const POINT:={"knife_flint":.27,"gladius":.60,"sword_leaf":.66,"arming_sword":.93}
const REST_WRIST:=Vector3(.014,-.011,.078)
const CARRY:=.295

var _style:=""
var _weapon:=""
var _shield:=""
var _body:=""
var _delay:=.5
var _phase:=1.
var _time:=0.
var _step:=0.
var _pace:=0.
var _pain:=0.
var _rebound:=0.
var _landing:=0.
var _air:=0.
var _fall:=0.
var _lean:=Vector2.ZERO
var _roll:=Vector2.ZERO
var _roll_time:=1.
var _last_yaw:=INF
var _impact:=false
var _using:=0.
var _guard:=0.
var _aim:=0.
var _reverse:=false
var _rig: Node3D
var _right: MeshInstance3D
var _left: MeshInstance3D
var _right_arm: MeshInstance3D
var _left_arm: MeshInstance3D
var _carried: Node3D
var _board: Node3D
var _arrow: Node3D
var _strings: Array[MeshInstance3D]=[]
var _flash: MeshInstance3D
var _supply: MeshInstance3D
var _supply_id:=""
var _fired:=false
var _shot: Node3D
var _loaded:=true

static func _add(part: Node3D,child: Node3D,label: String) -> void:
	child.name=label
	part.add_child(child)
	if child is MeshInstance3D:
		child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		child.gi_mode=GeometryInstance3D.GI_MODE_DISABLED

static func _mesh(parent: Node3D,mesh: Mesh,label: String) -> MeshInstance3D:
	var display:=MeshInstance3D.new()
	display.mesh=mesh
	_add(parent,display,label)
	return display

static func _model(node: Node3D,id: String,hand: String) -> MeshInstance3D:
	# Leave the arsenal's shared skinned bind transform and cache intact.
	var display:=_mesh(node,Arsenal.static_mesh(id,hand),id)
	display.transform=Arsenal.grip_transform(1.,hand).affine_inverse()
	for i in display.mesh.get_surface_count():
		display.set_surface_override_material(i,Parts.camera_material(display.mesh.surface_get_material(i)))
	return display

static func _face(shield: String) -> MeshInstance3D:
	var era:=2 if shield=="boss_shield" else 3 if shield=="heater_shield" else 1
	var spec:={"shape":SHIELDS.get(shield,"round"),"field":"chevrons","mark":"star",
		"c1":"#224768","c2":"#a54226","c3":"#ecd89e"}
	if shield=="hide_shield":
		spec.merge({"field":"plain","mark":"none","c1":"#925e39"},true)
	return Heritage.shield("bronze_spearman",era,0,{"attire":{"shield":spec}})

static func _cord_mesh() -> CylinderMesh:
	var string:=CylinderMesh.new()
	string.height=1.
	string.radial_segments=6
	string.rings=0
	string.bottom_radius=.0013
	string.top_radius=.0013
	var cord:=StandardMaterial3D.new()
	cord.albedo_color=Parts.CORD
	string.material=cord
	return string

static func _string_span(start: Vector3,end: Vector3) -> Transform3D:
	var span:=end-start
	var aligned:=Basis(Quaternion(Vector3.UP,span.normalized()))
	return Transform3D(aligned.scaled_local(Vector3(1.,span.length(),1.)),(end+start)*.5)

func sync(p: Dictionary,stats: Dictionary,_age: int) -> void:
	var weapon:=str(stats.get("weapon",""))
	var style:=str(stats.get("style","fist"))
	if not Arsenal.WEAPONS.has(weapon):
		weapon=""
		style="fist"
	var shield:=str(stats.get("shieldId","hide_shield")) if stats.get("shield",false) else ""
	var body:=str(stats.get("body",""))
	_delay=clampf(float(stats.get("delay",.55)),.18,2.0)
	var ammo:=str(stats.get("ammoId",""))
	_loaded=ammo=="" or not p.has("bag")
	if not _loaded:
		for item: Dictionary in p.bag:
			if item.id==ammo and int(item.count)>0:
				_loaded=true
				break
	if _rig!=null and _style==style and _weapon==weapon and _shield==shield and _body==body:return
	_weapon=weapon
	_style=style
	_shield=shield
	_body=body
	_phase=1.
	_aim=0.
	_guard=0.
	_strings.clear()
	if _rig!=null:_rig.free()
	_rig=Node3D.new()
	_add(self,_rig,"HeldEquipment")
	var gloves:=Parts.ARMOURS.find(body)>=3
	var grip:="shaft"
	if style=="bow":grip="nock"
	elif style=="fist":grip="empty"
	var support:="stock" if style in ["gun","crossbow"] else "empty" if shield.is_empty() and style!="bow" else "shaft"
	_right=_mesh(_rig,Parts.fist(gloves,grip),"RightPalm")
	_left=_mesh(_rig,Parts.fist(gloves,support,true),"LeftPalm")
	_right_arm=_mesh(_rig,Parts.sleeve(body),"RightSleeve")
	_left_arm=_mesh(_rig,Parts.sleeve(body),"LeftSleeve")
	_carried=Node3D.new()
	_add(_rig,_carried,"Weapon")
	if style=="gun":
		_mesh(_carried,Parts.firearm(weapon,float(MUZZLE.get(weapon,.7))),weapon)
	elif style=="crossbow":
		_mesh(_carried,Parts.crossbow(),weapon)
		_arrow=_mesh(_carried,Parts.quarrel(),"Bolt")
	elif weapon!="":
		_model(_carried,weapon,"L" if style=="bow" else "R")
	_supply=_mesh(_rig,null,"Provision")
	_supply.hide()
	_using=0.
	_supply_id=""
	_fired=false
	if shield!="":
		_board=Node3D.new()
		_add(_rig,_board,"Shield")
		var face:=_face(shield)
		face.material_override=Parts.camera_material(face.material_override)
		_add(_board,face,"Rim")
		face.rotation.y=PI
		face.position.z=-.087 if shield=="hide_shield" else -.1
		face.scale=Vector3.ONE*(.64 if shield=="hide_shield" else .76 if shield=="heater_shield" else .74)
		var rim:=_mesh(_board,Parts.rim(SHIELDS.get(shield,"round")),"InsideBinding")
		rim.position=face.position
		rim.scale=face.scale
		_mesh(_board,Parts.shield_back(shield=="hide_shield"),"Handgrip")
	if style=="bow":
		_arrow=Node3D.new()
		_add(_rig,_arrow,"NockedArrow")
		_model(_arrow,"arrow","R")
	if style in ["bow","crossbow"]:
		var string:=_cord_mesh()
		string.material=Parts.camera_material(string.material)
		var mount:=_carried if style=="crossbow" else _rig
		for i in 2:_strings.append(_mesh(mount,string,"Bowstring%d"%i))
	if style=="gun":
		var glare:=SphereMesh.new()
		glare.radial_segments=9
		glare.rings=4
		var light:=StandardMaterial3D.new()
		light.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		light.albedo_color=Color("ffe6a5")
		light.emission_enabled=true
		light.emission=Color("ff8033")
		light.emission_energy_multiplier=2.2
		glare.material=Parts.camera_material(light)
		_flash=_mesh(_carried,glare,"Flare")
		_flash.position.z=float(MUZZLE.get(weapon,.7))+.04
	animate(0.,0.,false,false)

func strike(result: Dictionary={}) -> void:
	_using=0.
	_fired=true
	_impact=result.get("hit",false)
	_reverse=not _reverse
	_phase=0.
	if _rig==null or not is_inside_tree() or not result.get("position") is Vector3:return
	if _shot==null:
		_shot=Shot.new()
		add_child(_shot)
	var origin:=global_position
	if _style=="bow":origin=_arrow.to_global(Vector3(0,0,.77))
	elif _style=="crossbow":origin=_arrow.to_global(Vector3(0,0,.368))
	elif _style=="gun":origin=_flash.global_position
	_shot.fire(origin,result.position,_style,bool(result.get("hit",false)))

func clear_effects() -> void:
	if _shot!=null:_shot.clear()
	_phase=1.
	_fired=false
	_pain=0.
	_rebound=0.
	_landing=0.
	_air=0.
	_fall=0.
	_roll_time=1.
	_lean=Vector2.ZERO
	_last_yaw=INF
	_guard=0.
	_aim=0.
	_pace=0.
	_using=0.
	if _rig!=null:animate(0.,0.,false,false)

func hurt(blocked:=false) -> void:
	if blocked:_rebound=1.
	else:_pain=1.

# Accelerations belong to the hands, not the camera or the aiming ray.
func movement_pose(dt:float,axis:Vector2,yaw:float,airborne:bool,vertical:float,roll:bool,duration:float)->void:
	if dt<=0.:return
	var turn:=0. if is_inf(_last_yaw) else clampf(angle_difference(_last_yaw,yaw)/dt,-3.,3.)
	_last_yaw=yaw
	_lean=_lean.lerp(Vector2(axis.x-.33*turn,axis.y),1.-exp(-dt*10.))
	if airborne:_fall=maxf(_fall,-vertical)
	elif _fall>0.:
		_landing=clampf(_fall/8.,.16,1.)
		_fall=0.
	_air=lerpf(_air,1. if airborne else 0.,1.-exp(-dt*13.))
	if roll:
		_roll=axis.normalized()
		_roll_time=0.
	_roll_time=minf(1.,_roll_time+dt/maxf(.01,duration))

func use_item(id: String="") -> void:
	_using=1.
	_supply_id=id if id in ["ration","salve","bandage"] else ""
	if _supply_id!="" and _supply!=null:_supply.mesh=Parts.provision(_supply_id)

func animate(dt: float,movement: float,guard: bool,aim: bool,step_phase: float=-1.0) -> void:
	if _rig==null:return
	dt=maxf(dt,0.)
	if _shot!=null:_shot.advance(dt)
	_time+=dt
	_phase=minf(_phase+dt/_delay,1.)
	_pain=maxf(_pain-dt*3.4,0.)
	_rebound=maxf(0.,_rebound-dt*4.8)
	_landing=maxf(0.,_landing-dt*3.6)
	_using=maxf(_using-dt*1.95,0.)
	_pace=lerpf(_pace,clampf(movement,0.,1.5),1.-exp(-dt*12.))
	_guard=lerpf(_guard,1. if guard else 0.,1.-exp(-dt*18.))
	_aim=lerpf(_aim,1. if aim else 0.,1.-exp(-dt*15.))
	_step=step_phase if step_phase>=0.0 else fposmod(_step+dt*8.6*_pace,TAU*2.)
	# Keep the gear between the camera near plane and nearby world objects.
	# Compensate for the aiming zoom without changing the combat camera.
	var camera:=get_parent() as Camera3D
	var focal:=1.
	if camera!=null:focal=tan(deg_to_rad(camera.fov*.5))/tan(deg_to_rad(34.))
	scale=CARRY*Vector3(focal,focal,1.)
	var bob:=_pace*(1.-_aim*.92)
	_rig.position=BodyMotion.carry(_step/(2.*TAU),_pace)*bob
	_rig.position+=BodyMotion.strike(_style,_reverse,_phase)*(1.-_using)
	_rig.position.y+=.004*sin(_time*2.15)
	_rig.position.y-=.03*_pain+(.19 if _supply_id=="" else .07)*sin(PI*_using)
	var roll:=sin(PI*_roll_time)
	var run:=smoothstep(.88,1.46,_pace)*(1.-_aim)*(1.-_guard)*smoothstep(.45,1.,_phase)
	var sway:=_lean*(1.-_aim*.92)
	var recoil:=sin(PI*_rebound)
	_rig.position+=Vector3(-.017*sway.x-.055*roll*_roll.x,-.093*roll+.027*_air-.066*_landing-.032*run,.014*sway.y+.048*recoil+.04*roll)
	_rig.rotation=Vector3(-.13*roll-.065*_landing+.042*_air,-.045*sway.x+.05*run*cos(_step*.5),.013*bob*sin(_step*.5)+.055*_pain+.039*sway.x+.20*roll*_roll.x-.14*run+.085*recoil)
	var using:=_using>.0 and _supply_id!=""
	_supply.visible=using
	_carried.visible=not using
	if _shield!="":_board.visible=not using
	if using:_lift_item()
	elif _style=="bow":_bow()
	elif _style=="gun" or _style=="crossbow":_stock()
	else:_melee()
	_sleeve(_right,_right_arm,1.)
	if _left.visible:_sleeve(_left,_left_arm,-1.)
	if dt>0.:_fired=false

func _lift_item() -> void:
	var lift:=sin(PI*_using)
	var center:=Vector3(.21,-.37,-.43).lerp(Vector3(.048,-.077,-.353),lift)
	var fist:=_palm(Vector3(-.27,.93,-.14),.74)
	_right.transform=Transform3D(fist,center)
	_supply.transform=_right.transform
	_left.visible=false
	_left_arm.visible=false
	if _style=="bow":
		_arrow.visible=false
		for string in _strings:string.visible=false

## The grip is the contact constraint. Position the wrist relative to the
## knuckles, then direct the forearm towards an elbow below the viewport.
func _sleeve(hand: MeshInstance3D,sleeve: MeshInstance3D,side: float) -> void:
	var wrist:=hand.transform*(REST_WRIST*Vector3(side,1.,1.))
	var elbow:=Vector3(.38*side,-.49,-.13)
	var line:=elbow-wrist
	var along:=Basis.looking_at(line,Vector3.UP,true)
	sleeve.transform=Transform3D(along.scaled_local(Vector3(1.,1.,maxf(.75,line.length()/.36))),wrist)

static func _palm(direction: Vector3,twist: float) -> Basis:
	var up:=direction.normalized()
	var right:=Vector3.RIGHT.slide(up).normalized()
	return Basis(right,up,right.cross(up)).rotated(up,twist)

func _melee() -> void:
	# Keep the point on the reticle at contact. Weight changes the draw,
	# overshoot and recovery without changing combat cooldowns.
	var heavy:=_style in ["axe","club"]
	var mass:=1. if heavy else .33 if _style=="fist" else .62
	var draw:=sin(PI*smoothstep(0.,.156,_phase))
	var swing:=smoothstep(.036+.03*mass,.19,_phase)*(1.-smoothstep(.25,.76+.19*mass,_phase))
	var follow:=smoothstep(.19,.35+.08*mass,_phase)*(1.-smoothstep(.46,.93,_phase))
	var force:=sin(PI*smoothstep(0.,.70,_phase))
	var stop:=sin(PI*smoothstep(.20,.41,_phase)) if _impact else 0.
	var rebound:=sin(PI*smoothstep(.34,.63,_phase)) if _impact else 0.
	var recover:=sin(PI*smoothstep(.56,.99,_phase))
	if _impact:follow*=.49
	var guarding:=_guard*(1.-swing)
	var with_board:=_shield!=""
	var fist:=_style=="fist"
	var hook:=fist and _reverse and not with_board
	var brace:=guarding*(.26 if with_board else 1.)
	var hand:=Vector3(.228,-.157,-.435)
	var line:=Vector3(.41,.70,-.60)
	var twist:=.93
	if fist:
		hand=Vector3(.206,-.146,-.41)
		line=Vector3(.24,.96,.08)
		if not hook:
			hand+=Vector3(-.2,.162,-.31)*swing
			twist-=swing*.55
		hand+=Vector3(-.11,.105,0)*brace
	elif _style=="spear":
		hand=Vector3(.213,-.152,-.422)+Vector3(-.09,.046,-.39)*swing
		line=Vector3(.15,.43,-.97).lerp(Vector3(-.09,.08,-1.),swing)
		twist=1.44
	elif POINT.has(_weapon) and (_reverse or _weapon in ["knife_flint","gladius"]):
		# A short blade leads with the point. Straight swords alternate
		# between drawing a cut and extending the arm for a thrust.
		if _weapon=="knife_flint":
			hand=Vector3(.202,-.113,-.366)
			line=Vector3(.54,.83,-.29)
		# Keep the hilt to one side so the hand does not eclipse the
		# entire blade. Only the point meets the central reticle.
		var reach:=float(POINT[_weapon])
		var grip:=Vector3(.144,-.099,-.692)
		var depth:=sqrt(reach*reach-grip.x*grip.x-grip.y*grip.y)
		hand=hand.lerp(grip,swing)
		line=line.lerp(Vector3(-grip.x,-grip.y,-depth).normalized(),swing)
		twist+=force*.38
	elif _style in ["axe","club"]:
		# The weighted head continues down once the haft reaches centre.
		var drop:=1. if _style=="club" else .62
		hand+=Vector3(-.214,.132,-.267)*swing+Vector3(-.085,-.157,0)*follow*drop
		line=line.lerp(Vector3(-.085,.137,-1.),swing)+Vector3(-.16,-.76,.10)*follow*drop
		twist=.81+force*.31
	else:
		# Diagonal cut and short follow-through before returning.
		hand+=Vector3(-.22,.095,-.19)*swing+Vector3(-.17,-.057,0)*follow
		line=line.lerp(Vector3(-.28,.17,-1.),swing)+Vector3(-.68,-.46,.17)*follow
		twist+=force*.46
	if not hook:
		hand+=Vector3(.046,.052,.095)*draw*mass
		hand+=Vector3(.018,.021,.063)*stop-Vector3(.012,.016,.018)*rebound
		hand+=Vector3(.031,-.052,.037)*recover*mass
		twist+=(-.31*draw+.14*stop-.09*rebound+.16*recover)*mass
		if heavy:
			line+=Vector3(.13,.16,.28)*draw+Vector3(-.06,.22,.07)*stop
			line+=Vector3(.12,-.21,.06)*recover
		elif _style=="spear":
			hand+=Vector3(.018,-.029,.064)*follow
		elif not fist:
			line+=Vector3(.19,.11,.14)*draw-Vector3(.13,.26,0.)*recover
	if not fist:
		hand+=Vector3(-.043,.133,-.07)*brace
		line=line.lerp(Vector3(-.83,.43,-.32),brace)
	_right.transform=Transform3D(_palm(line,twist),hand)
	_carried.transform=Transform3D(_right.basis*MELEE,hand)
	_left.visible=with_board or fist
	_left_arm.visible=_left.visible
	if with_board:
		var high:=clampf(guarding+_pain*.27,0.,1.)
		var center:=Vector3(-.403,-.313,-.494).lerp(Vector3(-.241,-.172,-.56),high)
		center.y-=.062*swing-.023*draw
		center.z+=.045*stop-.032*recover
		center.z+=.049*sin(PI*_rebound)
		_board.transform=Transform3D(Basis.from_euler(Vector3(-.095,.61-.54*high,.08)),center)
		_left.transform=Transform3D(_board.basis,center)
	elif fist:
		var other:=Vector3(-.206,-.153,-.42)+Vector3(.11,.099,0)*brace
		if hook:other+=Vector3(.2,.167,-.31)*swing
		_left.transform=Transform3D(_palm(Vector3(-.24,.96,.08),-.93),other)

func _bow() -> void:
	_left.show()
	_left_arm.show()
	var flight:=smoothstep(.0,.12,_phase)
	var reload:=smoothstep(.45,.97,_phase)
	var release:=flight*(1.-reload) if _loaded else 1.
	var draw:=_aim*(1.-release)
	var bow:=Vector3(-.278,-.119,-.675).lerp(Vector3(-.029,-.10,-.896),draw)
	bow.y-=.072*release
	var hold:=Basis(Vector3.UP,PI).rotated(Vector3.BACK,-.43+.51*draw)
	_carried.transform=Transform3D(hold,bow)
	_left.transform=Transform3D(hold*Basis(Vector3.UP,PI),bow)
	var rest_point:=bow+hold*Vector3(-.03,.056,0.)
	var nock:=Vector3(.176,-.116,-.378).lerp(Vector3(.114,-.125,-.336),draw)
	var grip:=nock.lerp(Vector3(.22,-.244,-.34),release)
	_right.transform=Transform3D(Basis.from_euler(Vector3(-.12,.35,.03)),grip)
	# Both halves of the string follow one nock, without allocating a new
	# surface every frame.
	var tip: Array=Heritage.TIPS.get(_weapon,[.82,-.16])
	var rest:=bow+hold*Vector3(0,0,float(tip[1]))
	var knot:=nock.lerp(rest,release)
	for i in 2:
		var end:=rest+hold.y*float(tip[0])*(-1. if i==0 else 1.)
		_strings[i].visible=true
		_strings[i].transform=_string_span(knot,end)
	_arrow.visible=_loaded and _phase>.57
	_arrow.transform=Transform3D(Basis.looking_at(rest_point-nock,Vector3.UP,true),knot)

func _stock() -> void:
	_left.show()
	_left_arm.show()
	var gun:=_style=="gun"
	var kick:=smoothstep(0.,.055,_phase)*(1.-smoothstep(.07,.34,_phase))
	var reload:=smoothstep(.21,.56,_phase)*(1.-smoothstep(.58,.98,_phase))
	var raised:=_aim*(1.-reload)
	var pos:=Vector3(.19,-.153,-.435).lerp(Vector3(.003,-.052,-.445),raised)
	var bore:=Vector3(-.16,.13,-1.).lerp(Vector3(-.005,.014,-1.),raised)
	if not gun:
		pos.y-=.033
		pos.z-=.16
	pos+=Vector3(.03,-.108,-.038)*reload+Vector3(0,.016,.06)*kick
	bore.y+=kick*.12-reload*.08
	var direction:=Basis.looking_at(bore,Vector3.UP,true).rotated(bore.normalized(),reload*.42)
	_carried.transform=Transform3D(direction,pos)
	_right.transform=Transform3D(Basis(Vector3.RIGHT,.32),pos+direction*Vector3(0,-.063,-.015))
	var support:=_carried.transform*Vector3(0,-.021,.285 if gun else .146)
	_left.transform=Transform3D(direction*Basis(Vector3.RIGHT,-PI*.5)*Basis(Vector3.UP,PI),support)
	if gun:
		_flash.visible=_fired or _phase<.08
		_flash.scale=Vector3(.084,.084,.162)*(1. if _fired else 1.-clampf(_phase,0.,.08)*11.)
	else:
		var slack:=smoothstep(0.,.045,_phase)*(1.-smoothstep(.24,.75,_phase)) if _loaded else 1.
		var nut:=Parts.GROOVE.lerp(Vector3(0,.022,Parts.NOCK.z),slack)
		for i in 2:
			var end:=Parts.NOCK*Vector3(1. if i==0 else -1.,1.,1.)
			_strings[i].transform=_string_span(nut,end)
		_arrow.position=nut
		_arrow.visible=_loaded and _phase>.74

## Strategy view reuses the same fitted figures, clips and equipment as
## townsfolk. A kit change can happen in another era; do not silently turn
## yesterday's hide coat into mail or put back an unequipped helmet.
const Items=preload("res://scripts/player_items.gd")
const Humans=preload("res://scripts/human_factory.gd")
const People=preload("res://scripts/world_marker_models.gd")
const Dress=preload("res://scripts/hero_wardrobe.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Motion=preload("res://scripts/human_motion.gd")
const Shields=preload("res://scripts/armorial_shields.gd")

## Render once, even when the world is paused. Pose the skeleton before
## UPDATE_ONCE and turn the weapon side towards a portrait camera at +Z.
static func pose_portrait(actor: Node3D) -> float:
	var tool:=Motion.tool_in_hand(actor)
	var clip:=tool+"_ready"
	var player: AnimationPlayer=actor.get_meta("human_player") if actor.has_meta("human_player") else null
	if is_instance_valid(player) and player.has_animation(clip):
		player.play(clip,0.)
		player.seek(player.current_animation_length*.36,true)
	else:
		Motion.new().apply(actor,.75,false)
	if actor.find_child("EquippedShield",true,false)!=null:return .03
	if tool=="w_bow":return .42
	if tool in ["w_gun","w_crossbow"]:return -.24
	return -.48

static func third_person(p: Dictionary,stats: Dictionary,age: int) -> Node3D:
	var body:=str(stats.get("body",""))
	var head:=str(stats.get("head",""))
	var feet:=str(stats.get("feet",""))
	var era:=Items.BODY.find(body)
	var dressed:=era>=0
	if not dressed:era=clampi(age,0,6)
	var kind:=Dress.kind_for_age(era) if dressed else ""
	var kit:={"head":head,"body":body}
	if era<=3:
		var pieces: Dictionary={}
		if head=="":pieces.head={"id":"-"}
		elif head=="stone_fur_hood":pieces.head={"id":"hat_fur","c1":"#694733"}
		if feet!="":pieces.feet={"id":"furboots" if era==0 else "shoes" if era==1 else "boots"}
		if not pieces.is_empty():kit.attire={"pieces":pieces}
	var actor:=Humans.create("man",era,"",int(p.get("appearance",487)),0,kind,"standard","standard",kit)
	actor.name="PlayerChampion"
	actor.scale=Vector3.ONE*1.66
	actor.set_meta("motion_no_turn",true)
	Humans.own_clips(actor)
	if actor.has_meta("human_hc") and (not dressed or Items.HEAD.find(head)!=era and (head!="" or era>3)):
		_adjust_hood(actor,era,kind,kit,head)
	var weapon:=str(stats.get("weapon",""))
	if People.hold_weapon(actor,weapon,1,{}) and Heritage.TIPS.has(weapon):
		# The arsenal stores the string separately for bows. In the field
		# our idle bow is unbent, so one line under the grip follows it.
		var bow: MeshInstance3D=actor.get_meta("held_weapon").get_node("Near")
		var tips: Array=bow.mesh.get_meta("string_tips",[])
		if tips.size()==2:
			var thread:=_mesh(bow,_cord_mesh(),"String")
			thread.transform=_string_span(tips[0],tips[1])
	var shield:=str(stats.get("shieldId",""))
	if shield=="" and int(p.get("gear",{}).get("shield",0))>0:
		for item: Dictionary in p.get("bag",[]):
			if int(item.get("uid",0))==int(p.gear.shield) and int(item.get("wear",100))>0:
				shield=str(item.get("id",""))
				break
	if SHIELDS.has(shield):
		if stats.get("shield",false):_hold_shield(actor,shield)
		else:_sling(actor,shield)
	return actor

static func _adjust_hood(actor: Node3D,era: int,kind: String,kit: Dictionary,head: String) -> void:
	var outfit:=Tailor.standard(era,"male") if kind=="" else Tailor.Wardrobe.military(kind,era,Humans.team_color(0),"standard","standard",kit)
	for slot: String in outfit.pieces.keys():
		var cut:=Tailor.variant(era,"male",str(outfit.pieces[slot].id))
		if slot in ["pea","head"] or cut.get("slot","")=="head":outfit.pieces.erase(slot)
	if head in Items.HEAD:
		var cut:=Tailor.variant(Items.HEAD.find(head),"male",head+"_male")
		if not cut.is_empty():outfit.pieces.head={"id":cut.id,"f":cut.f.duplicate(true)}
	Tailor.apply(actor.get_node("Body"),outfit)

static func _hold_shield(actor: Node3D,shield: String) -> void:
	var skeleton:=Humans.Rig.find_skeleton(actor)
	var rig: Variant=Humans.Rig.of(skeleton)
	if rig==null or not rig.index.has("hand_L") or not rig.index.has("chest"):return
	# Reuse the soldier's palm and torso constraint. Rotating the board
	# with the wrist alone would turn it edge-on during an idle cycle.
	var grip: Node3D=rig.grip_frame("hand_L")
	var chest: Node3D=rig.prop_frame("chest")
	var source:=_face(shield)
	var board:=Shields.FittedShield.new()
	board.name="EquippedShield"
	board.mesh=source.mesh
	board.material_override=source.material_override
	board.hand=rig.index.hand_L
	board.chest=rig.index.chest
	board.palm=grip.position
	var scale_factor:=.65 if shield=="hide_shield" else .76
	board.mount=chest.basis.scaled(Vector3.ONE*(scale_factor/1.66))*Basis(Vector3.UP,.085)
	grip.free()
	chest.free()
	source.free()
	skeleton.add_child(board)
	skeleton.skeleton_updated.connect(board.follow)
	board.follow()

static func _sling(actor: Node3D,shield: String) -> void:
	var skeleton:=Humans.Rig.find_skeleton(actor)
	var rig: Variant=Humans.Rig.of(skeleton)
	if rig==null:return
	var mount:=BoneAttachment3D.new()
	mount.name="ShoulderStrap"
	mount.bone_name=rig.bone_name("chest")
	skeleton.add_child(mount)
	var frame: Node3D=rig.prop_frame("chest")
	mount.add_child(frame)
	var face:=_face(shield)
	frame.add_child(face)
	face.position=Vector3(0,.01,-.142)
	face.rotation=Vector3(.06,PI,-.22)
	face.scale=Vector3.ONE*(.78/1.66)
