extends SceneTree
const Housing=preload("res://scripts/ai_housing.gd")
const Streets=preload("res://scripts/town_streets.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Builder=preload("res://scripts/builder_sim.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
const Ground=preload("res://scripts/settlement_ground.gd")
var checks:=0
var failures:=0
func check(value:bool,message:String)->void:
	checks+=1
	if not value:failures+=1;push_error(message)
func _initialize()->void:
	var civic:Array=[{"type":"hall","x":0.,"z":0.,"hp":350.}]
	var yaw:float=Housing.frontage_yaws(Vector2(24,0),civic,{})[0]
	check(Vector2(sin(yaw),cos(yaw)).dot(Vector2.LEFT)>.99,"A village house entrance faces its shared center")
	var road:Dictionary={Vector2i(2,1):[Vector2(24,18)]}
	yaw=Housing.frontage_yaws(Vector2(24,0),civic,road)[0]
	check(Vector2(sin(yaw),cos(yaw)).dot(Vector2.DOWN)>.99,"An established nearby road takes precedence over the distant center")
	check(Streets.traffic_budget(120)>Streets.traffic_budget(12),"Growing streets retain regular usage instead of disappearing in a long queue")
	check(Streets.traffic_budget(2000)<=8 and Streets.traffic_budget(1)==1,"Street updates remain bounded and do not duplicate a sole link")
	check(Streets.traffic_weight(32,10)>4.,"Normal village traffic survives the decay interval between sampled links")
	check(Streets.traffic_weight(10000,100)<=19.2,"Aggregate traffic remains bounded for huge road networks")
	var house:Dictionary={"type":"house","x":0.,"z":0.,"aiAutoHouse":true,"houseDesignV354":Sites.design("house@2",1,0)}
	var yard:=Sites.parcel("house@2",1,Vector2.ZERO,0.);var outer:=yard[0].lerp(yard[1],.5)*.8
	var world:Dictionary={"resources":[{"kind":"tree","x":outer.x,"z":outer.y,"amount":10.},{"kind":"tree","x":60.,"z":60.,"amount":10.},{"kind":"ore","x":0.,"z":0.,"amount":100.}]}
	Builder.clear_footprint(world,house)
	check(world.resources[0].get("removed",false),"Automatic Roman courtyard clears intruding wild vegetation")
	check(not world.resources[1].get("removed",false) and not world.resources[2].get("removed",false),"Courtyard clearance preserves distant forest and mineral deposits")
	var farmland:Dictionary={"resources":[{"kind":"tree","x":20.,"z":12.,"amount":10.},{"kind":"tree","x":30.,"z":12.,"amount":10.}]}
	Builder.clear_footprint(farmland,{"type":"field","x":0.,"z":0.,"width":48.,"depth":32.})
	check(farmland.resources[0].get("removed",false) and not farmland.resources[1].get("removed",false),"Fields clear the full cultivated footprint and preserve surrounding forest")
	for i in 12:
		var village:Dictionary={"id":"village-"+str(i),"kind":"village","villageType":"peaceful"}
		if Discoveries.village_type(village)=="raiders":continue
		var buildings:=Discoveries.village_layout(village)
		check(buildings==Discoveries.village_layout(village),"Village layout is stable across save and view reloads")
		check(buildings.filter(func(b):return b.type=="field").size()==2,"Peaceful village has agricultural plots outside its inhabited core")
		for a in buildings.size():
			for b in range(a+1,buildings.size()):
				var first:Dictionary=buildings[a];var second:Dictionary=buildings[b]
				var sa:Variant=Nav.clearance(first);var sb:Variant=Nav.clearance(second)
				if sa==null or sb==null:continue
				check(absf(first.x-second.x)>=float(sa.rx)+float(sb.rx) or absf(first.z-second.z)>=float(sa.rz)+float(sb.rz),"Village buildings do not intersect")
	var gates_and_market:Array=[
		{"type":"market","x":0.0,"z":0.0,"hp":100,"ready":true},
		{"type":"gatehouse","x":-25.0,"z":0.0,"hp":100,"ready":true},
		{"type":"house","x":25.0,"z":0.0,"hp":100,"ready":true}]
	check(Streets.connections(gates_and_market).any(func(link):return link.kind=="market-approach"),"Gates build up the market approach")
	var open:=Nav.new(-20,-20,41,41,func(_x,_z):return true)
	var path_cells:Dictionary={open.index(8,0):true}
	check(Ground.connection(open,Vector2.ZERO,path_cells,[])==Vector2(8,0),"Doorway meets the existing street")
	var field:Dictionary={"x":4.0,"z":0.0,"width":3.0,"depth":8.0,"buildingRotationV228":PI/3,"freeRotationV243":true}
	check(Ground.connection(open,Vector2.ZERO,path_cells,[field])==Vector2.ZERO,"No path through a rotated field")
	open.paint(4,0,1.0,4.0,false)
	check(Ground.connection(open,Vector2.ZERO,path_cells,[])==Vector2.ZERO,"No path through the wall")
	check(load("res://scripts/main.gd").can_instantiate(),"Game integration compiles")
	print("TOWN_FRONTAGE ",checks," checks, ",failures," failures");quit(1 if failures else 0)
