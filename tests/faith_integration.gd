extends SceneTree
# godot --headless --path . -s tests/faith_integration.gd
const Faith := preload("res://scripts/faith_rules.gd")
const Production := preload("res://scripts/production_bonuses.gd")
const Economy := preload("res://scripts/economy_rules.gd")
const Research := preload("res://scripts/research_rules.gd")
const Builder := preload("res://scripts/builder_sim.gd")
const Nav := preload("res://scripts/local_navigation.gd")
const Training := preload("res://scripts/military_training.gd")
const Encounters := preload("res://scripts/battle_encounter.gd")
const Tactics := preload("res://scripts/battle_tactics.gd")
const Heroes := preload("res://scripts/roaming_heroes.gd")
const Raids := preload("res://scripts/world_raids.gd")
const Diplomacy := preload("res://scripts/diplomacy_rules.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Faith integration: " + message)

func town(id: int, choices: Array = []) -> Dictionary:
	var economy := Economy.initial_state(3141, "tectonic", 2)
	economy.buildings = [{"type":"hall","ready":true,"hp":100.0,"x":0.0,"z":0.0,"team":0}]
	economy.realms[0].pop = 3.0
	economy.realms[0].resources = {"bread":110.0,"gold":80.0,"water":110.0,"wood":60.0}
	var city := {"team":0,"id":id,"name":"Taaramäe","c":3,"r":4,"world":{"resources":[]},"economy":economy}
	for id_choice: String in choices:
		Faith.tick(city, 2, 60.0*150.0)
		check(Faith.choose(city, 2, id_choice), "choose " + id_choice)
	return city

func construction(city: Dictionary, game: Dictionary) -> float:
	var nav := Nav.new(-40,-40,81,81,func(_x,_z):return true)
	var job := {"type":"house","x":11.0,"z":3.0,"workThisTick":0.0,"progress":0.0}
	var worker := {"workerKey":"builder:1:0","x":0.0,"z":0.0}
	var spot := Builder.work_spot(job,worker,nav)
	worker.x = spot.x
	worker.z = spot.z
	Builder.tick_worker(game,city,worker,job,1,{},nav,1.0,1.0)
	return job.progress

func training(city: Dictionary, game: Dictionary) -> float:
	var nav := Nav.new(-40,-40,81,81,func(_x,_z):return true)
	var job := {"kind":"axeman","total":45.0,"progress":0.0,"efficiency":1.0}
	city.training = [job]
	Training.new().tick(game,city,nav,1.0)
	return job.progress

func economy_checks() -> void:
	var city := town(1)
	var fresh := town(2)
	var game := {"time":0.0,"ages":[0],"cities":[city,fresh],"research":[Research.new_research()]}
	var berries := Production.basic(game, city, "berries")
	var fish := Production.workplace(game, city, "fisher", {})
	var food := Production.workplace(game, city, "farm", {})
	var wood := Production.workplace(game, city, "lumber", {})
	var river := town(1, ["nature","river_spirit"])
	game.cities[0] = river
	check(is_equal_approx(Production.basic(game,river,"berries"),berries*1.05), "gatherers")
	check(is_equal_approx(Production.workplace(game,river,"fisher",{}),fish*1.13), "fishers get additive total")
	check(is_equal_approx(Production.workplace(game,river,"farm",{}),food*1.05), "fields")
	check(is_equal_approx(Production.workplace(game,river,"lumber",{}),wood), "no unrelated boost")
	check(is_equal_approx(Production.workplace(game,fresh,"fisher",{}),fish), "not national")
	check(is_equal_approx(Faith.work_factor(game,{"districtOf":1,"team":0},"fisher"),1.13), "outlying fishing village shares parent")
	var stars := town(1, ["stars"])
	game.cities[0] = stars
	check(is_equal_approx(Research.city_science(stars).total,3.15), "reported city rate")
	game.research[0].active = "hunting"
	var cost := Research.research_cost(game,Research.DATA.data.techs.hunting)
	Research.tick_research(game,1.0)
	check(is_equal_approx(game.research[0].rate,6.15), "only one of two cities receives boost")
	check(is_equal_approx(float(game.research[0].progress.get("hunting",0.0)),6.15/60.0), "research actually advances faster")
	check(is_equal_approx(Research.research_cost(game,Research.DATA.data.techs.hunting),cost), "tech cost unchanged")
	var hearth := town(1, ["ancestors","hearth"])
	var base_work := construction(city,game)
	check(base_work > 0.0 and is_equal_approx(construction(hearth,game),base_work*1.07), "on-site builder work")
	var oath := town(1, ["oath","wall_oath"])
	var base_drill := training(city,game)
	check(base_drill > 0.0 and is_equal_approx(training(oath,game),base_drill*1.05), "actual trainer")
	for test in [city,hearth]:
		Economy.demographics_turn(test,test.economy,test.economy.buildings,true,0,10.0)
	var base_growth := float(city.economy.realms[0].growthProgress)
	check(base_growth > 0.0 and is_equal_approx(hearth.economy.realms[0].growthProgress,base_growth*1.08), "supplied city arrival progress")
	hearth.economy.realms[0].resources = {}
	hearth.economy.realms[0].growthProgress = 0.0
	Economy.demographics_turn(hearth,hearth.economy,hearth.economy.buildings,false)
	check(hearth.economy.realms[0].growthProgress == 0.0, "no growth from faith alone")
	check(hearth.economy.buildings.size() == 1, "does not add houses")

func army_checks() -> void:
	var city := town(17, ["oath"])
	var army := {"id":5,"team":0,"c":0,"r":0,"path":[]}
	var rival := {"id":6,"team":1,"c":0,"r":0,"path":[]}
	var fighters := [
		{"team":0,"cityId":17,"kind":"axeman","armyId":5,"hp":50.0},
		{"team":1,"cityId":17,"kind":"axeman","armyId":6,"hp":50.0}
	]
	var game := {"time":10.0,"cities":[city],"armies":[army,rival],"units":fighters}
	Diplomacy.set_relation(game,0,1,"war")
	var battle: Variant = Encounters.encounter(game,[{"c":0,"r":0,"land":true}])
	check(battle is Dictionary and battle.squads.size() == 2, "campaign encounter")
	if not battle is Dictionary:return
	var first: Dictionary = battle.squads[0]
	var second: Dictionary = battle.squads[1]
	var definition: Dictionary = Economy.DATA.data.troops.axeman
	var base := Tactics.tactical_stats(definition,second)
	var boosted := Tactics.tactical_stats(definition,first)
	check(not second.has("cityDrillV1") and is_equal_approx(boosted.dmg,base.dmg*1.04), "same-team hometown soldiers only")
	check(not first.has("ward") and not first.has("heroId") and not fighters[0].has("cityDrillV1"), "drill not magic or permanent unit change")
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(battle))
	Faith.prepare_battle(game,snapshot)
	check(is_equal_approx(Tactics.tactical_stats(definition,snapshot.squads[0]).dmg,boosted.dmg), "no stacking")
	first.heroId = 3
	Faith.prepare_battle(game,battle)
	check(not first.has("cityDrillV1"), "no hero double dip")

func raid_check(gift: bool) -> int:
	var city := town(7, ["oath","wall_oath","oath_hall","gate_ward"] if gift else [])
	city.economy.buildings.append({"type":"sacred_site","ready":true,"hp":100.0,"team":0})
	var game := {"time":0.0,"cities":[city],"ages":[1],"landmarks":[],"raidsV276":[]}
	var route := func(_a,_b,_t):return []
	var valid := func(_p):return true
	var raid := {"id":"r1","from":"bandit_camp","to":7,"fc":3,"fr":4,"start":0.0,"eta":160.0,"pressure":7,"age":1}
	game.raidsV276.append(raid)
	Heroes.tick(game,0.1,false,route,valid)
	var hero: Dictionary = Heroes.heroes(game)[0]
	check(hero.phase == "ask" and not raid.has("heroCoverV1"), "aid still required")
	Heroes.respond(game,0,7,"r1","supplies")
	Heroes.tick(game,0.1,false,route,valid)
	check(raid.has("heroCoverV1") and raid.heroCoverV1.has("ward") == gift, "interception resolves ward")
	var protected := Raids.defence(game,city,1,raid)
	check(bool(protected.full) == gift, "ward changes local outcome")
	raid.capital_assault = true
	check(not Raids.defence(game,city,1,raid).full, "no replacement for walls")
	return int(raid.heroCoverV1.power)

func school_checks() -> void:
	var campaign := preload("res://scripts/hero_campaign.gd")
	var commissions := preload("res://scripts/hero_quests.gd")
	var actor := {"id":0, "name":"Ash", "home":7, "age":1, "phase":"roam"}
	var place := {"type":"shrine", "team":0, "ready":true, "hp":100.0}
	var game := {"time":200.0, "ages":[1], "roamingHeroesV1":{"heroes":[actor]}}
	var city := town(7, ["nature","forest_spirit","herb_garden","grove_healer"])
	city.economy.buildings.append(place)
	game.cities = [city]
	var battle := {"heroBattleSerialV1":1, "result":"loss", "squads":[{"heroId":0,"heroName":"Ash","hp":0.0,"men":[],"team":0}]}
	campaign.settle_battle(game, battle.duplicate(true))
	check(actor.recoverUntil == 320.0, "nature recovery requires actual injury")
	place.hp = 0.0
	campaign.settle_battle(game, battle.duplicate(true))
	check(actor.recoverUntil == 380.0, "ruined venue does not shorten recovery")
	actor.erase("recoverUntil")
	city = town(7, ["stars","omens","dream_school","shadowseer"])
	city.economy.buildings.append(place)
	game.cities = [city]
	var army := {"id":3,"team":0}
	var normal := campaign.expedition_unit(game,actor,army)
	place.hp = 100.0
	var astral := campaign.expedition_unit(game,actor,army)
	check(is_equal_approx(astral.heroAttackMultiplier,normal.heroAttackMultiplier*1.10), "star gift changes only the temporary hero")
	check(not actor.has("heroAttackMultiplier"), "does not alter permanent hero gear")
	check(is_equal_approx(campaign.expedition_unit(game,actor,army).heroAttackMultiplier,astral.heroAttackMultiplier), "no repeated star boost")
	city.team = 1
	check(is_equal_approx(campaign.expedition_unit(game,actor,army).heroAttackMultiplier,normal.heroAttackMultiplier), "no benefit from a conquered home")
	city = town(7, ["ancestors","hearth","memorial_hall","spirit_guide"])
	city.economy.buildings.append(place)
	game.cities = [city]
	var q := {"id":99,"status":"return","city":7,"key":"granary_rats","mode":"hunt","count":1,"reward":2,"xp":30,"wallet":"household"}
	commissions.data(game).wallets.household = 10
	var duplicate := q.duplicate(true)
	commissions.finish(game,q,actor,city,200.0)
	check(q.earned == 56 and actor.xp == 56, "ancestral commission: 45 XP becomes 56 once")
	check(preload("res://scripts/hero_progression.gd").reward(actor,"commission:99","quest",4,true).earned == 0, "gift respects the original receipt")
	duplicate.id = 100
	place.disabled = true
	commissions.finish(game,duplicate,actor,city,210.0)
	check(duplicate.earned == 45 and actor.xp == 101, "no bonus after venue closes")

func run() -> void:
	economy_checks()
	army_checks()
	school_checks()
	var regular := raid_check(false)
	var warded := raid_check(true)
	check(warded == regular + 1, "arrived hero, +1 defence")
	print("Faith integration: %d checks; %d failures; hero cover %d -> %d." % [checks, failures, regular, warded])
	quit(1 if failures > 0 else 0)

