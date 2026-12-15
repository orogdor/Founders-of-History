extends RefCounted

const PRIORITIES := {
	"balanced": ["Balanced", "Normal division of labour."],
	"supplies": ["Stock up on food and water", "Food, water and gathering get more workers."],
	"building": ["Build faster", "Builders and wood and stone producers get more workers."],
	"defense": ["Prepare to defend", "Watchtowers, gates and training get more workers."],
}
const ROLES := {
	"trade": "General settlement",
	"food": "Farming village",
	"timber": "Forest village",
	"industry": "Mining settlement",
	"craft": "Craft town",
	"port": "Harbour town",
	"energy": "Energy industry",
}
const FOOD := ["hunter","fisher","farm","mill","bakery","watermill","windmill","pasture","vegetable_garden","orchard","dairy"]
const MATERIALS := ["lumber","forester","quarry","saw","mason","claypit"]
const DEFENSE := ["watchtower","stonetower","keep","gatehouse","siegeworkshop","smith","bronze_foundry","armor_workshop"]
const ROLE_JOBS := {
	"food": FOOD,
	"timber": ["lumber","saw","forester","cartwright"],
	"industry": ["mine","coal","coppermine","tinmine","gem_mine","smelter","steelworks"],
	"craft": ["pottery_kiln","weaver","jeweler","silk_weaver","mason","merchant_house","master_workshop"],
	"port": ["fisher","dock","harbor","trade_yard","warehouse","merchant_house"],
	"energy": ["oilwell","refinery","powerplant","engineworks"],
}

static func priority(city: Dictionary) -> String:
	var key := str(city.get("laborPriority", "balanced"))
	return key if PRIORITIES.has(key) else "balanced"

static func role(city: Dictionary) -> String:
	var key := str(city.get("economicRole", "trade"))
	return key if ROLES.has(key) else "trade"

static func job_bonus(city: Dictionary, type: String) -> int:
	var bonus := 22 if type in ROLE_JOBS.get(role(city), []) else 0
	match priority(city):
		"supplies":
			if type in FOOD or type == "well": return bonus + 70
		"building":
			if type in MATERIALS: return bonus + 45
		"defense":
			if type in DEFENSE: return bonus + 78
	return bonus

static func sheltering(city: Dictionary) -> bool:
	return bool(city.get("shelterHerds", false))
