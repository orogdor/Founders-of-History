extends SceneTree
## Render home construction cards with the in-game plan geometry.
## godot --rendering-method gl_compatibility -s tools/envelope/render_cards.gd
const Period=preload("res://scripts/house_period_styles.gd")
const Model=preload("res://scripts/house_plan_model.gd")
const Cards = preload("res://scripts/envelope_cards.gd")
const Catalog = Cards.CATALOG
const WIDTH := Cards.SIDE*2
var stage:SubViewport
var camera:Camera3D

func _initialize() -> void:
	render.call_deferred()

static func sample(group:String,style:String) -> Dictionary:
	var wall := style
	var age := 1
	var cover := "earth"
	var holes := []
	var form := "none"
	if group=="wallStyle":
		for era in range(7):
			if style in Period.WALLS[era]+Catalog.data.ERA_WALLS[era]:
				age = maxi(1,era)
				break
	elif group=="roofMat":
		cover = style
		age = 1 if style in ["earth","aegeanSlab"] else 2 if style in ["romanTile","tile"] else 5 if style in ["corrugation","khakiCanvas"] else 6 if style in ["membrane","darkCladding","metalTrim"] else 3
		wall = ["","mudbrick","romanStucco","norseTimber","","millBrick","boardConcrete"][age]
		form = "terrace" if style=="membrane" else "earthenShed" if age==1 else "gable"
	else:
		for entry in Catalog.data.DOOR_STYLES+Catalog.data.WINDOW_STYLES+[["workBay","",2]]:
			if style==entry[0]:age = maxi(1,int(entry[2]))
		if style=="arched":age=3
		wall = ["","aegeanPlaster","romanStucco","medievalMasonry","portBrick","millBrick","boardConcrete"][age]
		if style in ["hide","wattle","timberLintel","hole"]:wall="mudbrick"
		if style=="mycenaean":wall="cyclopean"
		holes.append({"type":group,"style":style,"point":{"x":480,"y":400},"group":"outer"})
	var rect := {"type":"rect","a":{"x":373,"y":251},"b":{"x":587,"y":400}}
	var plan := {"id":"house@"+str(age),"periodStyle":age,"rooms":[rect],"build":"wall",
		"roofMat":cover,"roofForm":form,"wallScale":140 if age==1 else 126,
		"inner":[],"wallStyle":wall,"wallRuns":[],"wallFinishes":[],"openings":holes,
		"fences":[],"items":[],"base":"none","porch":"none"}
	if style=="timberLintel" or (age==1 and group=="roofMat"):plan.periodOrnament="aegeanHousehold"
	return plan

func render() -> void:
	var options := OS.get_cmdline_user_args()
	var output := options[0] if options.size() else Cards.ATLAS
	setup()
	var keys := Cards.keys()
	var result := Image.create_empty(Cards.SIDE*Cards.COLUMNS,Cards.SIDE*ceili(keys.size()/float(Cards.COLUMNS)),false,Image.FORMAT_RGBA8)
	for i in keys.size():
		var pair:PackedStringArray = keys[i].split("-")
		var group := pair[0]
		var design := sample(group,pair[1])
		var model := Model.new()
		stage.add_child(model)
		model.rebuild(design,0)
		Model.PaintedMaterials.apply_relief(model)
		var focus := Vector3(.0,1.14,0.)
		var offset := Vector3(3.3,2.4,6.6)
		camera.size=4.18
		if group=="roofMat":
			focus.y=2.24
			offset=Vector3(3.7,7.,5.6)
			camera.size=5.1
		else:
			for item in model.find_children("*","MeshInstance3D",true,false):
				if item.has_meta("house_roof") or "Roof" in item.name:item.hide()
			if group=="door" or group=="window":
				var mid := model.local(Vector2(480,400))
				# A dark interior keeps frames legible at 55 px, even
				# where sunlight would hit the opposite wall in a room.
				var shade := MeshInstance3D.new()
				var board := BoxMesh.new()
				board.size=Vector3(2.9,2.1,.04)
				var interior := StandardMaterial3D.new()
				interior.albedo_color=Color("372822")
				interior.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
				board.material=interior
				shade.mesh=board
				shade.position=mid+Vector3(0,1.05,-.28)
				model.add_child(shade)
				var door := group=="door"
				focus=mid+Vector3(0,.965 if door else 1.024,.28 if door else 0.)
				offset=Vector3(1.74,1.05,6.6) if door else Vector3(.6,.64,6.6)
				camera.size=2.25 if door else 2.45 if pair[1]=="pictureWindow" else 1.55
		camera.position=focus+offset
		camera.look_at(focus)
		camera.force_update_transform()
		await process_frame
		await RenderingServer.frame_post_draw
		var art := stage.get_texture().get_image()
		art.convert(Image.FORMAT_RGBA8)
		art.resize(Cards.SIDE,Cards.SIDE,Image.INTERPOLATE_LANCZOS)
		art.fix_alpha_edges()
		result.blit_rect(art,Rect2i(Vector2i.ZERO,art.get_size()),Cards.cell(i).position)
		model.free()
		print(i," ",keys[i])
	var status:=result.save_png(output)
	Model.clear_cache()
	stage.free()
	await process_frame
	quit(0 if status==OK else 1)

func setup() -> void:
	stage=SubViewport.new()
	stage.size=Vector2i(WIDTH,WIDTH)
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	stage.own_world_3d=true
	stage.transparent_bg=true
	root.add_child(stage)
	var world:=WorldEnvironment.new()
	var environment:=Environment.new()
	environment.background_mode=Environment.BG_COLOR
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color=Color("e8d8ca")
	environment.ambient_light_energy=0.56
	world.environment=environment
	stage.add_child(world)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-42,-39,0)
	sun.light_color=Color("fff2d9")
	sun.light_energy=0.72
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=70
	stage.add_child(sun)
	var fill:=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-31,115,0)
	fill.light_color=Color("ccddeb")
	fill.light_energy=0.18
	stage.add_child(fill)
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.current=true
	stage.add_child(camera)
