extends SceneTree
## godot --path . -s tools/beasts/trellis_references.gd -- OUT_DIR [species ...]
## Render single subjects from the live game assets. These are inputs, not generated meshes.
const Beasts=preload("res://scripts/beasts.gd")
const Atlas=preload("res://scripts/atlas_fauna.gd")
const Coast=preload("res://scripts/habitat_fauna.gd")
const COASTAL:=["gull","partridge","partridge_rest","heron","heron_bank","otter","seal","kelpie","mire_turtle"]
const SIZE:=1024
func _initialize()->void:run.call_deferred()

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():
		quit(2)
		return
	var folder:=args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var names:=args.slice(1)
	if names.is_empty():
		for path in DirAccess.get_files_at("res://assets/beasts"):
			if path.ends_with(".scn"):names.append(path.get_basename())
		for species:String in Atlas.BODY:
			var file:=species.replace(" ","_")
			if file not in names and file not in COASTAL:names.append(file)
		names.append_array(COASTAL)
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(SIZE,SIZE)
	viewport.transparent_bg=true
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d=Viewport.MSAA_4X
	root.add_child(viewport)
	var cam:=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	viewport.add_child(cam)
	var env:=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("f7faff")
	env.ambient_light_energy=.64
	cam.environment=env
	for degrees in [Vector3(-44,28,0),Vector3(-22,-139,0)]:
		var sun:=DirectionalLight3D.new()
		sun.rotation_degrees=degrees
		sun.light_energy=1.13 if degrees.y>0 else .60
		viewport.add_child(sun)
	var records:=[]
	for id in names:
		var rigged:=Beasts.has(id)
		var coastal:=id in COASTAL
		var pet:=Coast.species(id) if coastal else Atlas.model(id.replace("_"," "),0)
		if coastal:
			pet.rotation.y=-PI*.5
			Coast.pose(pet,0.,0.)
		elif rigged:
			pet.scale=Vector3.ONE
			var player:AnimationPlayer=pet.get_node("AnimationPlayer")
			player.stop()
		viewport.add_child(pet)
		var bounds:=AABB()
		for mesh:MeshInstance3D in pet.find_children("*","MeshInstance3D",true,false):
			if rigged and mesh.name not in ["Near","Fur"]:
				mesh.hide()
				continue
			mesh.visibility_range_begin=0.
			mesh.visibility_range_end=0.
			var box:=mesh.global_transform*mesh.get_aabb()
			bounds=bounds.merge(box) if bounds.has_surface() else box
		var middle:=bounds.get_center()
		var dir:=Vector3(.88,.24,.55).normalized()
		cam.position=middle+dir*14.
		cam.look_at(middle)
		cam.size=bounds.size.length()*1.20
		# Refine framing on the projected silhouette (fur, antlers and tails).
		var frame:Image
		for pass_index in 3:
			await process_frame
			await RenderingServer.frame_post_draw
			frame=viewport.get_texture().get_image()
			var used:=frame.get_used_rect()
			if used.size==Vector2i.ZERO:break
			if pass_index==2:break
			var shift:=Vector2(used.get_center())/SIZE-Vector2.ONE*.5
			cam.position+=cam.basis*Vector3(shift.x,-shift.y,0.)*cam.size
			cam.size*=float(maxi(used.size.x,used.size.y))/(.84*SIZE)
		var rect:=frame.get_used_rect()
		if not Rect2i(16,16,SIZE-32,SIZE-32).encloses(rect) or maxi(rect.size.x,rect.size.y)<SIZE*.66:
			push_error("Check silhouette: "+id+" "+str(rect))
		else:
			var error:=frame.save_png(folder.path_join(id+".png"))
			if error!=OK:
				quit(1)
				return
			records.append({"id":id,"rigged":rigged,"source_size_m":[bounds.size.x,bounds.size.y,bounds.size.z],"image":id+".png","coverage_px":[rect.size.x,rect.size.y]})
		pet.free()
	var manifest:=FileAccess.open(folder.path_join("references.json"),FileAccess.WRITE)
	manifest.store_string(JSON.stringify(records,"  "))
	manifest.close()
	print("TRELLIS references: ",records.size(),"/",names.size())
	quit(0 if records.size()==names.size() else 1)
