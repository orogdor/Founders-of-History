extends "res://tests/living_realms.gd"
const W=preload("res://scripts/world_merchants.gd")
const Fleet=preload("res://scripts/ai_navy.gd")
const Settlers=preload("res://scripts/ai_settlement.gd")
const Board=preload("res://scripts/town_notice_board.gd")

func openings()->void:
	var s:=world()
	var c:Dictionary=s.cities[0]
	s.time=320.
	s.research=[{"known":["settlement"]},{},{}]
	s.armies=[{"team":0,"id":2,"c":1,"r":5}]
	s.units=[{"kind":"scout","armyId":2,"team":0,"hp":100}]
	c.economy.realms[0].housingCapacity=12
	Board.observe(s)
	s.time+=6.
	Board.observe(s)
	for kind:String in ["housing","explore","village_plan"]:
		check(Board.items(s).filter(func(e):return e.kind==kind).size()==1,"Offer once "+kind)
	var intro:Dictionary=Board.items(s).filter(func(e):return e.kind=="intro")[0]
	check(Board.set_first_priority(s,intro,"building") and c.laborPriority=="building" and intro.read,"Allocate by the player's choice")
	check(not Board.set_first_priority(s,intro,"supplies") and c.laborPriority=="building","Do not replay earlier decisions")
	s.armies[0].path=[{"c":2,"r":5}]
	check(Board.idle_scout(s)==null,"Do not override new orders")
	c.villageTrips=1
	s.time+=6.
	Board.observe(s)
	check(Board.items(s).front().kind=="village_trade","First real arrival")
	s.time+=8.
	Board.observe(s)
	check(Board.items(s).filter(func(e):return e.kind=="village_trade").size()==1,"No duplicate cart tips")

	var home:Dictionary=c.economy.realms[0]
	home.pop=13
	home.resources.merge({"stone":28.,"wood":60.,"bread":15.},true)
	check(not Board.expedition_ready(s,c),"Do not recommend taking the last bread")
	home.resources.bread=70.
	s.time+=6.
	Board.observe(s)
	check(Board.items(s).any(func(e):return e.kind=="expedition"),"Full stores unlock the expedition hint")
	s.cities.append(town(8,0))
	s.time+=6.
	Board.observe(s)
	check(Board.items(s).front().kind=="supply_network" and Board.items(s).front().city==8,"Point to the new town's stock policy")

func vessels()->void:
	var old:=Vector2i(W.Grid.COLS,W.Grid.ROWS)
	W.Grid.set_size(Vector2i(44,7))
	var cells:=[]
	# A narrow channel, a disconnected lake, an occupied beach and a
	# single viable landing beyond the old search radius.
	for r in 7:
		for c in 44:
			var wet:bool=(r==3 and c>=2 and c<=38) or (r==0 and c==16)
			var beach:bool=(r==2 and c in [2,17,19,33,37]) or (r==0 and c==15)
			cells.append({"land":not wet,"mountain":not wet and not beach,"c":c,"r":r})
	var d:=W.Naval.sea_distances(cells)
	var home:=town(1,1)
	home.c=2
	home.r=2
	var ship:={"c":2,"r":3,"team":1,"id":42,"kind":"transport","hp":90,"path":[]}
	var settler:={"id":5,"c":2,"r":2,"path":[],"team":1,"cargo":{"wood":60.}}
	var neighbor:=settler.duplicate(true)
	neighbor.id=6
	var s:={"time":1500.,"cities":[home],"settlers":[neighbor,settler],"research":[{},{"known":[]}],"landmarks":[{"kind":"village","c":17,"r":2}]}
	var territory:={"2:2":home,"19:2":{"team":2}}
	var surveyed:=[]
	var inspect:=func(_p,shore):surveyed.append(shore.c);return shore.c==37
	check(W.Naval.embark_settler(s,ship,settler).is_empty() and ship.cargo.id==5 and not neighbor.has("embarked"),"Only board the requested passenger")
	check(not Fleet.colonial_voyage(s,ship,settler,cells,d,territory,Callable(),inspect),"Shipbuilding first")
	s.research[1].known=["shipbuilding"]
	check(Fleet.colonial_voyage(s,ship,settler,cells,d,territory,Callable(),inspect),"Find a legal deep-coast route")
	check(surveyed==[33,37] and settler.get("aiRejectedSites",[])==["33:2"],"Ignore isolated basins, foreign claims, occupied and rejected beaches")
	check(ship.path.size()==35 and ship.c==2 and settler.c==2,"Planning must not teleport")
	if ship.has("landing"):
		W.Naval.advance_ship_movement(s,ship,cells,d,600.)
		check(W.Naval.disembark_settler(s,ship,ship.landing,cells,func(_t,_p):return true).is_empty(),"Physical landing")
		check(settler.c==37 and settler.r==2 and settler.cargo.wood==60 and settler.embarked==null,"Cargo arrives intact")
		check(W.Naval.embark_settler(s,ship,settler).is_empty(),"May sail again")
		territory["37:2"]={"team":2}
		s.time+=100.
		check(not Fleet.colonial_voyage(s,ship,settler,cells,d,territory,Callable(),inspect),"No empty beach")
		s.time+=70.
		check(not Fleet.colonial_voyage(s,ship,settler,cells,d,territory,Callable(),inspect),"Retry backoff")
		s.time+=20.
		check(Fleet.colonial_voyage(s,ship,settler,cells,d,territory,Callable(),inspect) and ship.resettlingAtHome and ship.landing.c==2,"Return via the actual channel")
	W.Grid.set_size(old)

func second_chance()->void:
	var s:=world()
	var home:=town(4,1)
	var realm:Dictionary=home.economy.realms[1]
	realm.pop=18
	realm.resources.merge({"water":50.,"wood":100.,"stone":55.},true)
	s.cities.append(home)
	s.settlers=[{"team":1,"id":8,"originCity":3,"path":[],"isolatedSince":2401.}]
	s.research=[{},{"known":["settlement"]},{}]
	s.nextSettler=9
	s.time=3000.
	check(Settlers.recruit(s,home).is_empty(),"No extra expedition in first ten minutes")
	s.time+=1.
	s.ages[1]=0
	check(Settlers.recruit(s,home).is_empty(),"Stranded families count against era limit")
	s.ages[1]=1
	check(Settlers.recruit(s,home).has("settler") and realm.pop==16 and realm.resources.wood==55,"Pay for a second expedition from a different town")
	check(Settlers.recruit(s,home).is_empty(),"One expedition per originating town")

func resupply()->void:
	var s:=world()
	var a:=town(1,0)
	var b:=town(2,0)
	s.cities=[a,b]
	var src:=W.city_stock(a)
	var dst:=W.city_stock(b)
	dst.bread=10.
	src.bread=52.
	b.economy.buildings.append({"type":"barracks","hp":100,"ready":true,"team":0})
	check(W.depot_reserve(b,W.buildings(b),1)==0,"Player controls priority orders")
	b.domesticOrders=true
	check(W.plan(s,path)==1 and s.shipments[0].get("domesticSupply")=="depot","Request campaign provisions from the other town")
	if s.shipments.is_empty():return
	var cart:Dictionary=s.shipments[0]
	var sent:=float(cart.goods.bread)
	check(sent>=14 and dst.bread==10 and cart.purchaseGold==0,"No credit before unloading")
	check(W.plan(s,path)==0,"No duplicate provisions already en route")
	W.advance(s,cart,600.,func(_t,_p):return true)
	W.receive(s,cart)
	W.receive(s,cart)
	check(dst.bread>=24 and is_equal_approx(src.bread+dst.bread,62.) and b.get("domesticArrivals",0)==1,"Credit once at warehouse")
	src.wood=102.
	dst.wood=1.
	check(W.plan(s,path)>0 and s.shipments[0].get("domesticSupply")=="wood","Expedite building goods")
	check(src.wood>=50 and dst.wood==1 and s.shipments[0].goods.has("wood"),"Local stocks and real travel")
	check(W.relief_load(s,b,a,18.,40.,{},24.).get("bread",0)<=dst.bread-24.,"No immediate re-export of recruitment reserve")
	var waiting:=W.urgent_material(b,W.demand(s,b),W.incoming_goods(s,b))
	check(waiting!="wood","Count material already en route")
	b.waterFetchV267=true
	dst.water=0.
	check(W.urgent_material(b,{"water":20.,"wood":40.},{})=="wood","Use the nearby spring before ordering water")
	b.economy.realms[b.team].waterShortage=true
	check(W.urgent_material(b,{"water":20.,"wood":40.},{})=="water","Actual water shortages still have priority")

func owner_change()->void:
	var s:=world()
	var hub:Dictionary=s.cities[1]
	hub.exchange={"family":"17","stock":{},"basis":{},"debt":3.,"ledger":{}}
	var cargo:={"cash":2.5,"purse":.275,"goods":{"grain":10.},"basis":7.,"returning":true,"team":1,"exchangeCity":hub.id}
	s.shipments=[cargo]
	W.Exchange.arrive(W,s,cargo,hub)
	check(s.shipments.is_empty() and hub.exchange.stock.grain==10 and hub.exchange.basis.grain==7,"Orphaned caravan unloaded")
	check(is_equal_approx(hub.exchange.unclaimedGold,2.775),"Hold money while family account is absent")
	hub.familyAccounts["18"]={"gold":4.}
	hub.economy.buildings.append({"type":"market","hp":100,"team":1,"ready":true,"assigned":1.,"ownerFamily":"18"})
	check(W.Exchange.establish(W,hub,1) and W.Exchange.establish(W,hub,1),"Exchange resumes under new family")
	check(hub.exchange.family=="18" and is_equal_approx(hub.familyAccounts["18"].gold,6.775) and not hub.exchange.has("unclaimedGold"),"Return funds only once")

func _initialize()->void:
	openings()
	vessels()
	second_chance()
	resupply()
	owner_change()
	print("EXPEDITIONS_AND_SUPPLIES ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)
