extends SceneTree
## Integration: independent pieces through the actual campaign workshop,
## applies a style, and keeps the editor separate from paid troop recruitment.
const Workshop = preload("res://scripts/equipment_workshop.gd")
const Rules = preload("res://scripts/wardrobe_issue.gd")
const Research = preload("res://scripts/research_rules.gd")
const TownTravellers = preload("res://scripts/detail_travellers.gd")
const BattleView = preload("res://scripts/battle_view.gd")
const Recruit = preload("res://scripts/military_recruitment.gd")
const Train = preload("res://scripts/military_training.gd")
const Battle = preload("res://scripts/battle_state.gd")
var failures := 0

func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func run() -> void:
	print("EQUIPMENT_CAMPAIGN: starting")
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await process_frame
	print("EQUIPMENT_CAMPAIGN: scene ready")
	var menu = scene.game_hud.game_menu
	menu.open_menu()
	menu.seed.text = "4242"
	menu.difficulty.select(1)
	menu.start_new()
	print("EQUIPMENT_CAMPAIGN: generating map")
	var deadline := Time.get_ticks_msec() + 180000
	while scene.generation_thread != null or not scene.pending_load.is_empty():
		if Time.get_ticks_msec() > deadline:
			check(false, "New campaign finished generation")
			quit(2)
			return
		await process_frame
	print("EQUIPMENT_CAMPAIGN: waiting for first settlement")
	menu.close_menu()
	scene.set_process(false)
	scene.paused = false
	var steps := 0
	while float(scene.game.time) < 121.0 and steps < 1200:
		scene._process(0.25)
		steps += 1
		if steps % 40 == 0:
			await process_frame
	# After the migration the player picks the town site.
	if not scene.city_created:
		scene.found_suggested_migration_city()
		for _f in 30:scene._process(0.25)
	var active: int = scene.game.cities.find_custom(func(city): return int(city.team) == 0)
	if active < 0:
		check(false, "A fresh player city exists")
		quit(2)
		return
	scene.active_city_index = active
	var city: Dictionary = scene.game.cities[active]
	scene.city_created = true
	scene.game.ages[0] = 2
	for id: String in Research.DATA.data.techs:
		if int(Research.DATA.data.techs[id].age) <= 2 and not scene.game.research[0].known.has(id):
			scene.game.research[0].known.append(id)
	print("EQUIPMENT_CAMPAIGN: player settlement ready")
	scene.show_training()
	var unit_kind := "infantry"
	for i: int in scene.unit_select.item_count:
		if str(scene.unit_select.get_item_metadata(i)) == unit_kind:
			scene.unit_select.select(i)
			break
	check(scene.unit_select.get_selected_metadata() == unit_kind, "Iron Age infantry is available in actual recruitment menu")
	var resources: Dictionary = city.economy.realms[0].resources
	var before := resources.duplicate(true)
	var training: Array = city.get("training", []).duplicate(true)
	scene.kit_button.pressed.emit()
	await process_frame
	var workshop: AcceptDialog
	for child: Node in scene.training_dialog.get_children():
		if child.get_script() == Workshop:
			workshop = child
	if workshop == null:
		check(false, "Equipment button opens actual workshop")
		quit(2)
		return
	var generate := workshop.find_child("Generate", true, false) as Button
	check(generate != null, "Generate is a discoverable action in the real workshop")
	if generate != null:
		var old_spec: Dictionary = workshop.draft.duplicate(true)
		generate.pressed.emit()
		check(workshop.draft != old_spec and Rules.clean(unit_kind, workshop.draft) == workshop.draft, "Generate produces a new, usable design in the actual workshop")
		check(city.get("equipmentPatterns", {}).get(unit_kind, {}) == {}, "Generate only changes the draft")
		check(resources == before, "Generate does not spend stock")
	# Start from explicit independent motifs, then generate exactly one slot.
	var before_piece := Rules.clean(unit_kind, {
		"head":"mil_negau_bronze", "body":"mil_mail_shirt", "shield":"oval",
		"shield_mark":"sun", "sword":"sun", "crest":"ridge", "armour_mark":"sun",
		"legs":"greaves",
	})
	workshop.draft = before_piece.duplicate(true)
	workshop.update_preview()
	var reroll := workshop.find_child("Generate_shield",true,false) as Button
	check(reroll!=null, "Live workshop has an independent shield generator")
	if reroll!=null:
		reroll.pressed.emit()
	var candidate: Dictionary = workshop.draft.duplicate(true)
	check(candidate.get("shield","") != before_piece.shield or candidate.get("shield_mark","") != before_piece.shield_mark, "Independent shield reroll changes visible shield")
	for key: String in ["head","body","sword","crest","armour_mark","legs"]:
		check(before_piece[key]==candidate.get(key,""), "Shield reroll preserves "+key)
	check(candidate.get("legs","")=="greaves", "Independent leg guards remain in the kit")
	check(resources==before, "Separate item edits don't touch real city stock")
	workshop.confirmed.emit()
	await process_frame
	check(city.get("equipmentPatterns", {}).get(unit_kind, {}) == candidate, "Actual workshop writes finished design to this city")
	check(resources == before, "Preview/confirmation alone do not consume resources")
	check(city.get("training", []) == training, "Editor never orders a unit implicitly")
	scene.kit_button.pressed.emit()
	await process_frame
	var reopened := false
	for child: Node in scene.training_dialog.get_children():
		if child.get_script() == Workshop and not child.is_queued_for_deletion():
			reopened = true
			check(child.draft == candidate, "Opening actual workshop restores the selected design")
			var reset := child.find_child("Reset", true, false) as Button
			if reset != null:reset.pressed.emit()
			child.canceled.emit()
	check(reopened, "Workshop can be reopened after saving a design")
	await process_frame
	check(city.get("equipmentPatterns", {}).get(unit_kind, {}) == candidate, "Cancel after Reset leaves the saved design unchanged")
	# A stocked fixture makes the regular order button available without
	# changing the production recruitment or spending rules.
	var definition: Dictionary = Recruit.ECON.DATA.data.troops[unit_kind]
	var realm: Dictionary = city.economy.realms[0]
	realm.pop = 30
	for key: String in resources:
		resources[key] = 100.0
	for required: String in definition.get("requires", []):
		if not Recruit.ECON.ready(city.economy, 0, required):
			city.economy.buildings.append({"type":required,"team":0,"x":5,"z":7,"ready":true,"hp":100})
	city.training = []
	scene.queue_selected_unit()
	check(not city.training.is_empty(), "Regular training button accepts the styled order")
	if not city.training.is_empty():
		var job: Dictionary = city.training[0]
		check(job.get("kitPattern", {}) == candidate, "Workshop style reaches paid training")
		check(job.get("paidCost", {}) == Recruit.troop_cost(definition, job.grade, job.get("kitIssue", "standard"), Rules.pattern_cost(unit_kind, candidate)), "Training price is the same quoted amount")
		city.trainingAgent = {"x":0., "z":0.}
		job.progress = job.total
		var outcome := Train.new().tick(scene.game, city, null, 0.)
		check(outcome.has("completed"), "Training can finish with the styled order")
		if outcome.has("completed"):
			var soldier: Dictionary = scene.game.units.back()
			check(soldier.get("kitPattern", {}) == candidate, "New unit receives the city design")
			var battle := Battle.create({"c":city.c,"r":city.r}, [soldier])
			check(not battle.squads.is_empty() and battle.squads[0].get("kitPattern", {}) == candidate, "Tactical squads receive the issued design")
			var travellers := TownTravellers.new()
			travellers.factory = BattleView.new()
			var person := travellers.make_person(unit_kind, 0, .8, soldier)
			check(person.has_meta("arsenal"), "Marching soldier uses the designed hand gear")
			var guards := person.find_child("LegGuards",true,false) as MeshInstance3D
			check(guards!=null and int(guards.material_override.get_shader_parameter("style"))==2,"Recruited greaves visible on the real marching model")
			person.free()
			travellers.factory.free()
			travellers.factory = null
			travellers.free()
	# Round-trip through native save validation and the production loader,
	# using a disposable slot, never the active campaign slot.
	var slot := "user://equipment_campaign_%s.json" % Time.get_ticks_usec()
	check(scene.save_partial(false,slot), "Native player save writes the designed kit")
	var verified: Dictionary = scene.recoverable_save(slot)
	if not verified.is_empty():
		var own_before: int = int(city.id)
		var saved_city: Variant = verified.data.game.cities.filter(func(item):return int(item.id)==own_before).front()
		check(saved_city.get("equipmentPatterns", {}).get(unit_kind, {})==candidate, "Recoverable save contains the city pattern")
		scene.training_dialog.hide()
		scene.set_process(true)
		scene.load_partial(slot)
		var until := Time.get_ticks_msec()+180000
		while scene.generation_thread!=null or not scene.pending_load.is_empty():
			if Time.get_ticks_msec()>until:
				check(false,"Reloading the native slot finished")
				break
			await process_frame
		scene.set_process(false)
		var own_after: Array = scene.game.cities.filter(func(item):return int(item.id)==own_before)
		check(not own_after.is_empty() and own_after[0].get("equipmentPatterns", {}).get(unit_kind, {})==candidate,"Loading the slot restores the design")
		check(scene.game.units.any(func(item):return item.get("kitPattern", {})==candidate),"Loading the slot restores the soldier's issued kit")
	else:
		check(false, "Native equipment save is recoverable")
	if FileAccess.file_exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	scene.queue_free()
	for frame in 4:
		await process_frame
	print("EQUIPMENT_PIECES_CAMPAIGN failures=", failures)
	quit(0 if failures == 0 else 1)
