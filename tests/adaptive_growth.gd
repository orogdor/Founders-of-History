extends SceneTree
const Planner=preload("res://scripts/ai_build_planning.gd")
const Economy=preload("res://scripts/economy_rules.gd")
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

func run()->void:
	var economy:=Economy.initial_state(4,"inland",2)
	for good in economy.realms[1].resources:
		economy.realms[1].resources[good]=120.
	var realm:Dictionary=economy.realms[1]
	var city:Dictionary={"team":1,"economy":economy,"c":1,"r":1,"waterFetchV267":true}
	var state:Dictionary={"time":1200.,"ages":[0,2],"research":[{"known":[]},{"known":[],"active":null}],"cities":[city],"units":[]}
	economy.buildings=[building("hall"),building("well"),building("lumber")]
	for i in 12:economy.buildings.append(building("house"))
	realm.pop=18.
	realm.shortageTurns=2
	realm.foodShortage=true
	for good in Economy.DATA.data.food_keys:
		if realm.resources.has(good):
			realm.resources[good]=0.
	var route:=func(kind):return "" if kind in ["farm","hunter","house","study"] else "no route"
	var choice:Variant=Planner.new().choose(state,city,route)
	check(choice is Dictionary and choice.type=="farm" and choice.get("essential_supply",false),"Sustained hunger and empty homes prioritize the first farm in the Iron Age")
	choice=Planner.new().choose(state,city,route,["farm"])
	check(choice is Dictionary and choice.type=="hunter" and choice.get("essential_supply",false),"A failed farm survey falls back to a legal food source")
	var project:=building("farm",false)
	economy.buildings.append(project)
	choice=Planner.new().choose(state,city,route)
	check(choice==null or choice.type not in ["house","farm","hunter"],"An accessible food project prevents duplicate food starts and unneeded homes")
	project.deliveryRetryAfter=1800.
	choice=Planner.new().choose(state,city,route)
	check(choice is Dictionary and choice.type=="hunter","A temporarily inaccessible food project permits one different, legal replacement")
	economy.buildings.erase(project)
	realm.shortageTurns=1
	check(Planner.growth_pressure(city,economy.buildings)=="","One brief food dip is not sustained pressure")
	realm.shortageTurns=0
	realm.foodShortage=false
	realm.resources.bread=180.
	realm.pop=Economy.housing_capacity(economy.buildings)
	choice=Planner.new().choose(state,city,route)
	check(choice is Dictionary and choice.type=="house" and choice.get("essential_supply",false),"An adequately fed Iron Age city with no spare beds prioritizes a home")
	for kind in ["saw","mine","workshop"]:economy.buildings.append(building(kind,false))
	choice=Planner.new().choose(state,city,route)
	check(choice==null,"The housing priority does not open a fourth normal queue slot")
	realm.pop=18.
	realm.foodShortage=true
	realm.shortageTurns=2
	choice=Planner.new().choose(state,city,route)
	check(choice==null,"A full active queue does not grow just because households are hungry")
	print("ADAPTIVE_GROWTH ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)
