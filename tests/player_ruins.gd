extends SceneTree
## A player may survey from the detail scene. Remote orders still require a
## party. The two paths must share their cooldown, clue, payment and ownership.
const Survey=preload("res://scripts/world_discoveries.gd")
const Journey=preload("res://scripts/player_journey.gd")
var checks:=0
var failures:=0

func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func resolve(action:String)->void:
	var entrance:=Vector2(45.,-8.)
	var site:={"id":"broken_gate","kind":"ruins","c":3,"r":5,"reward":{"gold":18}}
	var link:={"id":"stone_tablet","kind":"ruins","c":4,"r":5,"reward":{"gold":2}}
	var stock:={"gold":11.}
	var town:={"team":0,"c":1,"r":2,"economy":{"realms":[{"resources":stock}]}}
	var state:={"landmarks":[site,link],"time":100.,"cities":[town],"ages":[1],"explored":[{}],"research":[{"active":null}]}
	var p:=Journey.enter(state)
	var tile:=Vector2i(3,5)
	var at:=Vector3(45.,0.,-8.)
	Journey.save_place(p,tile,at,0.,0.)
	expect(not Survey.adventurer_at(state,site,entrance),"only an established hero")
	Journey.swear(p,"Leena","traveller",100.)
	p.tracking="ruins"
	expect(Journey.nearest_ruins(state,tile).is_empty(),"fog")
	state.explored[0]["4:5"]=true
	expect(Journey.nearest_ruins(state,tile)==link,"only charted landmarks")
	state.explored[0]["3:5"]=true
	expect(Journey.nearest_ruins(state,tile)==site,"closer entrance")
	expect(Survey.survey(state,[],site,"survey").has("error"),"no remote survey from map")
	expect(Survey.survey(state,[],link,"survey",entrance).has("error"),"different detail tile")
	expect(Survey.survey(state,[],site,"survey",Vector2.ZERO).has("error"),"world coordinate alone is insufficient")
	p.hp=0.
	expect(not Survey.adventurer_at(state,site,entrance),"dead adventurer")
	p.hp=50.
	expect(Survey.survey(state,[],site,"recover",entrance).has("error"),"no premature loot")
	var initial_gold:int=p.gold
	var result:=Survey.survey(state,[],site,"survey",entrance)
	Journey.report_survey(p,site,result,state.time)
	expect(site.get("surveyStage")==1 and p.xp==0,"opening the entrance")
	expect(Survey.survey(state,[],site,"survey",entrance).has("error"),"real wait")
	var restored:Dictionary=JSON.parse_string(JSON.stringify(state))
	restored.time+=Survey.RUIN_SURVEY_TIME
	p=Journey.enter(restored)
	site=Survey.find_site(restored,"broken_gate")
	link=Survey.find_site(restored,"stone_tablet")
	stock=restored.cities[0].economy.realms[0].resources
	result=Survey.survey(restored,[],site,"survey",entrance)
	expect(result.get("clue",{}).get("id")==link.id and site.surveyStage==2,"clue follows save")
	Journey.report_survey(p,site,result,restored.time)
	result=Survey.survey(restored,[],site,action,entrance)
	Journey.report_survey(p,site,result,restored.time)
	expect(p.xp==35 and p.tracking=="story" and p.gold==initial_gold,"private experience, public reward")
	Journey.report_survey(p,site,result,restored.time)
	expect(p.xp==35 and Survey.survey(restored,[],site,action,entrance).has("error"),"one payment")
	expect(Journey.nearest_ruins(restored,tile)==link,"claimed site no longer tracked")
	if action=="preserve":
		expect(restored.research[0].discoveryInsight==20 and stock.gold==11,"research and no money")
		expect(link.recordFrom==site.id and site.recordTarget==link.id,"linked inscription")
		restored.settlers=[{"c":4,"r":5,"team":0}]
		Survey.survey(restored,[],link,"survey")
		restored.time+=Survey.RUIN_SURVEY_TIME
		Survey.survey(restored,[],link,"survey")
		Survey.survey(restored,[],link,"recover")
		expect(stock.gold==13 and restored.research[0].discoveryInsight==32 and link.has("recordVerifiedAt"),"a normal expedition can confirm it")
	else:
		expect(stock.gold==29 and not link.has("recordFrom"),"recovery actually adds local stock")
	expect(Journey.nearest_ruins(restored,tile).is_empty()==(action=="preserve"),"follow-up chart")

func _initialize()->void:
	resolve("recover")
	resolve("preserve")
	print("RUINS checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
