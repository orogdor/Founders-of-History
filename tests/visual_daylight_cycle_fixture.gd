extends SceneTree

var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",what)

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty() and not ProjectSettings.load_resource_pack(args[0],false):quit(5);return
	var ext:=GDExtensionManager.load_extension("res://addons/terrain_3d/terrain.gdextension")
	if ext!=OK and not ClassDB.class_exists("Terrain3D"):quit(6);return
	var light_look:=load("res://scripts/landscape_lighting.gd") as GDScript
	var source:=load("res://scripts/main.gd") as GDScript
	if light_look==null or source==null or not light_look.can_instantiate() or not source.can_instantiate():quit(7);return
	var host=source.new()
	# Exercise the real world/detail controller, while avoiding UI or world generation.
	var rig:=Node3D.new();root.add_child(rig)
	var sun:=DirectionalLight3D.new();var fill:=DirectionalLight3D.new()
	rig.add_child(sun);rig.add_child(fill)
	var env:=WorldEnvironment.new();env.environment=Environment.new();rig.add_child(env)
	host.sunlight=sun;host.fill_light=fill;host.world_environment=env
	var marker:=Node3D.new();var glow:=Sprite3D.new();glow.name="VillageGlow"
	marker.add_child(glow);marker.set_meta("tile",Vector2i.ZERO)
	rig.add_child(marker);host.landmark_markers["example"]=marker

	var previous:float=light_look.visual_hour(-480.)
	var count_lit:=0
	var count_dark:=0
	var count_bright:=0
	for i in 14400:
		var elapsed:=float(i)*.1-480.
		var hour:float=light_look.visual_hour(elapsed)
		var elevation:=sin((hour-6.)*PI/12.)
		var daylight:float=light_look.daylight(elevation)
		count_lit+=int(elevation>0.)
		count_dark+=int(daylight<.00001)
		count_bright+=int(daylight>=.5)
		if i>0 and (hour<previous or hour-previous>.003):
			check(false,"solar phase advances smoothly")
			break
		previous=hour
	check(absi(count_lit-9600)<=2,"the sun is above the horizon for 16 hours")
	check(count_dark<4800,"full darkness lasts less than a third of the cycle")
	check(count_bright>2*14400/3-760,"practical daylight remains substantially longer than night")
	check(is_equal_approx(light_look.visual_hour(-240.),6.),"sunrise at 04:00")
	check(is_equal_approx(light_look.visual_hour(720.),18.),"sunset at 20:00")
	check(is_equal_approx(light_look.visual_hour(121.),light_look.visual_hour(121.+1440.)),"original simulation cycle duration")
	var next:=float(light_look.visual_hour(960.0001))
	var prior:=float(light_look.visual_hour(959.9999))
	check(absf(fposmod(next-prior,24.))<.001,"midnight stays continuous modulo a solar turn")

	host.elapsed=660.;host.game.time=660. # simulated 19:00, still visually light
	host.update_daylight();host.update_landmark_glow()
	check(host.daylight_hour()<18. and sun.light_energy>.13 and not glow.visible,"native sky and atlas lantern stay daytime at 19:00")
	check(is_equal_approx(float(host.game.time),660.),"visual read does not alter game clock")
	host.elapsed=840.;host.game.time=840.
	host.update_precipitation();host.update_landmark_glow() # 22:00
	check(host.daylight_hour()>19. and sun.light_energy<.30 and glow.visible,"native weather refresh updates sky and atlas lantern at night")
	for mode:String in ["day","evening","night"]:
		host.graphics_daylight=mode
		host.update_precipitation();host.update_landmark_glow()
		var target:=12. if mode=="day" else 17.4 if mode=="evening" else 0.
		check(is_equal_approx(host.daylight_hour(),target),"manual lighting override " + mode)
		if mode=="day":check(not glow.visible,"override Day also hides atlas lantern")
		if mode=="night":check(glow.visible,"override Night also lights atlas lantern")
	print("VISUAL_DAYLIGHT_CYCLE checks=",checks," failures=",failures," sun_minutes=",count_lit/600.," full_dark_minutes=",count_dark/600.," daylight_half_strength_minutes=",count_bright/600.)
	# This isolated controller never enters the tree to release its map nodes.
	for feature in [host.fantasy_sites,host.mythic_world]:host.add_child(feature)
	host.free();rig.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
