extends SceneTree

const Period = preload("res://scripts/house_period_styles.gd")
const Plan = preload("res://scripts/house_plan_geometry.gd")
const Edit = preload("res://scripts/house_plan_edit.gd")
const EditorPanel = preload("res://scripts/house_plan_panel.gd")
const Model = preload("res://scripts/house_plan_model.gd")
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)

func item_count(design: Dictionary, kind: String) -> int:
	return design.items.filter(func(item): return item.type == kind).size()

func run() -> void:
	var count := 0
	for id: String in Period.Catalogue.data.catalog:
		if Period.age_of(id) != 2:
			continue
		count += 1
		var original: Dictionary = Period.Defaults.data[id].duplicate(true)
		var design := Period.get_plan(id)
		check(Period.Defaults.data[id] == original, id + " modified the original plan")
		check(design.get("periodStyle") == 2 and design.has("ironFamily"), id + " missing Iron Age design")
		check(design.get("wallStyle") != "romanBrick", id + " has an exposed stock brick facade")
		if design.ironFamily != "fort" and not design.rooms.is_empty():
			check(design.roofMat == "romanTile", id + " lost tiled roof")
		var walls: Array = Plan.plan_geometry(design).walls
		for cut in design.openings:
			var matching := walls.filter(func(wall): return wall.group == cut.group)
			check(not Plan.nearest_wall(Plan.point(cut.point), matching, 2.01).is_empty(),
				"%s %s detached at %s" % [id, cut.type, cut.point])
		for item in design.items:
			check(Period.Catalogue.data.choices[id].has(item.type), "%s missing editor choice %s" % [id,item.type])
			check(not Edit.item_zone(design, item.type, Plan.point(item.point)).is_empty(),
				"%s item %s outside editor bounds at %s" % [id,item.type,item.point])
		for special in ["field","pier"]:
			check(design.get(special) == original.get(special), "%s changed its %s" % [id,special])
		if design.ironFamily == "fort":
			check(design.fences == original.fences and design.build == original.build, id + " lost its defensive alignment")
		var model := Model.from_design(design, 3, true)
		check(not model.find_children("*","MeshInstance3D",true,false).is_empty(), id + " has no real model")
		model.free()
	check(count == 62 and Period.designer_id("theater",2)=="theater@2" and Period.designer_id("story_circle",2)=="story_circle@2", "Wrong Iron Age catalogue size")
	var home := Period.get_plan("house@2")
	check(home.rooms.size() == 3 and item_count(home,"romanBasin") == 1 and item_count(home,"romanColumn") == 4, "Open atrium house")
	var market_service=preload("res://scripts/land_market.gd")
	var market_size:Dictionary={"x":7.,"z":2.,"width":18.,"depth":14.}
	for workplace in ["tannery","taberna","bakery","merchant_house","trading_post","saw","mason","smith","mill","cartwright","weaver","tailor","jeweler","pottery_kiln","bronze_foundry","smelter"]:
		var id:=Period.designer_id(workplace,2)
		var original:=Period.get_plan(id)
		var options:=market_service.family_workyard(original,workplace,market_size,"family")
		var mirror:Dictionary=options.first if options.first.has("mirroredWorkyard") else options.second
		var reflected:=Plan.plan_geometry(mirror)
		check(mirror.id==original.id and mirror.items.size()==original.items.size() and not original.has("mirroredWorkyard"),
			workplace+" has a separate reflected working plan")
		for cut in mirror.openings:
			var walls:Array=reflected.walls.filter(func(wall):return wall.group==cut.group)
			check(not Plan.nearest_wall(Plan.point(cut.point),walls,2.01).is_empty(),workplace+" reflected doorway remains attached")
		for item in mirror.items:
			check(not Edit.item_zone(mirror,item.type,Plan.point(item.point),reflected).is_empty(),workplace+" reflected fitting stays in its working area")
	var saved_workroom:=Period.get_plan("bakery@2").duplicate(true)
	saved_workroom.rooms[1].shedHigh=0.0
	var old_roof:=market_service.family_workyard(saved_workroom,"bakery",market_size,"old roof")
	var old_reflected:Dictionary=old_roof.first if old_roof.first.has("mirroredWorkyard") else old_roof.second
	check(old_reflected.get("mirroredWorkyard",false) and old_reflected.rooms[1].shedHigh==0.0,
		"A numeric roof marker in an older workroom remains usable when mirrored")
	var view=preload("res://scripts/detail_view.gd")
	check(view.saved_design_id("tannery",{"id":"tailor@2"})=="tailor@2" and view.saved_design_id("taberna",{"id":"merchant_house"})=="merchant_house",
		"Previously edited workshop and tavern plans remain loadable")
	var smithy := Period.get_plan("smith")
	var smith_model := Model.new()
	smith_model.rebuild(smithy)
	check(smith_model.find_child("RomanShedRoof*",true,false)!=null, "Smithy is missing its sloping workshop roof")
	var bays: Array = smithy.openings.filter(func(cut): return cut.style == "workBay")
	check(bays.size() == 3, "Smithy needs clear working bays")
	for cut in bays:
		var walls: Array = Plan.plan_geometry(smithy).walls
		var edge: Dictionary = Plan.nearest_wall(Plan.point(cut.point),walls,2.0).edge
		check(Plan.opening_width(cut,edge) > Plan.PX_PER_M * 1.5, "Work bay is too narrow")
	smith_model.free()
	var granary := Period.get_plan("warehouse@2")
	check(granary.rooms.size() == 2 and Plan.granary_supports(granary).size() >= 8, "Granary ranges lack buttresses")
	var market := Period.get_plan("market@2")
	check(item_count(market,"stall") == 4 and item_count(market,"romanTaberna") == 2, "Market courts")
	for item in market.items:
		if item.type == "stall" or item.type == "romanTaberna":
			check(Edit.item_zone(market, item.type, Plan.point(item.point)) == "yard", "Covered market stall")
	check(item_count(Period.get_plan("smelter"),"furnace") == 2, "Iron bloomery lacks both shafts")
	check(item_count(Period.get_plan("smith"),"anvil") == 1, "Smith has no anvil")
	check(item_count(Period.get_plan("watermill"),"waterwheel") == 1, "Watermill lacks its moving wheel")
	check(item_count(Period.get_plan("orchard"),"fruitTree") == 6, "Orchard rows incomplete")
	check(item_count(Period.get_plan("harbor@2"),"bronzeBoat") == 1, "Harbor boat missing")
	check(Period.get_plan("hall@2").porch == "front" and Period.get_plan("academy").rooms.size() == 3, "Public court not resolved")
	var furnace_index := -1
	var works := Period.get_plan("smelter")
	for i in works.items.size():
		if works.items[i].type == "furnace":
			furnace_index = i
			break
	check(furnace_index >= 0, "No movable furnace")
	if furnace_index >= 0:
		var at := Plan.point(works.items[furnace_index].point)
		var moved := Edit.move_item(works,furnace_index,at+Vector2(8,12),false)
		check(moved.has("design") and Plan.point(works.items[furnace_index].point) == at, "Moving furniture should create a new plan")
	var panel := EditorPanel.new()
	root.add_child(panel)
	check(panel.open_design("fisher@2","Kalameheonn"), "Fisher plan must open")
	check(panel.pier_available and panel.mini_preview.coast_active, "Fisher needs a drawable pier and coastal preview")
	var existing: Dictionary = Period.Defaults.data.smith.duplicate(true)
	existing.roofHeight = 126
	existing.items[0].point.x += 19
	check(panel.open_design("smith","Sepikoda",existing), "Existing smith design must open")
	check(not panel.canvas.design.has("ironFamily") and panel.canvas.design.rooms == existing.rooms and
			panel.canvas.design.items == existing.items and panel.canvas.design.roofHeight == 126,
			"Opening an older custom design must preserve the saved layout and roof")
	panel.free()
	Model.clear_cache()
	if failures.is_empty():
		print("IRON_BUILDING_PLANS_OK ", count, " editable designs")
	quit(0 if failures.is_empty() else 1)
