extends SceneTree
# godot --headless --path . -s tests/faith_rules.gd
const Faith := preload("res://scripts/faith_rules.gd")
var checks := 0
var failures := 0
var seen := {}
var terminals := 0
var wards := 0
var catalog := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Faith: " + message)

func town(team := 0) -> Dictionary:
	return {"id":5, "c":11, "r":7, "team":team,
		"economy":{"realms":[{"pop":3.0},{"pop":3.0}], "buildings":[]}}

func visit(city: Dictionary, expected: Array) -> void:
	var offered := Faith.options(city, 2)
	var state := Faith.state(city)
	check(offered.size() == expected.size(), "number of choices")
	if expected.is_empty():
		terminals += 1
		check(state.complete and state.rate == 0.0, "completed route")
		var before := JSON.stringify(city)
		Faith.tick(city, 2, 300.0)
		check(JSON.stringify(city) == before, "no currency treadmill on a completed route")
		return
	check(not state.complete and (expected.size() == 4 if state.path.is_empty() else expected.size() == 2), "binary after roots")
	for option: Dictionary in offered:
		var id: String = option.id
		check(id in expected and catalog.has(id) and not seen.has(id), "unique reachable " + id)
		if seen.has(id):return
		seen[id] = true
		check(not option.description.is_empty() and not option.name.is_empty() and not option.bonus.is_empty(), "named effect " + id)
		var fresh := city.duplicate(true)
		fresh.faithV1.points = float(option.cost) - 0.5
		var before := JSON.stringify(fresh)
		check(not Faith.choose(fresh, 2, id) and before == JSON.stringify(fresh), "cannot overspend " + id)
		fresh.faithV1.points += 0.5
		var age := int(option.min_age)
		check(not Faith.choose(fresh, age - 1, id), "age lock " + id)
		check(Faith.choose(fresh, age, id), "exact cost " + id)
		var selected := Faith.state(fresh)
		check(selected.points == 0.0 and selected.path == state.path + [id], "one-time payment " + id)
		var restored: Dictionary = JSON.parse_string(JSON.stringify(fresh))
		var saved := Faith.state(restored)
		check(saved.path == selected.path and saved.bonuses == selected.bonuses and saved.points == 0.0, "JSON round trip " + id)
		restored.faithV1.points = Faith.BANK_LIMIT
		for blocked: String in expected:
			check(not Faith.choose(restored, 2, blocked), "repeat or sibling rejected: " + blocked)
		for root: String in Faith.ROOTS:
			check(not Faith.choose(restored, 2, root), "root locked: " + root)
		for key: String in option.bonus:
			var value := float(selected.bonuses[key])
			check(value > float(state.bonuses.get(key, 0.0)) and value <= float(Faith.CAPS[key]), "bounded, nonzero gain " + id)
			check(is_equal_approx(value, float(state.bonuses.get(key, 0.0)) + float(option.bonus[key])), "listed gain " + id)
		if option.hero:
			wards += 1
			var h := {"id":1, "city":5, "team":0, "phase":"intercept", "path":[]}
			var game := {"ages":[2], "roamingHeroesV1":{"heroes":[h]}}
			check(Faith.hero_school(game,restored,h).is_empty(), "dormant without a venue")
			var venue := {"type":"sacred_site","ready":true,"hp":100.0,"team":0}
			restored.economy.buildings.append(venue)
			check(Faith.hero_school(game,restored,h) == selected.path[0], "hero-only gift available")
			check(Faith.ward(game,restored,h) == (id if selected.path[0] == "oath" else ""), "only Oaths grant raid cover")
			check(Faith.hero_school(game,restored,h.duplicate(true)).is_empty(), "unregistered actor rejected")
			h.hp = 80
			check(Faith.hero_school(game,restored,h).is_empty(), "no ordinary soldier spell")
			h.erase("hp")
			h.path = [{"c":8,"r":7}]
			check(Faith.ward(game,restored,h).is_empty(), "no distant spell")
			for key in ["disabled", "virtual", "hp", "ready", "team"]:
				var blocked := venue.duplicate()
				blocked[key] = {"disabled":true, "virtual":true, "hp":0.0, "ready":false, "team":1}[key]
				restored.economy.buildings[0] = blocked
				check(Faith.hero_school(game,restored,h).is_empty(), "inactive venue: " + key)
			restored.economy.buildings = []
			venue.type = "faith_school"
			restored.districts = {"14:6":{"districtOf":5,"economy":{"buildings":[venue]}}}
			game.ages[0] = 1
			check(Faith.hero_school(game,restored,h).is_empty(), "future venue rejected")
			check("dormant" in Faith.bonus_text(restored, 1) and "active" in Faith.bonus_text(restored, 2), "age shown on the magic summary")
			venue.type = "shrine"
			check(Faith.hero_school(game,restored,h) == selected.path[0], "working Bronze district venue")
		visit(restored, option.children)

func run() -> void:
	catalog = Faith.catalog()
	check(catalog.size() == 100 and Faith.TREE.data.size() == 100, "100 data rows")
	var old := town()
	var before := JSON.stringify(old)
	var preview := Faith.state(old)
	check(preview.path.is_empty() and preview.points == 0.0 and preview.bonuses.is_empty(), "neutral legacy city")
	check(Faith.options(old, 0).size() == 4 and JSON.stringify(old) == before, "UI reads do not modify saves")
	Faith.tick(old, 0, 0.0)
	check(JSON.stringify(old) == before, "paused")
	Faith.tick(old, 0, 720.0, [], true)
	check(Faith.state(old).points == 6.0 and Faith.state(old).path.is_empty(), "never auto-pick on player team")
	check(not Faith.choose(old, 2, "river_spirit"), "cannot skip origin")
	visit(old, Faith.ROOTS)
	check(seen.size() == 100 and terminals == 52 and wards == 12, "four reachable full trees")
	catalog.nature.children.clear()
	check(Faith.catalog().nature.children.size() == 2, "catalog isolated from callers")
	var invalid := town()
	invalid.faithV1 = {"points":INF,"path":["nature","river_spirit","stars"],"bonuses":{"army":9.0}}
	check(Faith.state(invalid).path == ["nature","river_spirit"] and Faith.factor(invalid,"army") == 1.0, "invalid suffix and injected effect ignored")
	check(not Faith.choose(invalid, 2, "river_school"), "non-finite balance ignored")
	invalid.faithV1 = "bad"
	check(Faith.state(invalid).path.is_empty(), "malformed state is neutral")
	var city := town()
	var buildings: Array = city.economy.buildings
	for kind in ["sacred_site","sacred_site","shrine","house","house","story_circle"]:
		buildings.append({"type":kind,"ready":true,"hp":100.0,"assigned":1.0})
	city.cultureV1 = {"showVenue":"story_circle","showLeft":20.0}
	city.districts = {"12:7":{"districtOf":5,"economy":{"buildings":[{"type":"faith_school","ready":true,"hp":100.0}]}}}
	check(is_equal_approx(Faith.state(city, 0).rate, 1.50), "no out-of-age venues in the meter")
	buildings[0].team = 1
	buildings[1].team = 1
	check(is_equal_approx(Faith.state(city, 0).rate, 0.75), "no foreign venues in meter")
	buildings[0].erase("team")
	buildings[1].erase("team")
	check(is_equal_approx(Faith.state(city).rate, 3.75), "community + active venues, no double count or empty homes")
	city.economy.realms[0].pop = 9
	check(is_equal_approx(Faith.state(city).rate, 3.95), "two occupied homes")
	buildings[0].ready = false
	buildings[1].disabled = true
	buildings[2].hp = 0.0
	buildings[4].hasSleepingPlace = false
	buildings[5].assigned = 0.0
	var original := JSON.stringify(buildings)
	Faith.tick(city, 2, 60.0)
	check(is_equal_approx(Faith.state(city).points, 1.85), "incomplete, disabled, dead, empty or unstaffed sources ignored")
	check(JSON.stringify(buildings) == original, "no housing or order mutation")
	city.economy.realms[0].pop = 0
	Faith.tick(city, 2, 3600.0)
	check(is_equal_approx(Faith.state(city).points, 1.85), "no deserted city income")
	var district: Dictionary = city.districts["12:7"]
	Faith.tick(district, 2, 9999.0)
	check(not district.has("faithV1") and Faith.options(district, 2).is_empty(), "district cannot double-tick")
	var ai := town(1)
	ai.economy.realms[1].needsShortage = true
	Faith.tick(ai, 0, 720.0, [], true)
	check(Faith.state(ai).path == ["nature"] and Faith.state(ai).points == 0.0, "rival can spend earned points, not free ones")
	var a := town()
	var b := town()
	for i in 300:Faith.tick(a, 0, 1.0)
	Faith.tick(b, 0, 300.0)
	check(is_equal_approx(Faith.state(a).points, Faith.state(b).points), "same income across tick sizes")
	var previous_locale := TranslationServer.get_locale()
	var et: Translation = load("res://data/i18n/faith_tree.et.po")
	TranslationServer.add_translation(et)
	TranslationServer.set_locale("et")
	var names := Faith.catalog()
	check(names.nature.name == "Looduse usk" and names.mist_cutter.name == "Udulõikaja", "named traditions in Estonian")
	check("kaitsemaagia" in names.gate_ward.description and "120" in names.water_keeper.description, "translated ward details")
	for row: Dictionary in Faith.TREE.data:
		check(et.get_message(row.name,"FaithTree") != &"" and et.get_message(row.lore,"FaithTree") != &"", "translated name and lore " + row.id)
	TranslationServer.set_locale(previous_locale)
	print("Faith: %d checks; %d failures; %d nodes, %d endings, %d hero gifts." % [checks, failures, seen.size(), terminals, wards])
	quit(1 if failures > 0 else 0)

