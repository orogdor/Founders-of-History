extends RefCounted
## A city remembers one irreversible trail of small choices, not a second
## national research queue. Saves contain IDs and an unspent balance only:
## never trust or compound saved multipliers, generated UI text or descendants.
const TREE := preload("res://data/faith_tree.json")
const Fittings := preload("res://scripts/property_fittings.gd")
const ROOTS := ["nature", "ancestors", "oath", "stars"]
const AGES := [0, 0, 1, 1, 2]
const COSTS := [6, 14, 24, 44, 66]
const SOURCES := {"sacred_site":0.75, "shrine":1.0, "faith_school":1.25}
const BANK_LIMIT := 99.0
const GIFTS := {
	"nature":"Home heroes recover from defeat in 120 seconds instead of 180.",
	"ancestors":"Heroes earn 25% more XP from successful local commissions and raid defence.",
	"oath":"Hero ward: +1 vs local raids (max 6).",
	"stars":"Home heroes deal 10% more personal battle damage (max ×2.4)."
}
const WORSHIP_AGES := {"sacred_site":0, "shrine":1, "faith_school":2}
const LABELS := {
	"food":"Food work", "building":"Construction", "research":"Learning",
	"army":"Soldier damage", "training":"Land drills", "growth":"Settler arrival",
	"fishing":"Fishing", "water":"Wells", "timber":"Woodcutting",
	"stone":"Quarrying", "craft":"Workshop speed"
}
const CAPS := {
	"food":0.20, "building":0.20, "research":0.25, "army":0.15,
	"training":0.20, "growth":0.20, "fishing":0.20, "water":0.20,
	"timber":0.20, "stone":0.20, "craft":0.20
}
const FOOD_WORK := ["berries", "hunter", "fisher", "farm", "mill", "bakery", "vegetable_garden", "orchard", "dairy", "pasture"]
const CRAFT_WORK := ["saw", "pottery_kiln", "mason", "bronze_foundry", "cartwright", "smelter", "smith", "weaver", "jeweler", "silk_weaver", "printer", "steelworks", "master_workshop", "armor_workshop"]
static var _nodes: Dictionary = {}

static func _static_init() -> void:
	# Rows are in parent-first order. Tests exhaust every path against the data.
	for row: Dictionary in TREE.data:
		var parent: String = row.parent
		var path: Array = []
		var total := {}
		if not parent.is_empty():
			var previous: Dictionary = _nodes[parent]
			previous.children.append(row.id)
			path = previous.path.duplicate()
			total = previous.total.duplicate()
		var tier := path.size()
		path.append(row.id)
		var bonus := {}
		for key: String in row.bonus:
			bonus[key] = float(row.bonus[key]) / 100.0
			total[key] = minf(CAPS[key], float(total.get(key, 0.0)) + float(bonus[key]))
		_nodes[row.id] = {
			"id":row.id, "parent":parent, "name":row.name, "lore":row.lore,
			"hero":row.get("hero", false), "bonus":bonus, "total":total,
			"cost":COSTS[tier], "min_age":AGES[tier], "children":[], "path":path
		}

static func _record(city: Dictionary) -> Dictionary:
	var record: Variant = city.get("faithV1")
	return record if record is Dictionary else {}

static func _points(city: Dictionary) -> float:
	var amount: Variant = _record(city).get("points", 0.0)
	if not (amount is float or amount is int) or not is_finite(float(amount)):return 0.0
	return clampf(float(amount), 0.0, BANK_LIMIT)

static func _current(city: Dictionary) -> String:
	# Keep only the longest contiguous prefix of an old or malformed save.
	if not city.has("faithV1"):return ""
	var path: Variant = _record(city).get("path")
	if not path is Array or path.is_empty():return ""
	var last := ""
	for id: Variant in path:
		if not id is String or not _nodes.has(id) or _nodes[id].parent != last:break
		last = id
	return last

static func _path(current: String) -> Array:
	return [] if current.is_empty() else _nodes[current].path.duplicate()

static func _next(current: String) -> Array:
	return ROOTS if current.is_empty() else _nodes[current].children

static func _tr(value: String) -> String:
	return TranslationServer.translate(value, "FaithTree")

static func _bonus_list(values: Dictionary) -> String:
	var details: Array[String] = []
	for key: String in LABELS:
		if float(values.get(key, 0.0)) > 0.0:
			details.append("%s +%d%%" % [_tr(LABELS[key]), roundi(float(values[key]) * 100.0)])
	return " · ".join(details)

static func bonus_text(city: Dictionary, age: int = 2) -> String:
	var text := _bonus_list(bonuses(city))
	var current := _current(city)
	if not current.is_empty() and _nodes[current].hero:
		text += "\n" + (_tr("Hero magic active.") if age >= int(_nodes[current].min_age) and _has_worship(city, age) else _tr("Hero magic dormant: build or restore a place of worship."))
	return text

static func _view(id: String) -> Dictionary:
	var node: Dictionary = _nodes[id].duplicate(true)
	node.name = _tr(node.name)
	node.description = _tr(node.lore) + " " + _bonus_list(node.bonus)
	if node.hero:
		node.description += "\n" + _tr(GIFTS[node.path[0]]) + " " + _tr("Requires active Standing Stones, Sun Shrine or Hall of Scribes.")
	return node

static func catalog() -> Dictionary:
	var result := {}
	for id: String in _nodes:result[id] = _view(id)
	return result

static func options(city: Dictionary, age: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if city.is_empty() or city.has("districtOf"):return result
	var balance := _points(city)
	for id: String in _next(_current(city)):
		var node := _view(id)
		node.reason = ""
		if age < int(node.min_age):
			node.reason = _tr("Requires the Bronze Age.") if int(node.min_age) == 1 else _tr("Requires the Iron Age.")
		elif balance + 0.000001 < float(node.cost):
			node.reason = _tr("Need %d more Faith.") % ceili(float(node.cost) - balance)
		node.available = node.reason.is_empty()
		result.append(node)
	return result

static func choose(city: Dictionary, age: int, id: String) -> bool:
	# Never rely on the button state: age, prerequisites and funds can change.
	if city.is_empty() or city.has("districtOf") or not _nodes.has(id):return false
	var node: Dictionary = _nodes[id]
	if node.parent != _current(city) or age < int(node.min_age):return false
	var remaining := _points(city) - float(node.cost)
	if remaining < -0.000001:return false
	city.faithV1 = {"path":node.path.duplicate(), "points":maxf(0.0, remaining)}
	return true

static func bonuses(city: Dictionary) -> Dictionary:
	var current := _current(city)
	return {} if current.is_empty() else _nodes[current].total.duplicate()

static func factor(city: Dictionary, key: String) -> float:
	var current := _current(city)
	if current.is_empty():return 1.0
	return 1.0 + float(_nodes[current].total.get(key, 0.0))

static func _sources(city: Dictionary, buildings: Array, age: int) -> Dictionary:
	var rates := {"community":0.0, "homes":0.0, "festival":0.0, "sacred_site":0.0, "shrine":0.0, "faith_school":0.0}
	var team := int(city.get("team", -1))
	var realms: Array = city.get("economy", {}).get("realms", [])
	if team < 0 or team >= realms.size() or city.has("districtOf"):return rates
	var population := float(realms[team].get("pop", 0.0))
	if population <= 0.0:return rates
	rates.community = 0.5
	var residents := maxf(0.0, population - 4.0)
	var occupied := 0
	var culture: Dictionary = city.get("cultureV1", {})
	var fair := float(culture.get("fairLeft", 0.0)) > 0.0
	var venue: String = culture.get("showVenue", "theater") if float(culture.get("showLeft", 0.0)) > 0.0 else ""
	for b: Dictionary in buildings:
		if int(b.get("team", team)) != team or b.get("virtual", false) or not b.get("ready", false) or float(b.get("hp", 0.0)) <= 0.0:continue
		var kind: String = b.get("type", "")
		# Same hall-first occupancy and sleeping-place test as the household loop.
		if kind == "house" and occupied < 6 and residents > 0.0:
			var capacity := Fittings.house_capacity(b)
			if capacity > 0.0:
				residents -= capacity
				occupied += 1
		if b.get("disabled", false):continue
		if SOURCES.has(kind) and age >= int(WORSHIP_AGES[kind]):
			rates[kind] = SOURCES[kind] # One active venue per kind, including districts.
		elif ((fair and kind == "market") or (not venue.is_empty() and kind == venue)) and float(b.get("assigned", 0.0)) >= 0.5:
			rates.festival = 0.25
	rates.homes = 0.1 * occupied
	return rates

static func _buildings(city: Dictionary) -> Array:
	var result: Array = city.get("economy", {}).get("buildings", [])
	if city.get("districts", {}).is_empty():return result
	result = result.duplicate()
	for district: Dictionary in city.districts.values():
		result.append_array(district.get("economy", {}).get("buildings", []))
	return result

static func _sum(rates: Dictionary) -> float:
	var rate := 0.0
	for key: String in rates:rate += float(rates[key])
	return rate

static func state(city: Dictionary, age: int = 2) -> Dictionary:
	var current := _current(city)
	var complete := _next(current).is_empty()
	var rates := _sources(city, _buildings(city), age)
	var points := _points(city)
	return {
		"path":_path(current), "points":points, "complete":complete, "limit":BANK_LIMIT,
		"rate":0.0 if complete or points >= BANK_LIMIT else _sum(rates),
		"breakdown":rates, "bonuses":bonuses(city)
	}

static func _ai_choice(city: Dictionary, children: Array, buildings: Array) -> String:
	# Resolve ties deterministically without consuming the campaign RNG.
	var seed_index := absi(int(city.get("id", 0)) * 17 + int(city.get("c", 0)) * 3 + int(city.get("r", 0)))
	var choice: String = children[seed_index % children.size()]
	var team := int(city.team)
	var realm: Dictionary = city.economy.realms[team]
	var priority := ""
	if realm.get("needsShortage", false):priority = "food"
	elif realm.get("housingShortage", false):priority = "building"
	elif not city.get("training", []).is_empty():priority = "army"
	else:
		for b: Dictionary in buildings:
			if not b.get("ready", false) and not b.get("disabled", false) and float(b.get("hp", 0.0)) > 0.0:
				priority = "building"
				break
	for id: String in children:
		if float(_nodes[id].bonus.get(priority, 0.0)) > float(_nodes[choice].bonus.get(priority, 0.0)):choice = id
	return choice

static func tick(city: Dictionary, age: int, seconds: float, buildings: Array = [], auto: bool = false) -> void:
	# Once per shared simulation interval, never triggered by UI or camera.
	if seconds <= 0.0 or not is_finite(seconds) or city.is_empty() or city.has("districtOf"):return
	var current := _current(city)
	var children := _next(current)
	if children.is_empty():return
	var sites := buildings if not buildings.is_empty() else _buildings(city)
	var rate := _sum(_sources(city, sites, age))
	if rate <= 0.0:return
	var points := minf(BANK_LIMIT, _points(city) + rate * seconds / 60.0)
	if not city.get("faithV1") is Dictionary:
		city.faithV1 = {"path":[], "points":0.0}
	city.faithV1.points = points
	if auto and int(city.get("team", 0)) > 0:
		var next: Dictionary = _nodes[children[0]]
		if age >= int(next.min_age) and points + 0.000001 >= float(next.cost):
			choose(city, age, _ai_choice(city, children, sites))

## Benefits are calculated from the owning city's committed path. No
## multiplier creates stock or bypasses material and staffing requirements.
static func work_factor(game: Dictionary, context: Dictionary, kind: String) -> float:
	var city := context
	if context.has("districtOf"):
		for owner: Dictionary in game.get("cities", []):
			if int(owner.get("id", -1)) == int(context.districtOf) and int(owner.team) == int(context.team):
				city = owner
				break
	var current := _current(city)
	if current.is_empty():return 1.0
	var bonus: Dictionary = _nodes[current].total
	if kind == "fisher":
		return 1.0 + minf(0.32, float(bonus.get("food", 0.0)) + float(bonus.get("fishing", 0.0)))
	if kind in FOOD_WORK:return 1.0 + float(bonus.get("food", 0.0))
	if kind in CRAFT_WORK:return 1.0 + float(bonus.get("craft", 0.0))
	match kind:
		"well":return 1.0 + float(bonus.get("water", 0.0))
		"lumber":return 1.0 + float(bonus.get("timber", 0.0))
		"quarry", "basic_stone":return 1.0 + float(bonus.get("stone", 0.0))
	return 1.0

## Snapshot ordinary hometown training when an encounter starts, after
## garrisons and heroes join. A conquered city never buffs its former army.
static func prepare_battle(game: Dictionary, battle: Dictionary) -> void:
	var home := {}
	for city: Dictionary in game.get("cities", []):
		var bonus := factor(city, "army") - 1.0
		if bonus > 0.0:home[int(city.id)] = {"team":int(city.team), "bonus":bonus}
	var units: Array = game.get("units", [])
	for squad: Dictionary in battle.get("squads", []):
		squad.erase("cityDrillV1")
		var index := int(squad.get("source", -1))
		if index < 0 or index >= units.size() or squad.has("heroId"):continue
		var unit: Dictionary = units[index]
		if unit.has("heroId") or not unit.has("cityId"):continue
		var school: Dictionary = home.get(int(unit.cityId), {})
		if not school.is_empty() and int(school.team) == int(unit.team) and int(unit.team) == int(squad.team):
			squad.cityDrillV1 = school.bonus

## Passive city choices survive a raid. Hero magic is conditional: check
## the venue, owning age and actual named person again at the moment of use.
static func _has_worship(city: Dictionary, age: int) -> bool:
	var team := int(city.get("team", -1))
	if team < 0:return false
	for site: Dictionary in _buildings(city):
		var kind: String = site.get("type", "")
		if not WORSHIP_AGES.has(kind) or age < int(WORSHIP_AGES[kind]):continue
		if site.get("virtual", false) or site.get("disabled", false) or not site.get("ready", false):continue
		if float(site.get("hp", 0.0)) > 0.0 and int(site.get("team", team)) == team:return true
	return false

static func hero_school(game: Dictionary, city: Dictionary, hero: Dictionary) -> String:
	var current := _current(city)
	if current.is_empty() or not _nodes[current].hero or city.has("districtOf"):return ""
	if hero.has("armyId") or hero.has("soldiers") or hero.has("hp") or hero.has("menCount"):return ""
	if int(hero.get("id", -1)) < 0:return ""
	var team := int(city.get("team", -1))
	var ages: Array = game.get("ages", [])
	if team < 0 or team >= ages.size() or int(ages[team]) < int(_nodes[current].min_age):return ""
	for person: Dictionary in game.get("roamingHeroesV1", {}).get("heroes", []):
		if is_same(person, hero) and _has_worship(city, int(ages[team])):
			return _nodes[current].path[0]
	return ""

static func ward(game: Dictionary, city: Dictionary, hero: Dictionary) -> String:
	if hero.get("phase") != "intercept" or not hero.get("path", []).is_empty():return ""
	if int(hero.get("city", -1)) != int(city.get("id", -2)) or int(hero.get("team", -1)) != int(city.get("team", -2)):return ""
	return _current(city) if hero_school(game, city, hero) == "oath" else ""
