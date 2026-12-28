extends SceneTree
# godot --headless -s tests/mythic_frontier.gd
const Rules=preload("res://scripts/mythic_rules.gd")
const F=Rules.Frontier
const Prices=preload("res://scripts/market_prices.gd")
const Village=preload("res://scripts/village_economy.gd")
const Roads=preload("res://scripts/world_roads.gd")
const Board=preload("res://scripts/town_notice_board.gd")
var checks:=0
var failures:=0
var grid:=[]

func check(condition:bool,label:String)->void:
	checks+=1
	if not condition:
		failures+=1
		push_error(label)

func fixture(team:=0)->Dictionary:
	var realm:={"pop":20,"resources":{"wood":30.,"iron":20.,"bread":50.}}
	var city:={"id":1,"name":"Elm","team":team,"c":15,"r":10,"economy":{"buildings":[{"type":"hall","ready":true,"hp":100}],"realms":[realm.duplicate(true),realm.duplicate(true)]}}
	var stock:={"wood":12.}
	var farm:={"type":"lumber","ready":true,"hp":100.,"assigned":1.,"x":4,"z":0}
	var home:={"type":"house","ready":true,"hp":100.}
	city.districts={"12:10":{"team":team,"c":12,"r":10,"economy":{"buildings":[farm,home,home.duplicate()]},"village":{"limit":12},"villageStore":stock}}
	return {"seed":999,"cities":[city],"ages":[1,1],"time":100.,"peaceUntilV276":0.,"armies":[],"units":[],"settlers":[],"explored":[{},{}],"shipments":[],"events":[],"mythicWorld":{"sites":[],"raids":[],"time":100.,"revision":0,"clock":0.}}

func add(s:Dictionary,kind:String,x:=10,y:=10)->Dictionary:
	var site:=Rules.new_site(kind,s.mythicWorld.sites.size()+1,Vector2i(x,y),999,1)
	site.discovered=true
	s.mythicWorld.sites.append(site)
	return site

func advance(s:Dictionary,seconds:int)->void:
	for i in seconds:
		s.time+=1.
		Rules.tick(s,grid,1.)

func village_raids()->void:
	for case in ["recovered","guarded","collected","looted","AI","hungry","lost district"]:
		var s:=fixture(1 if case in ["AI","hungry"] else 0)
		var city:Dictionary=s.cities[0]
		var district:Dictionary=city.districts["12:10"]
		var goblin:=add(s,"goblin")
		var stock:=Rules.city_stock(city)
		if case=="hungry":stock.bread=3.
		Rules.dispatch(s,grid,goblin,s.time)
		if s.mythicWorld.raids.is_empty():check(false,"No goblin raid");return
		var raid:Dictionary=s.mythicWorld.raids[0]
		check(raid.get("villageDepot",false) and int(raid.targetC)==12,case+" hit a treasury instead of the rural depot")
		check(not Rules.incoming_warning(s,city).is_empty(),"No village warning")
		if case=="guarded":
			check(F.call_watch(city,s.time) and not F.call_watch(city,s.time),"Watch double payment")
		if case=="lost district":city.districts.clear()
		if case=="collected":district.villageStore.clear()
		advance(s,40)
		check(stock.wood==30. and stock.iron==20.,"Rural thief emptied town or switched target")
		if case in ["guarded","AI"]:
			check(stock.bread==46. and district.villageStore.wood==12. and not city.has("creatureLoss"),"Watch did not defend "+case)
			var end:=float(city.villageWatchUntil)
			check(F.watching(city,end-.1) and not F.watching(city,end) and not F.call_watch(city,end) and F.call_watch(city,end+120.),"Watch cadence")
			continue
		if case in ["collected","lost district"]:
			check(raid.cargo.is_empty() and not city.has("creatureLoss"),"A vanished target was still robbed")
			continue
		if case=="hungry":check(stock.bread==3. and not city.has("villageWatchUntil"),"AI spent its emergency reserve")
		check(raid.cargo.get("wood")==4. and district.villageStore.wood==8.,"Public cargo missing")
		Prices.review(s)
		Village.review(city,s.time)
		check(Prices.quote("wood",1.,10.,city)>Prices.quote("wood",1.,10.),"Shortage had no local price effect")
		check(Prices.quote("wood",20.,10.,city)==Prices.quote("wood",20.,10.),"Glut got a premium")
		check(district.village.happiness==54.,"Loss did not affect village morale")
		if case=="recovered":
			s=JSON.parse_string(JSON.stringify(s))
			city=s.cities[0]
			district=city.districts["12:10"]
			raid=s.mythicWorld.raids[0]
			s.mythicWorld.sites[0].members[int(raid.member)].hp=0.
			advance(s,4)
			Prices.review(s)
			Village.review(city,s.time)
			check(s.mythicWorld.raids.is_empty() and district.villageStore.wood==12. and Rules.city_stock(city).wood==30.,"Recovery failed after reload")
			check(not city.has("marketPressure") and district.village.happiness==60.,"Recovered load still counted as lost")
			Rules.return_cargo(s,raid)
			check(district.villageStore.wood==12. and Rules.city_stock(city).wood==30.,"Recovery duplicated supplies")
		else:
			advance(s,64)
			check(goblin.loot.get("wood")==4. and goblin.get("crafts",[]).is_empty(),"Deposit did not conserve cargo or granted a free craft")
			s.time=330.
			Prices.review(s)
			Village.review(city,s.time)
			check(not city.has("marketPressure") and district.village.happiness==60.,"Impact never expired")

func clans()->void:
	var s:=fixture()
	var clan:=add(s,"orc")
	clan.campStores={"wood":24.,"food":15.}
	var stock:=Rules.city_stock(s.cities[0])
	check(Rules.act(s,1,"barter").has("error"),"Remote deal")
	s.settlers=[{"c":11,"r":10,"team":0,"id":2}]
	clan.waterStore=0.
	check(Rules.act(s,1,"barter").has("error"),"Dry clan trade")
	clan.erase("waterStore")
	s.villageWagons=[{"to":1,"goods":{"wood":205.}}]
	check(Rules.act(s,1,"barter").has("error"),"Reserved space ignored")
	s.villageWagons=[]
	check(Rules.act(s,1,"barter").get("ok",false),"First deal")
	check(Rules.act(s,1,"barter").has("error") and stock.iron==18. and stock.wood==36. and clan.campStores.wood==18. and clan.loot.iron==2.,"Spammed or unbalanced exchange")
	advance(s,20)
	check(not s.settlers[0].has("mythicHp") and F.standing(clan,0,120.)==1 and F.standing(clan,1,120.)==0,"Truce leaked or envoy killed")
	check(F.standing(clan,0,581.)==0,"Permanent passage")
	advance(s,160)
	check(Rules.act(s,1,"barter").get("ok",false) and F.standing(clan,0,s.time)==2,"Second exchange failed")
	var town:Dictionary=s.cities[0]
	var place:Dictionary=town.districts["12:10"]
	check(F.patrol(s,place,0,s.time) and not F.patrol(s,town,0,s.time),"Patrol radius")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(s))
	check(F.patrol(saved,place,0,saved.time),"Pact lost on save")
	var thief:=add(s,"goblin",14,10)
	var raid:={"kind":"goblin","target":1,"team":0,"c":12,"r":10,"targetC":12,"targetR":10,"member":0,"villageDepot":true,"cargo":{}}
	Rules.resolve_raid(s,raid,thief,s.time)
	check(raid.cargo.is_empty() and place.villageStore.wood==12. and thief.members[0].hp<90.,"Clan did not block a theft")
	place.world={"resources":[{"kind":"tree","amount":65.}]}
	advance(s,32)
	place.world.resources[0].amount=0.
	advance(s,32)
	check(not F.patrol(s,place,0,s.time) and F.terms(clan,0).is_empty(),"Overcutting failed to break pact")
	check(F.work_factor(s,place,"lumber")==.8 and F.work_factor(s,town,"lumber")==1.,"Forest pressure leaked")
	check(F.road_factor(s,place,0,s.time)==.7 and F.road_factor(s,place,1,s.time)==1.,"Road hostility leaked")
	saved.armies=[{"id":9,"team":0,"c":11,"r":10}]
	saved.units=[{"kind":"infantry","team":0,"armyId":9,"hp":100.}]
	check(Rules.act(saved,1,"attack").get("ok",false) and not F.patrol(saved,place,0,saved.time),"Attacker kept patrol")
	var ai:=fixture(1)
	var ally:=add(ai,"orc")
	ally.campStores={"wood":20.,"food":10.}
	ai.settlers=[{"id":9,"team":1,"c":11,"r":10}]
	advance(ai,2)
	check(F.standing(ally,1,ai.time)==1 and Rules.city_stock(ai.cities[0]).iron==18.,"AI envoy failed to pay for passage")

func roads()->void:
	var s:=fixture()
	var troll:=add(s,"troll",13,10)
	var bog:=add(s,"bog_beast",13,14)
	advance(s,2)
	var start:={"c":12,"r":10}
	var dest:={"c":13,"r":10}
	check(F.road_factor(s,dest,0,100.)==.8 and F.road_factor(s,dest,0,800.)==.55,"Troll time of day")
	check(F.road_factor(s,{"c":13,"r":14},0,100.)==.6 and F.road_factor(s,{"c":13,"r":15},0,100.)==1.,"Bog beast left marsh")
	check(Roads.road_boost(s,start,dest,100.)==1. and Roads.freight_boost(s,start,dest,100.,0)==.8,"Freight slowed ordinary traffic")
	s.peaceUntilV276=150.
	check(F.road_factor(s,dest,0,100.)==1.,"Opening peace ignored")
	s.peaceUntilV276=0.
	var cart:={"id":-5,"team":0,"mode":"road","goods":{"bread":12.},"origin":"12:10","to":1,"c":12,"r":10,"path":[dest,{"c":14,"r":10}],"travelClock":0.,"travelDuration":0.}
	s.villageWagons=[cart]
	s.nextVillageReview=1000.
	Village.tick(s,80.,func(_a,_b,_c,_d):return [],func(_p):return true)
	check(cart.c==12 and cart.travelDuration>75.,"Village road penalty absent in real movement")
	s.settlers=[{"c":14,"r":10,"team":0}]
	check(Rules.act(s,int(troll.id),"offer").get("ok",false) and F.road_factor(s,dest,0,s.time)==1.,"Offering did not clear the pass")
	Village.tick(s,12.,func(_a,_b,_c,_d):return [],func(_p):return true)
	check(cart.c==13,"Wagon failed to resume")
	check(F.road_factor(s,dest,0,405.)==.8,"Offer never expired")
	var harpy:=add(s,"harpy",14,9)
	Rules.dispatch(s,grid,harpy,s.time)
	advance(s,8)
	check(cart.goods.bread==9. and harpy.loot.get("bread")==3.,"Harpy food balance")
	s.armies=[{"id":4,"team":0,"c":13,"r":10}]
	s.units=[{"kind":"infantry","team":0,"armyId":4,"hp":100.}]
	check(F.road_factor(s,dest,0,405.)==1.,"Escort failed")
	Rules.dispatch(s,grid,harpy,s.time)
	advance(s,10)
	check(cart.goods.bread==9.,"Escorted wagon lost food")
	bog.cleared=true
	check(F.road_factor(s,{"c":13,"r":14},0,100.)==1.,"Dead beast still obstructs road")
	var frozen:=JSON.stringify(s)
	Rules.tick(s,grid,0.)
	Village.tick(s,0.,Callable(),Callable())
	check(frozen==JSON.stringify(s),"Paused world changed")

func guardians()->void:
	var s:=fixture()
	var spirit:=add(s,"forest_spirit",11,10)
	var district:Dictionary=s.cities[0].districts["12:10"]
	var guardian:=add(s,"stone_golem",13,10)
	district.economy.buildings.append({"type":"quarry","hp":100.,"assigned":1.,"ready":true})
	advance(s,4)
	check(F.work_factor(s,district,"quarry")==.65 and F.work_factor(s,district,"lumber")==.65,"Awakened guardians did nothing")
	check(F.work_factor(s,district,"farm")==1. and F.work_factor(s,s.cities[0],"quarry")==1.,"Wrong sector or district")
	s.settlers=[{"team":0,"c":12,"r":10}]
	Rules.city_stock(s.cities[0]).stone=20.
	check(Rules.act(s,guardian.id,"offer").get("ok",false) and F.work_factor(s,district,"quarry")==1.,"Stone offering")
	spirit.cleared=true
	check(F.work_factor(s,district,"lumber")==1.,"Dead guardian blocked work")

func relief()->void:
	var s:=fixture()
	var troll:=add(s,"troll",13,10)
	advance(s,2)
	var crossing:={"c":13,"r":10}
	var cargo:={"team":0,"id":5,"to":1,"c":12,"r":10,"path":[crossing],"mode":"road","goods":{"wood":5.}}
	var scout:={"team":0,"id":2,"c":11,"r":10,"phase":"roam"}
	var other:={"team":0,"id":3,"c":12,"r":10,"phase":"roam"}
	s.roamingHeroesV1={"heroes":[scout,other]}
	s.villageWagons=[cargo]
	var patrols=preload("res://scripts/road_patrols.gd")
	var path:=func(_from,_to,_team):return [{"c":12,"r":10},crossing]
	check(Roads.freight_boost(s,cargo,crossing,s.time,0,true)==1.,"Route planner saw an undiscovered lair")
	s.explored[0]["13:10"]=true
	check(Roads.freight_boost(s,cargo,crossing,s.time,0,true)==.8,"Known pass had no route cost")
	Board.freight_notices(s,Board.data(s))
	Board.freight_notices(s,Board.data(s))
	check(Board.items(s).size()==1 and int(Board.items(s)[0].c)==13,"Pass notice duplicated or pointed to wrong place")
	check(patrols.route(s,scout,path).size()==2 and scout.has("patrol"),"No response to a real delayed wagon")
	check(patrols.route(s,other,path).is_empty() and not other.has("patrol"),"Two heroes took the same post")
	check(F.road_factor(s,crossing,0,s.time)==.8,"A promise cleared the pass remotely")
	scout.c=13
	s.time+=100.
	check(patrols.watch(s,scout) and F.road_factor(s,crossing,0,s.time)==1.,"Hero reached pass without helping")
	check(F.road_factor(s,crossing,1,s.time)==.8,"Hero patronage leaked across kingdoms")
	var copy:Dictionary=JSON.parse_string(JSON.stringify(s))
	check(F.road_factor(copy,crossing,0,s.time)==1.,"Hero watch lost on reload")
	scout.phase="recover"
	check(F.road_factor(s,crossing,0,s.time)==.8,"Busy hero guards two places")
	scout.phase="roam"
	s.time+=120.
	check(not patrols.watch(s,scout) and F.road_factor(s,crossing,0,s.time)==.8,"Expired hero patrol")
	cargo.privateFamily="Mets"
	s.time+=300.
	Board.freight_notices(s,Board.data(s))
	check(patrols.route(s,other,path).is_empty() and Board.items(s).size()==1,"A private job became a public notice")
	troll.cleared=true
	check(F.road_factor(s,crossing,0,s.time)==1.,"Pass did not clear on defeat")

func contacts()->void:
	var s:=fixture()
	var clan:=add(s,"orc")
	clan.campStores={"wood":20.,"food":15.}
	s.settlers=[{"id":5,"team":0,"c":11,"r":10}]
	advance(s,12)
	check(clan.get("parleyUntil",0.)>s.time and not s.settlers[0].has("mythicHp"),"No chance to speak to a peaceful camp")
	var guard:=Rules.VillageLife.watch(clan,102.)
	var greeting:=preload("res://scripts/mythic_village_defence.gd").respond(clan,guard,103.,Vector2.RIGHT,Vector2.ZERO)
	check(not greeting.armed and greeting.clip=="greet","Alarm instead of greeting")
	check(Rules.act(s,1,"barter").get("ok",false) and clan.phase=="idle","Warning not cleared after barter")
	s.explored[0]["10:10"]=true
	var planner=preload("res://scripts/ai_settlement.gd")
	check(not planner.route_hazards(s,0).has("10:10"),"Settler still blocked by friendly clan")
	s.time+=490.
	check(planner.route_hazards(s,0).has("10:10"),"Expired orc agreement still in route planner")
	var village:Dictionary=s.cities[0].districts["12:10"]
	var danger:={"id":"village1","kind":"goblin","phase":"outbound","target":1,"team":0,"targetC":12,"targetR":10,"villageDepot":true}
	s.mythicWorld.raids=[danger]
	Board.observe(s)
	check(Board.items(s)[0].c==12 and Board.items(s)[0].kind=="raid","Warning led to the parent rather than the village")
	F.loss(s.cities[0],village,danger,s.time)
	var rural=preload("res://scripts/ai_rural.gd")
	check(rural.service_choices(village,{},26.,1,s.time).front()=="watchtower","Raided village did not prioritise a tower")
	check("watchtower" not in rural.service_choices(village,{},26.,0,s.time),"Watchtower too early")
	var cart:={"id":11,"c":12,"r":10,"mode":"rail","team":0,"goods":{"bread":10.},"merchantV87":true,"path":[{"c":13,"r":10}]}
	check(not Rules.food_cart(cart) and not Rules.CartThefts.eligible_cart(cart),"Train became a road wagon")
	cart.mode="air"
	check(not Rules.food_cart(cart) and not Rules.CartThefts.eligible_cart(cart),"Aircraft became a road wagon")
	cart.mode="road"
	cart.privateFamily="Oru"
	check(not Rules.food_cart(cart) and Rules.CartThefts.eligible_cart(cart),"Private cargo accounting bypassed")

func _initialize()->void:
	Rules.Grid.set_size(Vector2i(32,32))
	for r in 32:
		for c in 32:
			grid.append({"c":c,"r":r,"land":true,"h":15.,"river":r==14,"mountain":false,"biome":"plains"})
	village_raids()
	clans()
	roads()
	guardians()
	relief()
	contacts()
	print("MYTHIC_FRONTIER checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
