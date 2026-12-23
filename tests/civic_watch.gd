extends SceneTree
const Watch=preload("res://scripts/civic_watch.gd")
const Raids=preload("res://scripts/world_raids.gd")
const Labor=preload("res://scripts/labor_allocation.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const AI=preload("res://scripts/ai_military.gd")
const Research=preload("res://data/research.json")
const Security=preload("res://scripts/wall_security.gd")
const Properties=preload("res://scripts/city_properties.gd")
const Discovery=preload("res://scripts/world_discoveries.gd")
var failures:=0
var checks:=0
func _initialize()->void:
	for team:int in [0,1]:
		var town:=make_town(team)
		var nearby:Dictionary=town.districts["10:8"]
		var outside:Dictionary=town.districts["11:8"]
		var s:Dictionary={"time":600.0,"cities":[town],"ages":[0,0],"units":[],"armies":[],"landmarks":[]}
		check(Watch.patrol_strength(town,town)==2,"Hall starts two; faction %d"%team)
		check(Watch.patrol_strength(town,nearby)==2 and Watch.patrol_strength(town,outside)==0,"Two-tile coverage; faction %d"%team)
		check(not Raids.defence(s,town,0).full and Raids.defence(s,town,0).some,"Hall alone mitigates a small 3-strength raid")
		town.economy.buildings.append(build(Watch.HOUSE,6.0,false,1.0,team))
		check(Watch.patrol_strength(town,town)==2,"Incomplete watchhouse adds no patrol")
		town.economy.buildings.back().ready=true
		town.economy.buildings.back().assigned=0.0
		check(Watch.patrol_strength(town,town)==2,"Unstaffed watchhouse adds no patrol")
		town.economy.buildings.back().assigned=1.0
		check(Watch.patrol_strength(town,nearby)==4 and Raids.defence(s,nearby,0).full,"Staffed watchhouse protects nearby village")
		check(not Raids.defence(s,outside,0).full and not Raids.defence(s,outside,0).some,"Distant village is not protected for free")
		outside.economy.buildings.append(build(Watch.HOUSE,4.0,true,1.0,team))
		check(Watch.patrol_strength(town,outside)==2,"Distant village can build its own post")
		s.time=1930.0
		check(Raids.defence(s,nearby,0).pressure==5 and not Raids.defence(s,nearby,0).full,"Late Stone band outmatches four patrol guards")
		s.time=2800.0;s.ages[team]=1
		check(Raids.defence(s,nearby,1).pressure==6 and not Raids.defence(s,nearby,1).full,"Bronze band outmatches four patrol guards")
		s.units.append({"team":team,"kind":"spearman","hp":100,"garrison":{"c":10,"r":8}})
		check(Raids.defence(s,nearby,1).full,"Army reinforcement complements patrol in Bronze")
		var attacked:=make_town(team)
		attacked.districts.erase("11:8")
		attacked.economy.buildings.append(build(Watch.HOUSE,6.0,true,1.0,team))
		var source:=raider(12,8)
		var game:Dictionary={"time":100.0,"cities":[attacked],"ages":[0,0],"units":[],"armies":[],"landmarks":[source]}
		Raids.tick(game,1.0,false)
		check(game.raidsV276.is_empty(),"New-town grace is enforced")
		game.time=600.0
		Raids.tick(game,1.0,false)
		check(game.raidsV276.size()==1,"Natural raider queues exactly one raid per city")
		if game.raidsV276.is_empty():continue
		var raid:Dictionary=game.raidsV276.front()
		check(int(raid.target_c)==10 and int(raid.target_r)==8 and int(raid.pressure)==3,"Natural raid targets nearest inhabited district")
		var stock:Dictionary=attacked.economy.realms[team].resources
		game.time=float(raid.start)+float(raid.eta)+0.01
		Raids.tick(game,0.0,false)
		check(game.raidsV276.is_empty() and float(stock.bread)==100 and int(attacked.economy.realms[team].pop)==10,"Early district raid repelled without army or wall")
		game.time=2600.0;game.ages[team]=1;source.raidClockV276=420.0
		Raids.tick(game,1.0,false)
		check(game.raidsV276.size()==1,"Natural Bronze raid starts")
		if game.raidsV276.is_empty():continue
		raid=game.raidsV276.front()
		check(int(raid.pressure)==6 and raid.capital_assault and int(raid.target_c)==8,"Natural organized raid targets the mature capital")
		game.time=float(raid.start)+float(raid.eta)+0.01
		Raids.tick(game,0.0,false)
		check(float(stock.bread)==97 and int(attacked.economy.realms[team].pop)==10,"Strong band takes less from a watched town: 3 bread; watch prevents capture")
	check_services()
	check_capital(0)
	check_capital(1)
	print("WATCH_RESULT ",checks," checks, ",failures," failures.")
	quit(0 if failures==0 else 1)
func build(kind:String,x:float,ready:bool,assigned:float,team:int)->Dictionary:
	return {"type":kind,"x":x,"z":0.0,"ready":ready,"assigned":assigned,"team":team,"hp":100.0}
func make_town(team:int)->Dictionary:
	var realm:Dictionary={"pop":10,"log":[],"resources":{"bread":100,"wood":100,"stone":100,"gold":100}}
	var realms:Array=[{},{}]
	realms[team]=realm
	var hall:=build("hall",0.0,true,0.0,team)
	var town:Dictionary={"id":7,"team":team,"c":8,"r":8,"foundedAt":0.0,"name":"Taaramäe","economy":{"realms":realms,"buildings":[hall],"time":0.0},"districts":{}}
	for c:int in [10,11]:
		town.districts["%d:8"%c]={"id":7,"districtOf":7,"team":team,"c":c,"r":8,"economy":{"realms":realms,"buildings":[build("house",0,true,0.0,team)]}}
	return town
func raider(c:int,r:int)->Dictionary:
	for i:int in range(1000):
		var site:Dictionary={"kind":"village","c":c,"r":r,"id":"raider%d"%i,"raidClockV276":420.0}
		if Discovery.village_type(site)=="raiders":return site
	return {}
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func check_services()->void:
	var town:=make_town(1)
	var e:Dictionary=town.economy
	var stock:Dictionary=e.realms[1].resources
	stock.water=100
	stock.bronze=60
	stock.copper=60
	e.buildings.append(build("barracks",-15.0,true,0.0,1))
	var allowed:=func(_x,_z,_team):return true
	var ordered:=Econ.place_building(e,1,Watch.HOUSE,Vector2(12,9),allowed,Callable(),true)
	check(ordered.has("building") and int(stock.wood)==84 and int(stock.stone)==96,"Watchhouse is paid from the normal civilian build queue")
	if not ordered.has("building"):return
	# Commission the fixture directly; stock debit and labour use unmodified game entry points.
	var house:Dictionary=ordered.building
	if house not in e.buildings:e.buildings.append(house)
	house.ready=true
	var known:Array=Research.data.techs.keys().filter(func(k):return int(Research.data.techs[k].get("age",0))<=1)
	var s:Dictionary={"time":2700.0,"cities":[town],"ages":[0,1],"research":[{"known":[]},{"known":known}],"units":[],"armies":[],"landmarks":[]}
	Labor.allocate(s,town)
	check(is_equal_approx(float(house.assigned),1.0),"Normal labor allocator staffs the house")
	check(Watch.patrol_strength(town,town)==4,"Commissioned and staffed house yields the extra two")
	var active_windows:=0
	var duplicate:=false
	for when:int in range(0,288,18):
		var seen:Dictionary={}
		for site:Dictionary in Watch.rural_contexts(town):
			for post:Dictionary in Watch.display_posts(town,site,float(when)):
				var key:=str(post.kind)+"@"+str(post.c)+":"+str(post.r)
				if seen.has(key):duplicate=true
				seen[key]=true
				if int(site.c)==10:active_windows+=1
	check(not duplicate and active_windows>0,"Patrol roster visits nearby village without duplicating a post")
	var event:Dictionary={"pressure":6,"fc":12,"fr":8,"target_c":8,"target_r":8}
	Watch.remember(town,event,float(s.time),true)
	check(AI.emergency_recruit(s,town),"Small Bronze city can order a defender after a strong raid")
	check(town.get("training",[]).size()==1,"Only one immediate paid emergency order")
	e.realms[1].pop=10.0
	stock.bread=3
	town.training.clear()
	town.civicRecruitAtV1=0.0
	check(not AI.emergency_recruit(s,town),"Emergency recruitment preserves food reserve")

func panel(x:float,z:float,length:float,yaw:=0.0)->Dictionary:
	return {"type":"palisade","x":x,"z":z,"palisadeSpanV167":length,"wallAngleV175":yaw,"ready":true,"hp":100.0}

func check_capital(team:int)->void:
	var capital:=make_town(team)
	var satellite:=make_town(team)
	satellite.id=11;satellite.c=12
	var ages:Array=[0,0]
	var state:Dictionary={"time":1440.0,"cities":[capital,satellite],"ages":ages,"units":[],"armies":[],"landmarks":[]}
	check(Watch.capital_alarm(state,capital) and not Watch.capital_alarm(state,satellite),"Advanced planning targets the capital on both sides")
	check(not Watch.capital_assault(state,capital,capital),"At 24 minutes the capital has time to prepare")
	state.time=1920.0
	check(Watch.capital_assault(state,capital,capital) and not Watch.capital_assault(state,capital,capital.districts["10:8"]),"Late Stone organized assault targets the capital, not its village")
	var guardhouse:=build(Watch.HOUSE,6.0,true,1.0,team)
	var tower:=build("watchtower",28.0,true,1.0,team)
	capital.economy.buildings.append_array([guardhouse,tower])
	var attack:Dictionary={"capital_assault":true,"pressure":6,"fc":12,"fr":8}
	check(not Raids.defence(state,capital,0,attack).full,"Four civic guards and a lone tower cannot hold an open capital")
	tower.disabled=true
	var gate:Dictionary={"type":"woodgate","x":0.0,"z":-12.0,"ready":false,"hp":100.0}
	var south:=panel(0,12,24)
	capital.economy.buildings.append_array([south,panel(-12,0,24,PI/2),panel(12,0,24,PI/2),panel(-7.75,-12,8.5),panel(7.75,-12,8.5),gate])
	var cache:Dictionary={}
	Properties.apply_civic_enclosure(capital,Security.protected_zones(capital,cache))
	check(not capital.civicWallClosedV2 and not Raids.defence(state,capital,0,attack).full,"Unfinished gate cannot protect the capital")
	gate.ready=true
	Properties.apply_civic_enclosure(capital,Security.protected_zones(capital,cache))
	check(capital.civicWallClosedV2 and Raids.defence(state,capital,0,attack).full,"Closed palisade and four patrol guards repel late Stone assault without an army")
	south.hp=0.0
	Properties.apply_civic_enclosure(capital,Security.protected_zones(capital,cache))
	check(not capital.civicWallClosedV2 and not Raids.defence(state,capital,0,attack).full,"Broken curtain loses raid cover immediately")
	for i:int in range(2):
		state.units.append({"team":team,"kind":"spearman","hp":100,"garrison":{"c":8,"r":8}})
	check(Raids.defence(state,capital,0,attack).full,"Maintaining a regular garrison can temporarily substitute for a wall")
