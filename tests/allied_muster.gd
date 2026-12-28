extends "res://tests/ai_strategy.gd"
const Encounter=preload("res://scripts/battle_encounter.gd")
const Field=preload("res://scripts/battlefield.gd")
const Screen=preload("res://scripts/diplomacy_screen.gd")

func border()->Dictionary:
	var s:=world(15)
	s.ages.append(1)
	s.research.append({"known":["warfare"]})
	s.explored.append({})
	var third:=town(3,1,16,10)
	third.team=2
	third.economy.realms.append(Econ.realm())
	third.economy.buildings[0].team=2
	s.cities.append(third)
	Diplomacy.set_relation(s,0,2,"friendly")
	return s

func test_calls()->void:
	var s:=border()
	Diplomacy.set_relation(s,1,0,"war")
	Diplomacy.claim(s,1,s.cities[0])
	Diplomacy.negotiate(s,0,2,"alliance")
	check(not Diplomacy.at_war(s,1,2),"A new pact is separate from the current war")
	Diplomacy.set_relation(s,1,2,"neutral")
	Diplomacy.terms(s,1,2).truceUntil=s.time+10.
	check(not Diplomacy.call_defence(s,0,2,1).is_empty(),"A truce is respected")
	s.time+=11.
	check(Diplomacy.call_defence(s,0,2,1).is_empty() and Diplomacy.at_war(s,1,2),"New ally joins the existing defensive war")
	check(not Diplomacy.call_defence(s,0,2,1).is_empty(),"No duplicate calls")
	var column:=army(s,2,8,16,4,"spearman",{"rations":0.})
	var free:=[column]
	Military.allied_relief(s,2,free,line)
	check(column.path.is_empty() and column.has("marchMinutes"),"Relief packs food before leaving")
	s.cities[2].economy.realms[2].resources.bread=200.
	Supply.review(s,line)
	Military.allied_relief(s,2,[column],line)
	check(column.path.size()==6 and column.get("reliefTown")==1,"A real contingent marches to the claimed town")
	var b:={"squads":[{"team":0,"armyId":8},{"team":1,"armyId":8},{"team":2,"armyId":8}]}
	Encounter.joint_defence(s,b,s.cities[0])
	check(b.squads[0].team==b.squads[2].team and b.squads[2].get("ownerTeam")==2 and b.squads[1].team==1,"Allies never target each other")
	check(Field.identity(b.squads[0])!=Field.identity(b.squads[2]),"Coincident army IDs do not share retreats")
	Diplomacy.set_relation(s,0,1,"neutral")
	Military.allied_relief(s,2,[column],line)
	check(not Diplomacy.at_war(s,1,2) and column.path.is_empty() and not column.has("reliefEnemy"),"Peace ends the relief mission")
	s=border()
	Diplomacy.negotiate(s,0,2,"alliance")
	Diplomacy.set_relation(s,1,2,"war")
	check(not Diplomacy.at_war(s,0,1),"Player never enters an ally's war by surprise")
	check(Diplomacy.call_defence(s,2,0,1).is_empty() and Diplomacy.at_war(s,0,1),"Player may consent to join")
	Diplomacy.negotiate(s,0,2,"embargo")
	check(not Diplomacy.at_war(s,0,1) and Diplomacy.at_war(s,1,2),"Breaking the pact releases only the supporting side")
	s=border()
	Diplomacy.negotiate(s,0,2,"alliance")
	Diplomacy.set_relation(s,0,1,"war")
	check(not Diplomacy.call_defence(s,0,2,1).is_empty(),"No offensive use of a defensive pact")

func test_long_relief()->void:
	var s:=border()
	Diplomacy.negotiate(s,0,2,"alliance")
	Diplomacy.set_relation(s,1,0,"war")
	Diplomacy.claim(s,1,s.cities[0])
	var invader:=army(s,1,5,25,11)
	invader.strike=1
	invader.path=line(invader,s.cities[0],1)
	s.time+=3601.
	Diplomacy.review_realms(s)
	check(Diplomacy.at_war(s,1,2),"The ally stays while the enemy marches on the protected town")
	var reserve:=army(s,2,6,16,2,"spearman",{"rations":0.})
	var relief:=army(s,2,7,17,4,"spearman",{"rations":20.})
	Military.allied_relief(s,2,[reserve,relief],line)
	check(relief.get("reliefTown")==1 and reserve.path.is_empty(),"A supplied column can pass a depot waiting for food")
	invader.path=[]
	check(Diplomacy.campaigning(s,1,2),"A relief column on the road still has an active objective")
	invader.path=line(invader,s.cities[0],1)
	s.explored[2]["25:10"]=1
	relief.c=15
	relief.path=line(relief,s.cities[0],2)
	Military.plan_attack(s,2,line)
	check(relief.get("homeGuard")==3 and not relief.has("reliefEnemy") and not relief.path.is_empty() and relief.path.back().c==16,"Local defence reroutes a passing army towards home")
	s.time+=5400.
	Diplomacy.review_realms(s)
	check(not Diplomacy.at_war(s,1,2),"An unresolved supporting war retains its hard limit")
	Diplomacy.set_relation(s,1,0,"neutral")
	Military.plan_attack(s,2,line)
	Military.plan_attack(s,1,line)
	check(not relief.has("homeGuard") and not reserve.has("homeGuard"),"Peace releases all home guards")
	check(not invader.has("strike") and invader.path.is_empty(),"Peace cancels even a strike still at its own depot")

func test_route()->void:
	var s:=world(50)
	var forward:=town(3,1,40,10,20.)
	s.cities.append(forward)
	army(s,1,1,60,14)
	Military.plan_war(s,1,func(a,b,t):
		var path:Array=line(a,b,t)
		if a.c==40:
			for i in 40:path.push_front({"c":39+i%2,"r":10})
		return path)
	check(s.get("aiCampaign",{}).get("1",{}).get("base")==2,"Prefer supplied troops on a shorter real route despite straight-line distance")
	var depot:Dictionary=s.cities[1]
	var stock:Dictionary=depot.economy.realms[1].resources
	add(depot,"barracks")
	stock.bread=30.
	stock.gold=450.
	depot.familyAccounts={"4":{"goods":{"bread":100.},"gold":0.}}
	var old:=float(stock.gold)
	var initial:=float(stock.bread)
	check(Military.prepare_depot(s,depot,preload("res://scripts/city_needs.gd").food_total(stock)+3.),"Funded barracks buy local household surplus")
	check(float(stock.gold)<old and is_equal_approx(float(stock.gold)+depot.familyAccounts["4"].gold,old) and is_equal_approx(float(stock.bread)+depot.familyAccounts["4"].goods.bread,initial+100.),"No free rations or gold")

func test_guard()->void:
	var s:=world(15)
	s.ages[1]=0
	s.research[1].known=["stone_tools","warfare","hunting","settlement"]
	var city:Dictionary=s.cities[1]
	var realm:Dictionary=city.economy.realms[1]
	realm.pop=12.
	for key:String in ["wood","stone","bread","water"]:realm.resources[key]=150.
	for i in 7:add(city,"house",{"capacity":5})
	for b:String in ["well","hunter","quarry","lumber"]:add(city,b,{"assigned":1.})
	var choice:Variant=Planner.new().choose(s,city,func(_kind):return "")
	check(choice is Dictionary and choice.type=="barracks","A thriving Stone Age town prepares guards after warrior training")
	realm.resources.bread=0.
	realm.foodShortage=true
	choice=Planner.new().choose(s,city,func(_kind):return "")
	check(not choice is Dictionary or choice.type!="barracks","Food comes before the training camp")

func _initialize()->void:
	test_guard()
	test_calls()
	test_long_relief()
	test_route()
	if OS.get_cmdline_user_args().size()>0:
		var s:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])).game
		check(Diplomacy.negotiate(s,0,2,"accept").is_empty() and not Diplomacy.at_war(s,1,2),"Sweden accepts without automatically expanding an existing war")
		check(Diplomacy.call_defence(s,0,2,1).is_empty() and Diplomacy.at_war(s,1,2),"Sweden joins the defence of Kääpa in the saved game")
	print("ALLIED_MUSTER checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
