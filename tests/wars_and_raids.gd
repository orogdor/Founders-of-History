extends SceneTree
## Distant realms hear of each other and go to war, a rival gathers its army
## before marching, and raids grow with the town, are fought and ease off.
const Military=preload("res://scripts/ai_military.gd")
const Navy=preload("res://scripts/ai_navy.gd")
const News=preload("res://scripts/realm_news.gd")
const Raids=preload("res://scripts/world_raids.gd")
const Watch=preload("res://scripts/civic_watch.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const RaidBattle=preload("res://scripts/raid_battle.gd")
const Resolution=preload("res://scripts/battle_resolution.gd")
const Econ=preload("res://scripts/economy_rules.gd")
var checks:=0
var failures:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(label)

func town(id:int,team:int,c:int,r:int,pop:=20.)->Dictionary:
	var economy:=Econ.initial_state(7,"continents",2)
	economy.buildings=[{"type":"hall","x":0,"z":0,"team":team,"hp":1200,"ready":true}]
	economy.realms[team].pop=pop
	return {"id":id,"team":team,"c":c,"r":r,"name":"Town %d"%id,"economy":economy,"world":{"resources":[]},"districts":{},"foundedAt":0.}

func squads(state:Dictionary,team:int,army:int,count:int)->void:
	for i in count:state.units.append({"team":team,"armyId":army,"kind":"axeman","hp":100.,"maxHp":100.})

func world(distance:int)->Dictionary:
	return {"seed":7,"time":7300.,"peaceUntilV276":0.,"ages":[2,2],"rulers":{"1":"Builder"},"research":[{"known":[]},{"known":["shipbuilding"]}],
		"cities":[town(1,0,10,10),town(2,1,10+distance,10)],"settlers":[],"units":[],"armies":[],"ships":[],"landmarks":[],"explored":[{},{}],"events":[],"nextArmyId":9}

func line(from:Dictionary,to:Dictionary,_team:int)->Variant:
	var path:=[]
	var c:=int(from.c)
	while c!=int(to.c):
		c+=signi(int(to.c)-c)
		path.append({"c":c,"r":int(to.r)})
	return path

func sea(_from:Dictionary,_to:Dictionary,_team:int)->Variant:
	return null

func test_news_and_war()->void:
	var state:=world(100)
	state.time=5000.
	check(News.tick(state,1).is_empty(),"A town a hundred tiles away is unheard of at first")
	state.time=7300.
	check(not News.tick(state,1).is_empty() and Military.seen(state,1,state.cities[0]),"Traders eventually bring word of it")
	state.armies=[{"team":1,"id":1,"c":110,"r":10,"path":[]}]
	squads(state,1,1,10)
	Military.plan_war(state,1,sea)
	check(not Diplomacy.at_war(state,0,1),"No war across the sea without a shipyard")
	state.cities[1].economy.buildings.append({"type":"harbor","x":5,"z":5,"hp":100,"ready":true,"team":1})
	Military.plan_war(state,1,sea)
	check(Diplomacy.at_war(state,0,1),"With a shipyard the war crosses the sea")
	check(state.events.any(func(e):return "Town 1" in e.text and "Town 2" in e.text),"The player is told who is coming and where")
	check(Navy.fleet_size(state,1,sea)==2 and Navy.fleet_size(state,1,line)==1,"Ten squads leaving a guard need two ships, a land war none extra")
	var near:=world(100)
	near.explored[1]["10:10"]=1
	near.ages=[0,0]
	near.armies=[{"team":1,"id":1,"c":110,"r":10,"path":[]}]
	squads(near,1,1,10)
	Military.plan_war(near,1,line)
	check(not Diplomacy.at_war(near,0,1),"A Stone Age war party does not cross the world")

func test_muster()->void:
	var state:=world(30)
	state.explored[1]["10:10"]=1
	Diplomacy.set_relation(state,0,1,"war")
	state.armies=[{"team":1,"id":1,"c":40,"r":10,"path":[]},{"team":1,"id":2,"c":44,"r":10,"path":[]},{"team":1,"id":3,"c":48,"r":10,"path":[]},{"team":0,"id":4,"c":10,"r":10,"path":[]}]
	for id in [1,2,3]:squads(state,1,id,4)
	squads(state,0,4,5)
	Military.plan_attack(state,1,line)
	check(state.armies[0].path.is_empty(),"The first four squads wait instead of attacking alone")
	check(state.armies[1].path.size()==4 and state.armies[2].path.size()==8,"The others are called to the meeting place")
	for army in state.armies.slice(1,3):army.c=40;army.path=[]
	Military.plan_attack(state,1,line)
	var out:Array=state.armies.filter(func(a):return int(a.team)==1 and not a.path.is_empty())
	check(out.size()==1 and Military.strength(state,out[0])==10,"Ten of twelve squads march as one army")
	check(state.armies.any(func(a):return int(a.team)==1 and a.path.is_empty() and Military.strength(state,a)==2),"Two squads guard the home town")
	var before:int=out[0].path.size()
	Military.plan_attack(state,1,line)
	check(out[0].path.size()==before,"An army on the march is not called back")

func test_landing()->void:
	var state:=world(100)
	state.explored[1]["10:10"]=1
	Diplomacy.set_relation(state,0,1,"war")
	state.armies=[{"team":1,"id":1,"c":14,"r":10,"path":[],"landedFor":1,"landedAt":7300.}]
	squads(state,1,1,6)
	state.ships=[{"team":1,"kind":"transport","hp":300.,"landing":{"c":14,"r":10},"targetCity":1}]
	Military.plan_attack(state,1,line)
	check(state.armies[0].path.is_empty(),"The first ship's men wait for the second")
	state.ships[0].landing=null
	state.armies.append({"team":1,"id":2,"c":14,"r":10,"path":[],"landedFor":1,"landedAt":7320.})
	squads(state,1,2,6)
	Military.plan_attack(state,1,line)
	check(Military.strength(state,state.armies[0])==12 and state.armies[0].path.size()==4,"Both crews march on the town together")

func raid_on(state:Dictionary)->Dictionary:
	return {"id":"camp@%d"%int(state.time),"from":"camp","to":1,"start":state.time,"eta":0.,"fc":20,"fr":10,"age":2,"pressure":7,"capital_assault":true}

func test_raids()->void:
	var state:=world(100)
	var small:=Watch.raid_pressure(state,town(5,0,1,1,20.),2)
	var large:=Watch.raid_pressure(state,town(6,0,1,1,80.),2)
	check(small==7 and large>=2.5*small,"A town of eighty draws a far larger band: %d and %d"%[small,large])
	var waits:=[]
	for i in 4:
		state.raidsV276=[raid_on(state)]
		Raids.tick(state,0.,false)
		waits.append(roundi(float(state.cities[0].raidRecoveryUntil)-float(state.time)))
		state.time+=600.
	check(waits==[420,840,1680,3360],"Every loss in a row lengthens the respite: %s"%[waits])
	state.armies=[{"team":0,"id":4,"c":10,"r":10,"path":[]}]
	squads(state,0,4,6)
	state.raidsV276=[raid_on(state)]
	Raids.tick(state,0.,false)
	check(roundi(float(state.cities[0].raidRecoveryUntil)-float(state.time))==420 and int(state.cities[0].raidLossesInRow)==0,"A successful defence resets it")

func test_battle()->void:
	for win:bool in [true,false]:
		var state:=world(100)
		state.cities[0].economy.realms[0].resources.gold=500.
		state.armies=[{"team":0,"id":4,"c":10,"r":10,"path":[]}]
		squads(state,0,4,6)
		var cells:=[];cells.resize(CampaignGrid.COLS*CampaignGrid.ROWS)
		cells[10*CampaignGrid.COLS+10]={"c":10,"r":10,"land":true}
		var begin:=func(raid,home,site,guard):
			state.battle=RaidBattle.create(state,cells,Callable(),raid,home,site,guard)
			return state.battle!=null
		var raid:=raid_on(state);raid.pressure=16
		state.raidsV276=[raid]
		Raids.tick(state,0.,false,begin)
		var battle:Variant=state.get("battle")
		check(battle is Dictionary,"Soldiers in town turn the raid into a battle")
		if not battle is Dictionary:continue
		var own:=0;var bandits:=0
		for squad in battle.squads:
			if int(squad.team)==RaidBattle.TEAM:bandits+=int(squad.menCount)
			else:own+=int(squad.menCount)
		check(bandits>=72 and own>=bandits and own<=bandits*1.5+48,"%d bandits meet %d soldiers"%[bandits,own])
		check(float(state.cities[0].economy.realms[0].resources.gold)==500.,"Nothing is taken before the battle is decided")
		var loser:=RaidBattle.TEAM if win else 0
		for squad in battle.squads:
			if int(squad.team)!=loser:continue
			for man in squad.men:man.hp=0.
		Resolution.finish_tick(battle)
		battle.erase("result")
		RaidBattle.expire(battle,0)
		check(battle.result==("victory" if win else "defeat"),"The surviving side wins")
		var told:=RaidBattle.outcome(state,battle)
		check(told.size()>0 and (float(state.cities[0].economy.realms[0].resources.gold)<500.)==(not win),"Only a lost battle is followed by plunder")
		check(RaidBattle.outcome(state,battle).is_empty(),"The outcome counts once")

func _initialize()->void:
	test_news_and_war()
	test_muster()
	test_landing()
	test_raids()
	test_battle()
	print("WARS_AND_RAIDS checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
