extends SceneTree
const P=preload("res://scripts/ai_build_planning.gd")
const E=preload("res://scripts/economy_rules.gd")
const Family=preload("res://scripts/house_family_budget.gd")
const H=preload("res://scripts/house_site_plans.gd")
const Labor=preload("res://scripts/labor_allocation.gd")
var fails:=0
func check(ok:bool,label:String)->void:
	if not ok:fails+=1;push_error(label)
func b(kind:String,ready:=true)->Dictionary:
	return {"type":kind,"team":1,"hp":100.,"ready":ready,"x":1.,"z":1.}
func _initialize()->void:
	call_deferred("run")
func run()->void:
	check(float(E.DATA.data.buildings.house.cost.wood)==10. and float(E.DATA.data.buildings.house.cost.stone)==2.,"Civic house cost")
	check(H.roman_cost(0,{"wood":2.,"plank":5.}).plank==1.5,"Roman fractional timber replacement")
	check(Family.shell_cost(1,1,{"wood":30.}).wood==10.,"Middle Bronze shell cost")
	var economy:=E.initial_state(4,"inland",2)
	for good in economy.realms[1].resources:economy.realms[1].resources[good]=120.
	var city:Dictionary={"team":1,"economy":economy,"builderCount":2,"c":1,"r":1,"waterFetchV267":true}
	var state:Dictionary={"time":1800.,"ages":[0,0],"research":[{"known":[]},{"known":[],"active":null}],"cities":[city],"units":[]}
	economy.realms[1].pop=6.
	economy.buildings=[b("hall"),b("house"),b("lumber")]
	var choice:Variant=P.new().choose(state,city,func(t):return "" if t in ["house","well"] else "locked")
	check(choice is Dictionary and choice.type=="house" and choice.get("starter_core",false),"AI early house with two spare beds")
	economy.buildings.append(b("house"))
	city.waterFetchFarV280=true;economy.realms[1].resources.water=0.
	choice=P.new().choose(state,city,func(t):return "" if t in ["house","well"] else "locked")
	check(choice is Dictionary and choice.type=="well" and choice.get("starter_core",false),"Actual planner prioritizes a well over third home where spring is distant")
	city.waterFetchFarV280=false
	economy.realms[1].resources.water=120.
	economy.realms[1].pop=12.
	var home:=b("house",false);home.starterCoreJobV1=true
	economy.buildings.append_array([home,b("well",false)])
	Labor.allocate(state,city)
	check(city.buildersAssigned==3.,"Backed-up supplied town recruits spare third builder")
	city.waterFetchFarV280=true;economy.realms[1].resources.water=0.
	Labor.allocate(state,city)
	check(city.buildersAssigned<=2.,"No extra shift during shortage")
	var full:=city.duplicate(true);full.economy.realms[1].pop=E.housing_capacity(full.economy.buildings)
	full.economy.realms[1].resources.bread=120.;full.economy.realms[1].growthProgress=100.
	var capacity:=float(full.economy.realms[1].pop)
	E.demographics_turn(full,full.economy,full.economy.buildings,true)
	check(full.economy.realms[1].pop==capacity,"Full homes block faster arrivals")
	print("TOWN_GROWTH_FAILED ",fails)
	quit(0 if fails==0 else 1)
