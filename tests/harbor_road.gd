extends SceneTree

const Link=preload("res://scripts/harbor_road.gd")
const Roads=preload("res://scripts/world_roads.gd")
const Patrols=preload("res://scripts/road_patrols.gd")
const Raids=preload("res://scripts/world_raids.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
var checks:=0
var failed:=0
var territory_allocation:={"territory":{}}
var grid:=[]
var game:={"time":0.,"seed":1542,"cities":[],"ages":[2,2],"armies":[],"landmarks":[]}

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func district_land_path(_from,_to,_team,_city)->Array:
	return [{"c":1,"r":0},{"c":2,"r":0}]

func _initialize()->void:
	var stock:={"wood":100.,"plank":100.,"stone":100.}
	var pier:={"type":"dock","hp":100,"ready":true,"cargoYard":true,"harborOffice":true,"assigned":2,"portCalls":5}
	var port:={"c":0,"r":0,"team":0,"economy":{"buildings":[pier]}}
	var city:={"id":5,"team":0,"c":2,"r":0,"districts":{"0:0":port},"economy":{"realms":[{"resources":stock,"pop":100}]}}
	game.cities.append(city)
	for col in 3:grid.append({"land":true,"mountain":false})
	check(Link.quote(self,city,port).is_empty(),"no shortcuts through unowned land")
	territory_allocation.territory["1:0"]={"team":1,"id":2}
	check(not Link.order(self,city,port,1),"no construction through rival")
	territory_allocation.territory["1:0"]={"team":0,"id":5}
	check(not Link.consider(self,city,port),"no automatic player construction")
	game.ages[0]=0
	check(not Link.order(self,city,port,1),"stone age")
	game.ages[0]=1
	check(Link.order(self,city,port,1),"road order")
	check(not Link.order(self,city,port,1) and stock.wood==96 and stock.stone==90,"paid only once")
	game.time=35.
	Link.tick(self)
	check(game.portRoads.size()==1,"construction propagates from dock")
	var a:={"c":0,"r":0}
	var b:={"c":1,"r":0}
	var c:={"c":2,"r":0}
	check(Roads.road_boost(game,a,b,game.time)>1.65 and Roads.road_boost(game,b,c,game.time)==1.,"only built sections carry traffic")
	port.harborRoad=JSON.parse_string(JSON.stringify(port.harborRoad))
	game.time=70.
	Link.tick(self)
	check(port.harborRoad.stage==1 and game.portRoads.size()==2,"save and resume")
	check(Roads.visual_network(game,{},false).is_empty(),"fog")
	check(Roads.visual_network(game,{},true).size()==2,"paved route appears without traffic")
	check(not Link.order(self,city,port,2),"iron gated walls")
	game.ages[0]=2
	check(Link.order(self,city,port,2),"long walls")
	pier.assigned=0
	game.time=270.
	Link.tick(self)
	check(port.harborRoad.work==0.,"missing staff pauses work")
	pier.assigned=2
	game.time=400.
	Link.tick(self)
	var key:=Roads.road_key(a,b)
	check(game.portRoads[key].secure and port.harborRoad.stage==2,"staffed guard")
	check(Roads.visual_network(game,{},true).all(func(edge):return edge.longWalls),"visual walls")
	var camp:={"c":1,"r":0,"kind":"village","id":"port"}
	for n in 100:
		camp.id=str(n)
		if Raids.is_raider(camp):break
	game.landmarks.append(camp)
	var cart:={"to":5,"team":0,"c":1,"r":0,"goods":{"fish":8.}}
	Patrols.passage(game,cart,a)
	check(cart.goods.fish==8. and city.get("portEscorts",0)==1,"port patrol blocks raiders")
	var wrong:=cart.duplicate(true)
	wrong.team=1
	Patrols.passage(game,wrong,a)
	check(wrong.goods.fish==6.,"no foreign patrol benefit")
	var side:=cart.duplicate(true)
	Patrols.passage(game,side,{"c":1,"r":1})
	check(side.goods.fish==6.,"no benefit on intersecting road")
	grid[1].river=true
	game.time+=11.
	Link.tick(self)
	check(game.portRoads.is_empty(),"impassable crossing")
	grid[1].bridge=true
	game.time+=11.
	Link.tick(self)
	check(game.portRoads.size()==2,"bridge reopens route")
	pier.disabled=true
	game.time+=11.
	Link.tick(self)
	check(not game.portRoads[key].secure,"no free protection")
	city.districts.clear()
	game.time+=11.
	Link.tick(self)
	check(game.portRoads.is_empty(),"lost port invalidates index")
	# A second harbor can borrow the neighboring town's demand, but
	# not other players' traffic, closed piers or trade several tiles away.
	var neighbor:={"c":1,"r":0,"team":0,"economy":{"buildings":[]}}
	var coast:={"c":2,"r":0,"team":0,"economy":{"buildings":[]},"districts":{"1:0":neighbor}}
	var landing:={"type":"dock","hp":100,"ready":true,"portCalls":4}
	coast.economy.buildings=[landing]
	check(Link.nearby_demand(coast,neighbor),"busy coast justifies feeder")
	coast.c=4
	check(not Link.nearby_demand(coast,neighbor),"no remote traffic")
	coast.c=2
	coast.team=1
	check(not Link.nearby_demand(coast,neighbor),"no rival traffic")
	coast.team=0
	landing.disabled=true
	check(not Link.nearby_demand(coast,neighbor),"no traffic from closed dock")
	landing.disabled=false
	landing.portCalls=3
	check(not Link.nearby_demand(coast,neighbor),"small unproven route")
	print("HARBOR_ROAD checks=",checks," failed=",failed)
	quit(1 if failed>0 else 0)
