extends SceneTree

const Grid = preload("res://scripts/campaign_grid.gd")
const VisualRiver = preload("res://scripts/visual_river.gd")
const GroundCover = preload("res://scripts/detail_ground_cover.gd")
const Lights = preload("res://scripts/detail_lights.gd")
const View = preload("res://scripts/detail_view.gd")
const ForestFill = preload("res://scripts/detail_forest_fill.gd")

class TileHost extends Node:
	var game: Dictionary
	var detail_root: Node
	var detail_loading_initial:=true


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
	check_local_lights()
	await check_canopy()
	# The standalone fixture does not have Main's normal shutdown hook.
	preload("res://scripts/detail_ground_material.gd").finish_requests()
	print("DETAIL_LANDSCAPE_DENSITY_OK")
	quit()

func check_local_lights() -> void:
	var host := TileHost.new()
	root.add_child(host)
	var hall := {"type":"hall","ready":true,"hp":100,"x":1.0,"z":0.0}
	var home := {"type":"house","ready":true,"hp":100,"x":18.0,"z":8.0}
	var district := {"id":7,"team":0,"c":8,"r":7,"districtOf":7,"economy":{"buildings":[]}}
	var main := {"id":7,"team":0,"c":7,"r":7,"economy":{"buildings":[hall,home]},"districts":{"8:7":district}}
	host.game={"time":850.0,"ages":[0],"cities":[main]}
	var coast := PackedVector4Array()
	coast.resize(17*17)
	coast.fill(Vector4(0,0,-0.5,0))
	var height: Array=[]
	height.resize(81)
	height.fill(4.0)
	var lights := Lights.new()
	host.add_child(lights)
	lights.setup(host,7,Vector2i(8,7),height,coast)
	assert(is_same(lights.context(host.game),district),"Districts must use their exact coordinate despite sharing the capital's ID")
	lights._process(1.0)
	assert(lights.get_child_count()==0,"Empty district must not inherit capital torches")
	district.economy.buildings=[home]
	lights._process(1.0)
	assert(lights.get_child_count()==0,"Land fixtures must not float above the sea")
	lights.visual_heights=PackedVector4Array()
	lights.stamp=""
	lights._process(1.0)
	assert(lights.get_child_count()==1,"A real district can light its own home")
	var local_lamp: Node3D=lights.get_child(0)
	assert(absf(local_lamp.position.x-float(home.x))<3.0,"The light belongs at the district doorway")
	district.economy.buildings=[]
	lights._process(1.0)
	assert(lights.get_child_count()==0,"A removed building's fixtures disappear immediately")
	var view:=View.new()
	host.add_child(view)
	view.tree_cell=Vector2i(8,7);view.heights=height
	view.add_village_life(host,"city:7",0,true)
	assert(view.village_life==null,"Districts must not spawn fictional residents")
	host.free()

func visible_tree_count(view: Node3D) -> int:
	var count:=0
	for node: MultiMeshInstance3D in view.tree_instances.values():
		count+=node.multimesh.visible_instance_count
	return count

func check_canopy() -> void:
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(0,100,100)
	camera.current=true
	var host:=TileHost.new()
	root.add_child(host)
	var survey:=[{"type":"hall","virtual":true,"x":0.0,"z":0.0,"hp":1200.}]
	var district:={"c":10,"r":10,"districtOf":2,"economy":{"buildings":survey}}
	host.game={"cities":[{"id":2,"c":12,"r":10,"districts":{"10:10":district}}]}
	var view := View.new()
	host.detail_root=view
	host.add_child(view)
	view.set_meta("detail_context","city:2.0")
	view.heights.resize(81)
	view.heights.fill(12.0)
	view.tree_cell=Vector2i(10,10)
	view.tree_seed=1337
	view.tree_biome="forest"
	for i in 12:
		view.resources.append({"id":i,"kind":"tree","x":float(i%4)*19-39,"z":float(i/4)*24-23,"amount":32.})
	for resource: Dictionary in view.resources:view.register_tree(resource)
	# Generated shores reserve submerged tree IDs but initially draw only dry trees.
	view.resources.append({"id":12,"kind":"tree","x":-90.,"z":80.,"amount":32.,"removed":true,"cleared":true})
	view.sync_tree_instances(100.0,survey)
	var reference := ForestFill.new()
	reference.setup(view.tree_cell,view.tree_seed,true,view.resources,view.heights,[])
	while not reference.done:reference.step(256)
	assert(not reference.rows.is_empty(),"Fixture should generate real extra forest trees")
	view.start_forest_fill()
	var started:=Time.get_ticks_msec()
	while not view.initial_trees_ready() and Time.get_ticks_msec()-started<3500:
		assert(visible_tree_count(view)==0,"A partial canopy must not be uploaded before the forest layout is ready")
		await process_frame
	assert(view.initial_trees_ready(),"The background canopy must complete")
	assert(view.fill_trees.size()==reference.rows.size(),"Background generation preserves the deterministic canopy")
	var first_count:=visible_tree_count(view)
	assert(first_count>view.resources.size(),"The first visible canopy contains primary and decorative trees")
	for i in 5:await process_frame
	assert(visible_tree_count(view)==first_count,"Additional trees must not jump in after the first canopy")
	print("DETAIL_CANOPY_BATCH ",first_count," trees, ",Time.get_ticks_msec()-started," ms including observation")
	# Jump out over two sea cells and return with newly loaded resource
	# dictionaries. The first draw must match, even with a refresh pending.
	var returning:=View.new()
	returning.heights=view.heights.duplicate()
	returning.tree_cell=view.tree_cell
	returning.tree_seed=view.tree_seed
	returning.tree_biome=view.tree_biome
	returning.resources=view.resources.duplicate(true)
	# The first active economy tick removes the remaining placeholder timber
	# from already cleared shore slots. The actual living forest is unchanged.
	returning.resources.back().amount=0.
	var after_tick:=ForestFill.new()
	after_tick.setup(view.tree_cell,view.tree_seed,true,returning.resources,view.heights,[])
	while not after_tick.done:after_tick.step(256)
	assert(after_tick.rows==reference.rows,"Cleared shore slots must never start owning filler trees after an economy tick")
	returning.set_meta("detail_context","city:2.0")
	host.detail_root=returning
	host.add_child(returning)
	view.free()
	for item:Dictionary in returning.resources:returning.register_tree(item)
	host.game.roadRevision=1
	assert(not ForestFill.restore(returning,host),"A new road invalidates cached foliage")
	host.game.roadRevision=0
	survey.append({"type":"house","x":0.,"z":0.,"hp":300.})
	assert(not ForestFill.restore(returning,host),"A physical building replaces empty district woodland")
	survey.pop_back()
	returning.resources[0].removed=true
	assert(not ForestFill.restore(returning,host),"Never bring a felled tree back on a tile revisit")
	returning.resources[0].removed=false
	returning.start_forest_fill()
	assert(returning.restored_canopy and returning.forest_task==-1,"Reuse an unchanged wood without another worker")
	returning.refresh_resources(returning.resources,101.,[],true)
	returning._process(.01)
	assert(returning.initial_trees_ready() and visible_tree_count(returning)==first_count,"Return with the entire canopy on the first frame")
	var trunk:=Vector2(returning.resources[0].x,returning.resources[0].z)
	assert(returning.trunk_blocks(trunk+Vector2.RIGHT*2.,trunk),"The restored forest still blocks movement through a trunk")
	var branch:Dictionary=returning.fill_trees[0]
	assert(is_same(branch.owner,returning.resources[int(branch.owner.id)]),"Canopy follows the current resource, never the retired scene")
	branch.owner.removed=true
	returning.sync_removed_resources(returning.resources,102.)
	returning.update_tree_lods(camera)
	assert(visible_tree_count(returning)<first_count,"Felling still clears trunks and companion trees after return")
	# In a built district the old layout is unsafe to reuse. A crossing
	# without a loading screen still shows real trees during the first round.
	var changed:=View.new()
	changed.heights=returning.heights
	changed.resources=returning.resources
	changed.tree_cell=returning.tree_cell
	changed.tree_biome=returning.tree_biome
	changed.tree_seed=returning.tree_seed
	changed.set_meta("detail_context","city:2.0")
	host.detail_root=changed
	host.detail_loading_initial=false
	host.add_child(changed)
	survey.append({"type":"house","x":0.,"z":0.,"hp":300.})
	changed.start_forest_fill()
	changed.keep_resources(changed.resources,103.,survey,0)
	changed.refresh_resources(changed.resources,103.,survey,true)
	changed._process(.01)
	assert(not changed.restored_canopy and not changed.initial_trees_ready(),"Live clearance must still finish after a crossing")
	assert(visible_tree_count(changed)>0,"The changed landscape cannot lose every tree while the filler is rebuilt")
	assert(changed.tree_transforms[changed.tree_groups[branch.owner.id]][changed.tree_indices[branch.owner.id]].basis.get_scale().is_zero_approx(),"Freshly cut trees stay gone")
	host.free()
	camera.free()
