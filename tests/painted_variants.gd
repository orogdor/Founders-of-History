extends SceneTree

const Painted = preload("res://scripts/painted_building_materials.gd")
const Relief = preload("res://scripts/hd_texture_relief.gd")
const Detail = preload("res://scripts/detail_view.gd")
const FloorPlan = preload("res://scripts/house_plan_model.gd")
const Designs = preload("res://data/house_default_designs.json")
const WorldModels = preload("res://scripts/world_city_layout.gd")
const FAMILIES := ["meadow", "reed", "wood", "stone", "plaster", "tile", "forest", "soil", "earth", "weave", "sand", "bark", "foliage", "water", "brick", "linen", "hide", "metal"]


func _initialize() -> void:
	# The shells of the later periods and of --classic-houses; the houses up to
	# the Middle Ages have their own test, heritage_houses.gd.
	preload("res://scripts/heritage_types.gd").active=false
	run.call_deferred()


func run() -> void:
	var scale:=2 if Relief.baked() else 1
	for material: String in FAMILIES:
		var paths: Dictionary = {}
		for index in Painted.VARIANTS:
			var color := Painted.texture(material, index)
			var height := Painted.texture(material, index, true)
			assert(color != null and height != null)
			assert(color.get_size() == height.get_size() and color.get_width() == 384*scale)
			paths[color.resource_path] = true
			paths[height.resource_path] = true
		assert(paths.size() == 16)
	assert(Painted.atlas(Painted.MEADOW).get_size() == Vector2(1664,832)*scale)
	assert(Painted.atlas(Painted.REED).get_size() == Vector2(1664,832)*scale)
	for family in [Painted.FOREST, Painted.SOIL, Painted.STONE, Painted.SAND, Painted.BARK, Painted.FOLIAGE, Painted.WATER]:
		assert(Painted.atlas(family).get_size() == Vector2(1664,832)*scale)

	var designer := FloorPlan.new()
	designer.texture_variant = 6
	var brick := designer.material_for("brick")
	assert(brick.albedo_texture == Painted.texture("designer_proc-brick",6))
	assert(brick.heightmap_enabled and brick.heightmap_texture == Painted.texture("designer_proc-brick",6,true))
	assert(brick.normal_enabled and brick.normal_texture != null)
	var floor_image:=designer.material_for("floor").albedo_texture.get_image()
	if floor_image.is_compressed():assert(floor_image.decompress()==OK)
	assert(floor_image.detect_alpha() == Image.ALPHA_NONE)
	designer.free()

	var stock_mesh := MeshInstance3D.new()
	stock_mesh.mesh = BoxMesh.new()
	var original := StandardMaterial3D.new()
	var source: String = Painted.STOCK_SOURCES.data["257ea35e"]
	original.albedo_texture = load("res://assets/buildings/" + source)
	stock_mesh.set_surface_override_material(0,original)
	Painted.apply_stock(stock_mesh,4)
	var varied := stock_mesh.get_active_material(0) as BaseMaterial3D
	assert(varied.albedo_texture == Painted.texture("stock_257ea35e",4))
	assert(varied.heightmap_texture == Painted.texture("stock_257ea35e",4,true))
	stock_mesh.free()

	var tile := Vector2i(82,109)
	var variants: Dictionary = {}
	for x in range(-30,31,2):
		var place := Vector2(x,7)
		variants[Painted.variant_at(tile,place,"hunter")] = true
	assert(variants.size() == Painted.VARIANTS)
	var edge := Painted.variant_at(tile,Vector2(112.5,3),"hunter")
	assert(edge == Painted.variant_at(tile+Vector2i(1,0),Vector2(-112.5,3),"hunter"))

	var detail := Detail.new()
	root.add_child(detail)
	var house := detail.create_designed_building("house",0,{},1,3)
	var roof_found := false
	var reed_shader := FloorPlan.ReedShader if OS.get_cmdline_user_args().has("--classic-homes") else FloorPlan.EarlyKit.Straw
	# Editable thatch uses the reed-specific shader, with its height field
	# packed into alpha. Require the exact variant on the actual roof.
	var roof_reed := Painted.texture(Painted.REED,3)
	var packing := roof_reed.get_image()
	var reference := Painted.texture(Painted.REED,3,true).get_image()
	# The HD build stores both in block-compressed formats, each with its own
	# rounding per pixel. There the relief must agree on average.
	var lossy:=packing.is_compressed() or reference.is_compressed()
	if packing.is_compressed():assert(packing.decompress()==OK)
	if reference.is_compressed():assert(reference.decompress()==OK)
	var difference:=0.0
	var samples:=0
	var low:=1.0
	var high:=0.0
	for y in range(0,packing.get_height(),11):
		for x in range(0,packing.get_width(),11):
			var height:=packing.get_pixel(x,y).a
			var error:=absf(height-reference.get_pixel(x,y).r)
			assert(lossy or error<0.005,"Thatch alpha must encode the relief map")
			difference+=error
			samples+=1
			low=minf(height,low)
			high=maxf(height,high)
	assert(difference/samples<0.025,"Thatch alpha must encode the relief map")
	assert(high-low>0.20,"A flat height field cannot produce reed relief")
	for roof: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		for slot in roof.mesh.get_surface_count():
			var material := roof.get_active_material(slot) as ShaderMaterial
			if material != null and material.shader == reed_shader:
				if reed_shader==FloorPlan.EarlyKit.Straw:assert(material.get_shader_parameter("craft")==FloorPlan.EarlyKit.Atlas)
				assert(material.get_shader_parameter("painted_reed")==roof_reed)
				roof_found = true
	assert(roof_found, "The retextured stone-age dwelling needs visible reed relief")

	var bronze := preload("res://scripts/bronze_home_materials.gd").get_finish("rubble",5)
	var iron := preload("res://scripts/iron_age_materials.gd").get_finish("tile",2)
	assert(bronze.albedo_texture == Painted.texture(Painted.STONE,5))
	assert(iron.heightmap_texture == Painted.texture(Painted.TILE,2,true))
	for variant in Painted.VARIANTS:
		var lime := preload("res://scripts/iron_age_materials.gd").get_finish("lime",variant)
		assert(lime.albedo_texture == Painted.texture("period_romanStucco",variant))
		assert(lime.heightmap_texture == Painted.texture("period_romanStucco",variant,true))
		var plaster := Painted.texture(Painted.PLASTER,variant).get_image()
		if plaster.is_compressed():assert(plaster.decompress()==OK)
		for y in range(0,plaster.get_height(),11):
			for x in range(0,plaster.get_width(),11):
				assert(plaster.get_pixel(x,y).r > 0.26, "Packed height must preserve plaster pigment even in the deepest pores")
	house.free()

	var custom := FloorPlan.from_design(Designs.data.hunter,5)
	var custom_roof := custom.find_child("RoofDeck",true,false) as MeshInstance3D
	assert(custom_roof.get_active_material(0).get_shader_parameter("painted_reed") == Painted.texture(Painted.REED,5))
	custom.free()
	FloorPlan.clear_cache()

	var buildings := [{"type":"house","x":3.0,"z":4.0,"hp":100,"ready":true}]
	var town := WorldModels.build(buildings,Vector3.ZERO,func(_point):return 0.0,tile)
	var batch := town.get_child(0).multimesh as MultiMesh
	assert(batch.use_custom_data)
	if DisplayServer.get_name() != "headless":
		assert(roundi(batch.get_instance_custom_data(0).r*7.0) == Painted.variant_at(tile,Vector2(3,4),"house"))
	town.free()
	detail.queue_free()
	print("PAINTED_VARIANTS_OK ",FAMILIES.size()*Painted.VARIANTS)
	quit()
