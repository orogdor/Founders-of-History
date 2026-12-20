extends SceneTree
## Rendered regression for wall grain and the linear height channels.
## Run with a display driver at e.g. 1024x512. FOH_WALL_PROOF is optional.
const Batch=preload("res://scripts/wall_craft_batch.gd")
var failures:=0
var folder:=OS.get_environment("FOH_WALL_PROOF")

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		print("HISTORICAL_WALL_RELIEF skipped, needs a rendering device")
		quit()
		return
	run.call_deferred()

func take(label:String) -> Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var picture:=root.get_texture().get_image()
	if not folder.is_empty() and picture.save_jpg(folder.path_join(label+".jpg"),.95)!=OK:
		failures+=1
	return picture

# Correlate local changes in brightness along the horizontal axis, not
# absolute brightness which also includes patina and directional light.
func correlation(image:Image,offset:int) -> float:
	var a2:=0.
	var b2:=0.
	var ab:=0.
	for y in range(8,image.get_height()-8,3):
		for x in range(8,image.get_width()-8-offset,3):
			var a:=image.get_pixel(x+2,y).r-image.get_pixel(x-2,y).r
			var b:=image.get_pixel(x+2+offset,y).r-image.get_pixel(x-2+offset,y).r
			a2+=a*a
			b2+=b*b
			ab+=a*b
	return ab/sqrt(a2*b2) if a2*b2>.000001 else 1.

# Measure a sub-millimetre pixel footprint. Reverse the light and repeat
# with the same dye but no bump to distinguish normals from albedo.
func macro_test(name_:String,camera:Camera3D,sun:DirectionalLight3D,mat:ShaderMaterial) -> void:
	var size:=camera.size
	var rotation_before:=sun.rotation_degrees
	camera.size=.00024*root.get_texture().get_height()
	sun.rotation_degrees=Vector3(0,-62.,0.)
	var left:=await take(name_+"-left")
	sun.rotation_degrees=Vector3(0,62.,0.)
	var right:=await take(name_+"-right")
	mat.set_shader_parameter("relief_gain",0.)
	var flat:=await take(name_+"-flat")
	var response:=0.
	var baseline:=0.
	var samples:=0
	for x in range(7,right.get_width()-7,4):
		for y in range(7,right.get_height()-7,4):
			var value:=right.get_pixel(x,y).r
			response+=absf(value-left.get_pixel(x,y).r)
			baseline+=absf(value-flat.get_pixel(x,y).r)
			samples+=1
	response/=samples
	baseline/=samples
	print("WALL MACRO ",name_," reversed ",response," bump ",baseline)
	if response<.007 or baseline<.005:failures+=1
	mat.set_shader_parameter("relief_gain",1.)
	sun.rotation_degrees=rotation_before
	camera.size=size

# Two halves of a single draw. Only the half tagged as outside may
# change when the weather system sends rain to the shared shader.
func exposure_test(world:Node3D) -> void:
	var batch:=Batch.new()
	for i in 2:
		batch.interior=i==1
		var left:float=5.*(i-1)
		var uv:=PackedVector2Array([Vector2(left,0),Vector2(left+5.,0),Vector2(left+5.,3),Vector2(left,3)])
		var points:=PackedVector3Array()
		for q in uv:points.append(Vector3(q.x,q.y,0.))
		batch.face(points,uv,Vector3.BACK,Color("b5936c"),Batch.STONE)
	batch.install(world)
	var dry:=await take("both-dry")
	RenderingServer.global_shader_parameter_set(&"founders_rain",1.)
	var wet:=await take("rain-on-left")
	RenderingServer.global_shader_parameter_set(&"founders_rain",0.)
	var change:=Vector2.ZERO
	var samples:=0
	for x in range(8,dry.get_width()-8,4):
		for y in range(8,dry.get_height()-8,4):
			var delta:=absf(dry.get_pixel(x,y).r-wet.get_pixel(x,y).r)
			if x<dry.get_width()*.5-5:change.x+=delta
			elif x>dry.get_width()*.5+5:change.y+=delta
			samples+=1
	change*=2./samples
	print("WALL RAIN outside ",change.x," inside ",change.y)
	if change.x<.012 or change.y>.002:failures+=1

func run() -> void:
	var world:=Node3D.new()
	root.add_child(world)
	var camera:=Camera3D.new()
	world.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.
	camera.position=Vector3(0,1.5,4.)
	camera.current=true
	var environment:=Environment.new()
	environment.background_mode=Environment.BG_COLOR
	environment.background_color=Color("2a2519")
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color=Color("d4d8eb")
	environment.ambient_light_energy=.55
	camera.environment=environment
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-19.,-62.,0.)
	sun.light_energy=.94
	world.add_child(sun)
	RenderingServer.global_shader_parameter_set(&"founders_rain",0.)
	for kind in 3:
		var name_:String=["lime","stone","wood"][kind]
		var plate:=Node3D.new()
		world.add_child(plate)
		var batch:=Batch.new()
		var uv:=PackedVector2Array([Vector2(-5,0),Vector2(5,0),Vector2(5,3),Vector2(-5,3)])
		var points:=PackedVector3Array()
		for q in uv:points.append(Vector3(q.x,q.y,0.))
		batch.face(points,uv,Vector3.BACK,Color("b5936c"),kind)
		batch.install(plate)
		var surface:MeshInstance3D=plate.get_child(0)
		var mat:ShaderMaterial=Batch.material().duplicate()
		surface.material_override=mat
		mat.set_shader_parameter("relief_gain",0.)
		var plain:=await take(name_+"-plain")
		mat.set_shader_parameter("relief_gain",1.)
		var deep:=await take(name_+"-relief")
		var changed:=0
		var samples:=0
		for x in range(8,deep.get_width()-8,3):
			for y in range(8,deep.get_height()-8,3):
				samples+=1
				if absf(plain.get_pixel(x,y).r-deep.get_pixel(x,y).r)>1.5/255.:changed+=1
		var ratio:=float(changed)/maxi(samples,1)
		var strongest:=0.
		for offset in [.5,1.,1.5,2.]:
			var pixels:=roundi(deep.get_height()*offset*.5)
			if pixels<deep.get_width()*.84:
				strongest=maxf(strongest,absf(correlation(deep,pixels)))
		print("WALL RELIEF ",name_," changed ",ratio," peak autocorrelation ",strongest)
		if ratio<.03 or strongest>.35:failures+=1
		await macro_test(name_,camera,sun,mat)
		plate.free()
	await exposure_test(world)
	world.free()
	print("HISTORICAL_WALL_RELIEF failures ",failures)
	quit(1 if failures>0 else 0)
