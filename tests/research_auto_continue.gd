extends SceneTree
# godot --headless -s tests/research_auto_continue.gd
const R=preload("res://scripts/research_rules.gd")
var failures:=0
var checks:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func realm()->Dictionary:
	var stock:={"wood":100.,"stone":100.,"bread":100.,"plank":400.,"iron":200.,"steel":35.,"machines":17.5}
	var town:={"team":0,"economy":{"realms":[{"pop":60.,"resources":stock}]}}
	return {"time":0.,"ages":[0],"cities":[town],"research":[R.new_research()]}

func advance(game:Dictionary,dt:=1000000.)->void:
	game.time+=dt
	R.tick_research(game,dt)

# Enter each era legally but leave one branch unfinished. Also skip an
# unrelated leaf to catch a fallback that just grabs any older topic.
func branch_save(age:int,skip:String,legacy:bool)->Dictionary:
	var game:=realm()
	var r:Dictionary=game.research[0]
	r.autoContinue=true
	for step in range(age+1):
		if step>0:
			var gate:String=R.DATA.data.era_ids[step]
			check(R.tech_block(r,gate).is_empty(),"Fixture cannot enter "+gate)
			r.known.append(gate)
		var changed:=true
		while changed:
			changed=false
			for key:String in R.age_topics[step]:
				if key in [skip,"guided_practice"] or key in r.known:continue
				if R.tech_block(r,key).is_empty():
					r.known.append(key)
					changed=true
	game.ages[0]=age
	if legacy:
		r.erase("pointScale")
		r.progress[skip]=5.
	game=JSON.parse_string(JSON.stringify(game))
	R.restore_progress(game)
	return game

func skipped_branch(age:int,skip:String,expected:int)->void:
	var game:=branch_save(age,skip,age==3)
	var r:Dictionary=game.research[0]
	check(R.age_count(r.known,age)==expected,"Unexpected initial topic count")
	check(R.auto_topic(game,0)==skip,"Should resume the skipped branch at "+skip)
	var stock:Dictionary=game.cities[0].economy.realms[0].resources
	stock.machines=17.
	for i in 12:
		advance(game)
		if r.get("ageWait") is Dictionary:break
	check(skip in r.known and "guided_practice" not in r.known,"Only relevant earlier topics")
	check(game.ages[0]==5 and r.active=="modernity" and r.get("ageWait") is Dictionary,"Stop for the missing machines")
	check(stock.steel==35. and stock.machines==17.,"Unpaid age leaves all stocks intact")
	game=JSON.parse_string(JSON.stringify(game))
	R.restore_progress(game)
	stock=game.cities[0].economy.realms[0].resources
	stock.machines+=.5
	advance(game)
	check(game.ages[0]==6 and stock.steel==0. and stock.machines==0.,"Charge the final gate once after reload")

func _initialize()->void:
	var game:=realm()
	var pick:=R.auto_topic(game,0)
	check(not pick.is_empty() and R.tech_block(game.research[0],pick).is_empty(),"Initial player topic")
	advance(game)
	check(game.research[0].active==null and game.research[0].known.is_empty(),"No implicit auto choice")
	R.start_research(game,0,pick)
	var events:=R.tick_research(game,100000.)
	check(game.research[0].known==[pick] and events.back().get("chooseNext",false),"Manual completion stops and requests a decision")
	game=realm()
	var plan:Dictionary=game.research[0]
	plan.autoContinue=false
	plan.active="stone_tools"
	plan.known.erase("stone_tools")
	check(R.queue_research(game,0,"woodworking").has("ok"),"Queue a dependent topic manually")
	plan.progress.stone_tools=R.research_cost(game,R.DATA.data.techs.stone_tools)
	events=R.tick_research(game,1.)
	check(plan.active=="woodworking" and not events.back().get("chooseNext",false),"Finish own plan before asking")
	plan.progress.woodworking=R.research_cost(game,R.DATA.data.techs.woodworking)
	events=R.tick_research(game,1.)
	check(plan.active==null and events.back().get("chooseNext",false),"Ask after last explicit step")
	game=realm()
	game.research[0].autoContinue=true
	print("AUTO_PICK ",pick)
	for i in 26:advance(game)
	check(game.ages[0]==6 and game.research[0].known.size()==R.DATA.data.techs.size(),"Fresh campaign through the final topic")
	check(R.auto_topic(game,0).is_empty(),"No further era after Modernity")
	# A save at the previous release's cap may still have the era gate
	# open. Respect that choice before resolving any later dependency.
	game=branch_save(2,"fishing",true)
	check(R.auto_topic(game,0)=="civics","Do not delay the ready Medieval gate")
	for i in 16:advance(game)
	check(game.ages[0]==6 and "fishing" in game.research[0].known,"Iron Age save reaches Modernity automatically")
	skipped_branch(3,"fishing",71)
	skipped_branch(5,"bronze_chisels",70)
	game=branch_save(3,"fishing",false)
	var r:Dictionary=game.research[0]
	r.paused=true
	advance(game)
	check(r.active==null and "fishing" not in r.known,"Paused research")
	r.paused=false
	r.autoContinue=false
	advance(game)
	check(r.active==null and "fishing" not in r.known,"Manual research")
	r.autoContinue=true
	r.queue=["guided_practice"]
	advance(game,.001)
	check(r.active=="guided_practice","Respect player queue")
	print("RESEARCH_AUTO ","OK" if failures==0 else "FAIL"," · ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
