extends SceneTree
const Sites=preload("res://scripts/house_site_plans.gd")
const Lot=Sites.FreeLot
const Budget=preload("res://scripts/house_family_budget.gd")
const Properties=preload("res://scripts/city_properties.gd")
const Ops=preload("res://scripts/building_operations.gd")
const Trade=preload("res://scripts/world_merchants.gd")
const Economy=preload("res://scripts/economy_rules.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(label)

func town(id:int,c:int)->Dictionary:
	var economy:=Economy.initial_state(id,"inland",1)
	economy.realms[0].pop=7
	economy.buildings=[{"type":"market","ready":true,"hp":350,"x":20,"z":12,"team":0}]
	var city:={"id":id,"c":c,"r":1,"team":0,"name":"Linn","economy":economy,"familyAccounts":{"4":{"gold":200.}},"world":{"resources":[],"workers":{}}}
	Trade.city_stock(city).merge({"wood":85.,"stone":78.,"cutstone":20.,"clay":46.,"gems":0.,"gold":45.},true)
	return city

func road(a:Dictionary,b:Dictionary,_team:int)->Array:
	var route:Array=[]
	var c:=int(a.c)
	while c!=int(b.c):
		c+=signi(int(b.c)-c);route.append({"c":c,"r":a.r})
	return route

func _initialize():run.call_deferred()
func run()->void:
	var hub:=town(1,3);var source:=town(2,18)
	var stock:=Trade.city_stock(hub)
	var nav:=LocalNavigation.new(-32,-32,65,65,func(_x,_z):return true)
	var plain:=Sites.fit_automatic("house@2",Vector2.ZERO,[0.],nav,[],[],stock,[1])
	check(plain.has("parcel"),"Ordinary frontage has a usable lot")
	if not plain.has("parcel"):quit(1);return
	var box:=Lot.bounds(plain.parcel)
	var edge:=floori(box.end.x)-1
	for z in range(floori(box.position.y)-2,ceili(box.end.y)+2):
		var x:=edge if z<1 else edge+1
		nav.heat[str(nav.index(x,z))]=32.
	var cut:=Sites.fit_automatic("house@2",Vector2.ZERO,[0.],nav,[],[],stock,[1])
	check(cut.has("parcel") and cut.design.lotArea<plain.design.lotArea,"Diagonal street trims an actual lot")
	if not cut.has("parcel"):quit(1);return
	for vertex in cut.parcel:
		check(nav.road_strength(nav.index(vertex.x,vertex.y))<4.,"Yard stays off street")
	var deep:=Sites.fit_automatic("house@2",Vector2.ZERO,[0.],nav,[],[],stock,[1],PackedVector4Array(),8.)
	check(deep.has("design"),"Deepened yard is feasible")
	if not deep.has("design"):quit(1);return
	check(deep.design.lotArea>cut.design.lotArea and deep.gate.distance_to(cut.gate)<.01,"Dragging adds a rear garden without moving the gate")
	var blocked:=Sites.fit_automatic("house@2",Vector2.ZERO,[0.],nav,[{"type":"field","width":30.,"depth":30.,"x":0.,"z":0.,"hp":50.}],[],stock,[1])
	check(blocked.has("error"),"A field cannot be claimed")
	var waterfront:=LocalNavigation.new(-32,-32,65,65,func(x,z):return z>=-5 or x<0)
	var shore:=Sites.fit_automatic("house@2",Vector2.ZERO,[0.],waterfront,[],[],stock,[1])
	check(shore.has("parcel") and shore.design.lotArea<plain.design.lotArea,"Water cuts off one corner")
	var home:={"type":"house","x":0.,"z":0.,"buildingRotationV228":0.,"hp":350.,"ready":true,"team":0,"housePlanMode":0,"houseDesignV354":cut.design}
	var saved:Dictionary=JSON.parse_string(JSON.stringify(home))
	var outline:=Sites.saved_parcel(saved)
	for i in outline.size():check(outline[i].distance_to(cut.parcel[i])<.002,"Saved border is identical to preview")
	check(Sites.overlaps_private({"type":"field","width":4.,"depth":4.,"x":0,"z":-3},[saved]),"Later construction respects a family's land")
	check(Sites.fit_automatic("house@2",Vector2.ZERO,[0.],nav,[home],[],stock,[0]).has("error"),"No overlapping neighboring claim")
	var cash:Dictionary=hub.familyAccounts["4"]
	check(Budget.shapes(2,{"gold":0.},stock)==[0] and Budget.shapes(2,cash,stock)[0]==1,"Both the purse and the stock set the tier")
	check(Budget.shapes(2,{"gold":300.},stock,true)==[2,1,0] and Budget.shapes(2,{"gold":7.},stock,true)==[0],"Prosperous AI infill can commission the third preset")
	var poor:=Budget.quote(2,0,{"plank":40},{"gold":2})
	check(poor.wall=="plank" and poor.cost=={"plank":12},"Available boards select real timber siding and real cost")
	var rich:=Budget.quote(2,1,stock,cash)
	check(rich.cost.has("cutstone") and rich.finish!="","Local fine masonry itemized")
	var estate:Dictionary={"gold":2.};hub.familyAccounts["5"]=estate
	var before:=float(stock.gold)
	Budget.pay(hub,"5",12.,{})
	check(estate.gold==0 and estate.housingDebt==10 and stock.gold==before+2,"Starter credit transfers only the amount received")
	estate.gold+=2.;Budget.repayment(estate,2.,stock)
	check(is_equal_approx(estate.housingDebt,9.3),"Debt repaid from wages")
	hub.economy.buildings.append(home)
	Budget.pay(hub,"4",rich.fee,home)
	var state:={"cities":[hub,source],"ages":[2],"research":[{"known":[]}],"shipments":[],"nextShipment":0,"time":5.}
	var upgrade:=Ops.house_upgrade_preview(state,hub,home)
	check(upgrade.has("fee"),"Actual renovation has a private material quote")
	if upgrade.has("fee"):
		var balance:=float(cash.gold)
		var action:=Ops.upgrade_house(state,hub,home)
		check(action.has("upgrade") and is_equal_approx(cash.gold,balance-upgrade.fee) and Sites.saved_parcel(home)==outline,"Renovation paid once, keeps existing plot")
	cash.gold=200.
	check(Budget.finish_court(hub,home,2)!="valmis" and cash.get("materialOrder","")=="gems","Rich owner orders a missing exclusive material")
	var foreign:=Trade.city_stock(source);foreign.gems=25.
	var no_route:=func(_a,_b,_t):return null
	check(not Trade.family_shipment(state,hub,[source],no_route,[],PackedInt32Array(),{}) and cash.gold==200.,"Impossible journey is free of charges")
	var cash_before:=float(cash.gold)
	check(Trade.family_shipment(state,hub,[source],road,[],PackedInt32Array(),{}),"Real funded shipment dispatched")
	if state.shipments.is_empty():quit(1);return
	check(cash.gold<cash_before and foreign.gems==23 and not cash.has("privateMaterials") and not home.houseDesignV354.has("luxuryInlay"),"No delivery before arrival")
	check(not Trade.family_shipment(state,hub,[source],road,[],PackedInt32Array(),{}),"No duplicate order")
	state=JSON.parse_string(JSON.stringify(state))
	hub=state.cities[0];home=hub.economy.buildings.back();cash=hub.familyAccounts["4"]
	for i in 350:
		if state.shipments.is_empty():break
		var cargo:Dictionary=state.shipments[0]
		state.time+=30.
		Trade.advance(state,cargo,30.,func(_t,_p):return true)
		Trade.receive(state,cargo)
	check(state.shipments.is_empty() and cash.get("privateMaterials",{}).get("gems",0)==2.,"Saved convoy reaches the family after resting")
	check(Budget.finish_court(hub,home,2)=="valmis" and home.houseDesignV354.luxuryInlay=="gems" and cash.privateMaterials.gems==0.,"Delivered goods installed once")
	var end_gold:=float(cash.gold)
	check(Budget.finish_court(hub,home,2)=="" and cash.gold==end_gold,"No duplicate spending")
	preload("res://scripts/house_plan_model.gd").clear_cache()
	print("HOUSEHOLD_LOTS checks=",checks," failures=",failures)
	quit(1 if failures else 0)
