extends SceneTree

const Residents = preload("res://scripts/settlement_residents.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var sim := Residents.new()
	check(sim.movement.preference == "vulkan", "New simulations default to Vulkan movement")
	var reference := Residents.new()
	reference.movement.preference = "cpu"
	var town := {"id": 8, "team": 0, "c": 2, "r": 3, "economy": {"realms": [{"pop": 289}], "buildings": []}}
	var state := {"time": 120., "cities": [town], "landmarks": []}
	var life := Residents.prepare(town, 118.)
	for i in life.people.size():
		var person: Dictionary = life.people[i]
		person.phase = 0
		person.adultAt = -1.
		person.jobKind = "farm"
		person.x = -12.
		person.z = 5.
		person.job = [7., -3.]
		person.route = [[-11.,5.],[-11.,2.],[7.,-3.]]
		if i == 0:
			person.job = [-10.123, 5.]
			person.route = [person.job]
		if i == 1: person.detailAt = 120.
		if i == 2:
			person.job = [270., -1.]
			person.route = [person.job]
		if i == 3:
			person.route = []
			for j in 10: person.route.append([-12.+j*.1,5.])
			person.route.append(person.job)
	var copy := state.duplicate(true)
	sim.tick(state, 2., true)
	reference.tick(copy, 2., true)
	check(state == copy, "CPU and active backend agree across repeated and partial batches")
	check(life.people[0].activity == "work" and not life.people[0].has("route"), "Stop at the correct workplace")
	check(absf(life.people[0].x + 10.123) < .00001, "Restore exact entrance coordinates")
	check(life.people[1].at == 118., "A visible resident cannot be advanced twice")
	check(life.people[2].x > -12., "Long edge falls back to original walker")
	check(life.people[3].x > -10., "Truncated prefix is replayed without losing time")
	check(life.people[4].route.size() == 1 and life.people[4].x > -11., "Turn corners without switching routes")
	check(sim.movement.gpu_walks + sim.movement.cpu_walks == 288, "Real town tick uses the movement layer")
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(state, "", false, true))
	var resumed := Residents.new()
	sim.movement.preference = "auto" # Switching modes must preserve the ongoing routes.
	resumed.movement.preference = "cpu"
	resumed.frame_move_budget = 32
	sim.frame_move_budget = 32
	for i in 12:
		state.time += .2
		loaded.time = state.time
		sim.tick(state, .2, true)
		resumed.tick(loaded, .2, true)
		check(sim.movement.walkers.is_empty(), "No delayed results when the frame budget expires")
		for j in life.people.size():
			var other: Dictionary = loaded.cities[0].residentLife.people[j]
			check(life.people[j].x == other.x and life.people[j].z == other.z, "Saved route resumes identically")
	if RenderingServer.get_current_rendering_driver_name() == "vulkan":
		check(sim.movement.gpu_walks > 0, "Vulkan kernel executed and was verified")
		var layer := sim.movement
		layer.preference = "vulkan"
		var initial := layer.gpu_walks
		var rng := RandomNumberGenerator.new()
		rng.seed = 1789
		for size in [1, 7, 8, 63, 64, 65, 127, 128]:
			for actor in size:
				var pos := Vector2(rng.randf_range(-320.,320.), rng.randf_range(-320.,320.))
				var route := []
				var dest := pos
				for leg in layer.LEGS:
					dest += Vector2(rng.randf_range(-9.,9.), rng.randf_range(-9.,9.))
					route.append([dest.x, dest.y])
				layer.enqueue({"x":pos.x,"z":pos.y,"route":route},"work",rng.randf_range(.1,45.))
			check(layer.solve(size) == layer.cpu_routes(size), "Exact integer results for group size %d" % size)
			layer.walkers.clear()
			layer.activities.clear()
		check(layer.gpu_walks == initial + 463, "Vulkan preference dispatches even the smallest batches")
	else:
		check(sim.movement.gpu_walks == 0, "No GPU attempts on headless/OpenGL")
	print("RESIDENT_MOVEMENT gpu=",sim.movement.gpu_walks," cpu=",sim.movement.cpu_walks," failures=",failures)
	quit(1 if failures else 0)
