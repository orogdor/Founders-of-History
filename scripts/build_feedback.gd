extends RefCounted

const Economy = preload("res://scripts/economy_rules.gd")

static func cost_for(type: String) -> Dictionary:
	return Economy.DATA.data.buildings.get(type, {}).get("cost", {})

static func shortage(stock: Dictionary, cost: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key in cost:
		if key == "bread":
			continue
		var missing := float(cost[key]) - float(stock.get(key, 0.0))
		if missing > 0.0:
			result[key] = missing
	if cost.has("bread"):
		var available := 0.0
		for key in Economy.DATA.data.food_nutrition:
			var consumed := float(cost.get(key, 0.0)) if key != "bread" else 0.0
			available += maxf(0.0, float(stock.get(key, 0.0)) - consumed) * float(Economy.DATA.data.food_nutrition[key])
		var missing := float(cost.bread) - available
		if missing > 0.0:
			result.bread = missing
	return result

static func format(resources: Dictionary) -> String:
	var parts := PackedStringArray()
	for key in resources:
		var value := float(resources[key])
		var display := str(roundi(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % (ceilf(value * 10.0) / 10.0)
		var name := "Toit" if key == "bread" else str(Economy.DATA.data.resource_names.get(key, key))
		parts.append("%s %s" % [name, display])
	return ", ".join(parts)

static func cost_line(cost: Dictionary) -> String:
	return "Tasuta" if cost.is_empty() else format(cost)
