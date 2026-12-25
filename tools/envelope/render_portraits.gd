extends "res://tools/envelope/render_cards.gd"
## The building cards: every building as the game raises it in each age, at the edge of a wood.
## Draws raw cards; tools/envelope/grade_portraits.py makes the finished ones out of them.
## godot --rendering-method gl_compatibility -s tools/envelope/render_portraits.gd -- <raw folder> [first age] [last age] [kinds or ids,by,comma]
const View=preload("res://scripts/detail_view.gd")
const Trees=preload("res://scripts/painted_tree_models.gd")
const Proportions=preload("res://scripts/building_proportions.gd")
## Homes come in five sizes; the card shows the one that says "house" best in its age.
const HOME:={1:0,2:1,3:1,4:0,5:0,6:0}
## These share the designer's sheet of another building, yet are raised to a plan of their own.
const GUESTS:=["civic_watch_house","taberna","trading_post"]
const SIZE:=Vector2i(420,312)
const FLAT:=["field","story_circle","theater","road","bridge","vegetable_garden","flax_farm","dye_garden","orchard","spice_garden","airfield","palisade","stonewall","reinforced_wall","dock"]
const WOODS:=["spruce","birch","oak","lime","spruce","pine","maple","birch"]
var scenery:Node3D
var air:ShaderMaterial

func render()->void:
	var args:=OS.get_cmdline_user_args()
	var folder:=args[0] if not args.is_empty() else "user://building_cards"
	DirAccess.make_dir_recursive_absolute(folder)
	var first:=int(args[1]) if args.size()>1 else 0
	var last:=int(args[2]) if args.size()>2 else 6
	var only:=args[3].split(",",false) if args.size()>3 else PackedStringArray()
	stage_meadow()
	var view:=View.new();var failed:=0;var count:=0
	for age in range(first,last+1):
		var keys:Array=Period.Defaults.data.keys()
		for kind:String in GUESTS:
			if age>=maxi(1,int(View.BUILD_RULES.data.age.get(kind,0))) and not keys.has("%s@%d"%[kind,age]) and not Proportions.fresh(kind,age).is_empty():keys.append("%s@%d"%[kind,age])
		for key:String in keys:
			var kind:=key.get_slice("@",0)
			var guest:bool=not Period.Defaults.data.has(key)
			if (int(key.get_slice("@",1)) if guest else Period.age_of(key))!=age or not only.is_empty() and kind not in only and key not in only:continue
			# The site plan of a new building, not the starting sheet of the designer.
			var plan:Dictionary=Proportions.fresh(kind,age,int(HOME.get(age,0)) if kind=="house" else 0) if guest or key==Period.designer_id(kind,age) else {}
			var node:=view.create_designed_building(kind,age,plan)
			if node==null:
				push_error("Missing design for "+key);failed+=1;continue
			stage.add_child(node)
			frame(node,kind)
			await process_frame
			await RenderingServer.frame_post_draw
			var image:=stage.get_texture().get_image();image.convert(Image.FORMAT_RGB8)
			image.resize(SIZE.x,SIZE.y,Image.INTERPOLATE_LANCZOS)
			if image.save_jpg(folder.path_join(key+".jpg"),.84)!=OK:failed+=1
			count+=1
			node.free()
			if count%16==0:Model.clear_cache();View.clear_baked_buildings()
		Model.clear_cache();View.clear_baked_buildings()
		print("AGE ",age," ",count," ",Time.get_ticks_msec()/1000)
	view.free();stage.free()
	await process_frame
	print("PORTRAITS_OK ",count," failed ",failed)
	quit(1 if failed else 0)

## The camera stands low enough to leave the wood and a strip of sky behind the roof;
## things that lie flat are seen from higher up. The square in the middle holds the whole building.
func frame(node:Node3D,kind:String)->void:
	var extent:=AABB()
	for item:Node in [node]+node.find_children("*","MeshInstance3D",true,false):
		if not item is MeshInstance3D or not item.mesh or item.name in ["WeatheredYard","CourtyardPaving"]:continue
		var box:AABB=item.global_transform*item.mesh.get_aabb()
		if box.size.length()<.001:continue
		extent=extent.merge(box) if extent.size!=Vector3.ZERO else box
	var focus:=extent.get_center()
	var pitch:=27. if kind in FLAT or extent.size.y<maxf(extent.size.x,extent.size.z)*.22 else 15.5
	var away:=Vector3(sin(deg_to_rad(28.)),0,cos(deg_to_rad(28.)))*cos(deg_to_rad(pitch))+Vector3.UP*sin(deg_to_rad(pitch))
	camera.position=focus+away*extent.size.length()*2.4
	camera.look_at(focus);camera.force_update_transform()
	# Move in until the corners of the walls and roof touch the frame of the card.
	for turn in 3:
		var low:=Vector2(INF,INF);var high:=-low
		for item:Node in [node]+node.find_children("*","MeshInstance3D",true,false):
			if not item is MeshInstance3D or not item.mesh or item.name in ["WeatheredYard","CourtyardPaving"]:continue
			var box:AABB=item.global_transform*item.mesh.get_aabb()
			for corner in 8:
				var at:=camera.unproject_position(box.get_endpoint(corner))/Vector2(stage.size)
				low=low.min(at);high=high.max(at)
		var aspect:=float(SIZE.x)/SIZE.y
		var fill:=maxf((high.x-low.x)*aspect/1.08,(high.y-low.y)/.86)
		var mid:=(low+high)*.5-Vector2(.5,.53)
		var reach:=camera.position.distance_to(focus)
		var view_high:=2.*reach*tan(deg_to_rad(camera.fov*.5))
		focus+=camera.global_basis.x*mid.x*view_high*aspect-camera.global_basis.y*mid.y*view_high
		camera.position=focus+away*reach*clampf(fill,.3,3.)
		camera.look_at(focus);camera.force_update_transform()
	plant(extent,away,hash(kind))

## Wood behind, brush at its foot, grass and flowers around the yard.
func plant(extent:AABB,away:Vector3,seed_:int)->void:
	if scenery!=null:scenery.free()
	scenery=Node3D.new();stage.add_child(scenery)
	var r:=RandomNumberGenerator.new();r.seed=seed_
	var toward:=Vector3(away.x,0,away.z).normalized();var side:=Vector3(toward.z,0,-toward.x)
	var middle:=extent.get_center();middle.y=0.
	var radius:=Vector2(extent.size.x,extent.size.z).length()*.5
	var distance:=(camera.position-middle).length()
	for row in 3:
		var depth:float=radius+[7.,15.,27.][row]
		var half:float=(distance+depth)*tan(deg_to_rad(camera.fov*.5))*float(SIZE.x)/SIZE.y+5.
		var x:=-half
		while x<half:
			var kind:String=WOODS[r.randi()%WOODS.size()]
			var at:=middle-toward*(depth+r.randf_range(-2.4,2.4))+side*x
			# A glade opens straight behind small things, so that they stand out.
			if row>0 or absf(x)>half*.30 or r.randf()<.35:
				stand(Trees.mesh_for(kind,r.randi()%3,"near" if row<2 else "mid"),at,r.randf_range(.72,1.08),r)
			x+=r.randf_range(3.6,6.2)*(1.+row*.25)
		if row==0:
			for i in 14:
				var brush:String=["hazel","hawthorn","fern","juniper","bilberry"][r.randi()%5]
				stand(Trees.plant_mesh(brush,r.randi()%3),middle-toward*(depth-r.randf_range(1.5,4.5))+side*r.randf_range(-half,half),r.randf_range(.7,1.15),r)
	# Beyond the wood the meadow ends in haze and the sky begins.
	var card:=MeshInstance3D.new();var sheet:=QuadMesh.new();sheet.size=Vector2(900,240);card.mesh=sheet;card.material_override=air
	card.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;scenery.add_child(card)
	card.position=middle-toward*(radius+38.);card.rotation.y=atan2(toward.x,toward.z)
	var turf:=MultiMesh.new();turf.transform_format=MultiMesh.TRANSFORM_3D;turf.mesh=Trees.grass_mesh(true)
	var spots:Array[Transform3D]=[]
	for i in 520:
		var at:=middle+side*r.randf_range(-1.,1.)*distance*.55+toward*r.randf_range(-radius-7.,distance*.62)
		var out:=Vector2((at-middle).dot(side)/maxf(extent.size.x*.5,2.),(at-middle).dot(toward)/maxf(extent.size.z*.5,2.)).length()
		if out<1.28:continue
		spots.append(Transform3D(Basis(Vector3.UP,r.randf()*TAU).scaled(Vector3.ONE*r.randf_range(.55,1.0)),at))
	turf.instance_count=spots.size()
	for i in spots.size():turf.set_instance_transform(i,spots[i])
	var field:=MultiMeshInstance3D.new();field.multimesh=turf;field.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;scenery.add_child(field)

func stand(mesh:Mesh,at:Vector3,size:float,r:RandomNumberGenerator)->void:
	var tree:=MeshInstance3D.new();tree.mesh=mesh;tree.position=at
	tree.rotation.y=r.randf()*TAU;tree.scale=Vector3.ONE*size;scenery.add_child(tree)

func stage_meadow()->void:
	air=ShaderMaterial.new();air.shader=Shader.new()
	air.shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
varying float high;
void vertex() { high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() {
	vec3 haze = vec3(0.60, 0.62, 0.44);
	vec3 glow = vec3(0.86, 0.80, 0.62);
	vec3 blue = vec3(0.36, 0.56, 0.72);
	vec3 c = mix(haze, glow, smoothstep(0.0, 3.5, high));
	ALBEDO = mix(c, blue, smoothstep(3.0, 17.0, high));
}"""
	stage=SubViewport.new();stage.size=SIZE*2;stage.msaa_3d=Viewport.MSAA_4X
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS;stage.own_world_3d=true;root.add_child(stage)
	var world:=WorldEnvironment.new();var weather:=Environment.new()
	var sky:=Sky.new();var painted:=ProceduralSkyMaterial.new()
	painted.sky_top_color=Color("5a87ae");painted.sky_horizon_color=Color("eccf9c");painted.sky_curve=.22
	painted.ground_horizon_color=Color("c9c39a");painted.ground_bottom_color=Color("5a6a3c");painted.sun_angle_max=0.
	sky.sky_material=painted;weather.sky=sky;weather.background_mode=Environment.BG_SKY
	weather.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;weather.ambient_light_color=Color("b4c6de");weather.ambient_light_energy=.40
	weather.fog_enabled=true;weather.fog_light_color=Color("c9cbb0");weather.fog_density=.0016;weather.fog_sky_affect=0.
	weather.tonemap_mode=Environment.TONE_MAPPER_FILMIC;weather.tonemap_exposure=.93
	world.environment=weather;stage.add_child(world)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-36,-38,0);sun.light_color=Color("ffdca4");sun.light_energy=1.16
	sun.shadow_enabled=true;sun.directional_shadow_max_distance=90;sun.shadow_blur=1.3;stage.add_child(sun)
	var fill:=DirectionalLight3D.new();fill.rotation_degrees=Vector3(-31,115,0);fill.light_color=Color("ccddeb");fill.light_energy=.20;stage.add_child(fill)
	camera=Camera3D.new();camera.fov=27.;camera.far=600.;camera.current=true;stage.add_child(camera)
	var ground:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(900,900);ground.mesh=plane;ground.position.y=-.03
	var turf:=StandardMaterial3D.new();turf.roughness=1.;turf.albedo_texture=load("res://assets/ground/grass-color.webp");turf.albedo_color=Color("8f9f70")
	turf.normal_enabled=true;turf.normal_texture=load("res://assets/ground/grass-normal.webp");turf.uv1_scale=Vector3(190,190,1);turf.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	ground.material_override=turf;stage.add_child(ground)
