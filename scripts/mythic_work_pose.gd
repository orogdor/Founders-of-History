extends RefCounted

## Contact pass for the imported village skeletons. AnimationPlayer provides
## footwork, breathing, spine and timing. After it advances, solve each arm
## against the moving handles. All tool positions use the same normalized
## frame (+Z forward), scaled to the species only at the skeleton boundary.
const Art=preload("res://scripts/mythic_work_art.gd")
const Motion=preload("res://scripts/mythic_creature_motion.gd")
const Weight=preload("res://scripts/mythic_activity_poses.gd")
const Folk=preload("res://scripts/folk.gd")
const NEAR:=45.
# Keep the last few work stations ready for repeated trips. Prototypes
# are shared, but individual pivots and meshes are still live scene nodes.
const KIT_LIMIT:=3
const KITS:={
	"sharpen":"blade","hone":"blade","scrape":"scrape","show_find":"find",
	"saw":"saw","harvest":"harvest",
	"cast_stone":"cast_stone","stomp":"stomp",
	"chop":"chop","smash":"smash","hammer":"hammer","push":"push",
	"tinker":"gear","inspect":"gear","wind":"snare","drum":"drum",
	"pick":"pick","eat_bowl":"eat_bowl","feast":"feast","signal":"signal",
	"water_walk":"bucket","scoop":"bucket","pour":"bucket",
	"haul":"logs","shoulder":"shoulder"
}

class Arm:
	var upper:int
	var lower:int
	var hand:int
	var parent:int
	var a:Vector3
	var b:Vector3
	var upper_rest:Basis
	var lower_rest:Basis
	var side:float
	var length_a:float
	var length_b:float
	var miss:=0.

	func _init(s:Skeleton3D,suffix:String,unit:float)->void:
		upper=Folk.bone(s,"arm_upper_"+suffix)
		lower=Folk.bone(s,"arm_lower_"+suffix)
		hand=Folk.bone(s,"hand_"+suffix)
		parent=s.get_bone_parent(upper)
		side=1. if suffix=="L" else -1.
		var shoulder:=s.get_bone_global_rest(upper)
		var elbow:=s.get_bone_global_rest(lower)
		var wrist:=s.get_bone_global_rest(hand)
		a=elbow.origin-shoulder.origin
		# The hand origins in these GLBs are not the palms. Bind-space
		# contacts are approximate medians of the skinned hand vertices.
		var palm:=Vector3(.080*side,-.020,-.162)
		if unit<.8:palm=Vector3(.074*side,-.05,-.060)
		elif unit>1.2:palm=Vector3(-.175*side,.22,.11*side)
		var own:=Folk.is_figure(s)
		# On our own bodies the closed fist is known: between the knuckles and the palm.
		b=(Folk.grip(s,suffix.to_lower()).origin if own else wrist*palm)-elbow.origin
		length_a=a.length()
		length_b=b.length()
		a=a.normalized()
		b=b.normalized()
		upper_rest=shoulder.basis.orthonormalized()
		lower_rest=elbow.basis.orthonormalized()

	func solve(s:Skeleton3D,point:Vector3)->void:
		var start:=s.get_bone_global_pose(upper).origin
		var aim:=point-start
		var d:=clampf(aim.length(),absf(length_a-length_b)+.001,length_a+length_b-.001)
		miss=absf(d-aim.length())
		var dir:=aim.normalized() if not aim.is_zero_approx() else Vector3.DOWN
		# Bend the two elbows away from each other and behind the work.
		var pole:=Vector3(side,-.75,-.53).slide(dir)
		if pole.length_squared()<.0001:pole=Vector3.UP.slide(dir)
		var along:float=(length_a*length_a+d*d-length_b*length_b)/(2.*d)
		var first:=dir*along+pole.normalized()*sqrt(maxf(0.,length_a*length_a-along*along))
		var second:=dir*d-first
		var upper_frame:=Basis(Quaternion(a,first.normalized()))*upper_rest
		var lower_frame:=Basis(Quaternion(b,second.normalized()))*lower_rest
		var chest:=s.get_bone_global_pose(parent).basis.orthonormalized()
		s.set_bone_pose_rotation(upper,(chest.transposed()*upper_frame).get_rotation_quaternion())
		s.set_bone_pose_rotation(lower,(upper_frame.transposed()*lower_frame).get_rotation_quaternion())
		s.set_bone_pose_rotation(hand,s.get_bone_rest(hand).basis.get_rotation_quaternion())

var skeleton:Skeleton3D
var right:Arm
var left:Arm
var unit:float
var frame:Node3D
var kit:Node3D
var current:=""
var head:int
var body:int
var fallback:Node3D
var boulder:Node3D
var figure:=false

func attach(model:Node3D,kind:String)->bool:
	skeleton=model.find_child("Skeleton3D",true,false) as Skeleton3D
	if skeleton==null:return false
	for bone:String in ["root","head","arm_upper_L","arm_upper_R","arm_lower_L","arm_lower_R","hand_L","hand_R"]:
		if Folk.bone(skeleton,bone)<0:return false
	head=Folk.bone(skeleton,"head")
	body=Folk.bone(skeleton,"root")
	figure=Folk.is_figure(skeleton)
	unit=1.6 if kind=="troll" else .505 if kind=="goblin" else 1.
	right=Arm.new(skeleton,"R",unit)
	left=Arm.new(skeleton,"L",unit)
	frame=Node3D.new()
	frame.name="VillageWork"
	frame.scale=Vector3.ONE*unit
	model.add_child(frame)
	return true

static func release(model:Node3D)->void:
	if model.has_meta("work_pose"):model.get_meta("work_pose").stop()

func stop()->void:
	if current.is_empty():return
	current=""
	kit.hide()
	if fallback:fallback.show()
	if boulder:boulder.visible=false

static func animate(model:Node3D,kind:String,clip:String,loaded:bool,player:AnimationPlayer)->void:
	var key:String=KITS.get(clip,"")
	if clip=="lift":key="shoulder" if kind=="troll" else "logs"
	if key.is_empty():
		release(model)
		return
	var camera:=model.get_viewport().get_camera_3d() if model.is_inside_tree() else null
	if camera and camera.global_position.distance_squared_to(model.global_position)>NEAR*NEAR:
		release(model)
		if clip=="shoulder" and model.has_node("Tool_boulder"):model.get_node("Tool_boulder").show()
		return
	if not model.has_meta("work_pose"):
		var fresh:=new()
		if not fresh.attach(model,kind):return
		model.set_meta("work_pose",fresh)
	var rig=model.get_meta("work_pose")
	if player.speed_scale==0. and rig.current==key:return
	if rig.current!=key:
		rig.select(model,key)
	elif not rig.fallback and model.has_meta("tool_holder"):
		rig.fallback=model.get_meta("tool_holder")
		rig.fallback.hide()
	if clip=="shoulder" and model.has_node("Tool_boulder"):
		model.get_node("Tool_boulder").hide()
	var t:=player.current_animation_position/maxf(.001,player.current_animation_length)
	rig.apply(clip,t,loaded)

func select(model:Node3D,key:String)->void:
	stop()
	current=key
	kit=frame.get_node_or_null("Activity_"+key)
	if not kit:
		if frame.get_child_count()>=KIT_LIMIT:frame.get_child(0).free()
		kit=Art.spawn(key)
		frame.add_child(kit)
	else:
		frame.move_child(kit,frame.get_child_count()-1)
	kit.show()
	fallback=model.get_meta("tool_holder") if model.has_meta("tool_holder") else null
	boulder=model.get_node_or_null("Tool_boulder")
	if fallback:fallback.hide()
	if boulder:boulder.hide()

func hands(r:Vector3,l:Vector3)->void:
	right.solve(skeleton,r*unit)
	left.solve(skeleton,l*unit)

func apply(clip:String,t:float,loaded:bool)->void:
	var wave:=sin(TAU*t)
	var nod:=cos(TAU*t)
	right.miss=0.
	left.miss=0.
	match current:
		"blade":
			var blade:Node3D=kit.get_node("Knife")
			var stone:Node3D=kit.get_node("Whetstone")
			var level:=1.19 if clip=="hone" else .93
			blade.position=Vector3(.32,level+.026*nod,.61)
			blade.rotation=Vector3(0.,-.04*nod,PI*.49)
			var pass_:=.5-.5*cos(2.*TAU*t)
			stone.position=blade.transform*Vector3(.075+.041*maxf(0.,-sin(2.*TAU*t)),.24+.47*pass_,.021)
			stone.rotation=Vector3(.18,.34+.21*wave,-.32)
			hands(stone.position+Vector3(-.038,.07,-.04),blade.position)
		"scrape":
			var tool:Node3D=kit.get_node("Scraper")
			tool.position=Vector3(.046*nod,1.37-.324*wave,.711-.10*maxf(0.,-nod))
			tool.rotation.z=.065*nod
			hands(tool.transform*Vector3(-.25,0,0),tool.transform*Vector3(.25,0,0))
		"find":
			var jewel:Node3D=kit.get_node("Find")
			var lift:=Weight.weight(t,.03,.35,.72,.95)
			jewel.position=Vector3(-.22+.18*wave,.97+.72*lift,.62+.08*nod)
			jewel.rotation=Vector3(1.13+.47*lift,.37,1.15*wave)
			right.solve(skeleton,(jewel.position-Vector3(.049,.093,.05))*unit)
		"cast_stone":
			var shot:Node3D=kit.get_node("Shot")
			var wind:=Weight.weight(t,.03,.29,.34,.51)
			var release:=Weight.weight(t,.34,.51,.56,.91)
			var hold:=Vector3(-.57,1.22,.47).lerp(Vector3(-.62,2.13,-.39),wind)
			hold=hold.lerp(Vector3(-.19,1.78,1.01),release)
			right.solve(skeleton,hold*unit)
			var flight:=maxf(0.,(t-.51)*2.15)
			shot.position=hold if t<.51 else Vector3(-.19,1.78,1.01)+Vector3(.34,2.65-4.9*flight,7.3)*flight
			shot.rotation.x=flight*11.
			shot.visible=shot.position.y>.07
		"stomp":
			var grit:Node3D=kit.get_node("Gravel")
			var age:=(t-.52)*2.6
			grit.visible=age>=0. and age<.64
			if grit.visible:
				for i in grit.get_child_count():
					var pebble:Node3D=grit.get_child(i)
					var elapsed:=age*(1.+(i%4)*.26)
					var dir:=Vector3(sin(i*2.4),0,cos(i*2.4))
					pebble.position=Vector3(.22,.02,.28)+dir*(.25+elapsed*1.35)+Vector3.UP*maxf(0.,elapsed*(1.9-4.9*elapsed))
					pebble.scale=Vector3.ONE*(1.-smoothstep(.26,.64,elapsed))
		"chop","smash","hammer":swing(t)
		"push":
			var stone:Node3D=kit.get_node("Stone")
			var push:=Weight.weight(t,.05,.54,.67,.98)
			var travel:=.37*push
			stone.position=Vector3(0,.65+.067*push,.94+travel)
			stone.rotation.x=travel/.65
			var contact:=stone.position+Vector3(0,.47,-.32)
			hands(contact-Vector3(.32,0,0),contact+Vector3(.32,0,0))
		"logs","shoulder":carry(clip,t,loaded)
		"bucket":water(clip,t,loaded)
		"gear":
			var gear:Node3D=kit.get_node("Wheel")
			var lift:=Weight.weight(t,.1,.4,.7,.95) if clip=="inspect" else 0.
			gear.position=Vector3(.026*wave,.90+.49*lift+.04*nod,.88-.20*lift)
			# Spin about the tilted axle, not the world's vertical axis.
			var mount:=Basis(Vector3.RIGHT,1.19-.5*lift)*Basis(Vector3.FORWARD,.13*wave)
			gear.basis=mount*Basis(Vector3.UP,TAU*t if clip=="tinker" else .65*wave)
			var tick:=.092*sin(4.*TAU*t)
			hands(gear.position+mount*Vector3(-.17,0.,tick),gear.position+mount*Vector3(.17,0.,0.))
		"snare":
			var loop:Node3D=kit.get_node("Loop")
			loop.position=Vector3(0,.67+.07*wave,.72)
			loop.rotation=Vector3(.66+.26*nod,0.,-.15*wave)
			loop.scale=Vector3(1.+.23*wave,1.,1.-.23*wave)
			hands(loop.transform*Vector3(-.28,0,0),loop.transform*Vector3(.28,0,0))
		"feast","eat_bowl":meal(t)
		"drum":drum(t)
		"signal":
			var horn:Node3D=kit.get_node("Horn")
			var blow:=Weight.weight(t,.05,.25,.74,.96)
			horn.position=Vector3(-.27,1.32,.48).lerp(mouth(),blow)
			horn.rotation=Vector3(.76-.94*blow,-.13+.14*wave,-.11)
			right.solve(skeleton,(horn.transform*Vector3(0,.01,.17))*unit)
		"saw":
			var blade:Node3D=kit.get_node("Saw")
			blade.position=Vector3(-.246,1.05+.021*nod,.42+.222*wave)
			blade.rotation.x=.14
			hands(blade.position+Vector3(0,.08,0),Vector3(.293,1.052,.68))
			var sawdust:Node3D=kit.get_node("Chips")
			for i in sawdust.get_child_count():
				var piece:Node3D=sawdust.get_child(i)
				var u:=fposmod(t*2.+i*.165,1.)
				piece.position=Vector3(-.25+u*cos(2.4*i)*.20,.94+.06*u-u*u*.87,1.12+.31*u)
				piece.rotation=Vector3(u*8.,i,0.)
				piece.scale=Vector3.ONE*(1.-smoothstep(.75,1.,u))
		"harvest":
			var bush:Node3D=kit.get_node("Sprig")
			bush.position=Vector3(-.21,0,.73)
			bush.rotation.z=.14*wave
			var basket:Node3D=kit.get_node("Basket")
			basket.position=Vector3(.132,0,.55)
			var berry:Node3D=kit.get_node("Fruit")
			var transfer:=Weight.weight(t,.26,.59,.65,.96)
			berry.position=bush.position.lerp(basket.position,transfer)+Vector3(0,.582+.20*sin(PI*transfer),-.09)
			berry.visible=t>=.2 and t<.69
			hands(berry.position+Vector3(-.07,.08,-.06),Vector3(.32,.68+.071*wave,.52))
		"pick":
			var plant:Node3D=kit.get_node("Sprig")
			plant.position=Vector3(0,0,.69)
			plant.rotation.z=.16*wave
			hands(Vector3(-.17-.10*nod,.61-.16*wave,.60),Vector3(.18+.05*wave,.62+.08*wave,.58))

func swing(t:float)->void:
	var grip:Node3D=kit.get_node("Grip")
	var raised:=Motion.raise(t)
	var hit:=Motion.strike(t)
	var hammer:=current=="hammer"
	var angle:=1.03-1.6*raised+(.56 if hammer else .7)*hit
	var axis:=Basis(Vector3.RIGHT,angle)*Basis(Vector3.UP,-PI*.5)
	var at:=Vector3(-.035+.08*raised,1.44+.69*raised-.31*hit,.53-.09*raised+.158*hit)
	if hammer:at=Vector3(-.15,1.27+.54*raised-.17*hit,.42+.14*raised+.036*hit)
	grip.transform=Transform3D(axis,at+axis.y*(.14 if hammer else .33))
	if hammer:hands(at,Vector3(.30,1.08,.661))
	else:hands(at,at+axis.y*(.173+.12*raised))
	var chips:Node3D=kit.get_node("Chips")
	var time:=(t-.676)*1.6
	chips.visible=time>=0. and time<.46
	if chips.visible:
		chips.position=Vector3(-.12,.96,.93) if hammer else Vector3(0,.72,1.5)
		for i in chips.get_child_count():
			var chip:Node3D=chips.get_child(i)
			var v:=Vector3(cos(i*2.4)*1.35,1.36+.40*(i%3),sin(i*2.4)*.84)
			chip.position=v*time+Vector3.DOWN*4.9*time*time
			chip.rotation=Vector3(i,time*(13.+i),i+time*19.)
			chip.scale=Vector3.ONE*(1.-smoothstep(.26,.46,time))

func mouth()->Vector3:
	if figure:return skeleton.get_bone_global_pose(head)*Folk.mouth(skeleton)/unit
	var h:=skeleton.get_bone_global_pose(head).origin/unit
	return h+Vector3(-.052,-.014,.365)

func meal(t:float)->void:
	var bowl:Node3D=kit.get_node("Bowl")
	var bite:Node3D=kit.get_node("Bite")
	var take:=Weight.weight(t,.1,.39,.55,.88)
	bowl.position=Vector3(.126,.86+.07*take,.66)
	bowl.rotation=Vector3(-.09,.12*sin(TAU*t),-.14*take)
	bite.position=(bowl.position+Vector3(-.12,.06,0)).lerp(mouth(),take)
	bite.visible=t<.49 or t>.87
	var grip:=bite.position+Vector3(-.10,.01,-.02)
	hands(grip,bowl.position+Vector3(.225,-.065,0))

func drum(t:float)->void:
	var drum_body:Node3D=kit.get_node("Drum")
	drum_body.position=Vector3(0,0,.81)
	var positions:=[Vector3.ZERO,Vector3.ZERO]
	for i in 2:
		var stick:Node3D=kit.get_node("Left" if i==1 else "Right")
		var lift:=.5+.5*cos(TAU*(t+.5*i))
		var pos:=Vector3(.185 if i==1 else -.185,.86+.26*lift,.47+.10*lift)
		stick.transform=Transform3D(Basis(Vector3.RIGHT,2.54-1.6*lift),pos)
		positions[i]=pos
	hands(positions[0],positions[1])

func carry(clip:String,t:float,loaded:bool)->void:
	var heavy:=current=="shoulder"
	var cargo:Node3D=kit.get_node("Stone" if heavy else "Logs")
	var bounce:=skeleton.get_bone_global_pose(body).origin.y/unit-skeleton.get_bone_global_rest(body).origin.y/unit
	var raised:=1.
	if clip=="lift":
		raised=1.-smoothstep(.06,.42,t) if loaded else smoothstep(.47,.91,t)
		bounce=0.
	var top:=Vector3(-.69,1.89+bounce,.10) if heavy else Vector3(0,1.22+bounce,.50)
	var down:=Vector3(0,.40 if heavy else .21,.736)
	cargo.position=down.lerp(top,raised)
	# Roll the stone around the outside of the shoulder, clear of the head.
	if heavy:cargo.position+=Vector3(-.35,0,.28)*sin(raised*PI)
	cargo.rotation.z=.049*sin(TAU*t)
	if heavy:
		var r:=cargo.position+Vector3(-.24,.19-.34*raised,-.19+.26*raised)
		var l:=Vector3(.26,1.18,.49).lerp(cargo.position+Vector3(.27,.16,-.19),1.-smoothstep(.15,.55,raised))
		hands(r,l)
	else:
		var grasp:=cargo.position+Vector3(0,.187-.247*raised,-.083)
		hands(grasp-Vector3(.27,0,0),grasp+Vector3(.27,0,0))

func water(clip:String,t:float,loaded:bool)->void:
	var pail:Node3D=kit.get_node("Pail")
	var stream:Node3D=kit.get_node("Stream")
	var dip:=Motion.bow(t) if clip=="scoop" else 0.
	var tilt:=Weight.weight(t,.12,.43,.65,.95) if clip=="pour" else 0.
	var walk:=sin(t*TAU) if clip=="water_walk" else 0.
	var p:=Vector3(-.545,1.01+.045*walk,.26+.145*walk)
	p=p.lerp(Vector3(-.30,.475,.78),dip).lerp(Vector3(-.18,1.22,.669),tilt)
	pail.position=p
	pail.rotation=Vector3(.094*walk-.27*dip+1.97*tilt,0.,-.06*walk)
	var level:Node3D=pail.get_node("Water")
	level.visible=(loaded or (clip=="scoop" and t>.48)) and (clip!="pour" or t<.58)
	stream.visible=clip=="pour" and t>.32 and t<.68
	if stream.visible:
		var lip:Vector3=pail.transform*Vector3(0,-.14,.186)
		var distance:=lip.y*Weight.weight(t,.30,.40,.6,.70)
		stream.position=lip-Vector3.UP*distance*.5
		stream.scale=Vector3(1,distance,1)
	right.solve(skeleton,p*unit)
	if clip=="pour":
		var support:=pail.transform*Vector3(.15,-.34,0.)
		left.solve(skeleton,Vector3(.51,.89,.26).lerp(support,Weight.weight(t,.27,.45,.61,.77))*unit)
