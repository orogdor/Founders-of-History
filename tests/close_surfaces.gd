extends SceneTree
## Verify the shared texture, the two ground paths and close/far lighting.
## Use a display driver for the optical check. Binding checks also run headless.
const Fields=preload("res://assets/domestic/shell/surface_fields.png")
const Roof=preload("res://scripts/historical_roof_materials.gd")
const Ground=preload("res://scripts/detail_ground_material.gd")
const Terrain=preload("res://scripts/terrain_surface.gd")
const Paint=preload("res://scripts/painted_building_materials.gd")
const Early=preload("res://scripts/early_house_kit.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		push_error(label)
		failures+=1

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var surface:=Fields.get_image()
	check(surface.get_mipmap_count()>=10,"missing mip chain")
	var avg:=Vector4.ZERO
	var variation:=Vector4.ZERO
	var count:=0
	for x in range(0,surface.get_width(),17):
		for y in range(0,surface.get_height(),17):
			var c:=surface.get_pixel(x,y)
			var sample:=Vector4(c.r,c.g,c.b,c.a)
			avg+=sample
			variation+=(sample-Vector4.ONE*.5).abs()
			count+=1
	for i in 4:
		check(absf(avg[i]/count-.5)<.025 and variation[i]/count>.052,"height range "+str(i))
	var materials:=[Ground.make_material(Color("687752"),.2),
		preload("res://scripts/wall_craft_batch.gd").material(),
		preload("res://scripts/envelope_kit.gd").material(2),
		preload("res://scripts/house_domestic_yard.gd").work_soil(true),
		preload("res://scripts/domestic_finishes.gd").ground({},2),
		preload("res://scripts/detail_period_path_materials.gd").finish(3,4,0,true),
		preload("res://scripts/household_models.gd").surface(0),
		preload("res://scripts/domestic_facades.gd").fitting_material(),
		Early.finish(0),Early.reed(Fields,0),Roof.surface("slate",1),Roof.surface("shingle",0)]
	for m:ShaderMaterial in materials:
		check(m.get_shader_parameter("surface_fields")==Fields,m.shader.resource_path)
	check(materials[-1].get_shader_parameter("detail_grain")==1,"roof grain along shakes")
	for family:String in ["wood","period_norseTimber","period_romanStucco"]:
		var source:=StandardMaterial3D.new()
		source.albedo_texture=Paint.texture(family,2)
		Paint.apply_height(source,family,2)
		var rendered:=Paint.relief_material(source)
		check(rendered.get_shader_parameter("detail_grain")== (2 if family=="period_romanStucco" else 1),family)
	var img:=Image.create_empty(4,4,false,Image.FORMAT_RGBA8)
	Terrain.Coast.water_cells=ImageTexture.create_from_image(img)
	var maps:=Terrain.paint_textures(false,{"height":img,"normals":img,"tint":img,"attributes":img})
	check(maps.get("surface_fields")==Fields,"Terrain3D missing relief")
	if DisplayServer.get_name()!="headless":
		await optical()
	print("CLOSE_SURFACES ",checks," checks, ",failures," failures")
	quit(int(failures>0))

func optical()->void:
	# A constant undercoat isolates the response of the new layer. Keep the
	# same projected size when moving the camera beyond the fade distance.
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=1.6
	root.add_child(camera)
	var key:=DirectionalLight3D.new()
	root.add_child(key)
	var panel:=MeshInstance3D.new()
	panel.mesh=PlaneMesh.new()
	root.add_child(panel)
	var paint:=ShaderMaterial.new()
	paint.shader=preload("res://scripts/painted_surface.gdshader")
	var solid:=Image.create_empty(8,8,false,Image.FORMAT_RGBA8)
	solid.fill(Color(.6,.5,.4))
	paint.set_shader_parameter("albedo_map",ImageTexture.create_from_image(solid))
	paint.set_shader_parameter("surface_fields",Fields)
	panel.material_override=paint
	for distance:float in [1.65,18.]:
		camera.position=Vector3(0.,distance,.01)
		camera.look_at(Vector3.ZERO,Vector3.FORWARD)
		var frames:Array[Image]=[]
		for direction:float in [-1.,1.]:
			key.position=Vector3(5.*direction,3.,0.)
			key.look_at(Vector3.ZERO)
			await process_frame
			await RenderingServer.frame_post_draw
			frames.append(root.get_texture().get_image())
		var delta:=0.
		var count:=0
		for i in range(20,frames[0].get_width()-20,3):
			for j in range(20,frames[0].get_height()-20,3):
				delta+=absf(frames[0].get_pixel(i,j).get_luminance()-frames[1].get_pixel(i,j).get_luminance())
				count+=1
		delta*=255./count
		print("LIGHT_RESPONSE ",distance," m, ",delta," / 255")
		check(delta>.8 if distance<3. else delta<.55,"directional light or distance fade")
