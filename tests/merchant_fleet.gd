extends SceneTree

const RouteCard = preload("res://scripts/trade_route_card.gd")
const Merchants = preload("res://scripts/world_merchants.gd")
const Fleet = preload("res://scripts/merchant_models.gd")
const Traffic = preload("res://scripts/detail_travellers.gd")
const Grid = preload("res://scripts/campaign_grid.gd")
const Naval = preload("res://scripts/naval_rules.gd")
const Main = preload("res://scripts/main.gd")

class RiverBank extends Node3D:
	var river_segments := [[Vector2(-40,-8),Vector2(45,-8),29.4,29.4]]

class TradeMap extends Main:
	var ocean := false
	func _ready() -> void:
		pass
	func detail_rendered_height(_x:float,_z:float) -> float:
		return -1. if ocean else 6.

var checks := 0
var failures := 0
var completed := 0

func check(ok:bool,message:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func town(id:int,c:int) -> Dictionary:
	var economy := Merchants.Economy.initial_state(id,"inland",1)
	economy.buildings=[]
	for kind in ["hall","market","warehouse","dock"]:
		economy.buildings.append({"type":kind,"team":0,"hp":100.,"assigned":1.,"ready":true,
			"x":1.,"z":1.,"shoreAngle":0.})
	economy.realms[0].pop=4
	economy.realms[0].resources={"gold":120.,"water":50.,"bread":50.,"stone":12. if id==1 else 0.}
	return {"id":id,"team":0,"name":"Market %d"%id,"c":c,"r":4,"economy":economy,
		"world":{"resources":[],"workers":{}}}

# A short feeder road to the first port, then a mandatory crossing.
func feeder(a:Dictionary,b:Dictionary,_team:int) -> Variant:
	if a.c==b.c and a.r==b.r:return []
	if a.c==1 and b.c==2:return [{"c":2,"r":4}]
	return null

func detour(a:Dictionary,b:Dictionary,_team:int)->Variant:
	if a.c==b.c:return []
	if a.c!=2 or b.c!=8:return null
	var path:=[]
	for x in range(2,9):path.append({"c":x,"r":5})
	path.append({"c":8,"r":4})
	return path

func port_choice(game:Dictionary,port:Dictionary,destination:Dictionary,grid:Array,distances:PackedInt32Array)->void:
	var plan:=func():return Merchants.merchant_route(game,port,destination,0,detour,grid,distances,"visitor",12.)
	var water:=func(leg):return leg.mode=="sea"
	var legs:Array=plan.call()
	check(legs.any(water),"Clear harbor beats the detour")
	var sea:Dictionary=legs.filter(water)[0]
	check(is_equal_approx(sea.handlingSeconds,12./Merchants.Ports.BARE_RATE),"Handling included in route quote")
	game.shipments=[{"id":7,"portStage":"working","portKey":"3:8:4","goods":{"wood":125.}}]
	legs=plan.call()
	check(not legs.any(water),"A backed-up berth makes the road quicker")
	var dock:=Merchants.Ports.landing(destination)
	dock.harborOffice=true
	dock.assigned=3.
	legs=plan.call()
	check(legs.any(water),"Staffed harbor wins back freight")
	sea=legs.filter(water)[0]
	var time:=Merchants.Exchange.trip_cost(Merchants,game,destination,legs)
	check(is_equal_approx(time.time,137./Merchants.Ports.rate(dock)),"Queue drains during sailing")
	dock.erase("harborOffice")
	dock.assigned=1.
	game.shipments.clear()

func exercise(host:TradeMap,traffic:Node3D,age:int) -> void:
	var river := age==0
	var source := town(1,1)
	source.economy.buildings.pop_back()
	var port := town(2,2)
	var destination := town(3,8)
	var known := ["fishing"] if river else ["fishing","shipbuilding"]
	var game := {"cities":[source,port,destination],"time":0.,"ages":[age],
		"research":[{"known":known}],"landmarks":[],"shipments":[],"nextShipment":2}
	host.game=game
	host.grid=[]
	for r in Grid.ROWS:
		for c in Grid.COLS:
			var wet := r==4 and c>=3 and c<=7
			var cell := {"c":c,"r":r,"land":not wet or river,"h":10.,"river":wet and river}
			if wet and river:
				cell.riverWidth=7.
				if c<7:cell.riverTo={"c":c+1,"r":4}
			host.grid.append(cell)
	host.world_height_samples.resize(host.grid.size())
	host.world_height_samples.fill(10.)
	host.world_river_graph=Fleet.River.prepare(host.grid,53)
	var distances := Naval.sea_distances(host.grid)
	var p := Vector2i(3,4)
	check(not Naval.sea_allowed(host.grid,distances,["fishing"],p),"Early naval lock")
	check(Naval.sea_allowed(host.grid,distances,["fishing"],p,true)==river,"Dugout river restriction")
	check(not Naval.sea_allowed(host.grid,distances,[],p,true),"Fishing required")
	if river:
		var at:=4*Grid.COLS+4
		var cell:Dictionary=host.grid[at]
		cell.riverTo={"c":4,"r":3}
		check(Naval.sea_path(host.grid,distances,known,p,Vector2i(7,4),true)==null,"No shortcuts between catchments")
		cell.riverTo={"c":5,"r":4}
		cell.riverWidth=5.
		check(Naval.sea_path(host.grid,distances,known,p,Vector2i(7,4),true)==null,"Narrow stream")
		cell.riverWidth=7.
	port.economy.buildings.back().disabled=true
	check(Merchants.merchant_route(game,source,destination,0,feeder,host.grid,distances)==null,"Dock required")
	port.economy.buildings.back().disabled=false
	if age==3:port_choice(game,port,destination,host.grid,distances)
	var legs:Variant=Merchants.merchant_route(game,source,destination,0,feeder,host.grid,distances)
	check(legs!=null and legs.size()>=3,"Feeder and water route")
	if legs==null:return
	var cargo := {"id":1,"merchantV87":true,"team":0,"to":3,"from":1,"homeCity":3,"goods":{"stone":12.},
		"legs":legs,"leg":0,"path":legs[0].path.duplicate(true),"mode":legs[0].mode,"rangeLeft":32,
		"travelClock":0.,"shiftSteps":0,"fees":[],"c":1,"r":4,"purse":0.}
	Merchants.city_stock(source).stone-=12.
	game.shipments.append(cargo)
	host.ocean=false
	var permit := func(_team,_where):return true
	Merchants.advance(game,cargo,.1,permit,host.grid,distances)
	traffic.center=Vector2i(1,4)
	host.detail_mode=true
	traffic.sync()
	var wagon:Node3D=traffic.entries["trade:1"].root.get_node("MerchantWagon")
	check(wagon.get_meta("model_key")=="road_%d"%age,"Road model")
	check(wagon.get_node("Load").visible,"Visible freight")
	cargo.goods={}
	traffic.sync()
	check(not wagon.get_node("Load").visible,"Empty cart")
	cargo.goods={"stone":12.}
	traffic.sync()
	check(wagon.get_node("Load").visible,"Reload without rebuilding")
	check(wagon.get_parent().has_node("DraughtAnimal")== (age in [1,2,3,4]),"Draught animal")
	check(wagon.get_meta("axles").size()==[0,1,2,1,2,2,3][age],"Axle count")
	Merchants.advance(game,cargo,.03,permit,host.grid,distances)
	traffic.sync()
	if age>0:
		check(absf(wagon.get_node("Axle0").rotation.x)>.001,"Wheels turn")
		var angle:float=wagon.get_node("Axle0").rotation.x
		traffic.sync()
		check(wagon.get_node("Axle0").rotation.x==angle,"No slip at rest")
	host.detail_mode=false
	host.update_merchant_markers()
	var icon:Node3D=host.merchant_markers["1"]
	check(icon.get_child(0).get_meta("model_key")=="road_%d"%age,"Road world marker")
	Merchants.advance(game,cargo,120.,permit,host.grid,distances)
	for i in 3:
		if cargo.mode=="sea" or not cargo.path.is_empty():break
		Merchants.receive(game,cargo)
	check(cargo.mode=="sea","Transfer to merchant boat")
	Merchants.advance(game,cargo,float(cargo.get("restLeft",0.))+2.25,permit,host.grid,distances)
	check(cargo.c==3 and not cargo.blocked,"Vessel sailing")
	# Reload the shipment mid-voyage without storing scene nodes.
	cargo=JSON.parse_string(JSON.stringify(cargo))
	game.shipments[0]=cargo
	host.update_merchant_markers()
	check(icon.get_child_count()==1 and icon.get_child(0).get_meta("model_key")=="sea_%d"%age,"World vessel")
	host.ocean=not river
	host.detail_mode=true
	traffic.center=Vector2i(3,4)
	traffic.sync()
	var vessel:Node3D=traffic.entries["trade:1"].root.get_node("MerchantVessel")
	check(vessel.get_meta("model_key")=="sea_%d"%age,"Detail vessel")
	check(vessel.get_node("Load").visible,"Cargo aboard")
	check(vessel.get_node("Wake").visible and not icon.get_child(0).has_node("Wake"),"Wake only in detail view")
	check(RouteCard.progress(cargo)>0. and RouteCard.progress(cargo)<1.,"Journey progress")
	for mode in ["sea","road"]:
		check(RouteCard.artwork(mode,age).get_width()==272,"Era route artwork")
	if river:
		check(vessel.get_parent().position.y>1.,"Elevated river")
		var downstream := Fleet.channel(host,cargo)
		var reverse := cargo.duplicate(true)
		reverse.c=4
		reverse.path=[{"c":3,"r":4}]
		var upstream := Fleet.channel(host,reverse)
		check(upstream.point.is_equal_approx(downstream.point) and upstream.direction.dot(downstream.direction)<0.,"Upstream")
	else:
		check(vessel.get_parent().position.y==0.,"Waterline")
	Fleet.update(vessel,{},1.,0.,true)
	check(not vessel.get_node("Load").visible,"No phantom cargo")
	if age==3:
		game.ages[0]=4
		traffic.sync()
		check(traffic.entries["trade:1"].root.get_node("MerchantVessel").get_meta("model_key")=="sea_4","Upgrade during voyage")
		game.ages[0]=3
		traffic.sync()
		var second:=Fleet.make(true,age,1,false)
		var primary:=Fleet.make(true,age,0,false)
		check(second.get_node("Body").mesh==primary.get_node("Body").mesh,"Mesh shared between teams")
		check(second.get_node("Body").material_override!=primary.get_node("Body").material_override,"Distinct livery")
		second.free()
		primary.free()
	Merchants.advance(game,cargo,60.,permit,host.grid,distances)
	check(cargo.path.is_empty() and cargo.c==8,"Arrival")
	Merchants.receive(game,cargo)
	check(cargo.has("unloadAt") and game.shipments.size()==1,"Unloading queue")
	traffic.center=Vector2i(8,4)
	host.ocean=not river
	traffic.sync()
	check(not traffic.entries["trade:1"].root.get_node("MerchantVessel/Wake").visible,"No wake at dock")
	if river:
		check(traffic.entries["trade:1"].root.position.y>1. and traffic.entries["trade:1"].root.position.z==-8.,"Dock on an elevated bank")
	check(traffic.entries["trade:1"].root.position.z< -4.,"Tied up alongside pier")
	game.time+=10.
	Merchants.receive(game,cargo)
	var stock:=Merchants.city_stock(destination)
	check(is_equal_approx(RouteCard.progress(cargo),stock.stone/12.),"Unloading progress matches stock")
	check(stock.stone>0. and stock.stone<12. and is_equal_approx(stock.stone+cargo.goods.stone,12.),"Partial delivery")
	game.time+=100.
	Merchants.receive(game,cargo)
	check(is_equal_approx(stock.stone,12.) and game.shipments.is_empty(),"Delivered once")
	traffic.sync()
	host.detail_mode=false
	host.update_merchant_markers()
	check(traffic.entries.is_empty() and host.merchant_markers.is_empty(),"Remove delivered markers")
	completed+=1
	print("Age ",age," delivered ",stock.stone)

func other_traffic(host:TradeMap,traffic:Node3D) -> void:
	host.game.ages[0]=6
	var cargo := {"id":2,"c":1,"r":4,"path":[],"goods":{"wood":2.},"team":0}
	host.game.shipments=[cargo]
	traffic.center=Vector2i(1,4)
	host.ocean=false
	for mode in ["rail","air"]:
		cargo.mode=mode
		host.detail_mode=true
		traffic.sync()
		check(traffic.entries["trade:2"].kind==mode,"Keep "+mode+" freight")
		host.detail_mode=false
		host.update_merchant_markers()
		check(not host.merchant_markers["2"].has_node("MerchantWagon"),"Keep "+mode+" world marker")
	host.game.shipments=[]
	host.game.ships=[{"id":2,"c":1,"r":4,"path":[],"kind":"transport","hp":30,"team":0}]
	host.ocean=true
	host.detail_mode=true
	traffic.sync()
	check(not traffic.entries["fleet:2"].root.has_node("MerchantVessel"),"Keep naval transports separate")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	Grid.set_size(Vector2i(12,9))
	var host:=TradeMap.new()
	host.process_mode=Node.PROCESS_MODE_DISABLED
	root.add_child(host)
	host.detail_root=RiverBank.new()
	host.add_child(host.detail_root)
	host.merchant_root=Node3D.new()
	host.world_mesh_samples=PackedFloat32Array()
	host.add_child(host.merchant_root)
	host.world_vegetation=Main.WorldVegetation.new()
	host.world_vegetation.host=host
	host.add_child(host.world_vegetation)
	var traffic:=Traffic.new()
	host.add_child(traffic)
	traffic.setup(host,Vector2i.ZERO)
	for age in 7:exercise(host,traffic,age)
	other_traffic(host,traffic)
	host.free()
	check(completed==7,"All seven journeys completed")
	print("MERCHANT_FLEET ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
