extends SceneTree

const Economy = preload("res://scripts/economy_rules.gd")
const BuildingOperations = preload("res://scripts/building_operations.gd")
const Feedback = preload("res://scripts/build_feedback.gd")

func _initialize() -> void:
	call_deferred("run")

func town() -> Dictionary:
	var economy := Economy.initial_state(12345)
	economy.buildings = [{"type":"hall", "team":0, "x":0.0, "z":0.0, "hp":1200, "ready":true}]
	economy.realms[0].resources.wood = 40.0
	return {"id":0, "team":0, "economy":economy, "world":{"workers":{}}}

func run() -> void:
	var city := town()
	var stock: Dictionary = city.economy.realms[0].resources
	var passable := func(_x, _z, _team):return true
	var first := Economy.place_building(city.economy, 0, "house", Vector2(10.0, 0.0), passable)
	if first.has("error") or stock.wood != 30.0 or stock.stone != 16.0:
		fail("Queuing a family home should reserve 10 wood and 2 stone exactly once")
		return
	if not Economy.place_building(city.economy, 0, "house", Vector2(10.0, 0.0), passable).has("error") or stock.wood != 30.0 or stock.stone != 16.0:
		fail("Retrying the same location changed the resource stock")
		return
	var removed := BuildingOperations.remove({}, city, first.building)
	if removed.get("refund", {}) != {"wood":10.0,"stone":2.0} or stock.wood != 40.0 or stock.stone != 18.0:
		fail("An untouched construction should restore all reserved materials")
		return
	if not BuildingOperations.remove({}, city, first.building).has("error") or stock.wood != 40.0:
		fail("Removing the same construction again returned resources twice")
		return
	var partial := Economy.place_building(city.economy, 0, "house", Vector2(10.0, 0.0), passable)
	partial.building.materialsRemaining = 6.0
	partial.building.erase("constructionReservation")
	removed = BuildingOperations.remove({}, city, partial.building)
	if removed.get("refund", {}) != {"wood":5.0,"stone":1.0} or stock.wood != 35.0 or stock.stone != 17.0:
		fail("A legacy construction should refund only the remaining material")
		return
	var finished := Economy.place_building(city.economy, 0, "house", Vector2(10.0, 0.0), passable)
	finished.building.ready = true
	removed = BuildingOperations.remove({}, city, finished.building)
	if not removed.get("refund", {}).is_empty() or stock.wood != 25.0 or stock.stone != 15.0:
		fail("Demolishing a finished house refunded materials")
		return
	var cost := {"wood":12.0, "bread":5.0}
	var supplies := {"wood":4.0, "meat":14.0}
	if Feedback.shortage(supplies, cost) != {"wood":8.0}:
		fail("The price display must count alternate foods toward meal costs")
		return
	print("OPENING_CONSTRUCTION_OK")
	quit()

func fail(message: String) -> void:
	push_error(message)
	quit(1)
