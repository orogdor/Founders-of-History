extends SceneTree
## Rätsepa maja (tailor) mudel igal ajastul + reeglid ja kulud.
## Käivita: godot --path . --resolution 1600x900 -s tests/tailor_house.gd -- <pilt.png>
const Detail=preload("res://scripts/detail_view.gd")
const Rules=preload("res://data/build_rules.json")
const Economy=preload("res://data/economy.json")
const Labor=preload("res://scripts/labor_allocation.gd")
const Period=preload("res://scripts/house_period_styles.gd")
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var out:=OS.get_cmdline_user_args()[0]
	assert(Economy.data.buildings.has("tailor") and int(Rules.data.age.tailor)==0)
	assert("tailor" in Labor.IMPLEMENTED)
	var w:=Node3D.new();root.add_child(w)
	var env:=WorldEnvironment.new();var e:=Environment.new();e.background_mode=Environment.BG_COLOR;e.background_color=Color(0.55,0.62,0.7)
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("b8c2cc");e.ambient_light_energy=0.6;e.tonemap_mode=Environment.TONE_MAPPER_ACES;env.environment=e;w.add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-45,35,0);sun.shadow_enabled=true;w.add_child(sun)
	var view:=Detail.new();root.add_child(view)
	var ages:=[0,1,2,3]
	for i in ages.size():
		var id:=Period.designer_id("tailor",ages[i])
		assert(id!="","tailor kujundus ajastul %d" % ages[i])
		var b:=view.create_designed_building("tailor",ages[i])
		assert(b!=null,"tailor mudel ajastul %d" % ages[i])
		if b.get_parent()!=null:b.get_parent().remove_child(b)
		w.add_child(b);b.position=Vector3((i-1.5)*11.0,0,0)
		print("ajastu ",ages[i]," kujundus ",id)
	var cam:=Camera3D.new();cam.fov=40;w.add_child(cam);cam.position=Vector3(0,16,34);cam.look_at(Vector3(0,1,0))
	for f in 8:await process_frame
	var saved:=root.get_texture().get_image().save_png(out)
	# Drop all rendered models before the graphics backend shuts down.
	w.free()
	view.free()
	Detail.finish_asset_requests()
	Detail.HousePlanModel.clear_cache()
	await process_frame
	if saved!=OK:
		push_error(error_string(saved))
		quit(1)
		return
	print("TAILOR_HOUSE_OK ",out)
	quit()
