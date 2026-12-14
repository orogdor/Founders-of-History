extends SceneTree
# godot --headless -s tests/realm_overview.gd
const Overview=preload("res://scripts/realm_overview.gd")
const Rural=preload("res://scripts/ai_rural.gd")
const Research=preload("res://scripts/research_rules.gd")
const District=preload("res://scripts/district_context.gd")
const Hud=preload("res://scripts/web_hud.gd")
var checks:=0
var failed:=0
func check(condition:bool,description:String)->void:
	checks+=1
	if not condition:
		push_error(description)
		failed+=1

class View extends Node:
	var city_created:=true
	var detail_mode:=false
	var settler_mode:=false
	var detail_inspection:=false
	var selected:=Vector2i(-1,-1)
	var detail_district:Dictionary={}
	var active_city_index:=0
	var game:Dictionary

func location(id:int,pop:int,stock:Dictionary)->Dictionary:
	return {"name":"Town "+str(id),"id":id,"team":0,"economy":{"realms":[{"pop":pop,"resources":stock}],"buildings":[]},"districts":{},"wellbeingHouseholds":{"food":2.}}

func building(kind:String)->Dictionary:
	return {"type":kind,"ready":true,"hp":100.,"x":4.,"z":0.}

func _initialize()->void:
	var city:=location(2,8,{"bread":4.,"grain":10.,"wood":8.,"plank":1.,"gold":200.,"wine":5.})
	var other:=location(7,4,{"meat":12.,"stone":10.,"amber":3.})
	var enemy:=location(8,400,{"bread":1000.,"clay":1000.,"wine":100.})
	enemy.team=1
	city.economy.buildings.append(building("school"))
	var district:={"economy":{"buildings":[building("library")]}}
	District.attach(city,district)
	city.districts["1:1"]=district
	var game:={"cities":[city,other,enemy],"ages":[2,1],"research":[{"known":["apprenticeship"]}]}
	var view:=View.new()
	var hud:=Hud.new()
	view.game=game
	hud.host=view
	check(hud.scope_id()==-1,"World view scoped to selection")
	var world:=Overview.scope(game,hud.scope_id())
	check(Overview.number(79.999999)=="80" and Overview.amount(79.999999)=="80","Header and breakdown disagree near a whole unit")
	check(Overview.amount(61.17)=="61.17","Fractional stocks should not be truncated")
	check(world.cities.size()==2 and world.population==12,"Only owned cities count")
	check(world.totals.food==23. and world.pantry==4.,"Meals and private food must be separate")
	check(world.totals.materials==19. and world.stock.gold==200.,"Gold counted as building supplies")
	check(world.totals.luxury==8. and not world.stock.has("clay"),"Foreign stock visible")
	check(is_equal_approx(world.totals.science,Research.science_rate(game,0)),"Science must match real simulation")
	view.detail_mode=true
	check(hud.scope_id()==city.id,"Local map ignored")
	var local:=Overview.scope(game,hud.scope_id())
	check(local.local and local.totals.food==11. and local.totals.materials==9. and local.totals.luxury==5.,"Local stock incorrect")
	check(is_equal_approx(local.totals.science,8.*.5*2.*1.5*1.15),"Local school and district library")
	view.active_city_index=1
	check(hud.scope_id()==other.id and is_equal_approx(Overview.scope(game,hud.scope_id()).totals.science,4.*.5*1.15),"City switch")
	view.detail_inspection=true
	check(hud.scope_id()==-1,"Unowned inspection disclosed stock")
	view.selected=Vector2i(1,1)
	check(hud.scope_id()==city.id,"Read-only district of a different owned city")
	view.detail_district=district
	check(hud.scope_id()==city.id,"Selecting a district should show its parent")
	var cargo:=Overview.scope({"ages":[0],"research":[{"known":[]}],"cities":[]},-1,{"bread":9.})
	check(cargo.settler and cargo.totals.food==9. and cargo.totals.science==0.,"Migration")
	view.free()
	hud.free()
	growth()
	print("REALM_OVERVIEW ",checks," checks · ",failed," failures")
	quit(1 if failed>0 else 0)

func growth()->void:
	var parent:={"id":1,"c":1,"r":1,"team":1,"economy":{"realms":[{},{"pop":40}],"buildings":[]},"districts":{}}
	var border:={"2:1":parent,"4:1":parent}
	var close:={"c":2,"r":1,"economy":{"buildings":[building("mill")]}}
	var village:={"c":4,"r":1,"economy":{"buildings":[building("fisher")]}}
	parent.districts={"2:1":close,"4:1":village}
	check(Rural.settlement_sites(parent,border).is_empty(),"First houses must remain in town")
	for i in 12:parent.economy.buildings.append(building("house"))
	check(Rural.settlement_sites(parent,border).front().ctx.c==2,"Should expand into neighbouring district")
	close.economy.buildings.append(building("house"))
	check(Rural.settlement_sites(parent,border).front().ctx.c==4,"Mature town should seed a village")
	var lots:=[{"x":95.,"z":90.},{"x":40.,"z":20.},{"x":12.,"z":0.}]
	var order:=Rural.village_frontages(lots,village)
	check(order.size()==2 and order[0].x==12. and lots[0].x==95.,"Choose nearby street without changing shared survey")
	village.economy.buildings[0].disabled=true
	check(Rural.settlement_sites(parent,border).size()==1,"Closed job cannot seed a village")
	village.economy.buildings[0].disabled=false
	border.erase("4:1")
	check(Rural.settlement_sites(parent,border).size()==1,"Must own village tile")
	border["4:1"]=parent
	village.economy.buildings.append(building("house"))
	village.economy.buildings.back().ready=false
	check(Rural.settlement_sites(parent,border).is_empty(),"Finish pending housing first")
	check(Rural.village_kind(parent,village).is_empty(),"Unfinished home labelled as village")
	village.economy.buildings.back().ready=true
	village.economy.buildings.append(building("house"))
	check(Rural.village_kind(parent,village)=="Fishing village","Developed fishing village missing")
	var map:=preload("res://scripts/world_city_layout.gd")
	var sites:Array=village.economy.buildings
	check(map.has_homes(sites) and map.clearances(sites,Vector2.ZERO,1,false).size()==3,"Clear only the three actual village buildings")
	check(not map.has_homes([sites[0]]),"A lone fishery was treated as residential")
	village.economy.buildings.back().hp=0.
	check(Rural.village_kind(parent,village).is_empty(),"Ruined homes kept a stale village marker")
	parent.team=0
	check(Rural.settlement_sites(parent,border).is_empty(),"Player should control their own plots")
