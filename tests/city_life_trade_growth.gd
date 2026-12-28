extends SceneTree
const Econ=preload("res://scripts/economy_rules.gd")
const Residents=preload("res://scripts/settlement_residents.gd")
const Duty=preload("res://scripts/mythic_village_life.gd")
const Trade=preload("res://scripts/world_merchants.gd")
const Defense=preload("res://scripts/ai_stone_defenses.gd")
const Survey=preload("res://scripts/outer_ring_survey.gd")
const Urban=preload("res://scripts/historic_urban.gd")
const Terrain=preload("res://scripts/terrain_defense_plan.gd")
const District=preload("res://scripts/district_context.gd")
const Nav=preload("res://scripts/local_navigation.gd")
var checks:=0
var failures:=0
func verify(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(message)
func building(kind:String,x:float,z:float)->Dictionary:
	return {"type":kind,"x":x,"z":z,"hp":350.,"ready":true,"team":0}
func town(id:int,c:int)->Dictionary:
	var economy:=Econ.initial_state(id,"inland",1)
	economy.buildings=[building("hall",0,0)]
	return {"id":id,"name":"Asula "+str(id),"team":0,"c":c,"r":3,"economy":economy,"world":{"resources":[],"workers":{}}}

func households()->void:
	var city:=town(11,0);var realm:Dictionary=city.economy.realms[0]
	city.economy.buildings.append_array([building("house",16,0),building("house",32,0),building("school",0,24),building("well",15,24)])
	city.economy.buildings[4].assigned=1.;realm.pop=12
	var school_age:=int(preload("res://data/build_rules.json").data.age.school)
	verify(Residents.prepare(city.duplicate(true),0.,school_age).school.is_empty(),"An unstaffed school cannot teach children")
	city.economy.buildings[3].assigned=1.
	verify(Residents.prepare(city.duplicate(true),0.,school_age-1).school.is_empty(),"A school cannot teach before its era")
	var life:=Residents.prepare(city,0.,school_age)
	var children:=0;var partners:=0
	for person:Dictionary in life.people:
		if int(person.partnerId)>=0:
			var partner:Dictionary=life.people[int(person.partnerId)]
			verify(partner.partnerId==person.id and partner.home==person.home,"Partners share a home and identify each other");partners+=1
		if not person.parents.is_empty():
			children+=1
			for parent_id in person.parents:verify(life.people[int(parent_id)].home==person.home,"Child lives with parents")
			verify(person.job.is_empty() and Residents.routine(person,life,150.+person.phase).activity=="learn","Child learns during work hours without taking a worker slot")
			verify(Residents.routine(person,life,420.+person.phase).activity=="play","Afternoon play")
	verify(children>0 and partners>0,"A growing town contains families and children")
	var original:Dictionary=life.people[1].duplicate(true)
	var saved:Dictionary=JSON.parse_string(JSON.stringify(city))
	saved.economy.buildings.append(building("market",32,32))
	life=Residents.prepare(saved,90.,school_age)
	verify(life.people[1].givenName==original.givenName and int(life.people[1].familyId)==int(original.familyId) and Vector2i(life.people[1].home[0],life.people[1].home[1])==Vector2i(original.home[0],original.home[1]),"Identity, family and home survive a save and new construction")
	life=Residents.prepare(saved,Residents.Families.DAY*14.,school_age)
	verify(life.children==0,"Children grow into working-age residents")
	var shifts:={"workPhases":{"well":[0.],"bakery":[-120.]}}
	verify(Residents.Shifts.available(shifts,"well",900.,10.)==0. and Residents.Shifts.available(shifts,"well",185.,10.)==10.,"Workplaces close for the night")
	verify(is_equal_approx(Residents.Shifts.available(shifts,"bakery",1440.,1440.),480.),"One day contains eight paid working hours including a lunch break")
	var site_worker:={"working":true,"moving":true,"materialLoad":12.}
	var construction:={"residentLife":{"workPhases":{"builder":[0.]}},"builderAgents":[site_worker]}
	verify(Residents.Shifts.construction_time(construction,900.,1.)==0. and site_worker.offDuty and site_worker.materialLoad==12.,"Builder finishes the shift without losing reserved materials")
	verify(Residents.Shifts.construction_time(construction,120.,1.)==1. and not site_worker.offDuty,"Builder resumes the same commission in the morning")
	for kind in ["orc","goblin","troll"]:
		var site:Dictionary={"id":42,"kind":kind,"phase":"idle","members":[]}
		for i in 5:site.members.append({"hp":10.})
		Duty.update_duties(site,180.,[])
		var day:Array=site.members.duplicate(true);Duty.update_duties(site,900.,[])
		var night:Array=site.members.duplicate(true)
		verify(day!=night and day.filter(func(m):return m.duty=="guard").size()==1 and night.filter(func(m):return m.duty=="guard").size()==1,"Daily shifts and a rotating guard for "+kind)
		verify((day if kind!="orc" else night).any(func(m):return m.duty=="sleep"),"Species sleeps at its own time: "+kind)
		site.members[1].hp=0.;Duty.update_duties(site,950.,[{"site":42,"member":0}])
		verify(site.members[0].duty=="raid" and site.members[1].duty=="dead","Away and dead inhabitants never take the watch")

func household_reserves()->void:
	var city:=town(14,0);var realm:Dictionary=city.economy.realms[0]
	realm.pop=4.;var well:=building("well",16.,0.);city.economy.buildings.append(well)
	realm.resources.water=0.;realm.resources.bread=0.
	for i in 5:Econ.demographics_turn(city,city.economy,city.economy.buildings,false,0)
	verify(city.waterFetchSource=="well" and is_zero_approx(realm.resources.water),"Households fetch the meal's missing water from the local well without creating saleable surplus")
	verify(realm.pop==4 and realm.growthProgress==0,"A housed family need not emigrate after a few missed meals")
	for i in 5:Econ.demographics_turn(city,city.economy,city.economy.buildings,false,0)
	verify(realm.pop==3,"A sustained food shortage still costs population")
func district_commute()->void:
	var dry=func(_x,_z):return true
	var center:=Nav.new(-112,-97,225,195,dry)
	var east:=Nav.new(-112,-97,225,195,dry)
	var navs:Dictionary={Vector2i.ZERO:center,Vector2i.RIGHT:east}
	var path:=Residents.Commutes.route(Vector2(86,3),Vector2(149,19),navs)
	verify(not path.is_empty() and Vector2(path.back()[0],path.back()[1])==Vector2(149,19),"A real resident can walk from the center to an adjacent district")
	var water:=Nav.new(-112,-97,225,195,func(x,_z):return x> -104)
	navs[Vector2i.RIGHT]=water
	var inaccessible:Dictionary={}
	verify(Residents.Commutes.route(Vector2(86,3),Vector2(149,19),navs,inaccessible).is_empty(),"A flooded district seam cannot be crossed on foot")
	verify(inaccessible.size()==1,"An inaccessible pair of land components is remembered")
	verify(Residents.Commutes.route(Vector2(75,4),Vector2(155,20),navs,inaccessible).is_empty() and inaccessible.size()==1,"Other families reuse the same failed district crossing")
	navs[Vector2i.RIGHT]=east
	verify(not Residents.Commutes.route(Vector2(75,4),Vector2(155,20),navs,{}).is_empty(),"Revising the district map allows the newly connected walk")

func builder_routes()->void:
	var builders=preload("res://scripts/builder_sim.gd")
	var home:={"c":1,"r":2}
	var remote:={"c":3,"r":4}
	var tasks:=[{"ctx":home,"index":8},{"ctx":remote,"index":1}]
	var cart:={"job":"3:4:1","materialJob":"3:4:1","materialLoad":24.,"carried":24.}
	var other:={"job":"3:4:1"}
	var result:Array=builders.assign_sites(home,tasks,[cart,other],2)
	verify(result==[1,0] and cart.materialLoad==24. and cart.job=="3:4:1","An added town-centre job cannot recall a loaded district builder")
	result=builders.assign_sites(home,[tasks[0]],[cart,other],2)
	verify(result==[0,0],"Completing or cancelling a remote site releases its reservation")
	tasks=[{"index":3},{"index":3,"owner":{}},{"index":5}]
	result=builders.assign_sites(home,tasks,[{"job":"1:2:3:upgrade"},{},{}],3)
	verify(result==[1,0,2],"New workers cover unstaffed sites and distinguish wall upgrades")

func seasonal_construction()->void:
	var district=preload("res://scripts/district_builders.gd")
	var town_center:={"c":1,"r":2,"team":0};var shore:={"c":2,"r":2,"team":0}
	var remote:={"ctx":shore,"index":1,"building":{"ready":false,"materialsRemaining":25.}}
	var local_site:={"ctx":town_center,"index":2,"building":{"ready":false}}
	var cart:={"materialJob":"2:2:1","materialLoad":24.,"carried":24.}
	var free:={"job":"2:2:1"}
	var queue:=[remote,local_site]
	var chosen:Array=district.schedule(town_center,queue,[cart,free],2,func(_a,_b):return true)
	verify(chosen==[-1,1] and free.job=="1:2:2" and cart.carried==24.,"A flooded route keeps its cargo and sends the free builder to a reachable site")
	verify(remote.building.floodDelayed and remote.building.status==district.HIGH_WATER_WAIT,"The shoreline site names high water as the reason for the wait")
	chosen=district.schedule(town_center,queue,[cart,free],2,func(_a,_b):return false)
	verify(chosen==[0,1] and not remote.building.has("floodDelayed") and cart.materialLoad==24.,"Reopening the ford resumes the original load once")
	cart.c=2;cart.r=2;free.c=1;free.r=2
	chosen=district.schedule(town_center,queue,[cart,free],2,func(a,b):return int(a.c)!=int(b.c))
	verify(chosen==[0,1] and not remote.building.has("floodDelayed"),"A loaded builder already on the far bank may finish the delivery")
	town_center.economy={"buildings":[building("hall",0,0)]}
	shore.economy={"buildings":[building("warehouse",0,0)]}
	cart.team=0;cart.materialDepot={"c":1,"r":2,"index":0,"crossing":0,"terrain":0}
	var isolated=func(a,b,_team):return [] if int(a.c)==int(b.c) else null
	var depot:Variant=district.find_depot([town_center,shore],shore,cart,isolated,1,0)
	verify(depot!=null and depot.ctx==shore,"After a flood the builder uses the reachable shore warehouse instead of a cached depot beyond the water")



func narrow_shore()->void:
	var land=func(_x,_z):return true
	var bank=func(x,z):return x>116 or absf(z-49.)<.6
	var home:=Nav.new(-109,-94,219,189,land)
	var destination:=Nav.new(-112,-97,225,195,bank)
	var pass_at:=Residents.Commutes.crossing(home,destination,{"x":0.,"z":0.},Vector2i.RIGHT,{"x":5.,"z":49.})
	verify(pass_at.has("entry") and absf(float(pass_at.entry.z)-49.)<1.,"A narrow off-centre landing connects the actual worker and worksite")

func caravans()->void:
	verify(Trade.load_value({"jewelry":1.,"wood":2.})==8.,"Valuable finished exports are priced above raw timber")
	var source:=town(1,0);var inn:=town(2,5);var end:=town(3,18)
	var lodging:=building("inn",10,5);lodging.assigned=1.;inn.economy.buildings.append(lodging)
	for site in [source,inn,end]:
		site.economy.realms[0].resources.gold=0.;site.economy.realms[0].resources.wood=0.
	var state:Dictionary={"cities":[source,inn,end],"time":0.,"research":[{"known":[]}],"ages":[0],"shipments":[]}
	var path:=[]
	for i in range(1,19):path.append({"c":i,"r":3})
	var cargo:Dictionary={"id":1,"team":0,"from":1,"to":3,"c":0,"r":3,"mode":"road","rangeLeft":32,"travelClock":0.,"goods":{"wood":20.},"purse":0.4,"leg":0,"legs":[{"stop":{"cityId":3,"c":18,"r":3},"mode":"road","path":path.duplicate(true)}],"path":path.duplicate(true)}
	state.shipments=[cargo]
	var can_enter=func(_team,_point):return true
	for t in 500:
		state.time+=1;Trade.advance(state,cargo,1.,can_enter)
		if float(cargo.get("restLeft",0))>0:break
	verify(cargo.c==5 and is_equal_approx(cargo.restLeft,Trade.INN_REST),"Merchant stops at the staffed inn on the actual route")
	verify(inn.caravanIncome.stops==1 and is_equal_approx(inn.caravanIncome.gold,.4) and is_equal_approx(inn.caravanIncome.goods.wood,.6),"Lodging is paid from the purse, then from the actual cargo")
	var restored:Dictionary=JSON.parse_string(JSON.stringify(state))
	var convoy:Dictionary=restored.shipments[0]
	Trade.advance(restored,convoy,12.,can_enter)
	verify(int(convoy.c)==5 and is_equal_approx(convoy.restLeft,Trade.INN_REST-12.) and restored.cities[1].caravanIncome.stops==1,"Reloading during rest cannot move the cart or charge a second tax")
	Trade.advance(restored,convoy,Trade.INN_REST-12.,can_enter)
	for t in 800:
		restored.time+=1;Trade.advance(restored,convoy,1.,can_enter)
		if float(convoy.get("restLeft",0))>0:break
	verify(int(convoy.c)==13 and is_equal_approx(convoy.restLeft,Trade.CAMP_TIME),"Eight land tiles exhaust the next shift and require camping")
	Trade.advance(restored,convoy,2000.,can_enter);Trade.receive(restored,convoy)
	verify(restored.shipments.is_empty() and is_equal_approx(Trade.city_stock(restored.cities[1]).wood+Trade.city_stock(restored.cities[2]).wood,20.),"Town stock and final delivery conserve every unit")
	var ship:=cargo.duplicate(true);ship.mode="sea";ship.rangeLeft=Trade.SEA_RANGE-Trade.SEA_SHIFT;ship.erase("shiftSteps");ship.erase("restLeft");ship.c=0
	Trade.advance(state,ship,1.,can_enter)
	verify(int(ship.c)==0 and ship.get("restLeft",0.)>0.,"Legacy ships cannot sail indefinitely after loading")

func trading_towns()->void:
	var buyer:=town(22,18);var seller:=town(23,0);var stop:=town(24,8);var quiet:=town(25,25)
	quiet.r=9
	var inn:=building("inn",12,12);inn.assigned=1.;stop.economy.buildings.append(inn)
	var state:Dictionary={"cities":[buyer,seller,stop,quiet],"time":0.,"ages":[2],"research":[{"known":[]}],"shipments":[]}
	for city in state.cities:
		var stock:=Trade.city_stock(city)
		for key in Trade.reserves(city):stock[key]=Trade.reserves(city)[key]
		stock.gold=0.
	Trade.city_stock(buyer).gold=12.;Trade.city_stock(seller).wood=178.
	var path=func(a,b,_team):
		if int(a.r)!=int(b.r):return null
		var points:=[]
		var direction:=signi(int(b.c)-int(a.c))
		for i in absi(int(b.c)-int(a.c)):points.append({"c":int(a.c)+(i+1)*direction,"r":int(a.r)})
		return points
	var completed:=0
	for trip in 4:
		verify(Trade.request_import(state,buyer,seller,"wood"),"City can commission another real import")
		Trade.plan(state,path)
		var selected:Dictionary={}
		for cargo:Dictionary in state.shipments:
			if int(cargo.from)==23 and int(cargo.to)==22:selected=cargo;break
		if selected.is_empty():break
		for i in 1000:
			state.time+=6.;Trade.advance(state,selected,6.,func(_team,_next):return true);Trade.receive(state,selected)
			if not state.shipments.has(selected):completed+=1;break
	verify(completed==4 and int(stop.get("caravanIncome",{}).get("stops",0))>=4,"Four dispatched deliveries rest in the same town")
	verify(float(Trade.city_stock(stop).gold)>0. and Trade.city_stock(quiet).gold==0.,"The route town earns gold while the bypassed town receives none")
	print("TRADE_ROAD deliveries=",completed," stops=",stop.get("caravanIncome",{})," quiet_gold=",Trade.city_stock(quiet).gold)

func suburbs()->void:
	var city:=town(12,3);var realm:Dictionary=city.economy.realms[0];realm.pop=30.
	for k in realm.resources:realm.resources[k]=300.
	realm.resources.gold=20.
	var state:Dictionary={"ages":[1],"research":[{"known":["fortifications"]}],"time":5000.}
	var ring:=Defense.wall_plan(city.economy.buildings,12)
	city.stoneDefensePlanV166=ring
	for slot:Dictionary in ring.slots:
		var fort:=slot.duplicate(true);fort.team=0;fort.hp=350.;fort.ready=true;city.economy.buildings.append(fort)
	for x in [-24.,-8.,8.,24.]:
		for z in [-23.,0.,23.]:
			if x==8. and z==0.:continue
			city.economy.buildings.append(building("house",x,z))
	city.economy.buildings.append_array([building("smith",32.,13.),building("study",0.,-34.),building("well",-32.,12.),building("hunter",-54.,-20.),building("lumber",-59.,-40.)])
	for j in 6:city.economy.buildings.append(building("quarry",j*14.-35.,-82.))
	verify(not Survey.suburb_demand(city).ready,"Remote resource buildings alone never trigger a suburb")
	for p in [Vector2(-22,62),Vector2(19,60),Vector2(-20,79),Vector2(18,77)]:city.economy.buildings.append(building("house",p.x,p.y))
	var need:=Survey.suburb_demand(city)
	verify(need.ready and need.required==4 and need.cluster.size()==4,"Crowded core recognizes four settled roofs by its gate")
	verify(Defense.outer_survey_eligible(state,city),"A closed wooden enclosure is eligible before costly stone replacement")
	var survey:=Survey.new()
	var dry=func(_x,_z):return true
	var nav:=Nav.new(-112,-97,225,195,dry)
	var context=func(parent,tile):return District.existing(parent,tile) if District.existing(parent,tile)!=null else District.create(parent,tile,{"resources":[],"workers":{}},12,5000.)
	var runtime=func(_ctx):return {"nav":nav}
	var preview=func(slot:Dictionary)->bool:
		var district:=Vector2i(floori((float(slot.x)+112.5)/225.),floori((float(slot.z)+97.5)/195.))
		var ctx:Dictionary=context.call(city,Vector2i(city.c,city.r)+district)
		var local:=slot.duplicate();local.x=float(slot.x)-district.x*225.;local.z=float(slot.z)-district.y*195.;local.hp=350.
		return not Defense.blocked(local,ctx.economy.buildings,nav,dry) and not Defense.suburb_site(city,ctx,local,func(_x,_z,_team):return true).has("error")
	verify(survey.begin(city,func(_x,_z):return "land",dry,preview,false),"Rectangular legacy palisade enters the terrain survey")
	var result:Dictionary={}
	for i in 26000:
		result=survey.advance()
		if result.done:break
	var plan:Variant=result.get("plan")
	verify(plan is Dictionary,"The survey found a buildable enclosure on open land")
	if not plan is Dictionary:return
	verify(plan.slots.any(func(s):return s.type=="woodgate") and plan.protectedSuburbBuildingsV204>=3,"Suburb protects existing homes and has a gateway")
	city.outerRingV184=plan
	var count:=0
	for i in range(plan.slots.size()+1):
		var before:=int(plan.nextIndex)
		Defense.continue_outer_ring(state,city,context,runtime,func(_ctx,_type):return "",func(_city,_x,_z):return true)
		if int(plan.nextIndex)==before:break
		count+=1
		# Finish each commissioned site in this geometry test; game tests run real builders.
		for ctx:Dictionary in District.contexts(city):
			for wall:Dictionary in ctx.economy.buildings:
				if wall.get("outerRingV184",false):wall.ready=true
	verify(count==plan.slots.size() and realm.resources.wood<300.,"Every paid palisade segment can be placed on its surveyed site, including its gate")
	print("SUBURB existing_roofs=",plan.protectedSuburbBuildingsV204," built=",count,"/",plan.slots.size()," gold=",realm.resources.gold," wood=",realm.resources.wood," last=",city.get("outerRingDiagnosticV184",{}))

func price_and_access()->void:
	var normal:=Trade.unit_quote("wood",25,50,25,50)
	verify(Trade.unit_quote("wood",0,50,25,50)>normal,"Buyers short of timber pay a premium")
	verify(Trade.unit_quote("wood",25,50,90,50)<normal,"Sellers with excess stock charge less")
	var buyer:=town(40,2);var seller:=town(41,3)
	seller.team=1;seller.economy.realms.append(Econ.realm())
	var state:Dictionary={"cities":[buyer,seller],"time":0.,"ages":[2,2],"research":[{"known":[]},{"known":[]}],"shipments":[],"relations":{"0:1":{"status":"friendly"}}}
	for city:Dictionary in [buyer,seller]:
		var stock:=Trade.city_stock(city)
		for key in Trade.demand(state,city):stock[key]=Trade.demand(state,city)[key]
		stock.gold=0.
	Trade.city_stock(buyer).wood=0.;Trade.city_stock(buyer).gold=10.;Trade.city_stock(seller).wood=150.
	var price:=Trade.import_quote(state,buyer,seller,"wood")
	Trade.plan(state,func(_a,b,_team):return [{"c":b.c,"r":b.r}])
	verify(state.shipments.size()==1,"A priced foreign shipment was dispatched")
	if not state.shipments.is_empty():
		var cargo:Dictionary=state.shipments[0]
		var loaded:=float(cargo.goods.wood)
		for fee:Dictionary in cargo.fees:loaded+=float(fee.goods.get("wood",0))
		verify(is_equal_approx(price,float(cargo.unitPrices.wood)) and is_equal_approx(price*loaded,cargo.purchaseGold),"Quoted price matches the load before tolls")
		verify(is_equal_approx(float(Trade.city_stock(seller).gold),cargo.purchaseGold) and is_equal_approx(float(Trade.city_stock(buyer).gold),10.-cargo.purchaseGold),"Foreign purchase settles the same amount at both ends")
	var gates=preload("res://scripts/ai_road_gates.gd")
	var nav:=Nav.new(-10,-10,21,21,func(_x,_z):return true)
	var wall:Dictionary={"type":"stonewall","x":0.,"z":0.,"wallAngleV175":PI*.5}
	verify(gates.open_approaches(nav,wall),"Both approaches of a rotated gate are dry and clear")
	nav.mask[nav.index(-6.,0.)]=0
	verify(not gates.open_approaches(nav,wall),"A blocked approach prevents a blind road gate")

func _initialize()->void:
	price_and_access()
	households()
	household_reserves()
	district_commute()
	narrow_shore()
	seasonal_construction()
	builder_routes()
	caravans()
	trading_towns()
	suburbs()
	print("CITY_LIFE_TRADE_GROWTH ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
