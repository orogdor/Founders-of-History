extends SceneTree
const Nav=preload("res://scripts/local_navigation.gd")
const Economy=preload("res://scripts/economy_rules.gd")

func _initialize()->void:
	var host=load("res://scripts/main.gd").new()
	# This probe never enters the tree. Give the two pre-created scene
	# nodes the same lifetime as the host even when _ready never runs.
	host.add_child(host.fantasy_sites)
	host.add_child(host.mythic_world)
	var nav:=Nav.new(-50,-45,101,91,func(_x:int,_z:int):return true)
	var hall:={"type":"hall","x":0.,"z":0.,"team":0,"hp":350,"ready":true}
	var town:={"economy":Economy.initial_state(5150),"world":{"resources":[],"heat":{},"heatLast":{},"trailChanges":3.}}
	town.economy.buildings=[hall]
	for key in ["wood","stone","bread","gold"]:town.economy.realms[0].resources[key]=1000.
	nav.bind_world(town.world)
	nav.rebuild(town.economy.buildings,town.world.resources)
	var center:={"type":"house","x":23.,"z":0.,"team":0,"ready":false,"hp":350}
	var inside:=str(nav.index(23.,0.))
	var outside:=str(nav.index(23.,9.))
	town.world.heat[inside]=14.;town.world.heat[outside]=20.
	town.world.heatLast[inside]=3.;town.world.heatLast[outside]=3.
	var original:Dictionary=town.world.duplicate(true)
	var can_reach:bool=host.civic_door_reachable({"nav":nav},town,center)
	if not can_reach or original!=town.world:
		push_error("A reachable preview changed the real trail or a timestamp")
		host.free();quit(1);return
	var placed:=Economy.place_building(town.economy,0,"house",Vector2(23.,0.),func(_x,_z,_team):return true,Callable(),true)
	if placed.has("error"):
		push_error("Building command failed: "+str(placed))
		host.free();quit(2);return
	nav.rebuild(town.economy.buildings,town.world.resources)
	if town.world.heat.has(inside) or town.world.heatLast.has(inside) or town.world.heat.get(outside)!=20. or town.world.heatLast.get(outside)!=3. or town.world.trailChanges!=4.:
		push_error("Placed house must clear only its blocked road cell")
		host.free();quit(3);return
	host.free()
	print("PLACE_ROAD_OK preview preserved trail, actual placement removed only covered cell")
	quit()
