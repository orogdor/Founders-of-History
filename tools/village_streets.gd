extends "res://tools/early_village.gd"
## Fixed camera pairs to compare two settlements in the detail renderer.
## The test owns a temporary city and never opens a campaign save.
const Humans=preload("res://scripts/human_factory.gd")
const Move=preload("res://scripts/human_motion.gd")
const Fort=preload("res://scripts/fortification_profile.gd")
const Build=preload("res://scripts/early_house_build.gd")
var village:Node3D
var town:Node3D
var settlement:Dictionary
var citizens:Node3D
var flora:Node3D

func landscape()->void:
	setup()
	for node in stage.get_children():
		if node==camera or node==sun:continue
		node.free()
	root.size=Vector2i(1548,972)
	var environment:=camera.environment
	var sky:=Sky.new()
	var atmosphere:=ProceduralSkyMaterial.new()
	atmosphere.sky_horizon_color=Color("f7ebdc")
	atmosphere.sky_top_color=Color("5385ae")
	atmosphere.sky_curve=.24
	sky.sky_material=atmosphere
	environment.background_mode=Environment.BG_SKY
	environment.sky=sky
	environment.ambient_light_energy=.386
	environment.ambient_light_color=Color("d4e5ff")
	environment.fog_density=.00175
	environment.fog_light_color=Color("dbd6c6")
	environment.tonemap_exposure=.912
	environment.adjustment_saturation=1.05
	camera.fov=36.
	sun.rotation_degrees=Vector3(-36,-54,0)
	sun.light_energy=1.33
	sun.light_color=Color("ffe1ac")
	sun.directional_shadow_max_distance=78.
	var meadow:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(350,350)
	meadow.mesh=plane
	var soft:=ShaderMaterial.new()
	soft.shader=Shader.new()
	soft.shader.code="""shader_type spatial;
		uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
		uniform sampler2D clay : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
		uniform sampler2D lawn : hint_normal, repeat_enable;
		uniform sampler2D soil : hint_normal, repeat_enable;
		varying vec2 world;
		void vertex(){world=VERTEX.xz;}
		float road(vec2 p){
			float fore=abs(p.x-.4*sin(.43*p.y));
			float side=abs(p.y-4.9-.18*sin(.71*p.x));
			float line=min(max(side,abs(p.x)-21.),max(fore,-p.y-12.));
			return min(line,max(abs(p.y+8.9),abs(p.x)-18.));
		}
		void fragment(){
			vec2 w=world;
			vec2 uv=w*.172;
			float layer=texture(clay,w*.073).r;
			float fuzz=texture(grass,w*.147).b;
			float dst=road(w);
			float trail=1.-smoothstep(1.05,2.58,dst+layer*1.73-fuzz*3.);
			float fade=clamp(1.48-layer*2.7,.67,1.18);
			vec3 leaf=texture(grass,w*.17+vec2(.31,.52)).rgb;
			vec3 slick=texture(clay,uv).rgb;
			vec3 green=mix(leaf*1.22,texture(grass,w*.057).rgb,.39)*vec3(.62,.69,.61);
			float rut=1.-smoothstep(.033,.18,abs(dst-.89));
			ALBEDO=mix(green*fade,slick*vec3(1.09,1.13,1.19)*(1.-rut*.23),trail);
			NORMAL_MAP=mix(texture(lawn,uv).rgb,texture(soil,uv).rgb,trail);
			ROUGHNESS=.95;
			SPECULAR=.13;
		}"""
	soft.set_shader_parameter("grass",preload("res://assets/ground/grass-color.webp"))
	soft.set_shader_parameter("clay",preload("res://assets/ground/soil-color.webp"))
	soft.set_shader_parameter("lawn",preload("res://assets/ground/grass-normal.webp"))
	soft.set_shader_parameter("soil",preload("res://assets/ground/soil-normal.webp"))
	meadow.material_override=soft
	stage.add_child(meadow)
	meadow.position.y=-.018
	for i in 97:
		var theta:=rng.randf_range(-2.01,2.01)
		var d:=rng.randf_range(28,66)
		var tree:Node3D=load("res://assets/sapling-trees/"+["pine_03","oak_02","birch_01","lime_02","spruce_03"][i%5]+"/far.glb").instantiate()
		tree.position=Vector3(d*sin(theta),-.12,-d*cos(theta))
		tree.scale*=rng.randf_range(.51,1.09)
		tree.rotate_y(rng.randf()*TAU)
		stage.add_child(tree)
	for i in 26:
		var m:=MeshInstance3D.new()
		var mount:=SphereMesh.new()
		mount.radial_segments=24
		mount.rings=12
		m.mesh=mount
		var paint:=StandardMaterial3D.new()
		paint.albedo_color=Color("496239").lerp(Color("757d62"),rng.randf())
		paint.albedo_texture=preload("res://assets/ground/grass-color.webp")
		paint.uv1_scale=Vector3(32,24,1)
		m.material_override=paint
		m.position=Vector3(rng.randf_range(-119,119),-6.,rng.randf_range(-115,-57))
		m.scale=Vector3(rng.randf_range(34,75),rng.randf_range(12,35),rng.randf_range(35,64))
		stage.add_child(m)

func bushes()->void:
	var verts:=SurfaceTool.new()
	verts.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 26000:
		var x:=rng.randf_range(-25.,25.)
		var z:=rng.randf_range(-18.,21.)
		var path:=minf(absf(z-4.9),minf(absf(z+8.9),absf(x-.4*sin(.43*z))))
		if path<1.38+rng.randf()*.63:continue
		var middle:=Vector3(x,-.03,z)
		var stop:=false
		for b in settlement.economy.buildings:
			if absf(x-b.x)<(1.97 if b.type in ["watchtower","well"] else 4.12) and absf(z-b.z)<(1.03 if b.type in Fort.TYPES else 3.63):
				stop=true
				break
		if stop:continue
		var growth:=.76+.2*cos(z*1.3)+.2*sin(x*2.3)
		var c:=Color("515329").lerp(Color("a9af58"),rng.randf())
		var h:=growth*rng.randf_range(.09,.34)
		for j in 3:
			var width:=Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
			verts.set_color(c.darkened(.44))
			verts.add_vertex(middle+width*.019)
			verts.add_vertex(middle-width*.019)
			verts.set_color(c.lightened(.12))
			verts.add_vertex(middle+width*.114+Vector3.UP*h)
		if i%14==0:
			verts.set_color(Color("ffe7aa") if i%3 else Color("d795bb"))
			for j in 5:
				var p:=middle+Vector3.UP*h
				var side:=Vector3.RIGHT.rotated(Vector3.UP,j*TAU/5.)
				verts.add_vertex(p)
				verts.add_vertex(p+side*.048+Vector3.UP*.021)
				verts.add_vertex(p+side.rotated(Vector3.UP,1.16)*.049+Vector3.UP*.021)
	verts.generate_normals()
	var blades:=MeshInstance3D.new()
	blades.mesh=verts.commit()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=1.
	blades.material_override=mat
	blades.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	village.add_child(blades)
	var scatter:=MultiMeshInstance3D.new()
	var mill:=MultiMesh.new()
	mill.transform_format=MultiMesh.TRANSFORM_3D
	mill.use_colors=true
	var pebble:=SphereMesh.new()
	pebble.radial_segments=6
	pebble.rings=3
	mill.mesh=pebble
	mill.instance_count=1139
	for i in mill.instance_count:
		var z:=rng.randf_range(-14.,22.)
		var x:=rng.randf_range(-2.18,2.18)+sin(.43*z)*.4
		if i%3==0:
			x=rng.randf_range(-22.,22.)
			z=rng.randf_range(3.,6.8)
		var side:=rng.randf_range(.019,.137)
		var basis:=Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(side*1.52,side*.54,side))
		mill.set_instance_transform(i,Transform3D(basis,Vector3(x,-.011,z)))
		mill.set_instance_color(i,Color("897965").lerp(Color("d4b68f"),rng.randf()))
	scatter.multimesh=mill
	var rock:=mat.duplicate() as StandardMaterial3D
	rock.albedo_color=Color("94826f")
	scatter.material_override=rock
	village.add_child(scatter)

func place(kind:String,x:float,z:float,yaw:=.0,tier:=1,age:=0)->void:
	var b:={"type":kind,"team":0,"x":x,"z":z,"ready":true,"hp":100,"buildingRotationV228":yaw,"progress":100.,"buildTimeV1757":100.}
	if kind in Fort.TYPES:
		b.woodFortTierV1757=tier
		b.fortificationEra=age
		b.fortificationFinish=1 if kind=="watchtower" else 0
		if kind in Fort.WALLS:b.palisadeSpanV167=7.
	settlement.economy.buildings.append(b)

func build(age:int)->void:
	if is_instance_valid(village):village.free()
	village=Node3D.new()
	stage.add_child(village)
	town=View.new()
	village.add_child(town)
	town.heights.resize(81)
	town.heights.fill(.0)
	town.person=Node3D.new()
	town.add_child(town.person)
	settlement={"team":0,"economy":{"buildings":[]}}
	var a:=age==1
	place("hall",.0,-14.5,.045)
	town.place_hall(.0,-14.5,age,.045)
	place("market" if a else "lumber",-7.35,-1.78,.24)
	place("bronze_foundry" if a else "pottery_kiln",7.35,-1.6,-.33)
	place("house",-16.52,-12.25,.25)
	place("house",13.81,-12.39,-.43)
	place("well",-3.14,7.37,.23)
	place("weaver" if a else "farm",-17.62,.12,.49)
	place("warehouse" if a else "hunter",17.06,.08,-.79)
	place("house",-12.98,9.78,.0)
	place("bakery" if a else "house",14.75,9.91,.0)
	place("gatehouse" if a else "woodgate",0,16.3,0.,1,age)
	for i in [-3,-2,-1,1,2,3]:
		place("stonewall" if a else "palisade",i*7.,16.3,0.,1 if a else 3,age)
	place("stonetower" if a else "watchtower",-8.63,16.3,0.,3 if not a else 1,age)
	place("watchtower",8.65,16.3,0.,3 if not a else 1,age)
	town.sync_buildings(settlement,age)
	bushes()
	citizens=Node3D.new()
	village.add_child(citizens)
	var index:=0
	for p in [Vector3(-.93,0,9.2),Vector3(-1.6,0,8.5),Vector3(4.36,0,4.87),Vector3(3.69,0,3.98),Vector3(6.7,0,2.87),Vector3(-.61,0,-.6),Vector3(-5.9,0,3.72),Vector3(-4.78,0,3.49),Vector3(.34,0,-6.76),Vector3(1.78,0,13.7),Vector3(1.09,0,19.5),Vector3(-5.7,0,18.3)]:
		var human:=Humans.create("man" if index%3 else "woman",age,"",index*3471+7)
		human.position=p
		human.scale=Vector3.ONE*rng.randf_range(1.57,1.72)
		human.rotation.y=(-.75 if index%2 else 1.65)+index*.2
		citizens.add_child(human)
		Move.new().apply(human,1.3+index*1.77,index%3==1,"",1.,index*.48)
		index+=1

# The street viewer and all comparison renders use the same seven positions.
const POSES=["Square","Gate","Workshop","Village","Tower","Market street","Construction"]
const VIEWS=["valjak","varav","tanav","kula","torn","turg","ehitus"]
const FRACTIONS=[12,40,70,95,100]
var era:=0
var step:=4
var pose:=0
var centre:=Vector3.ZERO
var arm:=Vector3.ZERO
var hiding:=false
var stopped:=false
var overlay:=CanvasLayer.new()
var caption:=Label.new()
var help:=Label.new()

func viewpoint(age:int,index:int)->Array:
	match index:
		0:return [Vector3(2.57,6.34,14.45),Vector3(0,1.67,-4.8)]
		1:return [Vector3(-2.28,7.93,36.93) if age else Vector3(-5.3,5.12,33.41),Vector3(-2.26,3.54,16.23) if age else Vector3(-3.31,2.4,16.08)]
		2:return [Vector3(-.84,3.53,11.46),Vector3(6.32,1.62,.02)]
		3:return [Vector3(15.7,30.6,46.6),Vector3(0,1.09,3.01)]
		4:return [Vector3(-17.43,7.66,31.7) if age else Vector3(-14.53,4.02,25.32),Vector3(-8.57,4.1 if age else 2.45,16.21)]
		5:return [Vector3(-.63,3.9,10.28),Vector3(-6.9,1.46,0.28)]
	return [Vector3(2.54,6.78,10.46),Vector3(6.71,1.57,-1.34)]

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or args.has("interactive"):
		await explore(args)
		return
	dest=args[0]
	DirAccess.make_dir_recursive_absolute(dest)
	landscape()
	for age in 2:
		build(age)
		var name_key:="Pronks" if age else "Kivi"
		for index in 6:
			var v:=viewpoint(age,index)
			await shot(name_key+"-"+VIEWS[index],v[0],v[1])
		var building:Dictionary=settlement.economy.buildings[2]
		building.ready=false
		building.progress=0.
		town.sync_buildings(settlement,age)
		for p in [12,40,70,95]:
			building.progress=p
			town.update_building_animations(.1)
			var v:=viewpoint(age,6)
			await shot(name_key+"-ehitus-"+str(p),v[0],v[1])
	stage.free()
	Model.clear_cache()
	quit()

func panel(label:Label,top:bool)->void:
	overlay.add_child(label)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",19 if top else 16)
	label.add_theme_color_override("font_color",Color("ffefcf"))
	var plate:=StyleBoxFlat.new()
	plate.set_corner_radius_all(7)
	plate.set_content_margin_all(12)
	plate.bg_color=Color("111e20e8")
	label.add_theme_stylebox_override("normal",plate)
	if top:
		label.position=Vector2(16,16)
	else:
		label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		label.offset_top=-59
		label.offset_bottom=-14
		label.offset_left=16
		label.offset_right=-16
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func aim()->void:
	camera.position=centre+arm
	camera.look_at(centre)
	caption.text="%s   /   %s   ·   %s"%[tr("Bronze Age") if era else tr("Stone Age"),tr(POSES[pose]),tr("Complete") if step==4 else "%d%%"%FRACTIONS[step]]

func look()->void:
	var frame:=viewpoint(era,pose)
	centre=frame[1]
	arm=frame[0]-centre
	aim()

func roofing()->void:
	for model in [town.building_root,town.hall_model]:
		for piece in model.find_children("*","MeshInstance3D",true,false):
			if piece.has_meta("house_roof"):
				piece.visible=not hiding and int(piece.get_meta("early_stage",2))<=step

func progress(next:int)->void:
	var completed:=next==4
	var transition:bool=completed!=settlement.economy.buildings[0].ready
	step=next
	for b in settlement.economy.buildings:
		b.ready=completed
		b.progress=float(FRACTIONS[step])
	if transition:town.sync_buildings(settlement,era)
	town.update_building_animations(.1)
	roofing()
	aim()

func visit(age:int)->void:
	era=age
	rng.seed=451
	build(age)
	look()
	progress(step)

func finish()->void:
	if stopped:return
	stopped=true
	stage.free()
	Model.clear_cache()
	quit()

func handle(event:InputEvent)->void:
	if stopped:return
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		var elevation:=clampf(asin(arm.normalized().y)+event.relative.y*.007,.045,1.52)
		var yaw:float=atan2(arm.x,arm.z)-event.relative.x*.007
		arm=Vector3(sin(yaw)*cos(elevation),sin(elevation),cos(yaw)*cos(elevation))*arm.length()
		aim()
	if event is InputEventMouseButton and event.pressed:
		var length:=arm.length()
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:length*=.89
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:length/=.89
		arm=arm.normalized()*clampf(length,3.,101.)
		aim()
	if not event is InputEventKey or not event.pressed or event.echo:return
	match event.keycode:
		KEY_ESCAPE:finish()
		KEY_1,KEY_2:visit(event.keycode-KEY_1)
		KEY_LEFT,KEY_RIGHT,KEY_TAB:
			pose=posmod(pose+(-1 if event.keycode==KEY_LEFT else 1),POSES.size())
			look()
		KEY_SPACE:progress((step+1)%FRACTIONS.size())
		KEY_R:hiding=not hiding;roofing()
		KEY_HOME:look()
		KEY_H:overlay.visible=not overlay.visible

func explore(args:PackedStringArray)->void:
	var size:=root.size
	landscape()
	root.size=size
	root.title="Founders of History"
	root.add_child(overlay)
	panel(caption,true)
	panel(help,false)
	help.text=tr("1   Stone Age      2   Bronze Age       ← →   Camera       Space   Build       R   Roof       Drag   Orbit       Wheel   Zoom       H   Hide")
	visit(0)
	if args.has("verify"):
		var jobs:=0
		for age in 2:
			visit(age)
			for phase in FRACTIONS.size():
				progress(phase)
				await process_frame
				var expected:int=19 if phase<4 else 0
				assert(town.construction_models.size()==expected,"Unequal construction jobs")
				for job in town.construction_models:
					assert(job.early.stage==phase,"Unexpected phase")
					jobs+=1
				hiding=true
				roofing()
				hiding=false
				roofing()
				for index in POSES.size():
					pose=index
					look()
					assert(camera.position.is_finite())
					if args.has("capture"):
						await RenderingServer.frame_post_draw
						var file:="village-%d-%d-%d.jpg"%[age,phase,index]
						var folder:=args[args.find("capture")+1]
						DirAccess.make_dir_recursive_absolute(folder)
						root.get_texture().get_image().save_jpg(folder.path_join(file),.948)
		print("VILLAGE_STREETS ",jobs," active stages and 2 completed settlements")
		finish()
		return
	root.window_input.connect(handle)
	root.close_requested.connect(finish)
