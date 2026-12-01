extends RefCounted

const Discoveries = preload("res://scripts/world_discoveries.gd")
const Raids = preload("res://scripts/world_raids.gd")
const Navigation = preload("res://scripts/local_navigation.gd")
const TILE = Vector2(225, 195)
const INTERVAL = 2.0
const WALK_SPEED = 2.1
const CONTACT_RADIUS = 3.0
var cursor := 0
var credit := 0.0

static func point(value: Array) -> Vector2:
	return Vector2(value[0], value[1])

static func coords(p: Vector2) -> Array:
	return [p.x, p.y]

static func population(site: Dictionary) -> int:
	if site.has("economy"):
		return maxi(0, floori(site.economy.realms[int(site.team)].pop))
	return int(site.get("residentPopulation", 0))

# Anchors are outside building entrances. Persist only plain JSON values.
static func prepare(site: Dictionary, now: float) -> Dictionary:
	var life: Dictionary = site.get("residentLife", {})
	if life.is_empty():
		life = {"people": [], "nextId": 0, "layoutAt": -1.0, "encounters": 0}
		site.residentLife = life
	if now >= float(life.layoutAt) or not life.has("homes"):
		var city := site.has("economy")
		var buildings: Array = site.economy.buildings if city else Discoveries.village_layout(site)
		var homes := []
		var jobs := []
		var square := [0, 7]
		for b in buildings:
			if not b.get("ready", false) or b.get("virtual", false) or float(b.get("hp", 1)) <= 0:
				continue
			var entrance := Navigation.door(b)
			var door := [roundi(entrance.x), roundi(entrance.z)]
			match str(b.type):
				"hall": square = door
				"house": homes.append(door)
				_:
					if not b.get("disabled", false) and (b.has("assigned") or str(b.type) in ["barracks", "archery", "farm", "well", "pottery_kiln", "cellar"]):
						jobs.append(door)
		if not city and not site.has("residentPopulation"):
			site.residentPopulation = homes.size() * 2
		life.homes = homes if not homes.is_empty() else [square]
		life.jobs = jobs if not jobs.is_empty() else [square]
		life.square = square
		life.layoutAt = now + (20.0 if city else 86400.0)
	var people: Array = life.people
	var count := population(site)
	if people.size() > count:
		people.resize(count)
	while people.size() < count:
		var id := int(life.nextId)
		life.nextId = id + 1
		var home := point(life.homes[id % life.homes.size()])
		people.append({"id": id, "x": home.x, "z": home.y, "at": now,
			"phase": posmod(hash(str(site.id)) + id * 17, 47), "activity": "home"})
	return life

static func routine(person: Dictionary, life: Dictionary, now: float) -> Dictionary:
	var id := int(person.id)
	var home := point(life.homes[id % life.homes.size()])
	var square := point(life.square)
	if now < float(person.get("until", -1.0)):
		return {"activity": "panic", "goal": home}
	var hour := fposmod(480.0 + now - float(person.phase), 1440.0) / 60.0
	if hour < 6.0 or hour >= 21.0:
		return {"activity": "sleep", "goal": home}
	if hour < 8.0 or (hour >= 12.0 and hour < 13.0):
		return {"activity": "eat", "goal": home}
	if hour < 17.0:
		return {"activity": "work", "goal": point(life.jobs[id % life.jobs.size()])}
	return {"activity": "chat", "goal": square + Vector2(id % 5 - 2, id % 3 + 1)}

static func local_tracks(state: Dictionary, site: Dictionary, start: float, end: float) -> Array:
	var result := []
	var raids: Array = state.get("raidsV276", [])
	var tail: Array = state.get("residentRaidTail", [])
	if raids.is_empty() and tail.is_empty(): return result
	for raid in raids + tail:
		if not site.has("economy") and raid.from == site.id: continue
		var born := float(raid.start)
		var duration := float(raid.eta)
		var lo := maxf(start, born)
		var hi := minf(end, born + duration)
		if hi <= lo or duration <= 0: continue
		var dest := Vector2.ZERO
		if raid.has("tc"):
			dest = Vector2(raid.tc, raid.tr)
		else:
			var found := false
			for city in state.cities:
				if city.id == raid.to:
					dest = Vector2(city.c, city.r)
					found = true
					break
			if not found: continue
		var src := Vector2(raid.fc, raid.fr)
		var center := Vector2(site.c, site.r)
		var velocity := (dest - src) * TILE / duration
		var origin := (src - center) * TILE
		var a := origin + velocity * (lo - born)
		var b := origin + velocity * (hi - born)
		if minf(a.x, b.x) > 117 or maxf(a.x, b.x) < -117 or minf(a.y, b.y) > 103 or maxf(a.y, b.y) < -103: continue
		result.append({"id": str(raid.id), "born": born, "end": born + duration,
			"origin": origin, "velocity": velocity, "men": int(raid.get("men", 3)), "age": int(raid.get("age", 0))})
	return result

# Look for the first contact in relative coordinates during simultaneous motion.
static func contact(a: Vector2, b: Vector2, start: float, end: float, track: Dictionary) -> float:
	var lo := maxf(start, track.born)
	var hi := minf(end, track.end)
	if hi < lo or end <= start: return -1
	var speed := (b - a) / (end - start)
	var offset: Vector2 = a + speed * (lo - start) - (track.origin + track.velocity * (lo - float(track.born)))
	var relative: Vector2 = speed - track.velocity
	var c := offset.length_squared() - CONTACT_RADIUS * CONTACT_RADIUS
	if c <= 0: return lo
	var v2 := relative.length_squared()
	if v2 < 0.000001: return -1
	var dot := offset.dot(relative)
	var disc := dot * dot - v2 * c
	if dot >= 0 or disc < 0: return -1
	var t := c / (-dot + sqrt(disc))
	return lo + t if lo + t <= hi else -1.0

static func travel(state: Dictionary, site: Dictionary, person: Dictionary, target: Vector2, end: float, tracks: Array, activity: String) -> void:
	var start := float(person.at)
	if end <= start: return
	var origin := Vector2(person.x, person.z)
	var first := INF
	var threat: Dictionary = {}
	if activity != "sleep" and activity != "panic":
		for track in tracks:
			if person.get("met", {}).has(str(track.id)): continue
			var t := contact(origin, target, start, end, track)
			if t >= 0 and t < first:
				first = t
				threat = track
	person.activity = activity
	if not threat.is_empty():
		var life: Dictionary = site.residentLife
		target = origin.lerp(target, clampf((first - start) / (end - start), 0, 1))
		var guard := {"full": false, "some": false}
		if site.has("economy"): guard = Raids.defence(state, site, int(threat.age))
		var result := "valve saatis elaniku varju" if guard.full else "elanik pääses pakku" if guard.some or origin.distance_to(point(life.homes[int(person.id) % life.homes.size()])) < 10 else "elanik varjus röövlite eest"
		var delay := 3.0 if guard.full else 8.0 if guard.some else clampf(8 + int(threat.men) * 2, 10, 30)
		if site.has("economy") and not guard.full and not guard.some and activity=="walk" and result=="elanik varjus röövlite eest":
			var stock: Dictionary = site.economy.realms[int(site.team)].resources
			if float(stock.get("bread", 0)) >= 1:
				stock.bread = float(stock.bread) - 1
				result = "röövlid võtsid ühe leiva"
		person.until = first + delay
		person.activity = "panic"
		var met: Dictionary = person.get("met", {})
		for key in met.keys():
			if float(met[key]) < start: met.erase(key)
		met[str(threat.id)] = threat.end
		person.met = met
		life.encounters = int(life.encounters) + 1
		if first >= float(life.get("lastEncounter", {}).get("time", -1)):
			life.lastEncounter = {"time": first, "resident": int(person.id), "x": roundi(target.x), "z": roundi(target.y), "result": result}
	person.x = target.x
	person.z = target.y
	person.at = end if threat.is_empty() else first

# Use a mapped street when it connects the two entrances. Villages use their
# common square as the junction. Waypoints survive a save during the walk.
static func route_to(p: Vector2, goal: Vector2, life: Dictionary, runtime: Dictionary) -> Array:
	for link in runtime.get("streetMemo", {}).get("links", []):
		var path: Array = link.get("route", [])
		if path.size() < 2 or int(link.get("navRevision", -1)) != int(runtime.nav.revision): continue
		var a := Vector2(path.front().x, path.front().z)
		var b := Vector2(path.back().x, path.back().z)
		var reverse := p.distance_squared_to(b) <= 16 and goal.distance_squared_to(a) <= 16
		if not reverse and (p.distance_squared_to(a) > 16 or goal.distance_squared_to(b) > 16): continue
		var steps := []
		var direction := Vector2.ZERO
		for i in path.size():
			var n := path.size()-1-i if reverse else i
			var pos := Vector2(path[n].x, path[n].z)
			if not steps.is_empty():
				var last := point(steps.back())
				var heading := (pos-last).normalized()
				if heading.is_equal_approx(direction): steps.pop_back()
				direction = heading
			steps.append(coords(pos))
		steps.append(coords(goal))
		return steps
	var square := point(life.square)
	if runtime.is_empty() and p.distance_squared_to(square)>9 and goal.distance_squared_to(square)>9:
		return [coords(square), coords(goal)]
	return [coords(goal)]

static func move_resident(state: Dictionary, site: Dictionary, person: Dictionary, now: float, tracks: Array, runtime: Dictionary) -> void:
	var life: Dictionary = site.residentLife
	while float(person.at) < now:
		var start := float(person.at)
		var plan := routine(person, life, start)
		var p := Vector2(person.x, person.z)
		var goal: Vector2 = plan.goal
		var until := now
		if plan.activity == "panic":
			until = minf(until, float(person.until))
		else:
			var minute := fposmod(480.0 + start - float(person.phase), 1440)
			for boundary in [360,480,720,780,1020,1260,1800]:
				if boundary > minute + 0.00001:
					until = minf(until, start + boundary - minute)
					break
		if p.distance_squared_to(goal) < 0.001:
			person.erase("route")
			travel(state, site, person, goal, until, tracks, str(plan.activity))
			continue
		var route: Array = person.get("route", [])
		if route.is_empty() or point(route.back()) != goal:
			route = [coords(goal)] if plan.activity == "panic" else route_to(p, goal, life, runtime)
			person.route = route
		var next := point(route.front())
		var speed := 5.5 if plan.activity == "panic" else WALK_SPEED
		var distance := p.distance_to(next)
		if distance < 0.001:
			person.x = next.x
			person.z = next.y
			route.pop_front()
			continue
		var arrival := minf(until, start + distance / speed)
		travel(state, site, person, p.move_toward(next, (arrival - start)*speed), arrival, tracks, "panic" if plan.activity=="panic" else "walk")

func update_site(state: Dictionary, site: Dictionary, now: float, peace: bool, runtime: Dictionary={}) -> void:
	var life := prepare(site, now)
	var since := float(life.get("updated", now))
	var tracks := []
	if not peace and (not state.get("raidsV276", []).is_empty() or not state.get("residentRaidTail", []).is_empty()):
		for person in life.people:
			since = minf(since, float(person.at))
		tracks = local_tracks(state, site, since, now)
	for person in life.people:
		var start := float(person.at)
		if now <= start or now - float(person.get("detailAt", -10)) < 0.25: continue
		move_resident(state, site, person, now, tracks, runtime)
	life.updated = now

func tick(state: Dictionary, delta: float, peace: bool, runtimes: Dictionary={}) -> void:
	var cities: Array = state.get("cities", [])
	var landmarks: Array = state.get("landmarks", [])
	var count := cities.size() + landmarks.size()
	if count == 0: return
	credit = minf(count, credit + delta * count / INTERVAL)
	var quota := floori(credit)
	credit -= quota
	for i in quota:
		cursor %= count
		var site: Dictionary = cities[cursor] if cursor < cities.size() else landmarks[cursor - cities.size()]
		cursor += 1
		if site.has("economy") or (site.get("kind") == "village" and not site.get("destroyedV276", false)):
			var runtime: Dictionary = runtimes.get(str(int(site.id)), {}) if site.has("economy") else {}
			update_site(state, site, float(state.time), peace, runtime)
