extends SceneTree
## Towns away from the camera must give the same results whatever their step.
## Runs a save for a few game minutes with background steps of 0.25 s, 0.5 s and 1 s
## and compares population, stock, buildings and territory per town.
## godot --headless --path . --script res://tests/step_size_independence.gd -- <save> <game minutes> <tolerance %>

func _initialize() -> void:
	call_deferred("run")

func play(path: String, interval: float, minutes: float) -> Dictionary:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.load_partial(path)
	while scene.generation_thread != null or not scene.pending_load.is_empty():
		await process_frame
	scene.game_hud.game_menu.close_menu();scene.set_process(false);scene.paused=false
	scene.background_economy_interval = interval
	var end := float(scene.game.time) + minutes * 60.0
	var n := 0
	while float(scene.game.time) < end:
		scene._process(0.25)
		n += 1
		if n % 40 == 0: await process_frame
	var towns := {}
	for city in scene.game.cities:
		var realm: Dictionary = city.economy.realms[city.team]
		var stock := 0.0
		for key in realm.resources: stock += float(realm.resources[key])
		var buildings := 0
		for ctx in [city] + city.get("districts", {}).values():
			for b in ctx.economy.buildings:
				if b.get("ready", false) and not b.get("virtual", false): buildings += 1
		towns[int(city.id)] = {"pop": float(realm.pop), "stock": stock, "buildings": float(buildings)}
	var result := {"towns": towns, "territory": float(scene.territory_allocation.get("territory", {}).size()), "armies": float(scene.game.armies.size())}
	scene.queue_free()
	await process_frame
	return result

func pct(a: float, b: float) -> float:
	return 0.0 if absf(a) + absf(b) < 0.0001 else 100.0 * absf(a - b) / maxf(1.0, maxf(absf(a), absf(b)))

func run() -> void:
	var a := OS.get_cmdline_user_args()
	var path := a[0] if a.size() > 0 else "user://perf_late.json"
	var minutes := float(a[1]) if a.size() > 1 else 5.0
	var tolerance := float(a[2]) if a.size() > 2 else 1.0
	if not FileAccess.file_exists(path):
		print("STEP_SIZE_SKIP missing save ", path); quit(); return
	var reference: Dictionary = await play(path, 0.25, minutes)
	var failures := 0
	for interval in [0.5, 1.0]:
		var other: Dictionary = await play(path, interval, minutes)
		var worst := {"pop": 0.0, "stock": 0.0, "buildings": 0.0}
		var totals := {"pop": [0.0, 0.0], "stock": [0.0, 0.0], "buildings": [0.0, 0.0]}
		for id in reference.towns:
			if not other.towns.has(id): continue
			for key in worst:
				worst[key] = maxf(worst[key], pct(reference.towns[id][key], other.towns[id][key]))
				totals[key][0] += reference.towns[id][key]; totals[key][1] += other.towns[id][key]
		var line := "STEP_SIZE %.2fs vs 0.25s after %.0f min:" % [interval, minutes]
		for key in totals:
			var diff := pct(totals[key][0], totals[key][1])
			line += " %s total %.2f%% (worst town %.1f%%)" % [key, diff, worst[key]]
			if diff > tolerance: failures += 1
		line += " territory %.2f%% armies %d vs %d" % [pct(reference.territory, other.territory), int(reference.armies), int(other.armies)]
		print(line)
	print("STEP_SIZE failures=%d (tolerance %.1f%% on totals)" % [failures, tolerance])
	quit(1 if failures > 0 else 0)
