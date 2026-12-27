extends RefCounted
## Blender meshes shared by the construction tool, animated hands and streets.
const C=preload("res://scripts/civic_catalog.gd")
const Gestures=preload("res://scripts/civic_gestures.gd")
const Lights=preload("res://scripts/detail_lights.gd")
const Rig=preload("res://scripts/human_rig.gd")
const Hands=preload("res://scripts/tailor_motion.gd")
static var paint:StandardMaterial3D
static var assets:Dictionary={}
static var lit:Dictionary={}

static func pigment()->StandardMaterial3D:
	if paint==null:
		paint=StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo=true
		paint.roughness=.91
	return paint

static func mesh(key:String,era:int)->Mesh:
	var id:="%s_%d"%[key,clampi(era,0,6)]
	if not assets.has(id):assets[id]=load("res://assets/town_life/"+id+".res")
	return assets[id]

static func instance(parent:Node3D,key:String,era:int,where:=Vector3.ZERO,yaw:=0.)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=key.capitalize()
	part.mesh=mesh(key,era)
	part.material_override=pigment()
	parent.add_child(part)
	part.position=where
	part.rotation.y=yaw
	return part

static func dark(hour:float)->bool:
	return hour>=18.5 or hour<6.

static func luminous(tint:Color)->StandardMaterial3D:
	if not lit.has(tint):
		var mat:=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color=tint
		mat.emission_enabled=true
		mat.emission=tint
		mat.emission_energy_multiplier=.72
		lit[tint]=mat
	return lit[tint]

static var tongues:Array[ArrayMesh]=[]
static var ember_mesh:SphereMesh

# Painted facets taper towards a curved tip. The vertex colours keep the
# heart of the fire white-hot and the upper edges amber, also in daylight.
static func tongue(index:int)->ArrayMesh:
	if not tongues.is_empty():return tongues[index%tongues.size()]
	for k in 3:
		var s:=SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var prev:=PackedVector3Array()
		var tints:=[Color("d74010"),Color("fff699"),Color("ffb01c"),Color("fb6921"),Color("f53810")]
		for j in 5:
			var y:float=[-.061,.084,.196,.31,.50][j]
			var radius:float=[.062,.129,.097,.054,.003][j]
			var row:=PackedVector3Array()
			for i in 7:
				var a:=i*TAU/7.
				var bend:=sin(j*1.78+k*2.39)*j*.019
				row.append(Vector3(bend+cos(a)*radius,y,sin(a)*radius))
			if j:
				for i in 7:
					var v:=(i+1)%7
					for q in [prev[i],prev[v],row[i],row[i],prev[v],row[v]]:
						var c:Color=tints[j if q.y==y else j-1]
						s.set_color(c.lightened(.12) if k==1 else c.darkened(.076) if k==2 else c)
						s.add_vertex(q)
			prev=row
		var m:=s.commit()
		var fire_mat:=StandardMaterial3D.new()
		fire_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		fire_mat.vertex_color_use_as_albedo=true
		fire_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.surface_set_material(0,fire_mat)
		tongues.append(m)
	return tongues[index%3]

static func source(parent:Node3D,at:Vector3,flames:bool,scale:float,daylight:=false)->Node3D:
	var fire:=Node3D.new()
	fire.name="Flame" if flames else "Glow"
	parent.add_child(fire)
	fire.position=at
	var glow:=Sprite3D.new()
	glow.texture=Lights.glow()
	glow.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	glow.shaded=false
	glow.pixel_size=scale*2.28/64.
	glow.position.y=.23*scale if flames else 0.
	glow.modulate=Color(1.,.61,.22,.71) if not daylight else Color(.82,.94,1.,.81)
	fire.add_child(glow)
	if not flames:
		var bulb:=MeshInstance3D.new()
		var glass:=CylinderMesh.new()
		glass.top_radius=.191*scale
		glass.bottom_radius=.155*scale
		glass.height=.321*scale
		glass.radial_segments=8
		bulb.mesh=glass
		bulb.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulb.material_override=luminous(Color("dfefff" if daylight else "ffe2a3"))
		fire.add_child(bulb)
		return fire
	fire.scale=Vector3.ONE*scale
	glow.pixel_size/=scale
	glow.position.y=.25
	for i in 6:
		var spark:=MeshInstance3D.new()
		spark.mesh=tongue(i)
		spark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fire.add_child(spark)
		var a:=TAU*i/5.
		spark.position=Vector3(cos(a)*.108,-.036,sin(a)*.108) if i<5 else Vector3.ZERO
		spark.rotation.y=a
	if scale>1.5:
		if ember_mesh==null:
			ember_mesh=SphereMesh.new()
			ember_mesh.radius=.009
			ember_mesh.height=.026
			ember_mesh.radial_segments=5
			ember_mesh.rings=2
		for i in 7:
			var chip:=MeshInstance3D.new()
			chip.mesh=ember_mesh
			chip.material_override=luminous(Color("ff9e42"))
			chip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fire.add_child(chip)
	return fire

static func flame(fire:Node3D,now:float,phase:=0.)->void:
	if fire.get_child_count()<3:return
	for i in range(1,7):
		var part:MeshInstance3D=fire.get_child(i)
		var t:=now*7.24+i*2.31+phase
		part.scale.y=(1.03 if i==6 else .653)+.229*sin(t)+.146*cos(t*.81)
		part.rotation.z=.14*sin(t*.71)+.11*sin(t*.43)
	for i in range(7,fire.get_child_count()):
		var ember:MeshInstance3D=fire.get_child(i)
		var u:=fposmod(now*.865+i*.417,1.)
		ember.position=Vector3(cos(i*2.83+u)*.157,.19+.695*u,.139*sin(i*1.78+u))
		ember.scale=Vector3.ONE*maxf(.01,1.-u*u)

static func lamp(parent:Node3D,at:Vector3,radius:float)->OmniLight3D:
	var light:=OmniLight3D.new()
	preload("res://scripts/scene_light.gd").flame(light)
	light.light_color=Color("ffb36b")
	light.position=at
	light.omni_range=radius
	light.light_energy=1.38
	light.distance_fade_enabled=true
	light.distance_fade_begin=28.
	light.distance_fade_length=12.
	parent.add_child(light)
	return light

# A grip in the skinned hand follows the real palm. Items live beside the
# figure so scale and wrist rotation do not distort a hanging basket or lamp.
static func grip(figure:Node3D,hand:String)->Node3D:
	var key:="town_"+hand
	if figure.has_meta(key):return figure.get_meta(key)
	var skeleton:=Rig.find_skeleton(figure)
	if skeleton==null:return null
	var frame:Node3D=Hands.grip(figure,skeleton,hand,"CivicGrip")
	if frame!=null:figure.set_meta(key,frame)
	return frame

# BoneAttachment3D normally updates at the end of the skeleton pass. Read the
# animated hand now so a fast release and the held model share the same frame.
static func palm_position(frame:Node3D)->Vector3:
	var joint:BoneAttachment3D=frame if frame is BoneAttachment3D else frame.get_parent()
	var skeleton:=joint.get_parent() as Skeleton3D
	if skeleton==null or joint.bone_idx<0:return frame.global_position
	var bone:=skeleton.get_bone_global_pose(joint.bone_idx)
	return skeleton.to_global(bone.origin if joint==frame else bone*frame.position)

# Reuse the game's two-bone contact pass. Keep the wrist rotation from the
# clip while moving the point between thumb and fingers to the real surface.
static func contact(actor:Dictionary,hand:String,target:Vector3,strength:float)->void:
	var figure:Node3D=actor.figure
	var root:Node3D=actor.root
	var frame:=grip(figure,hand)
	if frame==null or not actor.has("motion"):return
	var joint:BoneAttachment3D=frame if frame is BoneAttachment3D else frame.get_parent()
	var skeleton:=joint.get_parent() as Skeleton3D
	var solver=actor.motion.contacts
	if skeleton==null or joint.bone_idx<0:return
	if solver.skeleton!=skeleton:solver.bind(skeleton)
	if not solver.chains.has(hand):return
	var offset:=root.to_global(target)-palm_position(frame)
	if offset.length_squared()>.245:return
	var origin:=skeleton.get_bone_global_pose(joint.bone_idx).origin
	solver.solve(solver.chains[hand],origin+skeleton.global_basis.inverse()*offset*strength)

static func contact_weight(figure:Node3D)->float:
	var cam:=figure.get_viewport().get_camera_3d()
	if cam==null:return 1.
	return 1.-smoothstep(17.,29.,cam.global_position.distance_to(figure.global_position))

static func perform(actor:Dictionary,action:String,face:Variant)->void:
	var figure:Node3D=actor.figure
	var root:Node3D=actor.root
	var player:AnimationPlayer=figure.get_meta("human_player",null)
	if not is_instance_valid(player) or player.current_animation!="activity_"+action or face==null:return
	var weight:=contact_weight(figure)
	if weight<.01:return
	var t:=TAU*player.current_animation_position/maxf(.001,player.current_animation_length)
	var centre:=Vector3(face.x-root.position.x,0.,face.y-root.position.z)
	var front:=centre.normalized()
	var right:=front.cross(Vector3.UP)
	for i in 2:
		var s:float=-1. if i==0 else 1.
		var hand:="hand_L" if i==0 else "hand_R"
		var beat:=.5-.5*s*cos(t)
		var scan:=sin(t+s*1.12)
		var key:=pow(.5-.5*s*cos(4.*t),2.)
		var target:Vector3
		match action:
			"drum":
				target=centre-front*.174+right*(s*.132)+Vector3.UP*(.946+.304*(1.-pow(beat,2.6)))
			"lyre":
				target=centre-front*(.159+.04*sin(4.*t+s))+right*(s*.131+.052*scan)+Vector3.UP*(1.171+.127*scan)
			"psaltery":
				target=centre-front*(.104+.06*scan)+right*(s*.171+.102*sin(2.*t))+Vector3.UP*(1.078-.11*key)
			"dulcimer":
				var tap:=pow(.5-.5*s*cos(2.*t),2.)
				target=centre-front*.294+right*(s*.179+.083*scan)+Vector3.UP*(1.26-.236*tap)
			"piano":
				target=centre-front*.177+right*(s*.189+.096*scan)+Vector3.UP*(1.059-.076*key)
			_:return
		contact(actor,hand,target,weight)

static func carry_light(figure:Node3D,age:int,on:bool,now:float,real_light:bool)->void:
	var hand:=grip(figure,"hand_R")
	if hand!=null:
		var staff:Node3D=figure.get_node_or_null("DutyStaff")
		if staff==null:
			staff=instance(figure,"staff",age)
			staff.name="DutyStaff"
		var orientation:=figure.global_basis.orthonormalized()
		if age>=5:orientation=orientation*Basis(Vector3.RIGHT,1.98)
		staff.global_transform=Transform3D(orientation,palm_position(hand))
	var holder:Node3D=figure.get_node_or_null("NightWatch")
	if not on:
		if holder!=null:holder.visible=false
		return
	var palm:=grip(figure,"hand_L")
	if palm==null:return
	if holder==null:
		holder=instance(figure,"torch",age)
		holder.name="NightWatch"
		var offset:=Vector3.UP*(.653 if age<3 else -.272)
		source(holder,offset,age<2,.55 if age<5 else .71,age==6)
		lamp(holder,offset,4.7)
	holder.visible=true
	holder.global_transform=Transform3D(figure.global_basis.orthonormalized(),palm_position(palm))
	var flame_node:Node3D=holder.get_child(0)
	flame(flame_node,now)
	var bulb:OmniLight3D=holder.get_child(1)
	bulb.visible=real_light
	bulb.light_color=Color("ffe2b7") if age<6 else Color("ddeaff")
	bulb.light_energy=1.13+.14*sin(now*7.) if age<2 else .91

# One mesh per vessel and material, shared by every inn on the detail map.
static var vessels:Dictionary={}
static func vessel(parent:Node3D,kind:String,age:int)->MeshInstance3D:
	var finish:=clampi(age,0,6)
	var key:="%s%d"%[kind,finish]
	if not vessels.has(key):
		var shape:=CylinderMesh.new()
		shape.radial_segments=12
		shape.rings=1
		shape.top_radius=.058 if kind=="cup" else .112
		shape.bottom_radius=.043
		shape.height=.123 if kind=="cup" else .061
		var material:=StandardMaterial3D.new()
		# Wood, red clay, bronze, glazed earthenware, faience, enamel, porcelain.
		material.albedo_color=[Color("966338"),Color("bb6540"),Color("c19453"),Color("667447"),Color("bccfdd"),Color("345a80"),Color("f6efe3")][finish]
		material.roughness=[.74,.74,.41,.38,.28,.33,.23][finish]
		material.metallic=.55 if finish==2 else .25 if finish==5 else 0.
		if age>=3:
			shape.radial_segments=18
			shape.bottom_radius=[.051,.036,.055,.042][finish-3]
			if kind=="cup":shape.height=[.138,.102,.127,.096][finish-3]
		shape.material=material
		vessels[key]=shape
	var prop:=MeshInstance3D.new()
	prop.mesh=vessels[key]
	parent.add_child(prop)
	return prop

static func serve(actor:Dictionary,prop:Node3D,kind:String,face:Variant,time:float)->void:
	var root:Node3D=actor.root
	var figure:Node3D=actor.figure
	if face==null:return
	var weight:=contact_weight(figure)
	var front:=Vector3(face.x-root.position.x,0.,face.y-root.position.z).normalized()
	var side:=front.cross(Vector3.UP)
	var lift:=smoothstep(.15,.83,.5-.5*cos(time*TAU/4.7+float(actor.get("slot",0))))
	var mouth:=front*.176+Vector3.UP*1.49
	var hand:="hand_R" if kind=="cup" else "hand_L"
	var palm:=grip(figure,hand)
	if palm==null:return
	if weight>.01:
		var low:=root.to_local(palm_position(palm))
		if kind=="cup":contact(actor,hand,low.lerp(mouth+side*.055,lift),weight)
		else:
			contact(actor,hand,front*.305-side*.133+Vector3.UP*1.06,weight)
			contact(actor,"hand_R",(front*.306+Vector3.UP*1.14).lerp(mouth,lift),weight)
	prop.position=root.to_local(palm_position(palm))+Vector3.UP*.043
	if kind=="cup":
		prop.basis=Basis(side.normalized(),-.71*lift) if side.length_squared()>.01 else Basis.IDENTITY

const STUDY_PROPS:={"guild_meeting":"ledger","lecture":"ledger","broadsheet":"notice","star_chart":"stars",
	"technical_class":"blueprint","timetable":"notice","rail_parcel":"parcel","lab_demo":"tablet","flight_manifest":"clipboard"}

# Build each small object once, with its paper, brass corners, lines and
# binding batched into a single coloured mesh. No per-resident textures.
static func block(surface:SurfaceTool,box:BoxMesh,where:Vector3,size:Vector3,tint:Color)->void:
	var arrays:=box.get_mesh_arrays()
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	for index:int in arrays[Mesh.ARRAY_INDEX]:
		surface.set_normal(normals[index])
		surface.set_color(tint)
		surface.add_vertex(where+points[index]*size)

static func study_mesh(kind:String)->Mesh:
	if assets.has(kind):return assets[kind]
	var shape:=SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box:=BoxMesh.new()
	box.size=Vector3.ONE
	var paper:=Color("e9d8ae")
	var ink:=Color("403126")
	var brass:=Color("ca9947")
	if kind=="parcel":
		block(shape,box,Vector3.ZERO,Vector3(.34,.18,.26),Color("ad7949"))
		block(shape,box,Vector3.ZERO,Vector3(.009,.186,.266),paper)
		block(shape,box,Vector3.ZERO,Vector3(.346,.187,.009),paper)
		block(shape,box,Vector3(.08,.091,-.064),Vector3(.104,.003,.055),Color("eddfbc"))
	else:
		var cover:Color={"ledger":Color("702d22"),"tablet":Color("222837"),"blueprint":Color("1a4c76"),"stars":Color("152849")}.get(kind,ink)
		var leaf:Color={"tablet":Color("448baf"),"blueprint":cover,"stars":cover}.get(kind,paper)
		var text:=paper if kind in ["tablet","blueprint","stars"] else ink
		var thick:=.032 if kind=="ledger" else .011
		block(shape,box,Vector3(0,-thick*.5,0),Vector3(.312,thick,.233),cover)
		block(shape,box,Vector3.ZERO,Vector3(.284,.004,.207),leaf)
		if kind=="stars":
			for i in 16:
				var point:=Vector3(.122*sin(2.4*i),.003,.084*cos(4.1*i))
				block(shape,box,point,Vector3(.009,.002,.009),brass if i%3==0 else paper)
		else:
			for i in 6:
				block(shape,box,Vector3(-.052,.003,.026*(i-2)),Vector3(.139-.014*(i%3),.002,.007),text)
			block(shape,box,Vector3(.084,.003,.015),Vector3(.062,.002,.091),text)
			if kind=="ledger":block(shape,box,Vector3(-.142,0.,0.),Vector3(.015,.01,.231),brass)
			if kind=="clipboard":block(shape,box,Vector3(0.,.004,.095),Vector3(.089,.008,.031),brass)
	shape.index()
	var shared:=shape.commit()
	shared.surface_set_material(0,pigment())
	assets[kind]=shared
	return shared

static func hold_study(actor:Dictionary,prop:Node3D,kind:String,face:Variant,time:float)->void:
	var root:Node3D=actor.root
	var figure:Node3D=actor.figure
	var left:=grip(figure,"hand_L")
	var right:=grip(figure,"hand_R")
	prop.visible=left!=null and right!=null and face!=null
	if not prop.visible:return
	var front:=Vector3(face.x-root.position.x,0.,face.y-root.position.z).normalized()
	if front==Vector3.ZERO:front=Vector3.BACK
	var side:=front.cross(Vector3.UP)
	var parcel:=kind=="parcel"
	var rise:=sin(time*2.35+float(actor.slot))
	var height:=1.0+rise*.13 if parcel else 1.16+rise*.022
	var center:=front*.335+Vector3.UP*height
	var gap:=side*(.167 if parcel else .139)
	var weight:=contact_weight(figure)
	if weight>.01:
		contact(actor,"hand_L",center-gap,weight)
		contact(actor,"hand_R",center+gap,weight)
	prop.position=root.to_local((palm_position(left)+palm_position(right))*.5)+Vector3.UP*(.063 if parcel else .024)
	prop.basis=Basis(-side,Vector3.UP,front).rotated(-side,0. if parcel else -.48+.055*rise)

static func show_action(actor:Dictionary,action:String,age:int,face:Variant,time:=0.)->void:
	var figure:Node3D=actor.figure
	var root:Node3D=actor.root
	if action in C.MELODY:perform(actor,action,face)
	if actor.has("beaters") and action!="dulcimer":
		for beater:Node3D in actor.beaters:beater.queue_free()
		actor.erase("beaters")
	if action=="dulcimer" and age==4:
		if not actor.has("beaters"):
			actor.beaters=[instance(root,"mallet",age),instance(root,"mallet",age)]
		for i in 2:
			var hand:=grip(figure,"hand_L" if i==0 else "hand_R")
			if hand==null:continue
			var stick:Node3D=actor.beaters[i]
			stick.position=root.to_local(palm_position(hand))
			var down:=clampf(1.377-stick.position.y,0.,.38)
			stick.rotation=Vector3(down,figure.rotation.y+(.14 if i==1 else -.14),0.)
	var kind:="cup" if action=="drink" else "bowl" if action=="eat" else "basket" if action in ["shopping","show_goods","loading"] else "toy" if action in Gestures.THROWS else ""
	if STUDY_PROPS.has(action):kind=STUDY_PROPS[action]
	var old:Node3D=actor.get("townProp")
	var id:="%s_%d"%[kind,age]
	if old!=null and actor.get("propId")!=id:
		old.queue_free()
		actor.erase("townProp")
		old=null
	if kind=="":return
	if old==null:
		if STUDY_PROPS.has(action):
			var item:=MeshInstance3D.new()
			item.mesh=study_mesh(kind)
			root.add_child(item)
			old=item
		else:old=vessel(root,kind,age) if kind in ["cup","bowl"] else instance(root,kind,age)
		actor.townProp=old
		actor.propId=id
	if STUDY_PROPS.has(action):
		hold_study(actor,old,kind,face,time)
		return
	if kind in ["cup","bowl"]:
		serve(actor,old,kind,face,time)
		return
	if action=="loading" and face!=null:
		var lift:=.5-.5*cos(time*2.7)
		var front:=Vector3(face.x-root.position.x,0.,face.y-root.position.z).normalized()
		var weight:=contact_weight(figure)
		for index in 2:
			var side:=front.cross(Vector3.UP)*(-.16 if index==0 else .16)
			contact(actor,"hand_L" if index==0 else "hand_R",front*(.32+.17*lift)+side+Vector3.UP*(.83+.41*lift),weight)
	var grip_node:=grip(figure,"hand_L" if kind=="basket" else "hand_R")
	if grip_node==null:old.visible=false;return
	old.visible=true
	var local:=root.to_local(palm_position(grip_node))
	old.position=local
	old.rotation.y=figure.rotation.y
	if kind=="basket":return
	var player:AnimationPlayer=figure.get_meta("human_player",null)
	if not is_instance_valid(player) or player.current_animation!="activity_"+action:
		old.visible=false
		return
	var t:=player.current_animation_position/maxf(.001,player.current_animation_length)
	var end:=Vector3(face.x-root.position.x,.12,face.y-root.position.z)
	var front:=Vector3(end.x,0.,end.z).normalized()
	var side:=front.cross(Vector3.UP)
	if action=="ball_kick":old.position=front*.319+side*.116+Vector3.UP*.12
	if t<Gestures.RELEASE:
		actor.releaseAt=old.position
		return
	if t>=.872:
		old.visible=false
		return
	var from:Vector3=actor.get("releaseAt",front*.33+Vector3.UP*.52)
	if action=="ball_kick":from=front*.319+side*.116+Vector3.UP*.12
	var u:=clampf((t-Gestures.RELEASE)/(Gestures.LAND-Gestures.RELEASE),0.,1.)
	if action=="hoop_toss":end.y=.082
	old.position=from.lerp(end,u)
	old.position.y+=4.*u*(1.-u)*(.93 if action=="hoop_toss" else .25 if action=="ball_kick" else .062)
	if action!="hoop_toss":old.rotation.x=u*TAU*2.
	elif u<1.:old.rotation.z=.24*sin(u*TAU)
