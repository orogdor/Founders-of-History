extends SceneTree

const Grid = preload("res://scripts/campaign_grid.gd")
const VisualRiver = preload("res://scripts/visual_river.gd")
const GroundCover = preload("res://scripts/detail_ground_cover.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var source := PackedFloat32Array()
	source.resize(Grid.COLS * Grid.ROWS)
	source.fill(14.0)
	var cells: Array = []
	cells.resize(source.size())
	cells.fill({"land":true,"mountain":false})
	var tile := VisualRiver.color_heights(cells,source,34,29,1337,{})
	var east := VisualRiver.color_heights(cells,source,35,29,1337,{})
	var greatest := -INF
	var smallest := INF
	for vertex in tile:
		greatest = maxf(greatest,vertex.z)
		smallest = minf(smallest,vertex.z)
	assert(greatest-smallest > 0.5, "Lowland detail terrain should contain visible relief")
	for row in 17:
		assert(is_equal_approx(tile[row*17+16].z,east[row*17].z), "Relief must match across streamed tile edges")
	assert(is_zero_approx(VisualRiver.detail_relief(5,10,0.1,{},1337)))
	assert(is_zero_approx(VisualRiver.detail_relief(5,10,5.0,{"distance":3.0,"width":5.0},1337)))

	var base: Array = []
	base.resize(81)
	base.fill(4.0)
	var cover := GroundCover.new()
	root.add_child(cover)
	cover.setup(34,29,"grassland",base,[],0.2,tile,[],1337)
	for step in 32:
		cover._process(0.0)
	var found := false
	for batch: Dictionary in cover.jobs:
		if batch.name!="boulder" or batch.points.is_empty():continue
		var staged: Transform3D = batch.transforms[0]
		var point: Vector2 = batch.points[0]
		var radius: float = batch.radii[0]
		var multi: MultiMesh = batch.multi
		cover.set_areas([{"x":point.x+radius+0.1,"z":point.y,"rx":radius/2.0+0.1,"rz":1.0}])
		assert(not cover.blocked(point) and cover.blocked(point,radius), "The boulder footprint must clear the building edge")
		if DisplayServer.get_name() != "headless":
			assert(multi.get_instance_transform(0).basis.get_scale() == Vector3.ZERO)
		cover.set_areas([])
		assert(not cover.blocked(point,radius), "Removing a blocker should reopen the original scenery site")
		if DisplayServer.get_name() != "headless":
			assert(multi.get_instance_transform(0).is_equal_approx(staged))
		found = true
		break
	assert(found, "The fixture should contain decorative boulders")
	cover.free()
	print("DETAIL_LANDSCAPE_DENSITY_OK")
	quit()
