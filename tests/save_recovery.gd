extends SceneTree

# The production slot controls and save writer operate on disposable files.
class TestMenu extends "res://scripts/game_menu.gd":
	var prefix := "user://recovery_test_%d_" % Time.get_ticks_usec()
	func slot_path(index: int) -> String:
		return prefix + str(index) + ".json"

var failures := 0

func check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.paused = false
	var research := {"known":[], "progress":{}, "queue":[]}
	scene.game = {"seed":12345, "time":120, "settlers":[{"id":1,"team":0,"c":1,"r":2,"path":[]}],
		"cities":[], "research":[research,research], "ages":[0,0], "explored":[{},{}]}
	var menu := TestMenu.new()
	menu.host = scene
	menu.slots = VBoxContainer.new()
	menu.add_child(menu.slots)
	menu.save_button=Button.new()
	menu.load_auto_button=Button.new()
	menu.export_button=Button.new()
	for button in [menu.save_button,menu.load_auto_button,menu.export_button]:
		menu.add_child(button)
	var slot := menu.slot_path(1)
	var backup := slot + ".bak"
	check(scene.save_partial(false,slot), "Write first save")
	var original := FileAccess.get_sha256(slot)
	scene.game.time = 240
	check(scene.save_partial(false,slot), "Write second save")
	check(FileAccess.get_sha256(backup)==original, "Previous save should rotate to backup")
	# Syntactically valid JSON can still fail while applying the world.
	var intact:Dictionary=scene.read_partial_json(slot)
	var short_position:=intact.duplicate(true)
	short_position.site_position=[0]
	var broken_age:=intact.duplicate(true)
	broken_age.game.ages[1]=null
	var broken_map:=intact.duplicate(true)
	broken_map.game.explored[0]=[]
	var wrong_type:=intact.duplicate(true)
	wrong_type.selected_world="invalid"
	for damaged in [short_position,broken_age,broken_map,wrong_type]:
		var broken_file:=FileAccess.open(slot,FileAccess.WRITE)
		broken_file.store_string(JSON.stringify(damaged))
		broken_file.close()
		check(scene.recoverable_save(slot).get("backup",false),"Skip unsafe world data and use the good turn")
	var file := FileAccess.open(slot,FileAccess.WRITE)
	file.store_string('{"schema":1,"game":')
	file.close()
	menu.refresh_slots()
	var row: HBoxContainer = menu.slots.get_child(-3)
	check(not menu.save_button.disabled and not row.get_child(-2).disabled, "An active game can save")
	check(not row.get_child(-1).disabled and "3" in row.get_child(0).text, "Offer valid backup's turn when primary is truncated")
	check(menu.slots.get_child(-2).get_child(-1).disabled, "An empty slot should be disabled")
	check(scene.save_partial(false,slot), "Replace truncated primary")
	check(FileAccess.get_sha256(backup)==original, "Never rotate a broken primary over a valid backup")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	menu.refresh_slots()
	check(not menu.slots.get_child(-3).get_child(-1).disabled, "Recover when primary is missing")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(backup))
	scene.game={}
	menu.refresh_slots()
	check(menu.save_button.disabled and menu.export_button.disabled and menu.slots.get_child(-3).get_child(-2).disabled, "No save or export before starting a game")
	menu.free()
	scene.free()
	for i in 4:await process_frame
	print("SAVE_RECOVERY failures=",failures)
	quit(1 if failures else 0)
