extends SceneTree
# Real render path, no editor required.
# godot --rendering-method gl_compatibility -s tests/weather_render.gd
const Precipitation=preload("res://scripts/weather_precipitation.gd")
var rain:=Precipitation.new()
var camera:=Camera3D.new()
var failures:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,message:String)->void:
	if not ok:
		failures+=1
		push_error(message)

func frame(clock:float,amount:float,snow:float)->Image:
	rain.apply_sample({"clock":clock,"amount":amount,"snow":snow,"cover":0.},camera,true)
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func coverage(img:Image,clear:Image)->int:
	var sides:=[0,0,0]
	for y in range(0,img.get_height(),2):
		for x in range(0,img.get_width(),2):
			if img.get_pixel(x,y).b>clear.get_pixel(x,y).b+.04:
				sides[mini(2,x*3/img.get_width())]+=1
	for pixels:int in sides:check(pixels>12,"Missing precipitation across the view "+str(sides))
	return sides[0]+sides[1]+sides[2]

func run()->void:
	if DisplayServer.get_name()=="headless":
		printerr("This test needs a rendering driver.")
		quit(2)
		return
	root.size=Vector2i(832,520)
	var sky:=Environment.new()
	sky.background_mode=Environment.BG_COLOR
	sky.background_color=Color("283542")
	camera.environment=sky
	camera.fov=43.
	root.add_child(camera)
	root.add_child(rain)
	var original_mesh:=rain.mesh
	await process_frame
	for distance:float in [18.,148.]:
		camera.position=Vector3(144,234,240).normalized()*distance
		camera.look_at(Vector3.ZERO)
		var clear:=await frame(15124.,0.,0.)
		var drops:=await frame(15124.,1.,0.)
		var count:=coverage(drops,clear)
		var drizzle:=await frame(15124.,.25,0.)
		check(coverage(drizzle,clear)<count,"Drizzle should be lighter than a downpour")
		var paused:=await frame(15124.,1.,0.)
		check(paused.get_data()==drops.get_data(),"Rain changes on pause")
		var moved:=await frame(15124.1,1.,0.)
		check(moved.get_data()!=drops.get_data(),"Rain does not fall")
		rain.material.set_shader_parameter("daylight",0.)
		var night:=await frame(15124.,1.,0.)
		check(coverage(night,clear)<count,"Night rain should not glow like daylight")
		rain.material.set_shader_parameter("daylight",1.)
		var sleet:=await frame(15124.,1.,.5)
		var flakes:=await frame(15124.,1.,1.)
		var flakes_count:=coverage(flakes,clear)
		var frozen:=await frame(15124.,1.,1.)
		check(frozen.get_data()==flakes.get_data(),"Snow changes on pause")
		var drifting:=await frame(15124.2,1.,1.)
		check(drifting.get_data()!=flakes.get_data(),"Snow does not fall")
		check(sleet.get_data()!=drops.get_data() and sleet.get_data()!=flakes.get_data(),"Sleet is missing")
		check(count>100 and flakes_count>100,"Precipitation too sparse")
		check(count<13000 and flakes_count<13000,"Precipitation obscures scene")
		var stopped:=await frame(15124.,0.,0.)
		check(stopped.get_data()==clear.get_data(),"Particles persist after a storm")
		print("WEATHER_PIXELS ",distance," rain ",count," snow ",flakes_count)
	check(original_mesh==rain.mesh and rain.mesh.get_surface_count()==1,"Weather must keep one mesh")
	rain.free()
	camera.free()
	print("WEATHER_RENDER ",failures," failures")
	quit(1 if failures>0 else 0)
