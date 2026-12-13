extends SceneTree

const Heroes = preload("res://scripts/roaming_heroes.gd")
const Notices = preload("res://scripts/town_notice_board.gd")
const Raids = preload("res://scripts/world_raids.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func town(id:int, team:int, c:int) -> Dictionary:
	return {"id":id,"team":team,"name":"Town %d"%id,"c":c,"r":7,"economy":{"buildings":[],"realms":[{"resources":{"bread":30.,"gold":40.}},{"resources":{"bread":30.,"gold":40.}}]}}

func route(from:Dictionary,to:Dictionary,_team:int) -> Variant:
	if int(to.r) != 7: return null
	var path: Array = []
	var c:=int(from.c)
	while c != int(to.c):
		c += 1 if int(to.c)>c else -1
		path.append({"c":c,"r":int(to.r)})
	return path

func step(state:Dictionary, now:float, delta:=0.1) -> void:
	state.time=now
	Heroes.tick(state,delta,false,route,func(_p):return true)

func raid(id:String, city:Dictionary, starts:float, pressure:=4) -> Dictionary:
	return {"id":id,"from":"bandit_camp","to":city.id,"fc":city.c,"fr":city.r,"start":starts,"eta":160.,"pressure":pressure,"age":1}

func run() -> void:
	var city:=town(7,0,4)
	var rival:=town(8,1,7)
	var state:Dictionary={"time":0.,"cities":[city,rival],"ages":[0,0],"raidsV276":[],"landmarks":[]}
	step(state,0.)
	check(Heroes.heroes(state).is_empty(),"No wandering hero in the opening Stone Age")
	state.ages[0]=1
	step(state,4.)
	var hero:Dictionary=Heroes.heroes(state)[0]
	check(Heroes.heroes(state).size()==1 and not hero.path.is_empty(),"Bronze-age hero moves independently")
	hero.c=5;hero.path=[];hero.progress=0.
	state.raidsV276=[raid("first",city,8.)]
	step(state,8.)
	check(hero.phase=="ask" and Notices.items(state)[0].hero_id==hero.id and Notices.unread(state)==1,"Real raid generates one actionable unread request")
	check(int(hero.quote)==20 and Heroes.fee(hero,8)==20,"Neutral quote is specific to the hero and city")
	Heroes.respond(state,0,7,"first","supplies")
	check(Heroes.fee(hero,7)==20 and Heroes.resources(city).bread==30.,"Promised help does not charge stock or increase trust")
	step(state,33.,25.)
	check(Heroes.resources(city).bread==30. and hero.c==5,"The hero must reach the city along its route")
	state=JSON.parse_string(JSON.stringify(state))
	hero=Heroes.heroes(state)[0];city=Heroes.town(state,7);rival=Heroes.town(state,8)
	step(state,61.,28.)
	check(hero.phase=="guard" and Heroes.resources(city).bread==26.,"Actual delivery spends provisions once and the hero takes up protection")
	check(Heroes.fee(hero,7)==15 and Heroes.fee(hero,8)==20,"Delivered supplies lower the next local quote, not the rival city's quote")
	check(Notices.unread(state)==2,"Request and delivery notification survive serialization")
	var covered:Dictionary=state.raidsV276[0]
	check(Raids.defence(state,city,1,covered).full,"Arriving hero can turn back the small force")
	covered.capital_assault=true
	check(not Raids.defence(state,city,1,covered).full,"Hero cannot substitute for capital defense")
	state.raidsV276=[]
	step(state,62.)
	hero.ready=62.
	state.raidsV276=[raid("second",city,65.)]
	step(state,65.)
	check(hero.phase=="ask" and hero.quote==15,"Equivalent later request uses the actual reduced price")
	Heroes.respond(state,0,7,"second","contract")
	Heroes.respond(state,0,7,"second","contract")
	step(state,66.)
	step(state,67.)
	check(Heroes.resources(city).gold==25. and Heroes.fee(hero,7)==15,"Contract charges the quoted gold once and payment alone is not loyalty")
	state.raidsV276=[]
	step(state,68.)
	hero.ready=68.
	state.raidsV276=[raid("third",city,70.)]
	step(state,71.)
	Heroes.respond(state,0,7,"third","supplies")
	step(state,72.)
	check(Heroes.fee(hero,7)==10 and Heroes.resources(city).bread==22.,"Second delivered help makes the hero a protector")
	state.raidsV276=[]
	step(state,74.)
	hero.ready=74.
	state.raidsV276=[raid("fourth",city,74.,3)]
	step(state,77.)
	step(state,77.5)
	check(hero.phase=="guard" and Heroes.resources(city).gold==25.,"Protector can volunteer without payment")
	state.raidsV276=[]
	step(state,80.)
	hero.ready=80.
	state.raidsV276=[raid("fifth",city,78.,6)]
	step(state,83.)
	check(hero.phase=="ask" and hero.quote==10,"A stronger request still offers the protector's discounted contract")
	Heroes.respond(state,0,7,"fifth","declined")
	step(state,84.)
	check(hero.phase=="roam" and Heroes.fee(hero,7)==10 and Heroes.resources(city).gold==25.,"Declining leaves trust and stock unchanged")
	state.raidsV276=[]
	step(state,85.)
	hero.ready=85.
	state.raidsV276=[raid("sixth",city,89.,6)]
	step(state,89.)
	step(state,255.)
	check(hero.phase=="roam" and Heroes.fee(hero,7)==10,"An unanswered request expires without a penalty")
	var allied:=town(7,0,4)
	var stranger:=town(8,1,6)
	var choice:Dictionary=state.duplicate(true)
	choice.cities=[allied,stranger]
	var traveller:Dictionary=Heroes.heroes(choice)[0]
	traveller.path=[]
	traveller.c=5;traveller.r=7;traveller.ready=255.
	choice.raidsV276=[raid("stranger",stranger,260.,6),raid("old_friend",allied,260.,6)]
	step(choice,260.)
	check(traveller.raid=="old_friend","Equal-distance problems favor the city that actually helped")
	var blocker:Dictionary=choice.duplicate(true)
	blocker.time=261.
	Heroes.tick(blocker,1.,false,route,func(_p):return false)
	check(Heroes.heroes(blocker)[0].phase=="roam","Retreat when the agreed land route becomes impassable")
	print("ROAMING_HEROES ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)
