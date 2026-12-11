extends SceneTree
# CLI arguments: first seed, number of campaigns, ticks per campaign.
# The conservation scenarios have no producers or sinks for the marked
# commodities. Include even temporarily stranded wares and travelling cash.
const W=preload("res://scripts/world_merchants.gd")
const A=preload("res://scripts/market_access.gd")
const MARKED:=["wood","grain","fish","grapes","wine","milk","amber","cloth","cinnamon","sugar","cheese"]
var rng:=RandomNumberGenerator.new()
var checks:=0
var failed:=false
var caravans:=0
var steps:=0
var scenario:=0
var frame:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok and not failed:
		failed=true
		push_error("seed=%d tick=%d %s"%[scenario,frame,message])

func road(a:Dictionary,b:Dictionary,_team:int)->Array:
	var cursor:=Vector2i(a.c,a.r)
	var path:=[]
	while cursor!=Vector2i(b.c,b.r):
		if cursor.x!=int(b.c):cursor.x+=signi(int(b.c)-cursor.x)
		else:cursor.y+=signi(int(b.r)-cursor.y)
		path.append({"c":cursor.x,"r":cursor.y})
	return path

func building(kind:String)->Dictionary:
	return {"type":kind,"team":0,"hp":100.,"assigned":1.,"ready":true,"x":1.,"z":1.}

func setup(seed_id:int)->Dictionary:
	scenario=seed_id
	rng.seed=seed_id
	var age:=posmod(seed_id,7)
	var state:={"cities":[],"time":0.,"ages":[age],"research":[{"known":[]}],"landmarks":[],"shipments":[],"nextShipment":1}
	for i in rng.randi_range(3,8):
		var economy:=W.Economy.initial_state(i+1,"inland",1)
		economy.buildings=[building("hall"),building("market"),building("warehouse"),building("cellar")]
		if i%2==0:economy.buildings.append(building("inn"))
		var city:={"id":i+1,"team":0,"name":"Market %d"%i,"c":1+i*3,"r":rng.randi_range(1,6),"economy":economy,"world":{"resources":[],"workers":{}}}
		var stock:=W.city_stock(city)
		stock.clear()
		stock.gold=500.
		economy.realms[0].pop=rng.randi_range(4,17)
		for key:String in MARKED:
			if A.DATA.data.goods.has(key) and not A.eligible(key,age):continue
			stock[key]=rng.randi_range(14,32) if rng.randf()<.4 else 0
		stock.wood=156. if i==0 else 0.
		stock.grain=0. if i==0 else 44.
		state.cities.append(city)
	W.agree(state,state.cities[1],state.cities[0],"wood",70.)
	return state

func tally(sum:Dictionary,stock:Dictionary)->void:
	for key:String in stock:
		var qty:=float(stock[key])
		check(qty>=-.00001 and is_finite(qty),"invalid %s %s"%[key,qty])
		if key in MARKED or key=="gold":sum[key]=float(sum.get(key,0))+qty

func audit(state:Dictionary)->Dictionary:
	var totals:={}
	for city:Dictionary in state.cities:
		tally(totals,W.city_stock(city))
		check(city.get("tradeHistory",[]).size()<=48,"history limit")
	var active:={}
	for cargo:Dictionary in state.shipments:
		tally(totals,cargo.goods)
		tally(totals,{"gold":cargo.get("purse",0)})
		if cargo.has("traderId"):
			check(not active.has(int(cargo.traderId)),"merchant dispatched twice")
			active[int(cargo.traderId)]=true
	for trader:Dictionary in state.get("freeTraders",[]):
		tally(totals,trader.goods)
		tally(totals,{"gold":trader.cash})
		totals.gold-=64.
	return totals

func run(seed_id:int,ticks:int)->void:
	var state:=setup(seed_id)
	var starting:=audit(state)
	var dt:float=[3.,9.,15.,35.,60.][seed_id%5]
	for i in ticks:
		frame=i
		steps+=1
		state.time+=dt
		if i%67==0:
			var town:Dictionary=state.cities[rng.randi_range(1,state.cities.size()-1)]
			W.Taxes.set_rate(town,"visitor",rng.randf_range(0,.15))
			W.Taxes.set_rate(town,"independent",rng.randf_range(0,.12))
			W.agree(state,town,state.cities[0],"wood",rng.randi_range(16,90))
		if i%109==55:state.cities[1].tradeDisabled=true
		if i%109==75:state.cities[1].tradeDisabled=false
		if i%71==21:
			state=JSON.parse_string(JSON.stringify(state,"",true,true))
		W.tick(state,dt,road,func(_team,_point):return i%101!=43)
		if i%5==0 or i==ticks-1:
			var sum:=audit(state)
			for key:String in starting:
				check(absf(float(starting[key])-float(sum.get(key,0)))<.0001,"unbalanced %s %.6f != %.6f"%[key,starting[key],sum.get(key,0)])
		if failed:return
	caravans+=int(state.nextShipment)-1
	check(state.nextShipment>1,"no shipments")
	check(not state.get("freeTraders",[]).is_empty(),"no independent merchants")

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var first:=int(args[0]) if args.size()>0 else 1
	var count:=int(args[1]) if args.size()>1 else 7
	var ticks:=int(args[2]) if args.size()>2 else 160
	for i in count:
		run(first+i,ticks)
		if failed:break
	print("TRADE_ENDURANCE first=%d runs=%d ticks=%d dispatches=%d checks=%d success=%s"%[first,count,steps,caravans,checks,not failed])
	quit(1 if failed else 0)
