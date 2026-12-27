extends SceneTree
## A rival realm waiting to pay for the next age must not stall for want of
## a processed material: the town builds the producer itself instead of only
## offering a plot, and its treasury buys the material from a merchant
## village when one is near.
const Labor=preload("res://scripts/labor_allocation.gd")
const Market=preload("res://scripts/land_market.gd")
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

# Feed a staffed industrial town only raw inputs for the last transition.
# The workers walk to the job, consume stock and deliver actual cargo.
func industrial_deliveries()->void:
	var economy:=Economy.initial_state(31,"tectonic",2)
	var realm:Dictionary=economy.realms[1]
	realm.pop=18.
	realm.resources={"wood":70.,"stone":50.,"bread":85.,"water":78.,"ore":45.,"coal":57.,"plank":12.}
	var stock:Dictionary=realm.resources
	for item in [["hall",0,15],["smelter",-22,-12],["steelworks",0,-12],["engineworks",22,-12]]:
		var works:=building(item[0])
		works.x=item[1];works.z=item[2]
		works.timer=0.
		economy.buildings.append(works)
	var city:={"id":1,"c":1,"r":1,"team":1,"economy":economy,"world":{"resources":[],"workers":{},"revision":0}}
	var study:=Science.new_research()
	for topic:String in Science.DATA.data.techs:
		if int(Science.DATA.data.techs[topic].age)<=5:study.known.append(topic)
	var game:={"ages":[0,5],"research":[Science.new_research(),study],"time":44000.,"cities":[city]}
	var nav:=preload("res://scripts/local_navigation.gd").new(-50,-45,101,91,func(_x,_z):return true)
	var production:=preload("res://scripts/lumber_production.gd").new()
	check(Science.start_research(game,1,"modernity").has("ok"),"A prepared industrial realm may research Modernity")
	Science.tick_research(game,60000.)
	check(study.get("ageWait") is Dictionary and game.ages[1]==5,"Research alone cannot advance without steel and machines")
	Treasury.prepare_transition(game,1,[city])
	check(city.transitionReserve=={"steel":35.,"machines":17.5},"The working town sets the full final payment aside")
	var moved:={}
	for step in 3200:
		game.time+=.5
		economy.time=game.time
		if step%4==0:Labor.allocate(game,city)
		production.tick(game,city,nav,.5,[])
		for cargo:Dictionary in economy.cargo:moved[cargo.key]=true
		if step%4==0:Science.tick_research(game,2.)
		if game.ages[1]==6:break
	check(moved.has("iron") and moved.has("steel") and moved.has("machines"),"Real workers deliver all three intermediate loads")
	check(game.ages[1]==6 and study.get("ageWait")==null,"The final era is paid after the machines arrive")
	check(stock.ore==0. and stock.coal==0. and stock.plank==0. and stock.get("iron",0.)==0.,"No raw fuel, ore or wood is fabricated")
	check(stock.get("steel",0.)==1. and stock.get("machines",0.)==.5,"Fifteen batches of iron, nine of steel and six of machines pay the final transition exactly")


func competing_workshops()->void:
	var city:={"id":1,"team":1,"economy":Economy.initial_state(31,"tectonic",2)}
	var other:={"id":2,"team":1,"economy":Economy.initial_state(32,"tectonic",2)}
	var realm:Dictionary=city.economy.realms[1]
	realm.pop=35.
	realm.resources={"iron":12.,"plank":51.,"bread":120.,"water":120.,"gold":52.}
	other.economy.realms[1].resources={"iron":8.,"plank":24.}
	var stock:Dictionary=realm.resources
	var study:={"ageWait":{"id":"civics","missing":{"iron":20.}},"active":"civics"}
	var game:={"ages":[0,2],"research":[{},study],"cities":[city,other],"time":100.}
	Treasury.prepare_transition(game,1,game.cities)
	check(city.transitionReserve.iron==12. and other.transitionReserve.iron==8. and city.transitionReserve.plank==51.,"The real era bill is shared across stores")
	var smith:=building("smith")
	var recipe:Dictionary=Economy.DATA.data.buildings.smith.input
	city.economy.buildings=[building("hall"),smith]
	Labor.allocate(game,city)
	check(smith.assigned==0. and not Market.supply(city,smith,recipe,true) and stock.iron==12. and stock.plank==51.,"A public smith neither takes the reserve nor ties up a worker")
	stock.iron+=2.
	stock.plank+=1.
	check(Market.supply(city,smith,recipe,true) and stock.iron==12. and stock.plank==51.,"A public smith may spend all surplus over the local share")
	var private_smith:=smith.merged({"tenure":"rented","ownerFamily":10})
	city.localQuotes={"iron":3.,"plank":1.}
	city.familyAccounts={"10":{"gold":5.,"goods":{"iron":1.}},"11":{"gold":0.,"goods":{"iron":1.,"plank":1.}}}
	check(Market.supply(city,private_smith,recipe,true) and stock.iron==12. and stock.plank==51. and stock.gold==52.,"A private smith uses its own iron and pays another household, leaving civic supplies intact")
	check(city.familyAccounts["10"].gold==1. and city.familyAccounts["11"].gold==4. and Market.available(city,"iron")==0.,"Private supply is debited and paid exactly once")
	check(not Market.supply(city,private_smith,recipe,true),"Municipal credit does not grant access to an earmarked ingot")
	check(Era.pay_era_cost(game,1,"civics").paid and stock.iron==0. and other.economy.realms[1].resources.iron==0.,"The shared era payment remains possible")
	city.team=0
	city.economy.realms[0].resources={"iron":2.,"plank":1.}
	check(Market.supply(city,smith,recipe,true) and city.economy.realms[0].resources.iron==0.,"A player-controlled town ignores a former ruler's reserve")
	city.team=1
	game.ages[1]=5
	study.ageWait={"id":"modernity","missing":{"machines":17.5}}
	stock.steel=40.
	stock.machines=17.5
	Treasury.prepare_transition(game,1,game.cities)
	check(Planner.reserves_needed_foundation(game,city,"railstation",["railstation"]),"A competing rail project cannot spend the Modernity payment")
	check(not Planner.reserves_needed_foundation(game,city,"engineworks",["engineworks"]),"A required machine producer is still buildable")

# At a staffed logging yard the planner holds a house's worth of wood in
# reserve. A charcoal kiln costs 45 logs and an ordinary request asks for
# 49. Unless the request includes the reserve (55 total), rivals with iron
# ore and rich timber households cannot open the next link in the chain.
func kiln_and_housing()->void:
	var economy:=Economy.initial_state(55,"inland",2)
	var realm:Dictionary=economy.realms[1]
	realm.pop=28.
	realm.resources={"gold":80.,"wood":49.,"plank":100.,"stone":74.,"bread":100.,"water":90.,"ore":12.}
	var stock:Dictionary=realm.resources
	var yard:=building("lumber")
	yard.assigned=2.
	economy.buildings=[building("hall"),yard,building("well"),building("farm"),building("mine"),building("quarry"),building("saw")]
	for i in 12:economy.buildings.append(building("house"))
	var city:={"id":1,"c":1,"r":1,"team":1,"economy":economy,"localQuotes":{"wood":2.},"aiImportRequestsV128":{"wood":49.},"familyAccounts":{"2":{"gold":7.,"goods":{"wood":80.}}}}
	var study:={"known":["iron","smelting","woodworking"],"active":"civics","ageWait":{"id":"civics","missing":{"iron":20.}}}
	var game:={"seed":4242,"time":16200.,"ages":[0,2],"research":[{},study],"units":[],"cities":[city]}
	var route:=func(kind):return "" if kind=="coal" else "Other site"
	var planner:=Planner.new()
	planner.choose(game,city,route)
	var need:=float(city.aiImportRequestsV128.wood)-float(stock.wood)
	check(need==6. and planner.candidates.all(func(c):return c.type!="coal"),"A short kiln order includes the housing reserve without spending it")
	if need<=0.:return
	Market.buy_for_planner(city,"wood",minf(8.,need))
	check(stock.gold==68. and city.familyAccounts["2"].gold==19. and stock.wood==55. and Market.available(city,"wood")==74.,"The treasury pays full price for exactly the missing logs")
	var candidate:Variant=Planner.new().choose(game,city,route)
	check(candidate is Dictionary and candidate.type=="coal" and candidate.essential_supply,"The missing kiln is commissioned from real funds and timber")
	Economy.spend_resources(stock,Economy.DATA.data.buildings.coal.cost)
	check(stock.wood==Economy.DATA.data.buildings.house.cost.wood and stock.plank==73.,"The kiln leaves the housing reserve intact")


func run()->void:
	kiln_and_housing()
	competing_workshops()
	industrial_deliveries()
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
