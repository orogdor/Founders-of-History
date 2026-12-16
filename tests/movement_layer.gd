extends SceneTree
## Movement layer: the processor backend is deterministic, keeps characters on
## their paths, records arrivals and monster contacts, and (where a Vulkan device
## exists, i.e. not headless) the GPU backend gives exactly the same result.
## Optional args: <towns per side> <residents> <monsters> <steps> (benchmark mode prints timings).

const Layer = preload("res://scripts/movement_layer.gd")
var failures := 0

func fail(message: String) -> void:
	failures += 1
	push_error(message)

static func world(towns_side: int, residents: int, monsters: int, seed_value := 4242) -> Dictionary:
	const TILE := 22500
	const PER := 64
	const POINTS := 32
	var rng := RandomNumberGenerator.new(); rng.seed = seed_value
	var paths := towns_side * towns_side * PER
	var pts := PackedInt32Array(); pts.resize(paths * POINTS * 2)
	var seglen := PackedInt32Array(); seglen.resize(paths * (POINTS - 1))
	for p in paths:
		var town := p / PER
		var ox := (town % towns_side) * TILE
		var oz := (town / towns_side) * TILE
		var x := ox + rng.randi_range(2000, TILE - 2000)
		var z := oz + rng.randi_range(2000, TILE - 2000)
		for i in POINTS:
			if i > 0:
				x = clampi(x + rng.randi_range(-300, 300), ox + 200, ox + TILE - 200)
				z = clampi(z + rng.randi_range(-300, 300), oz + 200, oz + TILE - 200)
			pts[(p * POINTS + i) * 2] = x
			pts[(p * POINTS + i) * 2 + 1] = z
		for i in POINTS - 1:
			var a := (p * POINTS + i) * 2
			var dx := pts[a + 2] - pts[a]
			var dz := pts[a + 3] - pts[a + 1]
			seglen[p * (POINTS - 1) + i] = maxi(1, int(round(sqrt(float(dx * dx + dz * dz)))))
	var n := residents + monsters
	var pos := PackedInt32Array(); pos.resize(n * 2)
	var st := PackedInt32Array(); st.resize(n * 4)
	for i in n:
		var kind := 0 if i < residents else 1
		var p := rng.randi() % paths
		st[i * 4] = p
		st[i * 4 + 1] = rng.randi() % (POINTS - 1)
		st[i * 4 + 3] = (rng.randi_range(12, 16) if kind == 0 else rng.randi_range(16, 24)) * 2 + kind
		var a := (p * POINTS + st[i * 4 + 1]) * 2
		pos[i * 2] = pts[a]; pos[i * 2 + 1] = pts[a + 1]
	return {"points": pts, "seglen": seglen, "pos": pos, "state": st, "size": Vector2i(towns_side * TILE, towns_side * TILE)}

func make(w: Dictionary) -> RefCounted:
	var layer: RefCounted = Layer.new()
	layer.setup(w.points, w.seglen, w.pos, w.state, w.size)
	return layer

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var a := OS.get_cmdline_user_args()
	var bench := a.size() >= 4
	var side := int(a[0]) if bench else 3
	var residents := int(a[1]) if bench else 600
	var monsters := int(a[2]) if bench else 120
	var steps := int(a[3]) if bench else 60
	var w := world(side, residents, monsters)
	var one := make(w)
	var t := Time.get_ticks_usec()
	one.step(steps)
	var cpu_ms := (Time.get_ticks_usec() - t) / 1000.0 / steps
	var two := make(w)
	for s in steps: two.step()
	if one.pos != two.pos or one.state != two.state or one.contacts != two.contacts or one.arrivals != two.arrivals:
		fail("The processor backend must be deterministic")
	var contacts := 0
	for v in one.contacts: contacts += v
	if one.arrivals <= 0: fail("Characters should finish paths and pick new ones")
	if contacts <= 0: fail("Residents near monsters should record contacts")
	for i in one.n:
		var p: int = one.state[i * 4]
		if p / 64 != int(w.state[i * 4]) / 64: fail("Character %d left its town's paths" % i); break
		if one.pos[i * 2] < 0 or one.pos[i * 2 + 1] < 0 or one.pos[i * 2] > w.size.x or one.pos[i * 2 + 1] > w.size.y: fail("Character %d left the world" % i); break
	var gpu := make(w)
	var chosen: String = gpu.use_gpu(8)
	var line := "MOVEMENT_LAYER characters=%d steps=%d cpu=%.3f ms/step arrivals=%d contacts=%d backend=%s" % [one.n, steps, cpu_ms, one.arrivals, contacts, chosen]
	if gpu.backend == "gpu":
		t = Time.get_ticks_usec()
		for s in steps: gpu.step()
		var gpu_ms := (Time.get_ticks_usec() - t) / 1000.0 / steps
		gpu.sync_from_gpu()
		if gpu.pos != one.pos or gpu.state != one.state or gpu.contacts != one.contacts or gpu.arrivals != one.arrivals:
			fail("The GPU backend must match the processor exactly")
		line += " gpu=%.3f ms/step same=%s" % [gpu_ms, gpu.pos == one.pos and gpu.contacts == one.contacts]
		gpu.free_gpu()
	print(line)
	print("MOVEMENT_LAYER failures=%d" % failures)
	if DisplayServer.get_name() != "headless":
		var file := FileAccess.open(ProjectSettings.globalize_path("res://movement_layer_result.txt"), FileAccess.READ_WRITE if FileAccess.file_exists(ProjectSettings.globalize_path("res://movement_layer_result.txt")) else FileAccess.WRITE)
		if file:
			file.seek_end()
			file.store_line(line + " failures=%d" % failures)
			file.close()
	quit(1 if failures > 0 else 0)
