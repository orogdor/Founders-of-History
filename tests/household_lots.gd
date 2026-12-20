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
	var city:={"id":id,"c":c,"r":1,"team":0,"name":"Town","economy":economy,"familyAccounts":{"4":{"gold":200.}},"world":{"resources":[],"workers":{}}}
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
	var frontage:=preload("res://scripts/fortress_frontage.gd")
	var wall:={"type":"stonewall","x":0.,"z":-5.,"wallAngleV175":.17,"palisadeSpanV167":22.,"hp":350.,"ready":true,"team":0}
	var shaped:=Sites.fit_automatic("house@2",Vector2.ZERO,[0.],null,[wall],[],stock,[1],PackedVector4Array(),8.)
	check(shaped.has("parcel"),"A courtyard can fit against an angled city wall")
	if shaped.has("parcel"):
		var wall_poly:=frontage.rectangle(wall,frontage.Profile.span(wall)*.5,-frontage.Profile.depth(wall),frontage.Profile.depth(wall))
		check(Geometry2D.intersect_polygons(shaped.parcel,wall_poly).is_empty(),"The reshaped title does not claim the wall itself")
	var tower:={"type":"watchtower","x":9.,"z":-6.,"buildingRotationV228":0.,"hp":350.,"ready":true,"team":0}
	var by_tower:=Sites.fit_automatic("house@2",Vector2.ZERO,[0.],null,[tower],[],stock,[1],PackedVector4Array(),8.)
	check(by_tower.has("parcel") and not frontage.blocks_passage(by_tower.parcel,[tower]),"The tower entrance remains outside the private plot")
	var low_wallet:={"gold":.7};var funds:={"gold":0.};var book:={}
	preload("res://scripts/city_properties.gd").collect_dues(book,{"tenure":"rented"},low_wallet,funds)
	check(is_equal_approx(low_wallet.gold,.7) and is_zero_approx(funds.gold),"Rent and taxes leave a cash reserve for a poor household")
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
	# Family quotes use half-units since the housing rebalance. Test a
	# street lot with exactly enough stock to pay for the smaller shell.
	var poor:=Budget.quote(2,0,{"plank":40},{"gold":2})
	check(poor.wall=="plank" and poor.cost=={"plank":6.} and is_equal_approx(poor.fee,Budget.price(poor.cost)),"Available boards select real timber siding and real cost")
	var board_stock:={"plank":2.5}
	var small:=Budget.quote(1,0,board_stock,{}, {},true)
	check(small.wall=="plank" and small.cost=={"plank":2.5} and is_equal_approx(small.fee,Budget.price(small.cost)),"A family can buy the boards for a street house when a full-sized shell is unaffordable")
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
	var courtyards=preload("res://scripts/household_courtyards.gd")
	var building:={"x":3.,"z":2.,"type":"house","ready":true,"streetHome":true,"ownerAuto":true,"buildingRotationV228":.63}
	var original:=Sites.fit_automatic("house",Vector2(3,2),[.63],null,[],[],stock,[0])
	building.houseDesignV354=original.design
	var boundary:=Sites.saved_parcel(building)
	var contents:int=original.design.items.size()
	check(courtyards.update(building,2) and building.houseDesignV354.id=="house@2","Occupied stone-age house adopts the current shell")
	var after:=Sites.saved_parcel(building)
	check(boundary.size()==after.size() and range(after.size()).all(func(n):return after[n].distance_to(boundary[n])<.001),"Renovation keeps the titled boundary in world space")
	check(building.houseDesignV354.items.size()==contents and not courtyards.update(building,2),"Furniture survives and a second load is idempotent")
	check(building.houseDesignV354.fences.any(func(f):return f.get("domesticWall",false)) and building.houseDesignV354.fences.any(func(f):return f.kind=="gateLine" and f.open),"Courtyard has continuous walls with an open street gate")
	var open_home:=building.duplicate(true)
	open_home.houseDesignV354.fences=[]
	open_home.houseDesignV354.yardEnclosureV1="open"
	check(not courtyards.update(open_home,2) and open_home.houseDesignV354.fences.is_empty(),"An open street plot remains open on later reviews")
	var poor_quote:Dictionary=Budget.quote(2,0,stock,{"gold":0.},{},true)
	check(not Budget.add_courtyard_wall(poor_quote,stock,{"gold":0.}),"An unfunded family does not get a free courtyard wall")
	var rich_quote:Dictionary=Budget.quote(2,0,stock,{"gold":200.},{},true)
	var before_wall:=float(rich_quote.fee)
	check(Budget.add_courtyard_wall(rich_quote,stock,{"gold":200.}) and float(rich_quote.fee)>before_wall,"A funded family pays for courtyard wall materials")
	var later_town:=town(99,2)
	var later_home:=open_home.duplicate(true)
	later_home.ownerFamily="4"
	later_home.tenure="private"
	var later_cash:float=later_town.familyAccounts["4"].gold
	check(Properties.invest_courtyard_wall(later_town,later_home,2) and later_home.houseDesignV354.yardEnclosureV1=="walled" and later_town.familyAccounts["4"].gold<later_cash,"A family that later becomes wealthy can pay to enclose its own open courtyard")
	var courtyard_nav:=LocalNavigation.new(-24,-24,49,49,func(_x,_z):return true)
	courtyard_nav.rebuild([building],[])
	var visitor:={"x":18.,"z":18.}
	var reachable_yard:=false
	for z in range(-10,14):
		for x in range(-10,14):
			if not Geometry2D.is_point_in_polygon(Vector2(x,z),after):continue
			if courtyard_nav.is_open(x,z) and not courtyard_nav.is_site_open(x,z) and courtyard_nav.reachable(visitor,{"x":x,"z":z}):
				reachable_yard=true
				break
		if reachable_yard:break
	check(reachable_yard,"A resident can walk from the street into a rotated courtyard while the site remains reserved")
	var manual:=building.duplicate(true)
	manual.ownerAuto=false
	check(not courtyards.update(manual,3),"Player-controlled house keeps its chosen period")
	var street_lot:=PackedVector2Array([Vector2(-5,-5),Vector2(5,-5),Vector2(5,5),Vector2(-5,5)])
	check(Budget.shapes(2,{"gold":0.},stock,false,true)==[0],"A household without savings selects the affordable starter home")
	check(Budget.shapes(2,{"gold":200.},stock,false,true)==[1,0],"A wealthy street household can choose a larger home")
	for period_id:String in ["house@1","house@2"]:
		var starter_area:=0.
		var larger_area:=0.
		var estate_area:=0.
		for room:Dictionary in Sites.design(period_id,0,0).rooms:starter_area+=Lot.area(Sites.Geometry.room_polygon(room))
		for room:Dictionary in Sites.design(period_id,1,0).rooms:larger_area+=Lot.area(Sites.Geometry.room_polygon(room))
		for room:Dictionary in Sites.design(period_id,2,0).rooms:estate_area+=Lot.area(Sites.Geometry.room_polygon(room))
		check(larger_area>starter_area*1.5,"The larger period plan has a meaningfully larger floor area")
		check(estate_area>larger_area*1.4,"The expensive courtyard house adds real covered space")
	var street_offer:Dictionary=preload("res://scripts/historical_streets.gd").street_plot(Vector2.ZERO,Vector2.DOWN)
	var street_outline:PackedVector2Array=preload("res://scripts/land_market.gd").polygon(street_offer)
	var larger:=Sites.fit_automatic("house@2",Vector2.ZERO,[0.],null,[],[],stock,[1,0],PackedVector4Array(),1.8,false,Callable(),Callable(),street_outline,false,true)
	check(larger.has("shape") and larger.shape==1,"The larger home fits a normal street plot")
	if larger.has("parcel"):check(Geometry2D.clip_polygons(larger.parcel,street_outline).is_empty(),"The larger home does not claim ground outside its street plot")
	street_offer.width=16.5
	var wide_outline:PackedVector2Array=preload("res://scripts/land_market.gd").polygon(street_offer)
	var bronze_wide:=Sites.fit_automatic("house@1",Vector2.ZERO,[0.],null,[],[],stock,[2,1,0],PackedVector4Array(),1.8,false,Callable(),Callable(),wide_outline,true,true)
	var bronze_narrow:=Sites.fit_automatic("house@1",Vector2.ZERO,[0.],null,[],[],stock,[2,1,0],PackedVector4Array(),1.8,false,Callable(),Callable(),Lot.rect_points(Rect2(-3.2,-4.6,6.4,9.2)),true,true)
	check(bronze_wide.get("shape")==2 and bronze_narrow.get("shape")==0,"A deep wide Bronze Age plot can take the larger plan, while a narrow street site takes a starter")
	var prestige:=Sites.fit_automatic("house@2",Vector2.ZERO,[0.],null,[],[],stock,[2],PackedVector4Array(),1.8,false,Callable(),Callable(),wide_outline,true)
	check(prestige.has("shape") and prestige.shape==2,"A wealthy household can fit a courtyard house on a wide street plot")
	var claimed:=Sites.fit_automatic("house",Vector2.ZERO,[0.],null,[],[],stock,[0],PackedVector4Array(),1.8,false,Callable(),Callable(),street_lot)
	check(claimed.has("parcel") and Lot.area(claimed.parcel)>85. and Geometry2D.clip_polygons(claimed.parcel,street_lot).is_empty(),"New courtyard uses the available plot up to its inset boundary")
	var street_buildings:Array=[]
	for i in 4:
		var at:=Vector2(i*10.96,0)
		var lot:=preload("res://scripts/historical_streets.gd").street_plot(at,Vector2.DOWN)
		var fit:=Sites.fit_automatic("house@2",at,[0.],null,street_buildings,[],stock,[0],PackedVector4Array(),1.8,false,Callable(),Callable(),preload("res://scripts/land_market.gd").polygon(lot))
		check(fit.has("parcel"),"Adjacent street lot accepts a family without overlapping a title")
		if not fit.has("parcel"):quit(1);return
		courtyards.enclose(fit.design)
		street_buildings.append({"type":"house","x":at.x,"z":at.y,"streetHome":true,"ready":true,"hp":100,"houseDesignV354":fit.design,"buildingRotationV228":0.})
	var shared=preload("res://scripts/shared_yard_walls.gd")
	var paired:Dictionary=shared.effective(street_buildings)
	check(paired.size()==3,"Four adjoining courtyards use three common boundaries")
	var open_gates:=true
	for i:int in paired:
		open_gates=open_gates and paired[i].any(func(f):return f.kind=="gateLine" and f.open)
	check(open_gates,"Every adjoining courtyard retains its own street gate")
	var rail_row:Array=street_buildings.duplicate(true)
	for fence:Dictionary in rail_row[0].houseDesignV354.fences:
		if fence.get("domesticWall",false):
			fence.erase("domesticWall")
			fence.kind="rail"
	check(shared.effective(rail_row).has(1),"A new household can also reuse an existing timber yard fence")
	street_buildings[1].hp=0
	check(shared.effective(street_buildings).keys()==[3],"Demolishing the second home exposes complete boundaries on both surviving sides")
	var heading:=-1.117435
	var oblique_site:=Vector2(-11.926423,27.26399)
	var forward:=Vector2.DOWN.rotated(-heading)
	var offer:Dictionary=preload("res://scripts/historical_streets.gd").street_plot(oblique_site,forward)
	var oblique:=Sites.fit_automatic("house@1",oblique_site,[heading],null,[],[],stock,[0],PackedVector4Array(),1.8,false,Callable(),Callable(),preload("res://scripts/land_market.gd").polygon(offer))
	courtyards.enclose(oblique.design)
	var angled:={"type":"house","ready":true,"hp":100,"streetHome":true,"x":oblique_site.x,"z":oblique_site.y,"buildingRotationV228":heading,"houseDesignV354":oblique.design}
	var diagonal:=LocalNavigation.new(-36,8,50,45,func(_x,_z):return true)
	diagonal.rebuild([angled],[])
	var entrance:Vector2=oblique.gate
	var outside:Vector2=entrance+forward*2.5
	check(diagonal.reachable({"x":entrance.x,"z":entrance.y},{"x":outside.x,"z":outside.y}),"A gate between four diagonal grid cells opens directly onto the street")
	var fort=preload("res://scripts/fortress_frontage.gd")
	var first_home:Dictionary=street_buildings[0].duplicate(true)
	first_home.team=0
	var curtain:={"type":"stonewall","team":0,"x":0.,"z":-6.65,"hp":100,"ready":true,"palisadeSpanV167":7.}
	var backed:Array=[curtain,first_home]
	check(shared.effective(backed).has(1),"A single courtyard uses the adjoining part of a finished curtain")
	curtain.hp=0
	check(shared.effective(backed).is_empty(),"Destroying the curtain restores the family's own enclosure")
	curtain.hp=100
	curtain.team=1
	check(shared.effective(backed).is_empty(),"A foreign curtain cannot be adopted as a private boundary")
	var manual_row:Array=rail_row.duplicate(true)
	for manual_home:Dictionary in manual_row:
		manual_home.streetHome=false
		var drawing:Dictionary=manual_home.houseDesignV354
		drawing.modelOrigin=drawing.lotOrigin
		drawing.erase("lotOrigin")
	check(shared.effective(manual_row).size()==3,"Four hand-designed homes can share their adjoining boundaries")
	var unanchored:Dictionary=manual_row[1].houseDesignV354.duplicate(true)
	unanchored.erase("modelOrigin")
	var resolved:Dictionary=shared.resolved_plan(unanchored,[])
	check(shared.Collision.origin(resolved).is_equal_approx(shared.Collision.origin(unanchored)),"Adopting a boundary keeps an unanchored hand-drawn house on its foundation")
	var entry_tower:={"type":"watchtower","team":0,"x":3.,"z":4.,"wallAngleV175":PI/3.,"ready":true,"hp":100}
	var doorway:Vector2=fort.Profile.world_point(Vector2(0,6.),entry_tower)
	var across_door:=Lot.rect_points(Rect2(doorway-Vector2.ONE,Vector2.ONE*2.))
	check(fort.blocks_passage(across_door,[entry_tower]),"A rotated tower entrance reserves public ground past the threshold")
	var corridor:=LocalNavigation.new(-10,-5,25,11,func(_x,z):return abs(z)<=1)
	var access_points:=[{"type":"hall","x":-8.,"z":0.,"accessEntry":{"x":-8.,"z":0.},"hp":100},{"type":"watchtower","x":9.,"z":0.,"accessEntry":{"x":9.,"z":0.},"hp":100}]
	check(not corridor.preserves_tower_paths(Lot.rect_points(Rect2(-1,-2,2,4)),access_points),"A remote private yard cannot sever the only public street to a tower")
	var starter:=Sites.design("house@2",0,0)
	var floor_area:=Lot.area(Sites.Geometry.room_polygon(starter.rooms[0]))
	var forms:Dictionary={}
	for i in 30:
		var plan:=Sites.street_house(starter.duplicate(true),Vector2(i,0))
		var covered:=0.
		for room:Dictionary in plan.rooms:covered+=Lot.area(Sites.Geometry.room_polygon(room))
		check(absf(covered-floor_area)<.1,"A starter wing preserves the purchased floor area")
		forms[int(plan.get("streetWing",0))]=true
	check(forms.size()==5,"Street houses include four mirrored rear-wing arrangements and a simple cottage")
	print("HOUSEHOLD_LOTS checks=",checks," failures=",failures)
	quit(1 if failures else 0)
