extends SceneTree
func _initialize() -> void:run.call_deferred()
func run() -> void:
	var output:=OS.get_environment("FOH_MYTHIC_QA")
	if output.is_empty():output=ProjectSettings.globalize_path("user://mythic-previews")
	DirAccess.make_dir_recursive_absolute(output)
	root.size=Vector2i(640,720)
	var args:=OS.get_cmdline_user_args()
	var stage:=Node3D.new();root.add_child(stage)
	var env:=WorldEnvironment.new();var settings:=Environment.new()
	settings.background_mode=Environment.BG_COLOR;settings.background_color=Color("1b2b36")
	settings.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;settings.ambient_light_color=Color("dfebe9");settings.ambient_light_energy=.7
	env.environment=settings;stage.add_child(env)
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-38,-40,0);light.light_energy=1.5;stage.add_child(light)
	var fill:=DirectionalLight3D.new();fill.rotation_degrees=Vector3(-20,130,0);fill.light_energy=.45;fill.light_color=Color("c3d6e5");stage.add_child(fill)
	var camera:=Camera3D.new();stage.add_child(camera);camera.current=true;camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	for key: String in args:
		var doc:=GLTFDocument.new();var state:=GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path("res://assets/mythic/models/"+key+".glb"),state)!=OK:quit(1);return
		var model:=doc.generate_scene(state);stage.add_child(model)
		var aabb:=AABB();var first:=true
		for node in model.find_children("*","MeshInstance3D",true,false):
			var box: AABB=node.global_transform*node.get_aabb()
			aabb=box if first else aabb.merge(box);first=false
		var center:=aabb.get_center();var height:=aabb.size.y
		camera.position=center+Vector3(height*.8,height*.3,height*1.6);camera.look_at(center)
		camera.size=maxf(height*1.25,maxf(aabb.size.x,aabb.size.z)*1.12*720./640.)
		var player: AnimationPlayer=model.find_child("AnimationPlayer",true,false)
		for clip: String in ["idle","walk","attack","fly"]:
			if not player or not player.has_animation(clip):continue
			player.play(clip);player.seek(.35,true);player.pause()
			for i in 4:await process_frame
			await RenderingServer.frame_post_draw
			var photo:=root.get_texture().get_image()
			photo.save_png(output+"/"+key+"-"+clip+".png")
			if clip=="idle":
				photo.resize(320,360,Image.INTERPOLATE_LANCZOS)
				photo.save_png("res://assets/mythic/portraits/"+key+".png")
		print("PORTRAIT_OK ",key," ",aabb)
		model.queue_free();await process_frame
	quit()
