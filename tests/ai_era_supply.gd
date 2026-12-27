extends SceneTree
## A rival realm waiting to pay for the next age must not stall for want of
## a processed material: the town builds the producer itself instead of only
## offering a plot, and its treasury buys the material from a merchant
## village when one is near.
const Labor=preload("res://scripts/labor_allocation.gd")
const AI=preload("res://scripts/ai_research.gd")
const Science=preload("res://scripts/research_rules.gd")
const Planner=preload("res://scripts/ai_build_planning.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Era=preload("res://scripts/era_economy.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Treasury=preload("res://scripts/ai_treasury.gd")
var failures:=0
var checks:=0

func check(result:bool,label:String)->void:
	checks+=1
	if not result:
		failures+=1
		push_error(label)

func building(kind:String,ready:=true)->Dictionary:
	return {"type":kind,"team":1,"hp":100.,"ready":ready,"x":1.,"z":1.}

func _initialize()->void:
	call_deferred("run")

# A controlled treasury tests topic selection and payment, separately from
# the long-running settlement simulation. No techs or ages are pre-unlocked.
func research_through_modernity()->void:
	var stock:={}
	for costs:Dictionary in Era.DATA.data.era_materials.values():
		for good:String in costs:
			stock[good]=float(stock.get(good,0))+float(costs[good])
	var machines:=float(stock.machines)
	stock.machines=0.
	var city:={"id":1,"team":1,"c":1,"r":1,"economy":{"buildings":[],"realms":[{},{"pop":60,"resources":stock}]}}
	var game:={"seed":4242,"research":[Science.new_research(),Science.new_research()],"cities":[city],"ages":[0,0],"time":10.,"strategyPacingV125":true}
	var stopped:=false
	for _step in Science.DATA.data.techs.size()+1:
		var age:=int(game.ages[1])
		var id:Variant=AI.plan(game,1,false)
		if id==null:break
		game.time+=10000.
		Science.tick_research(game,10000.)
		if game.research[1].get("ageWait") is Dictionary:
			var wait:Dictionary=game.research[1].ageWait
			check(not stopped and age==5 and wait.id=="modernity" and wait.missing=={"machines":machines},"The final era waits only for its unpaid machine tools")
			if stopped or age!=5:break
			stopped=true
			var saved:Dictionary=JSON.parse_string(JSON.stringify(game))
			Science.restore_progress(saved)
			check(saved.ages[1]==5 and saved.research[1].ageWait==wait and saved.cities[0].economy.realms[1].resources.steel==stock.steel,"A loaded unpaid era does not consume steel")
			game=saved
			stock=game.cities[0].economy.realms[1].resources
			stock.machines=machines
		if int(game.ages[1])!=age:
			check(game.ages[1]==age+1 and id==Era.next_gate(age),"The AI completes each era in order")
			if int(game.ages[1])==Science.MAX_AGE:break
	check(stopped and game.ages[1]==6 and game.research[1].get("ageWait")==null,"The AI resumes all the way through Modernity")
	check(stock.values().all(func(value):return is_zero_approx(float(value))),"Each gate charges its real material cost once")

func late_transition_jobs()->void:
	var economy:=Economy.initial_state(4,"inland",2)
	var realm:Dictionary=economy.realms[1]
	for good in realm.resources:realm.resources[good]=120.
	realm.resources.machines=0.
	realm.resources.weapons=0.
	realm.resources.steel=6.
	realm.pop=3.
	var city:Dictionary={"id":1,"name":"Yngve","team":1,"economy":economy,"c":20,"r":20,"waterFetchV267":true}
	var machine:=building("engineworks")
	var smith:=building("smith")
	economy.buildings=[building("hall"),smith,machine]
	var state:Dictionary={"time":12700.,"seed":4242,"ages":[0,5],"research":[{"known":[]},{"known":[],"active":"modernity","ageWait":{"id":"modernity","missing":{"machines":17.5}}}],"cities":[city],"units":[]}
	Labor.allocate(state,city)
	check(machine.assigned>smith.assigned and machine.assigned+smith.assigned<=realm.pop,"The supplied engine works gets a crew even with an unmet routine weapons target")
	realm.resources.steel=0.
	Labor.allocate(state,city)
	check(machine.assigned==0. and smith.assigned>0.,"A factory without steel releases its workers")
	realm.resources.steel=6.
	machine.workerLimit=0.
	Labor.allocate(state,city)
	check(machine.assigned==0.,"An era requirement cannot override a closed workplace")

func run()->void:
	late_transition_jobs()
	research_through_modernity()
	var gates:=["bronze","iron","civics","renaissance","industrialization","modernity",""]
	for age in gates.size():
		check(Era.next_gate(age)==gates[age],"Campaign age %d resolves the correct JSON research gate"%age)
	var economy:=Economy.initial_state(4,"inland",2)
	var realm:Dictionary=economy.realms[1]
	for good in realm.resources:realm.resources[good]=120.
	realm.resources.plank=0.
	realm.pop=24.
	var city:Dictionary={"id":1,"name":"Yngve","team":1,"economy":economy,"c":20,"r":20,"waterFetchV267":true}
	economy.buildings=[building("hall"),building("well"),building("lumber"),building("quarry"),building("farm"),building("hunter"),building("barracks"),building("mason")]
	for i in 10:economy.buildings.append(building("house"))
	var state:Dictionary={"time":7800.,"seed":4242,"ages":[0,1],"research":[{"known":[]},{"known":[],"active":"iron","ageWait":{"id":"iron","missing":{"plank":50.}}}],"cities":[city],"units":[],"explored":[{},{}],"landmarks":[]}
	check(Era.age_deficit(state,1,"iron").has("plank"),"The Iron Age is waiting for planks")
	var route:=func(_kind):return ""
	var planner:=Planner.new()
	planner.choose(state,city,route)
	var saw:Array=planner.candidates.filter(func(c):return c.type=="saw")
	check(not saw.is_empty() and saw[0].get("essential_supply",false),"The sawmill the next age waits for is built by the town, not only offered as a plot")
	realm.resources.plank=120.
	planner=Planner.new()
	planner.choose(state,city,route)
	saw=planner.candidates.filter(func(c):return c.type=="saw")
	check(saw.is_empty() or not saw[0].get("essential_supply",false),"Without an age waiting for planks the sawmill is ordinary development")
	# A merchant village within reach sells the missing planks for gold.
	realm.resources.plank=0.
	realm.resources.gold=100.
	var village:Dictionary={}
	for i in 40:
		var candidate:={"id":"v%d"%i,"kind":"village","c":26,"r":22}
		if Discoveries.village_type(candidate)=="traders":village=candidate;break
	check(not village.is_empty(),"Test village is a merchant village")
	state.landmarks=[village]
	Treasury.tick(state,30.)
	check(float(realm.resources.plank)>0. and float(realm.resources.gold)<100.,"The treasury buys planks the next age still needs (%s planks)"%str(realm.resources.plank))
	var before:=float(realm.resources.get("iron",0.))
	state.research[1].ageWait=null;state.research[1].active=null
	realm.resources.plank=0.
	Treasury.tick(state,30.)
	check(float(realm.resources.plank)==0.,"No age waiting, no plank purchase")
	check(float(realm.resources.get("iron",0.))==before,"Only materials an age is waiting for are bought")
	print("AI_ERA_SUPPLY checks=%d failures=%d" % [checks,failures])
	quit(1 if failures>0 else 0)
