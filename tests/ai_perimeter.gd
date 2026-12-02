extends SceneTree
const P=preload("res://scripts/ai_perimeter.gd")
const T=preload("res://scripts/terrain_defense_plan.gd")
const Defense=preload("res://scripts/ai_stone_defenses.gd")
const Housing=preload("res://scripts/ai_housing.gd")
const Cliff=preload("res://scripts/cliff_ground.gd")
const Wall=preload("res://scripts/wall_draw.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Econ=preload("res://scripts/economy_rules.gd")
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(message)
func _initialize()->void:run.call_deferred()
func run()->void:
	check(load("res://scripts/main.gd").can_instantiate(),"Game compiles")
	var flat=func(_x,_z):return 1.
	var dry=func(_x,_z):return true
	var obstacle:Dictionary={"type":"house","x":0.,"z":0.,"hp":350.,"ready":true}
	var route:=P.route(Vector2(-20,0),Vector2(20,0),[obstacle],dry,flat)
	check(route.size()>=3,"Gap repair goes around a house")
	for i in range(1,route.size()):check(P.line_clear(route[i-1],route[i],[obstacle],dry,flat),"Each repair leg clears the occupied footprint")
	check(P.route(Vector2(-20,0),Vector2(20,0),[],func(x,_z):return absf(x)>3,flat).is_empty(),"Repair cannot bridge an impassable terrain strip")
	var wall:Dictionary={"type":"stonewall","x":0.,"z":0.,"palisadeSpanV167":7.,"wallAngleV175":0.,"hp":350.,"ready":true}
	check(P.covered(wall,[wall],true),"An existing wall is reused")
	var short:=wall.duplicate();short.palisadeSpanV167=2.
	check(not P.covered(wall,[short]),"Matching centers do not hide missing wall ends")
	var gate:Dictionary={"type":"gatehouse","x":0.,"z":0.,"hp":350.,"ready":true}
	check(not P.covered(gate,[wall]),"A solid wall does not count as a gate")
	var boundary:Array=[{"x":-35.,"z":-35.},{"x":35.,"z":-35.},{"x":35.,"z":35.},{"x":-35.,"z":35.}]
	var slots:=[]
	for i in 4:
		for b:Dictionary in Wall.plan([boundary[i],boundary[(i+1)%4]],"straight",128).segments:
			b.type="stonewall";b.hp=350.;b.ready=true;slots.append(b)
	var plan:Dictionary={"slots":slots,"outlineV176":boundary}
	check(P.status(plan,slots).closed,"Completed polygon has a continuous geometric perimeter")
	var broken:=slots.duplicate();broken.remove_at(3)
	check(not P.status(plan,broken).closed and P.status(plan,broken).geometry_gaps>0,"A real hole is detected geometrically")
	var inherited:=plan.duplicate(true);var retained:=slots.filter(func(b):return not (b.z< -30. and absf(b.x)<15.))
	var later_house:Dictionary={"type":"house","x":0.,"z":-35.,"hp":350.,"ready":true}
	retained.append(later_house);var originals:=retained.duplicate(true)
	check(P.reroute(inherited,retained,dry,flat,Defense.crosses),"An inherited obstructed curtain gets a replacement route")
	check(retained==originals,"Rerouting retains all standing walls and the obstructing house")
	for replacement:Dictionary in inherited.slots:
		if not P.covered(replacement,retained):
			var copy:=replacement.duplicate();copy.hp=350.;copy.ready=true;retained.append(copy)
	check(P.status(inherited,retained).closed,"Completed replacement legs actually close the inherited enclosure")
	check(not P.reroute(inherited,retained,dry,flat,Defense.crosses),"Completed repairs do not generate duplicate detours")
	var rotated_gate:=gate.duplicate();rotated_gate.x=7.;rotated_gate.z=9.;rotated_gate.wallAngleV175=PI/3
	var entry:=Nav.door(rotated_gate)
	check(Vector2(entry.x,entry.z)==Vector2(7,9),"Rotated gate access uses its real passage center")
	var town:Dictionary={"id":9,"team":0,"c":0,"r":0,"economy":Econ.initial_state(4,"continents",1),"world":{"resources":[]}}
	for key in ["wood","stone","cutstone","plank","water","bread","gold"]:town.economy.realms[0].resources[key]=1000.
	var adjacent:=wall.duplicate();adjacent.team=0;town.economy.buildings=[adjacent]
	town.economy.buildings.append({"type":"lumber","x":30.,"z":20.,"team":0,"hp":350.,"ready":true})
	var joining:=wall.duplicate();joining.x=3.;joining.z=2.;joining.team=0;joining.type="palisade";joining.wallAngleV175=PI/2
	var economy:=Defense.placement_economy(town,town,joining)
	var rule:=Econ.build_rule(economy,0,"palisade",Vector2(3,2),func(_x,_z,_team):return true,Callable(),true)
	check(not rule.has("error"),"Valid fortification joins are not vetoed by generic house spacing: %s" % rule)
	check(not town.economy.buildings[0].get("virtual",false),"Placement context never virtualizes the actual standing wall")
	for key in town.economy.realms[0].resources:town.economy.realms[0].resources[key]=0.
	check(Econ.build_rule(Defense.placement_economy(town,town,joining),0,"palisade",Vector2(3,2),func(_x,_z,_team):return true,Callable(),true).has("error"),"Wall-join spacing exception still requires construction resources")
	var cliff_pass=func(x,_z):return x<34.
	var cliff_kind=func(x,_z):return "cliff" if x>=34. else ""
	var natural:Variant=T.plan({"world":{"resources":[]}},[{"type":"hall","x":0.,"z":0.,"hp":350.}],11,cliff_pass,cliff_kind,flat,Defense.crosses)
	check(natural is Dictionary,"Natural planner can anchor to a cliff")
	if natural is Dictionary:
		var live:=[]
		for b:Dictionary in natural.slots:var copy:=b.duplicate();copy.hp=350.;copy.ready=true;live.append(copy)
		var status:=P.status(natural,live,cliff_kind)
		check(status.natural_samples>0,"Cliff replaces a real wall interval, not a decorative backdrop")
		check(status.closed,"Walls and the cliff form a closed perimeter")
	var cliff:=Cliff.new();cliff.index_span(Vector2(-10,0),Vector2(10,0),Vector2.DOWN,2.,3.,3.)
	check(cliff.blocks(Vector2.ZERO),"High rock face is impassable")
	check(not cliff.blocks(Vector2(0,-12)) and not cliff.blocks(Vector2(12,0)),"Cliff shoulder and open end remain traversable")
	var mask:=PackedByteArray();mask.resize(21*21);mask.fill(1);cliff.paint_navigation(mask,-10,-10,21,21,Vector2.ZERO)
	check(mask[10*21+10]==0,"Citizens and defense planning use the same cliff barrier")
	var terrace:=Cliff.new();terrace.index_span(Vector2(-10,0),Vector2(10,0),Vector2.DOWN,2.,3.,3.,true)
	check(terrace.blocks(Vector2.ZERO),"Terrain-step cliffs also participate in navigation")
	var low_rock:=Cliff.new();low_rock.index_span(Vector2(-10,0),Vector2(10,0),Vector2.DOWN,2.,.5,.5)
	check(not low_rock.blocks(Vector2.ZERO),"Low rock ledges cannot replace defensive walls")
	var state:Dictionary={"ages":[2,2],"seed":91}
	var city:Dictionary={"id":1,"team":1,"c":0,"r":0,"economy":{"buildings":[{"type":"house","x":0.,"z":0.,"hp":250.,"ready":true,"houseUpgradeLevelV218":1}],"realms":[{},{}]}}
	check(Housing.refresh_models(state,city)==1,"Legacy AI stock house receives the current Roman model")
	var house:Dictionary=city.economy.buildings[0]
	check(house.houseDesignV354.romanCourtyardVariant==2 and house.hp==250. and house.houseUpgradeLevelV218==1 and house.x==0.,"Model migration preserves gameplay and position")
	check(Housing.refresh_models(state,city)==0,"Migration is idempotent")
	var custom:=city.duplicate(true);custom.erase("aiHouseModels");custom.economy.buildings[0].houseDesignV354={"id":"house@2","rooms":[],"custom":"player"}
	check(Housing.refresh_models(state,custom)==0 and custom.economy.buildings[0].houseDesignV354.custom=="player","Edited saved house plans remain intact")
	var player:=city.duplicate(true);player.team=0;player.erase("aiHouseModels");player.economy.buildings[0].erase("houseDesignV354")
	check(Housing.refresh_models(state,player)==0,"AI appearance migration does not rewrite player houses")
	print("AI_PERIMETER ",checks," checks, ",failures," failures");quit(1 if failures else 0)
