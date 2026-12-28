extends SceneTree

const Charter=preload("res://scripts/village_charter.gd")
const Rural=preload("res://scripts/ai_rural.gd")
const Villages=preload("res://scripts/village_economy.gd")
const Labor=preload("res://scripts/labor_allocation.gd")
const Delivery=preload("res://scripts/district_builders.gd")
const Nav=preload("res://scripts/local_navigation.gd")
var game:={"time":0.}
var territory_allocation:={"territory":{"3:5":{"id":1},"5:7":{"id":1}}}
var town:={"c":5,"r":5,"id":1,"team":0,"economy":{"buildings":[],"realms":[{"pop":10,"resources":{"wood":30,"stone":10}}]},"districts":{}}
var failures:=0
var blocked:=false

func check(test:bool,what:String)->void:
	if not test:
		failures+=1
		printerr("FAIL ",what)

func city_cell_data(site):
	return {"land":true,"mountain":false,"deposits":{"wood":site.c==3,"game":site.r==7}}

func district_land_path(_origin,_site,_team,_town):
	return null if blocked else [{},{}]

func city_build_error(_ctx,_kind):
	return ""

func district_context_at(city,at,_create):
	var key:=Charter.District.key(at)
	if not city.districts.has(key):
		city.districts[key]={"c":at.x,"r":at.y,"id":1,"economy":{"buildings":[]}}
	return city.districts[key]

func ensure_city_runtime(_ctx):
	return {}

func place_ai_building(ctx,_runtime,kind,city,_preview,_budget):
	var stock:Dictionary=city.economy.realms[0].resources
	var cost:Dictionary=Charter.Economy.DATA.data.buildings[kind].cost
	if not Charter.Economy.can_afford(stock,cost):return false
	for key in cost:stock[key]-=cost[key]
	ctx.economy.buildings.append({"type":kind,"hp":100,"ready":false})
	return true

func _initialize():
	var initial:=town.duplicate(true)
	var sites:=Charter.proposals(self,town)
	Charter.tick(self,town)
	check(sites.size()==2 and town==initial,"Read-only choice of two sites, no spending without approval")
	check(Charter.wood_with_home(sites)==53 and Charter.wood_with_home([])==0,"Cheapest village plus a city home is advice, not a payment")
	var site:Dictionary=sites.filter(func(row):return row.type=="lumber")[0]
	check(Charter.approve(self,town,site) and not Charter.approve(self,town,site),"Approval cannot be duplicated")
	var ctx:Dictionary=town.districts["3:5"]
	var built:Array=ctx.economy.buildings
	var stock:Dictionary=town.economy.realms[0].resources
	check(built.size()==1 and stock.wood==0,"Only one paid workplace")
	built[0].ready=true
	game.time=30.
	Charter.tick(self,town)
	check(town.villageOrderV1.missing.wood==10 and built.size()==1,"No free houses")
	stock.wood=30.
	blocked=true
	game.time=60.
	Charter.tick(self,town)
	check(built.size()==1 and stock.wood==30,"Route rechecked")
	blocked=false
	for i in 4:
		game.time+=30.
		Charter.tick(self,town)
	check(built.size()==3 and stock.wood==10 and Rural.village_kind(town,ctx)=="","Two paid houses do not make a village until built")
	built[1].ready=true
	built[2].ready=true
	game.time+=30.
	Charter.tick(self,town)
	check(not town.has("villageOrderV1"),"Completed plan retires")
	Villages.review(town,game.time)
	ctx.villageStore={"wood":4.}
	built[0].timberExhausted=true
	Villages.review(town,game.time+40.)
	check(ctx.village.has("idleSince") and ctx.villageStore.wood==4 and not Rural.village_kind(town,ctx).is_empty(),"Keep settled homes and stock during a shutdown")
	var recovery:=Charter.proposals(self,town)
	check(not recovery.any(func(row):return row.c==3),"Never duplicate the exhausted timber site")
	built[0].timberExhausted=false
	Villages.review(town,game.time+50.)
	check(not ctx.village.has("idleSince") and ctx.village.kind=="Woodland village","Reopen without founding a duplicate")
	built[2].hp=0
	Villages.review(town,game.time+60.)
	check(not ctx.has("village"),"No phantom settlement after destruction")
	town.buildersAssigned=2
	town.economy.buildings=[{"type":"house","ready":false,"hp":20},{"type":"well","ready":false,"hp":20}]
	check(Labor.opening_crew(town,{"pop":10,"housingCapacity":10},2.)==1. and Labor.opening_crew(town,{"pop":10,"foodShortage":true},2.)==0.,"Only spare paid labour on urgent homes")
	check_detour()
	check_assignments()
	print("VILLAGE_CHARTER ",failures)
	quit(failures)

func check_detour():
	var open:=Nav.new(-24,-24,49,49,func(_x,_z):return true)
	var split:=Nav.new(-24,-24,49,49,func(x,_z):return absi(x)>2)
	open.rebuild([],[])
	split.rebuild([],[])
	var w:={"x":-14,"z":0,"c":1,"r":1,"team":0,"materialLoad":12.}
	var to:={"c":2,"r":1}
	var endpoint:={"x":5,"z":6}
	var lookup:=func(_tile):return {}
	var nav_for:=func(_ctx,_worker):return open
	var path:=func(_from,dest,_team):return [dest]
	var route:=Delivery.around_seam(w,to,endpoint,split,open,lookup,nav_for,path)
	check(route.size()==3 and route.back()==to and w.materialLoad==12,"Detour over three adjacent real edges preserves the load")
	var closed:=func(_from,_dest,_team):return null
	check(Delivery.around_seam(w,to,endpoint,split,open,lookup,nav_for,closed).is_empty(),"No route through inaccessible territory")

func check_assignments():
	var realm:={"pop":10,"housingCapacity":10}
	var city:={"team":0,"c":1,"r":1,"economy":{"realms":[realm]},"villageOrderV1":{"c":3,"r":1,"type":"lumber"}}
	var far:={"c":3,"r":1,"villageWork":true}
	var jobs:=[{"ctx":city,"building":{"type":"quarry","x":2,"z":2},"index":0},{"ctx":city,"building":{"type":"house","x":1,"z":1},"index":1},{"ctx":far,"building":{"type":"lumber"},"index":0}]
	var workers:=[{"c":1,"r":1},{"c":1,"r":1}]
	var picks:=BuilderSim.assign_sites(city,jobs,workers,2)
	check(picks.has(1) and picks.has(2),"Urgent home and approved rural order receive separate workers")
	workers[1].materialJob="1:1:0"
	workers[1].materialLoad=5.
	picks=BuilderSim.assign_sites(city,jobs,workers,2)
	check(picks[1]==0 and picks[0]==1,"A loaded cart is never redirected")
	realm.housingCapacity=15
	realm.resources={"wood":12}
	jobs[0].building.type="lumber"
	picks=BuilderSim.assign_sites(city,jobs,[{"c":1,"r":1},{"c":1,"r":1}],2)
	check(picks.has(0) and picks.has(2),"Finish the local wood supply while founding a remote village")
