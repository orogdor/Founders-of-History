extends SceneTree

const Builders = preload("res://scripts/district_builders.gd")
const Defenses = preload("res://scripts/ai_stone_defenses.gd")
const Nav = preload("res://scripts/local_navigation.gd")

func _initialize() -> void:
	var hall := {"type":"hall", "hp":1200, "ready":true, "x":-14, "z":0}
	var city := {"c":4, "r":5, "economy":{"buildings":[hall]}}
	var virtual_hall := {"type":"hall", "hp":1200, "ready":true, "x":0, "z":0, "virtual":true}
	var east := {"c":5, "r":5, "economy":{"buildings":[virtual_hall]}}
	var split := Nav.new(-24,-24,49,49,func(x,_z):return abs(x)>2)
	var open := Nav.new(-24,-24,49,49,func(_x,_z):return true)
	var remote := Nav.new(-24,-24,49,49,func(_x,_z):return true)
	split.rebuild([hall],[])
	open.rebuild([hall],[])
	remote.rebuild([virtual_hall],[])
	var runtime := {"nav":split}
	var source := func(_town):return runtime
	var target := {"x":14,"z":0}
	assert(not Builders.can_supply_site(city,east,remote,target,source), "The virtual hall cannot supply a disconnected district")
	var gate := {"type":"woodgate","x":14,"z":0}
	var wall := {"type":"palisade","x":14,"z":0}
	for site in [gate,wall]:
		assert(not Defenses.survey_delivery(city,city,site,split,source))
		assert(not Defenses.survey_delivery(city,east,site,remote,source))
		assert(not site.has("accessEntry"))
	var warehouse := {"type":"warehouse","x":10,"z":12,"ready":false,"hp":100}
	east.economy.buildings.append(warehouse)
	remote.rebuild(east.economy.buildings,[])
	assert(not Builders.can_supply_site(city,east,remote,target,source))
	warehouse.ready=true
	assert(Builders.can_supply_site(city,east,remote,target,source))
	warehouse.hp=0
	assert(not Builders.can_supply_site(city,east,remote,target,source))
	runtime.nav=open
	assert(Builders.can_supply_site(city,east,remote,target,source))
	assert(Defenses.survey_delivery(city,east,gate,remote,source))
	print("DISTRICT_SITE_ACCESS_OK")
	quit()
