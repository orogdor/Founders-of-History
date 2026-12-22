extends SceneTree
## Timed implementation test: different paid authored kits, actual trainer
## walking out to a fitting stand and to training, saved halfway and resumed
## without moving any progress bar by hand.
const Issue = preload("res://scripts/wardrobe_issue.gd")
const Train = preload("res://scripts/military_training.gd")
const Recruit = preload("res://scripts/military_recruitment.gd")
const Nav = preload("res://scripts/local_navigation.gd")
const Econ = preload("res://scripts/economy_rules.gd")
const Fixture = preload("res://tests/recruitment_fixture.json")
const KIND := "man_at_arms"
var checks:=0
var failures:=0
func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",message)

func run() -> void:
	var state: Dictionary=Fixture.data.cases[0].state.duplicate(true)
	state.nextArmyId=12
	state.ages[0]=3
	state.research[0].known=["armor_craft"]
	var city: Dictionary=state.cities[0]
	city.world={"revision":0}
	var root_stock: Dictionary=city.economy.realms[0]
	root_stock.pop=70.
	for key: String in Econ.DATA.data.resource_names:root_stock.resources[key]=200.
	city.economy.buildings=[
		{"type":"hall","ready":true,"team":0,"hp":100,"x":-7,"z":0,"angle":0,"width":5,"depth":5},
		{"type":"armor_workshop","ready":true,"team":0,"hp":100,"x":9,"z":-3,"angle":0,"width":4,"depth":3},
		{"type":"barracks","ready":true,"team":0,"hp":100,"x":-9,"z":11,"angle":0,"width":6,"depth":4},
	]
	city.training=[]
	var nav:=Nav.new(-25,-25,51,51,func(x:int,z:int): return x!=0 or z in [4,5,6,7])
	var requested: Array[Dictionary]=[]
	var expected_stock: Dictionary=root_stock.resources.duplicate(true)
	for i: int in 4:
		var age3_spec:=Issue.clean(KIND,{
			"head":"mil_great_helm","helmet_front":["slit","oval_eyes","beak","hex"][i],
			"forge_helmet":{"crown":["barrel","dome","bascinet","sallet"][i],"height":46+i*9,"sweep":46+i*8,
				"ornament":["none","plume","brush","ridge"][i],"sides":["none","none","ram","wings"][i],"size":42+i*2},
			"body":"mil_plate_cuirass","armour_forge":{"mirror":i%2==0,"left_width":42+i*5,"right_width":38,
				"chest_style":["smooth","ribbed","banded","lamellar"][i],"hem_count":i+1,"hem_shape":["round","pointed","tabs","scalloped"][i]},
		})
		requested.append(age3_spec)
		var result:=Recruit.queue_land_unit(state,city,KIND,"standard","dress",age3_spec)
		check(result.has("unit"),"order accepted "+str(i))
		if result.has("unit"):
			Econ.spend_resources(expected_stock,result.unit.paidCost)
	check(root_stock.resources==expected_stock,"each quoted cost is charged once from the actual food and material pools")
	var expected_initial:=int(state.units.size())
	var trainer:=Train.new()
	var observed: Array[String]=[]
	var completed: Array[Dictionary]=[]
	var restored:=false
	var elapsed:=0.
	var last_progress:=-1.
	while elapsed<1450. and not city.training.is_empty():
		var job: Dictionary=city.training.front()
		job.efficiency=0.83
		var result:=trainer.tick(state,city,nav,.25)
		var worker: Dictionary=city.get("trainingAgent",{})
		if worker.has("action"):
			var action:=str(worker.get("action",""))
			if action in ["sew","train"] and action not in observed:observed.append(action)
		if not restored and float(job.get("progress",0))>.35 and float(job.get("progress",0))<float(job.get("equipmentWork",0)):
			last_progress=float(job.progress)
			state=JSON.parse_string(JSON.stringify(state))
			city=state.cities[0]
			root_stock=city.economy.realms[0]
			trainer=Train.new()
			check(is_equal_approx(float(city.training[0].progress),last_progress),"mid-fitting resume did not lose work")
			restored=true
		if result.get("completed","")==KIND:
			completed.append(Issue.clean(KIND,state.units.back().kitPattern))
		elapsed+=.25
	check(restored,"actually resumed halfway through fitting")
	check(observed==["sew","train"],"walked to the outfit shop and then practiced")
	check(completed==requested and state.units.size()==expected_initial+4,"four wearing the respective authored pattern in order")
	var same:=true
	for key: String in expected_stock:
		if not is_equal_approx(float(root_stock.resources.get(key,0.)),float(expected_stock[key])):same=false
	check(same,"no second resource payment on completion or reload")
	print("PRECISION_DURATION checks=",checks," failures=",failures," simulated_seconds=",elapsed," fitted_orders=",completed.size())
	quit(1 if failures>0 else 0)
