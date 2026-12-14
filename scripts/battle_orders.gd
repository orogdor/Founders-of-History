extends RefCounted

const Contact = preload("res://scripts/battle_contact.gd")
const Formations = preload("res://scripts/battle_formations.gd")
const Field = preload("res://scripts/battle_state.gd")

static func group_of(unit: Dictionary) -> String:
	var role := Contact.troop_role(unit.kind)
	if role in ["cavalry", "vehicle"]: return "mounted"
	if role in ["ranged", "siege"]: return "missile"
	return "foot"

static func available(unit: Dictionary) -> bool:
	return int(unit.team) == 0 and (int(unit.source) >= 0 or unit.has("heroId")) and float(unit.hp) > 0 and not unit.get("reserve", false) and not unit.get("retreated", false)

static func can_order(unit: Dictionary) -> bool:
	return available(unit) and not unit.get("routing", false)

static func release_post(unit: Dictionary) -> void:
	unit.erase("orderedPost")
	unit.erase("fixedFacing")

static func attack(unit: Dictionary, enemy: Dictionary, elapsed: float) -> void:
	release_post(unit)
	if Formations.FORMATIONS.get(unit.get("formation",""), {}).get("hold", false):
		Formations.set_formation(unit, "line", elapsed, false)
	unit.attackTargetSource = enemy.source
	unit.target = null
	unit.manualOrder = false
	unit.advance = true

# Return a destination per squad. Each rank keeps its current lateral order,
# with room for its formation footprint and a second rank for missile troops.
static func destinations(units: Array, center: Vector2, heading: float) -> Dictionary:
	var front := []
	var back := []
	var forward := Vector2(sin(heading), cos(heading))
	var lateral := Vector2(forward.y, -forward.x)
	var points := {}
	for unit in units:
		if group_of(unit) == "missile": back.append(unit)
		else: front.append(unit)
	for rank: Array in [front, back]:
		rank.sort_custom(func(a, b):
			return Vector2(a.x,a.z).dot(lateral) < Vector2(b.x,b.z).dot(lateral))
		var widths := []
		var total := 0.0
		for unit in rank:
			var mounted := group_of(unit) == "mounted"
			var formation: Dictionary = Formations.FORMATIONS.get(unit.get("formation",""), Formations.FORMATIONS.line)
			var width := maxf(6.0, float(formation.columns) * (6.2 if unit.kind == "chariot" else 4.1 if mounted else float(formation.width)) + 2.0)
			widths.append(width)
			total += width
		var offset := -total * 0.5
		for i in rank.size():
			var pos := center + lateral * (offset + float(widths[i]) * 0.5)
			if rank == back and not front.is_empty(): pos -= forward * 13.0
			points[int(rank[i].source)] = {"x":pos.x, "z":pos.y}
			offset += float(widths[i])
	return points

static func move(unit: Dictionary, point: Dictionary, facing: Variant, nav: Variant) -> bool:
	var field: Dictionary = Field.FIELD
	if not Rect2(field.minX,field.minZ,field.maxX-field.minX,field.maxZ-field.minZ).has_point(Vector2(point.x,point.z)):
		return false
	if nav != null:
		if not nav.is_open(point.x, point.z):
			var open_point: Variant = nav.nearest(point, 6)
			if open_point == null: return false
			point = open_point
		if not nav.reachable(unit, point): return false
	release_post(unit)
	unit.target = point
	unit.attackTargetSource = null
	unit.advance = false
	unit.manualOrder = true
	if facing != null:
		unit.orderedPost = true
		unit.fixedFacing = float(facing)
	return true
