extends "res://tests/mythic_frontier.gd"
# godot --headless -s tests/frontier_stories.gd
const Heroes=preload("res://scripts/roaming_heroes.gd")
const D=preload("res://scripts/world_discoveries.gd")
const Atlas=preload("res://scripts/mythic_ui.gd")
const Ledger=preload("res://scripts/hero_ledger.gd")

func path(from:Dictionary,to:Dictionary,_team:int)->Array:
	return Rules.route(grid,from,to)

func regional_heroes()->void:
	var s:=fixture()
	s.ages=[0,0,1]
	s.cities=[]
	# Seed 4242, same order as the first six city records.
	for row in [[1,107,29],[2,33,74],[0,14,44],[0,31,46],[1,107,19],[2,22,74]]:
		s.cities.append({"id":s.cities.size(),"team":row[0],"c":row[1],"r":row[2]})
	var roster:={"origins":[],"heroes":[]}
	Heroes.spawn(s,roster)
	check(roster.origins==["1"],"One distant region must not occupy every hero slot")
	s.ages=[1,1,1]
	Heroes.spawn(s,roster)
	check(roster.origins==["1","0","2"],"The later Bronze Age realms need a local hero too")
	roster=JSON.parse_string(JSON.stringify(roster))
	s.time+=481.
	Heroes.spawn(s,roster)
	Heroes.spawn(s,roster)
	check(roster.heroes.size()==6,"Distinct remote regions after reload")
	var names:={}
	var ids:={}
	for hero:Dictionary in roster.heroes:
		names[hero.name]=true
		ids[int(hero.id)]=true
	check(names.size()==6 and ids.size()==6,"Names and saved IDs are unique")
	# Older saves may have both original heroes in the same realm.
	roster={"heroes":[roster.heroes[0],roster.heroes[5]],"origins":["1","5"]}
	Heroes.spawn(s,roster)
	check(roster.heroes.size()==4 and int(roster.heroes[2].id)>5,"Older saves gain coverage without ID reuse")

func border()->void:
	var s:=fixture()
	var goblin:=add(s,"goblin")
	var city:Dictionary=s.cities[0]
	var hero_system:={"origins":[],"heroes":[]}
	s.roamingHeroesV1=hero_system
	Heroes.spawn(s,hero_system)
	var hero:Dictionary=hero_system.heroes[0]
	Rules.dispatch(s,grid,goblin,s.time)
	var raid:Dictionary=s.mythicWorld.raids[0]
	check(not Heroes.answer_frontier(s,hero,path,s.time),"Cannot arrive from three tiles away before the theft")
	hero.c=13
	raid.path.append_array([{"c":11,"r":10},{"c":12,"r":10}])
	check(Heroes.answer_frontier(s,hero,path,s.time),"Reachable village asks its local hero")
	var context:Dictionary=city.districts["12:10"]
	check(Rules.frontier_guard(s,raid,context,s.time).is_empty(),"No distant protection")
	s=JSON.parse_string(JSON.stringify(s))
	goblin=s.mythicWorld.sites[0]
	city=s.cities[0]
	hero=s.roamingHeroesV1.heroes[0]
	raid=s.mythicWorld.raids[0]
	Heroes.run_frontier(s,hero,51.,func(_step):return true,s.time+51.)
	check(not Rules.frontier_guard(s,raid,city.districts["12:10"],s.time+51.).is_empty(),"Hero must reach the actual store")
	s.settlers=[{"id":7,"team":0,"c":11,"r":10}]
	check(Rules.act(s,1,"truce").has("error"),"No peace reward before the incident")
	check(F.call_watch(city,s.time),"Food paid to the watch")
	raid.c=12
	raid.r=10
	Rules.resolve_raid(s,raid,goblin,s.time)
	raid.phase="returning"
	check(raid.cargo.is_empty() and raid.frontierOutcome.contains(hero.name) and hero.renownV1==1,"Actual joint defence is remembered")
	var stock:=Rules.city_stock(city)
	s.settlers.clear()
	check(Rules.act(s,1,"truce").has("error") and stock.bread==46.,"No remote agreement")
	s.settlers=[{"id":7,"team":0,"c":11,"r":10}]
	check(Rules.act(s,1,"truce").get("ok",false) and stock.bread==40.,"Pay for one real truce")
	check(Rules.act(s,1,"truce").has("error") and stock.bread==40.,"No repeat spending")
	s.mythicWorld.raids=[]
	s=JSON.parse_string(JSON.stringify(s))
	goblin=s.mythicWorld.sites[0]
	check(F.truce(goblin,0,s.time) and not F.truce(goblin,1,s.time),"Team-specific peace persists")
	check(Rules.goblin_target(s,grid,goblin).is_empty(),"Truce covers rural stores")
	s.shipments=[{"id":9,"c":11,"r":10,"path":[{"c":12,"r":10}],"team":0,"goods":{"wood":10},"merchantV87":true}]
	check(not Rules.ambush_cart(s,grid,goblin,s.time),"Truce covers passing wagons")
	var war:Dictionary=s.duplicate(true)
	war.armies=[{"team":0,"id":6,"c":11,"r":10}]
	war.units=[{"team":0,"armyId":6,"kind":"infantry","hp":20.}]
	check(Rules.act(war,1,"attack").has("ok") and not F.truce(war.mythicWorld.sites[0],0,s.time),"Provocation breaks the truce")
	s.time+=900.
	check(not F.truce(goblin,0,s.time) and not Rules.goblin_target(s,grid,goblin).is_empty(),"Threat returns after fifteen minutes")
	check(Rules.ambush_cart(s,grid,goblin,s.time),"The same shipment can be ambushed without a truce")

func records()->void:
	var s:=fixture()
	s.armies=[{"team":0,"c":10,"r":10,"autoExplore":true}]
	s.units=[{"team":0,"kind":"scout","hp":10.}]
	s.research=[{"active":null}]
	s.landmarks=[{"id":"a","kind":"ruins","c":10,"r":10,"reward":{"gold":18}},{"id":"b","kind":"ruins","c":15,"r":10,"reward":{"gold":18}}]
	var party:Dictionary=s.armies[0]
	var site:Dictionary=s.landmarks[0]
	D.collect(s,0,party)
	check(D.awaiting_survey(s,party) and D.survey(s,[],site,"survey").has("error"),"Explorer waits through shoring")
	s.time+=36.
	check(D.awaiting_survey(s,party) and D.awaiting_survey(s,party) and Board.items(s).size()==1,"One reminder at readiness")
	check(D.survey(s,[],site,"survey").has("clue") and not D.survey(s,[],site,"preserve").has("error"),"Default army ID and clue")
	check(not D.awaiting_survey(s,party) and s.research[0].discoveryInsight==20.,"Choice releases explorer")
	s=JSON.parse_string(JSON.stringify(s))
	party=s.armies[0]
	party.c=15
	site=s.landmarks[1]
	D.collect(s,0,party)
	s.time+=130.
	check(not D.awaiting_survey(s,party) and site.get("claimedBy")==null,"Never trap the explorer or choose the reward")
	D.survey(s,[],site,"survey")
	D.survey(s,[],site,"recover")
	check(D.survey(s,[],site,"recover").has("error") and s.research[0].discoveryInsight==32.,"Second site verifies the first record exactly once")

func handover()->void:
	var s:=fixture()
	var roster:={"origins":[],"heroes":[]}
	Heroes.spawn(s,roster)
	var hero:Dictionary=roster.heroes[0]
	var city:Dictionary=s.cities[0]
	var quest:={"key":"trapped_healer","id":9,"city":city.id,"wallet":"volunteer","reward":15,"xp":34,"status":"posted","mode":"rescue","count":1}
	Heroes.Quests.finish(s,quest,hero,city,s.time)
	check(not city.has("localDeeds"),"Posting does not create permanent benefits")
	quest.status="return"
	Heroes.Quests.finish(s,quest,hero,city,s.time)
	check(city.localDeeds.trapped_healer==9 and quest.has("legacy"),"Town remembers the actual rescue")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(s))
	hero.questGold=0
	hero.recoverUntil=200.
	Heroes.HeroLife.visit(saved,hero,100.)
	check(hero.recoverUntil==150. and hero.questGold==0,"Rescued healer treats a poor visitor after reload")
	var ai:=fixture(1)
	var village:=add(ai,"goblin")
	F.repelled(village,ai.cities[0],{"id":"test"},ai.time,"Guards")
	ai.settlers=[{"id":7,"team":1,"c":11,"r":10}]
	advance(ai,2)
	check(F.truce(village,1,ai.time) and Rules.city_stock(ai.cities[0]).bread==44.,"AI negotiates in person and pays")

func _initialize()->void:
	Rules.Grid.set_size(Vector2i(32,32))
	for r in 32:
		for c in 32:grid.append({"c":c,"r":r,"land":true,"h":15.,"river":r==14,"mountain":false,"biome":"plains"})
	regional_heroes()
	border()
	records()
	handover()
	print("FRONTIER_STORIES checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
