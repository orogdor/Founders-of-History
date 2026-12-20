extends SceneTree
const Needs=preload("res://scripts/city_needs.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Residents=preload("res://scripts/settlement_residents.gd")
const Shoppers=preload("res://scripts/market_households.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const District=preload("res://scripts/district_context.gd")
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(message)
func town()->Dictionary:
	var economy:=Economy.initial_state(4,"continents",1)
	economy.realms[0].pop=12;economy.realms[0].employed=9
	for key in ["bread","water","meat","fish","berries","pottery","cloth","jewelry"]:economy.realms[0].resources[key]=100.
	economy.buildings=[{"type":"hall","x":0.,"z":0.,"team":0,"ready":true,"hp":350.},{"type":"house","x":16.,"z":0.,"team":0,"ready":true,"hp":350.},{"type":"house","x":32.,"z":0.,"team":0,"ready":true,"hp":350.},{"type":"farm","x":40.,"z":30.,"team":0,"ready":true,"hp":350.,"assigned":3.},{"type":"well","x":0.,"z":25.,"team":0,"ready":true,"hp":350.,"assigned":1.}]
	return {"id":1,"team":0,"c":0,"r":0,"economy":economy,"world":{"workers":{},"resources":[]},"basicAssigned":{"berries":1.},"buildersAssigned":0.}
func town_life()->void:
	var city:=town()
	var plain:=Needs.calculate(city,2)
	city.world.publicWorksV1=[{"kind":"square","readyAt":30.},{"kind":"road"},{"kind":"timber"},{"kind":"stone"}]
	check(Needs.town_life(city,29.)==0.,"No points for roads, fences or unfinished squares")
	check(Needs.town_life(city,30.)==1.5,"Finished square")
	city.districts={"east":{"world":{"publicWorksV1":[{"kind":"lamp"},{"kind":"lamp"},{"kind":"garden"},{"kind":"play"},{"kind":"seat"},{"kind":"game"},{"kind":"music"}]}}}
	check(Needs.town_life(city,30.)==5.,"Town-wide variety without stacking")
	city.residentLife={"people":[{"activity":"play_table"},{"activity":"work"},{"activity":"sleep"},{"activity":"work"}]}
	city.reviewTime=30.
	var lively:=Needs.calculate(city,2)
	check(lively.town_life==6. and lively.happiness_target>plain.happiness_target,"Public activities raise the target")
	check(Needs.town_life(JSON.parse_string(JSON.stringify(city)),30.)==6.,"Town life survives reload")
	city.wellbeing={"happiness":plain.happiness}
	Needs.consume_luxuries(city,2,0.,30.)
	check(city.wellbeing.happiness==plain.happiness,"Paused mood is stable")
	Needs.consume_luxuries(city,2,1.,30.)
	check(city.wellbeing.happiness>plain.happiness and city.wellbeing.happiness<lively.happiness_target,"Gradual gain")
	city.economy.realms[0].foodShortage=true
	check(Needs.calculate(city,2).happiness_target<=40.,"No bypass of food shortage")
	city.districts.clear()
	city.world.publicWorksV1.clear()
	city.publicRevision=1
	Needs.consume_luxuries(city,2,1.,31.)
	check(Needs.calculate(city,2).town_life==0.,"Removal invalidates cached benefit")

func _initialize()->void:
	town_life()
	var city:=town();var stock:Dictionary=city.economy.realms[0].resources
	var test_market:={"type":"market","ready":true,"assigned":1.,"hp":100.}
	Needs.consume_luxuries(city,2,60.)
	check(stock.pottery==100. and Needs.calculate(city,2).luxuries.is_empty(),"Storage alone does not provide market access")
	city.economy.buildings.append(test_market)
	city.erase("wellbeingHouseholds")
	city.erase("wellbeing")
	var plain:=Needs.calculate(city,2)
	stock.wool_cloth=10.
	stock.wine=10.
	stock.cheese=10.
	stock.mead=10.
	Needs.Access.meal(stock,1.,city.economy.realms[0],true)
	Needs.consume_luxuries(city,2,60.)
	var rich:=Needs.calculate(city,2)
	check(rich.happiness>plain.happiness+10 and rich.productivity>plain.productivity and rich.happiness_growth>plain.happiness_growth,"Luxury goods affect happiness, productivity and growth")
	check(Needs.food_total({"grain":10.})==10.*float(Economy.DATA.data.food_nutrition.grain),"Need forecasts use nutritious meal equivalents")
	for key in Economy.DATA.data.food_nutrition:stock[key]=0.
	for key in ["pottery","cloth","jewelry"]:stock[key]=100.
	city.erase("wellbeing")
	var hungry:=Needs.calculate(city,2)
	check(hungry.happiness<=40 and hungry.food_minutes==0,"Luxury cannot compensate for starvation")
	stock.bread=100.;stock.water=0.
	check(Needs.calculate(city,2).happiness<=35,"Thirst is reflected independently of luxury")
	city=town();stock=city.economy.realms[0].resources;stock.chocolate=10.
	city.economy.buildings.append(test_market)
	var bread_before:=float(stock.bread)
	Needs.consume_luxuries(city,2,60.)
	check(is_equal_approx(stock.pottery,99.76) and stock.chocolate==10.,"Only age-appropriate luxuries are consumed at the population rate")
	check(stock.bread==bread_before,"Happiness does not consume household meals a second time")
	var old:=float(city.wellbeing.happiness)
	for key in Economy.DATA.data.food_nutrition:stock[key]=0.
	Needs.consume_luxuries(city,2,1.)
	check(city.wellbeing.happiness>old-2 and city.wellbeing.target<=40,"One short shortage changes the target without instant mood collapse")
	Needs.consume_luxuries(city,2,600.)
	check(city.wellbeing.happiness<41,"A sustained shortage makes residents unhappy")
	var parent:=town();parent.name="QA"
	var district:Dictionary={"c":1,"r":0,"economy":{"buildings":[],"realms":[]},"world":{"workers":{},"resources":[]}}
	parent.districts={"1:0":district}
	Needs.consume_luxuries(parent,2,60.);District.attach(parent,district)
	var whole:=Needs.calculate(parent,2);var local:=Needs.calculate(district,2)
	check(is_equal_approx(whole.happiness,local.happiness) and is_equal_approx(whole.productivity,local.productivity) and whole.housing==local.housing,"A district without houses shares citywide happiness and housing instead of receiving a false penalty")
	check(is_same(parent.economy.realms[0],district.economy.realms[0]) and is_same(parent.wellbeingHouseholds,district.wellbeingHouseholds),"Shared district wellbeing preserves the common realm and household snapshot")
	city=town();var life:=Residents.prepare(city,0.)
	check(life.people.size()==12 and life.jobs.size()==4,"Resident jobs reflect actual allocated work and workplace capacity, including gathering")
	var stale:=town();stale.economy.buildings[1].assigned=1.
	stale.economy.buildings.append({"type":"stonewall","x":50.,"z":0.,"team":0,"ready":true,"hp":350.,"assigned":1.})
	check(Residents.prepare(stale,0.).jobs.size()==4,"Legacy construction assignments on completed houses and walls do not create jobs")
	var homes:Dictionary={}
	for person:Dictionary in life.people:
		person.phase=0.;var key:=str(person.home);homes[key]=int(homes.get(key,0))+1
	check(homes.size()==3 and homes.values().all(func(n):return n==4),"Resident homes use the same occupancy as real household consumption")
	check(Residents.routine(life.people[0],life,120.).activity=="work" and Residents.routine(life.people[11],life,120.).activity=="idle","Unallocated residents do not invent a workplace")
	life.supplied=false
	check(Residents.routine(life.people[0],life,240.).activity=="hungry","A hungry household does not animate an imaginary meal")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(city));var resumed:=Residents.prepare(saved,1.)
	check(resumed.people[0].id==life.people[0].id and Residents.point(resumed.people[0].home)==Residents.point(life.people[0].home) and Residents.point(resumed.people[0].job)==Residents.point(life.people[0].job),"Saved resident identities and assignments survive loading")
	var nav:=Nav.new(-20,-20,41,41,func(x,_z):return absf(x)>1)
	check(Residents.route_to(Vector2(-10,0),Vector2(10,0),life,{"nav":nav}).is_empty(),"Background residents cannot walk straight through impassable terrain")
	var edge_nav:=Nav.new(-20,-20,41,41,func(x,_z):return x<10)
	var walker:Dictionary=life.people[0];walker.x=8.;walker.z=0.;walker.at=120.;walker.job=[10.,0.]
	Residents.move_resident({"raidsV276":[]},city,walker,122.,[],{"nav":edge_nav})
	check(walker.at==122. and walker.x<10.,"A blocked entrance resolves to reachable ground without stalling the simulation")
	walker.x=99.999992;walker.z=0.;walker.at=1000000000000.;walker.job=[100.,0.];walker.phase=0.
	var distant_now:=float(walker.at)+.1
	Residents.move_resident({"raidsV276":[]},city,walker,distant_now,[],{})
	check(walker.at==distant_now,"Float32 position precision cannot leave resident travel at zero elapsed time")
	walker.x=0.;walker.z=0.;walker.at=120.;walker.job=[10.,0.];walker.route=[]
	for i in 1000:walker.route.append([0.,0.])
	walker.route.append([10.,0.])
	Residents.move_resident({"raidsV276":[]},city,walker,122.,[],{})
	check(walker.at==122. and not walker.has("route"),"A legacy route with repeated zero-length waypoints is bounded and safely retried")
	var empty:=town();empty.economy.realms[0].pop=4.;empty.economy.realms[0].resources.bread=10.;empty.economy.realms[0].resources.water=10.
	empty.economy.buildings[1].foodHeld=5.;empty.economy.buildings[1].waterHeld=3.
	var market:=Shoppers.new()
	market.tick({},empty,1.,Callable(),Callable(),Callable())
	check(empty.world.workers.is_empty() and empty.economy.realms[0].resources.bread==15. and empty.economy.realms[0].resources.water==13.,"Empty houses do not spawn shoppers and their old pantry stock is recovered")
	market.tick({},empty,1.,Callable(),Callable(),Callable())
	check(empty.economy.realms[0].resources.bread==15.,"Recovering an empty pantry never duplicates food")
	var small:=town();small.economy.realms[0].pop=5.;small.economy.buildings.append({"type":"merchant_house","x":7.,"z":5.,"ready":true,"hp":100.,"assigned":1.,"team":0})
	var walkable:=Nav.new(-50,-50,101,101,func(_x,_z):return true)
	var state:Dictionary={"time":0.,"ages":[2]}
	for i in 300:
		state.time+=.2;market.tick(state,small,.2,func(_tile):return small,func(_ctx,_person):return walkable,func(_start,_end,_team):return [])
		if float(small.economy.buildings[1].get("foodHeld",0))>0:break
	check(is_equal_approx(float(small.economy.buildings[1].get("foodHeld",0)),2.*Economy.MEAL) and is_equal_approx(float(small.economy.buildings[1].get("waterHeld",0)),.9),"A one-person household fetches exactly two minutes of food and water")
	print("RESIDENTS_BALANCE ",checks," checks, ",failures," failures");quit(1 if failures else 0)
