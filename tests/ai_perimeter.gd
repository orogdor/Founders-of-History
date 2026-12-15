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
func coast_fixture()->Dictionary:
	var boundary:Array=[{"x":-20.,"z":-20.},{"x":20.,"z":-20.},{"x":20.,"z":20.},{"x":-20.,"z":20.}]
	var slots:=[];var live:Array=[{"type":"hall","x":0.,"z":0.,"hp":350.,"ready":true}]
	# Three completed land-facing curtains and an unbuilt northern waterfront.
	for i in range(1,4):
		var first:Dictionary=boundary[i].duplicate();var last:Dictionary=boundary[(i+1)%4].duplicate()
		if first.z<0.:first.z=-18.
		if last.z<0.:last.z=-18.
		for b:Dictionary in Wall.plan([first,last],"straight",128).segments:
			b.type="stonewall";b.hp=350.;b.ready=true;slots.append(b.duplicate(true));live.append(b)
	for ends:Array in [[boundary[0],{"x":-3.5,"z":-20.}],[{"x":3.5,"z":-20.},boundary[1]]]:
		for b:Dictionary in Wall.plan(ends,"straight",128).segments:
			b.type="stonewall";b.plannedDefense=true;slots.append(b)
	var gate:Dictionary={"type":"woodgate","x":0.,"z":-20.,"wallAngleV175":0.,"plannedDefense":true,"road":"north"}
	slots.append(gate)
	return {"plan":{"slots":slots,"outlineV176":boundary,"gates":[gate.duplicate(true)],"gateOpenings":1},"economy":{"buildings":live,"realms":[{"resources":{"wood":91.,"stone":73.,"plank":27.,"gold":19.}}],"cargo":[{"wood":4.}]}}

func staged_breach_regressions()->void:
	var fixture:=coast_fixture()
	var plan:Dictionary=fixture.plan
	var buildings:Array=fixture.economy.buildings
	var coast=func(_x,z):return "water" if z<=-18. else ""
	var ford=func(x,z):return "water" if z<=-18. and absf(x)>1.5 else ""
	for terrain:Callable in [coast,ford,Callable()]:
		var expected:=P.breach(plan,buildings,terrain)
		for budget:int in [1,11,96]:
			var scan:=P.begin_breach_survey(plan,buildings)
			var steps:=0
			while not scan.done and steps<8000:
				scan.advance(terrain,budget)
				steps+=1
			check(scan.done and scan.has_breach==expected,"Budgeted breach search matches the exact synchronous result")
	var state:={"ages":[1],"terrainRevision":1,"crossingRevision":2,"time":120.}
	var city:={"team":0,"stoneDefensePlanV166":plan,"c":1,"r":1}
	var job:=Defense.begin_repair_survey(state,city,plan,buildings,func(_city,_kind):return "")
	state.crossingRevision=3
	var terrain=func(_city,_x,_z):return {"kind":"","height":0.,"passable":true}
	check(Defense.advance_repair_survey(state,city,job,Callable(),Callable(),terrain)==-1 and city.stoneDefensePlanV166==plan,"A crossing change invalidates pending work without committing its draft")

func staged_repair_commit_regression()->void:
	var fixture:=coast_fixture()
	var live:Array=fixture.economy.buildings
	var plan:Dictionary=fixture.plan
	var pristine:=plan.duplicate(true)
	var oracle:=plan.duplicate(true)
	var terrain=func(_city,_x,z):return {"kind":"water" if z<=-18. else "","height":0.,"passable":z>-18.}
	var passable=func(_x,z):return z>-18.
	var feature=func(_x,z):return "water" if z<=-18. else ""
	var height=func(_x,_z):return 0.
	var state:={"ages":[1],"terrainRevision":1,"crossingRevision":2,"time":120.}
	var city:={"id":1,"team":0,"stoneDefensePlanV166":plan,"c":1,"r":1,"economy":fixture.economy,"districts":{}}
	var no_site=func(_city,_tile):return null
	var closed_site=func(_slot):return false
	oracle.localCurtainRepairs=true
	P.repair_shore(oracle,live,passable,feature,height,closed_site)
	P.recover_coast(oracle,live,feature)
	P.reroute(oracle,live,passable,height,Defense.crosses)
	var expected:=P.status(oracle,live,feature)
	var fitted:=false
	if expected.geometry_gaps>0 and expected.missing>0:
		fitted=P.fit_gate_flanks(oracle,live,passable,height,closed_site)
	if fitted or P.adopt_road_gates(oracle,live,expected):expected=P.status(oracle,live,feature)
	var job:=Defense.begin_repair_survey(state,city,plan,live,func(_city,_kind):return "")
	var result:=0
	var steps:=0
	var premature:=false
	while result==0 and steps<8000:
		result=Defense.advance_repair_survey(state,city,job,no_site,Callable(),terrain)
		if result==0 and city.stoneDefensePlanV166!=pristine:premature=true
		steps+=1
	check(result==1 and steps>6 and not premature,"Wall plan is committed only after all budgeted stages")
	check(city.stoneDefensePlanV166==oracle and city.perimeterIntegrity==expected,"Budgeted repair matches the synchronous outline and integrity")

func coast_regressions()->void:
	var coast=func(_x,z):return "water" if z<=-18. else ""
	var ford=func(x,z):return "water" if z<=-18. and absf(x)>1.5 else ""
	var fixture:=coast_fixture();var plan:Dictionary=fixture.plan;var live:Array=fixture.economy.buildings
	var original_economy:Dictionary=fixture.economy.duplicate(true)
	check(not P.breach(plan,live,coast),"Actual coast and three completed curtains prevent a land escape")
	check(not P.status(plan,live,coast).closed,"Unreconciled underwater proposals are still reported as missing")
	check(P.recover_coast(plan,live,coast),"A wholly submerged unbuilt waterfront is reconciled")
	check(P.status(plan,live,coast).closed,"Reconciled physical walls and actual water form a closed perimeter")
	check(plan.gates.is_empty() and plan.gateOpenings==0,"Retired underwater gate is removed from gate metadata")
	check(fixture.economy==original_economy,"Coastal planning preserves every building, resource and cargo item")
	var recovered:=plan.duplicate(true)
	check(not P.recover_coast(plan,live,coast) and plan==recovered,"A second coastal survey creates no duplicate barriers or plan changes")
	var opened:Dictionary=P.status(plan,live,ford)
	check(not opened.closed and opened.geometry_gaps>0 and opened.natural_gaps>0,"A dry ford through the former water barrier reopens physical access")
	var dry_hole:Array=live.filter(func(b):return not (b.type=="stonewall" and b.z>19. and absf(b.x)<8.))
	var hole_status:Dictionary=P.status(plan,dry_hole,coast)
	check(not hole_status.closed and hole_status.geometry_gaps>0 and hole_status.missing>0,"A separate dry hole remains missing and physically open beside a valid coast")
	var river=func(_x,z):return "river" if z<=-18. else ""
	check(P.status(plan,live,river).closed,"A genuinely impassable river can provide the same physical boundary")
	var ford_fixture:=coast_fixture()
	P.recover_coast(ford_fixture.plan,ford_fixture.economy.buildings,ford)
	check(ford_fixture.plan.slots.any(func(b):return b.type=="woodgate") and not P.status(ford_fixture.plan,ford_fixture.economy.buildings,ford).closed,"An unbuilt gate on a dry ford is retained for real construction")
	var mixed:Dictionary={"type":"stonewall","x":30.,"z":-18.,"wallAngleV175":PI/2,"palisadeSpanV167":7.,"plannedDefense":true}
	var mixed_fixture:=coast_fixture();mixed_fixture.plan.slots.append(mixed.duplicate(true))
	P.recover_coast(mixed_fixture.plan,mixed_fixture.economy.buildings,coast)
	check(not P.submerged(mixed,[],coast) and mixed in mixed_fixture.plan.slots,"A curtain crossing wet and dry ground retains its complete proposal")
	var gate:Dictionary={"type":"woodgate","x":0.,"z":-20.,"wallAngleV175":0.}
	check(not P.submerged(gate,[],func(_x,_z):return "edge"),"Map edges and inaccessible foreign land are not mistaken for water")
	check(not P.submerged(gate,[],Callable()),"An absent terrain classifier cannot retire defenses")
	var standing_fixture:=coast_fixture();var standing_live:Array=standing_fixture.economy.buildings
	var north:Array=standing_fixture.plan.slots.filter(func(b):return b.type=="stonewall" and b.z< -19. and absf(b.x)<19.)
	var full:Dictionary=north[0].duplicate(true);full.hp=177.;full.ready=true;full.savedDetail="keep"
	var partial:Dictionary=north[1].duplicate(true);partial.hp=83.;partial.ready=false;partial.palisadeSpanV167=1.2
	var built_gate:Dictionary=gate.duplicate(true);built_gate.hp=211.;built_gate.ready=true;built_gate.savedDetail="keep gate"
	standing_live.append_array([full,partial,built_gate]);var standing_before:=standing_live.duplicate(true)
	check(not P.covered(north[1],standing_live),"Partial existing masonry does not cover the whole planned curtain")
	P.recover_coast(standing_fixture.plan,standing_live,coast)
	check(standing_live==standing_before,"Coastal reconciliation preserves standing and unfinished physical structures byte for byte")
	check(north[0] in standing_fixture.plan.slots and north[1] in standing_fixture.plan.slots and standing_fixture.plan.gateOpenings==1,"Fully and partially built waterfront records and the built gate remain planned")
	var unpaid_fixture:=coast_fixture();var unpaid_live:Array=unpaid_fixture.economy.buildings
	var absent:Dictionary=unpaid_live.filter(func(b):return b.type=="stonewall" and b.z>19. and absf(b.x)<8.)[0]
	unpaid_live.erase(absent);var unpaid_before:Dictionary=unpaid_fixture.economy.duplicate(true)
	check(P.recover_coast(unpaid_fixture.plan,unpaid_live,coast) and unpaid_fixture.plan.gateOpenings==0,"A submerged gate can retire when the remaining planned curtains will close the land side")
	var unpaid_status:Dictionary=P.status(unpaid_fixture.plan,unpaid_live,coast)
	check(not unpaid_status.closed and unpaid_status.missing>0 and unpaid_status.geometry_gaps>0 and unpaid_fixture.economy==unpaid_before,"Preview closure never commissions a free wall, spends stock or reports unfinished masonry as complete")
	var unsafe_fixture:=coast_fixture()
	unsafe_fixture.plan.slots=unsafe_fixture.plan.slots.filter(func(b):return not (b.type=="stonewall" and b.z>19. and absf(b.x)<8.))
	unsafe_fixture.economy.buildings=unsafe_fixture.economy.buildings.filter(func(b):return not (b.type=="stonewall" and b.z>19. and absf(b.x)<8.))
	P.recover_coast(unsafe_fixture.plan,unsafe_fixture.economy.buildings,coast)
	check(unsafe_fixture.plan.gateOpenings==1 and unsafe_fixture.plan.gates.size()==1,"A submerged gate is retained when even the remaining planned perimeter has an unclosed dry escape")
	check(P.breach(unsafe_fixture.plan,unsafe_fixture.economy.buildings,coast),"An unsafe dry escape is not hidden by retiring other underwater proposals")

func shore_terminal_regressions()->void:
	var flat=func(_x,_z):return 1.
	var dry=func(x,_z):return x>0.
	var feature=func(x,_z):return "water" if x<=0. else ""
	var slot:Dictionary={"type":"stonewall","x":0.,"z":0.,"wallAngleV175":0.,"palisadeSpanV167":7.,"drawnWallV175":true,"plannedDefense":true,"from":{"x":-3.24,"z":0.},"to":{"x":3.24,"z":0.},"savedDetail":"retained"}
	var original:=slot.duplicate(true);var repaired:Dictionary=P.shore_terminal(slot,dry,feature,flat)
	check(not repaired.is_empty(),"A shoreline proposal with a usable dry body receives a bank terminal")
	if repaired.is_empty():return
	check(slot==original and repaired.savedDetail=="retained","Shore terminal preserves the input and existing wall metadata")
	check(repaired.palisadeSpanV167>=2.4 and repaired.palisadeSpanV167<7. and Wall.terrain_error(repaired,dry,flat).is_empty(),"The shorter terminal is a valid wall segment on the actual terrain")
	var ends:=Wall.end_points(repaired)
	check(ends[0].x>=-.3501 and ends[0].x<=0. and is_equal_approx(ends[1].x,3.5),"Only a bounded toe reaches water and the original dry attachment stays fixed")
	var dry_body:=true
	for i in 12:
		var x:=lerpf(.1,3.5,float(i)/11.)
		for across:float in [-1.1,0.,1.1]:dry_body=dry_body and bool(dry.call(x,across))
	check(dry_body and dry.call(repaired.x,repaired.z),"The terminal center and both sides of its dry body remain on land")
	check(P.shore_terminal(slot,func(_x,_z):return false,func(_x,_z):return "water",flat).is_empty(),"An entirely underwater curtain cannot become a shoreline terminal")
	check(P.shore_terminal(slot,func(x,_z):return x>2.8,func(x,_z):return "water" if x<=2.8 else "",flat).is_empty(),"A minuscule dry tip cannot support a new wall")
	check(P.shore_terminal(slot,func(x,_z):return x>1.3,func(x,_z):return "water" if x<=1.3 else "",flat).is_empty(),"Adding a wet toe cannot disguise a dry body shorter than 2.4 meters")
	check(P.shore_terminal(slot,func(x,_z):return absf(x)<2.,func(x,_z):return "water" if absf(x)>=2. else "",flat).is_empty(),"A land island between two wet ends is not trimmed into a coastal attachment")
	check(P.shore_terminal(slot,func(x,_z):return absf(x)>.8,func(x,_z):return "water" if absf(x)<=.8 else "",flat).is_empty(),"An internal pond cannot be hidden by choosing only one dry bank")
	check(P.shore_terminal(slot,func(_x,_z):return true,func(_x,_z):return "",flat).is_empty(),"An ordinary dry wall is not changed by shoreline repair")
	check(P.shore_terminal(slot,dry,func(x,_z):return "edge" if x<=0. else "",flat).is_empty(),"A non-water obstruction cannot be relabeled as a shoreline")
	var cliff:=P.shore_terminal(slot,dry,func(x,_z):return "cliff" if x<=0. else "",flat)
	check(not cliff.is_empty() and Wall.terrain_error(cliff,dry,flat).is_empty(),"A supported terminal also connects to an actual cliff")
	var nav:=Nav.new(-10,-10,21,21,dry)
	check(not Defense.blocked(repaired,[],nav),"A valid bank terminal passes actual construction navigation")
	var ordinary:=repaired.duplicate(true);ordinary.erase("coastalShoreRepair")
	check(Defense.blocked(ordinary,[],nav),"Ordinary walls keep the original strict water rejection")
	var bad_nav:=Nav.new(-10,-10,21,21,func(x,_z):return x>0. and x!=2.)
	check(Defense.blocked(repaired,[],bad_nav),"The shoreline tag never bypasses an impassable navigation cell in the wall body")
	check(Defense.blocked(repaired,[{"type":"house","x":repaired.x,"z":repaired.z,"hp":350.,"ready":true}],nav),"Shoreline repair still rejects occupied civilian plots")
	var wet_tip=func(x,_z):return "water" if x<=2.8 else ""
	var bank_land=func(x,_z):return x>2.8
	var attachment:=slot.duplicate(true);attachment.x=7.;attachment.hp=350.;attachment.ready=true
	var anchored:=P.bank_turn(slot,bank_land,wet_tip,flat,[attachment],func(candidate):return Wall.terrain_error(candidate,bank_land,flat).is_empty())
	check(not anchored.is_empty(),"A short remnant can tie back to the adjacent completed wall for a supported bank terminal")
	if not anchored.is_empty():
		var end_points:=Wall.end_points(anchored)
		check(end_points.any(func(p):return P.at(p,[attachment],true)),"A moved bank terminal physically overlaps the existing paid curtain")
	check(P.bank_turn(slot,bank_land,wet_tip,flat,[attachment],func(_b):return false).is_empty(),"An occupied or unnavigable bank cannot receive the turned terminal")
	var standing:=slot.duplicate(true);standing.z=8.;standing.hp=171.;standing.ready=true
	var standing_slot:=standing.duplicate(true)
	var economy:Dictionary={"buildings":[standing],"resources":{"wood":38.,"stone":61.},"cargo":[{"stone":3.}]}
	var economy_before:=economy.duplicate(true);var plan:Dictionary={"slots":[slot.duplicate(true),standing_slot]}
	check(P.repair_shore(plan,economy.buildings,dry,feature,flat),"The shoreline survey updates an unbuilt proposal")
	check(plan.slots[1]==standing_slot and economy==economy_before,"The survey preserves standing walls, stored materials and cargo")
	var after:=plan.duplicate(true)
	check(not P.repair_shore(plan,economy.buildings,dry,feature,flat) and plan==after,"A tagged shoreline terminal is stable across repeated surveys")

func run()->void:
	staged_breach_regressions()
	staged_repair_commit_regression()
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
	var district_edge:={"c":3,"r":7,"economy":{"buildings":[]}}
	var edge_nav:=Nav.new(-8,-8,12,16,func(_x,_z):return true)
	var end_piece:=wall.duplicate();end_piece.x=2.
	var true_ground:=func(_city,_x,_z):return {"passable":true,"height":1.,"kind":""}
	check(Defense.blocked(end_piece,[],edge_nav) and not Defense.repair_blocked(end_piece,district_edge,edge_nav,district_edge,true_ground),"A paid curtain may cross the local navigation grid edge onto surveyed land")
	var cliff_tip:=func(_city,x,_z):return {"passable":x<5.3,"height":1.,"kind":"cliff" if x>=5.3 else ""}
	check(not Defense.repair_blocked(end_piece,district_edge,edge_nav,district_edge,cliff_tip),"A short wall can seat its end against a cliff")
	var foreign_land:=func(_city,x,_z):return {"passable":x<5.3,"height":1.,"kind":""}
	check(Defense.repair_blocked(end_piece,district_edge,edge_nav,district_edge,foreign_land),"A foreign district cannot be used as a cliff footing")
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
	var masonry_town:={"team":1,"economy":{"realms":[{},{"pop":24.}]},"stoneDefensePlanV166":plan,"perimeterIntegrity":P.status(plan,slots)}
	var bronze_state:={"ages":[1,1],"cities":[masonry_town],"time":6000.}
	check(Defense.Growth.needs_masonry(bronze_state,masonry_town) and Defense.stone_curtain_ready(masonry_town,slots),"A 24-person Bronze town recognizes its completed stone enclosure")
	var mixed:=slots.duplicate(true)
	mixed[2].type="palisade"
	check(not Defense.stone_curtain_ready(masonry_town,mixed),"A physically closed mixed curtain still needs masonry")
	mixed[2].type="stonewall";mixed[2].ready=false
	check(not Defense.stone_curtain_ready(masonry_town,mixed),"A paid unfinished stone section does not complete the Bronze target")
	var research=preload("res://scripts/ai_research.gd")
	check(research.finishing_bronze_curtains(bronze_state,1,0.),"Iron advancement gives an unfinished large city time to complete its wall")
	masonry_town.economy.realms[1].pop=23.
	check(not research.finishing_bronze_curtains(bronze_state,1,0.),"A small settlement can advance without a municipal wall")
	masonry_town.economy.realms[1].pop=24.;masonry_town.bronzeStoneCurtain=true
	check(not research.finishing_bronze_curtains(bronze_state,1,0.),"Completing the stone curtain releases the research priority")
	masonry_town.bronzeStoneCurtain=false;bronze_state.time=10000.
	check(not research.finishing_bronze_curtains(bronze_state,1,0.),"A stalled construction site cannot permanently suspend research")
	masonry_town.masonrySupplyWork=true
	BuilderSim.record_masonry_work(masonry_town,{"type":"stonewall","targetType":"gatehouse"},{},bronze_state.time)
	check(research.finishing_bronze_curtains(bronze_state,1,0.),"Cart deliveries to a stone gate count as progress while the number of standing stone sections stays constant")
	BuilderSim.record_masonry_work(masonry_town,{"type":"stonewall"},{"outerRingV184":true},bronze_state.time+5.)
	check(masonry_town.bronzeMasonryProgressAt==bronze_state.time,"Suburban work cannot hold up advancement for the main curtain")
	var broken:=slots.duplicate();broken.remove_at(3)
	check(not P.status(plan,broken).closed and P.status(plan,broken).geometry_gaps>0,"A real hole is detected geometrically")
	var road_plan:=plan.duplicate(true)
	var gate_site:Dictionary=slots[4].duplicate(true);gate_site.type="gatehouse"
	var detour:=gate_site.duplicate(true);detour.type="palisade";detour.wallAngleV175=PI/2;detour.perimeterReroute=true
	road_plan.slots.append(detour)
	var gate_ring:=slots.duplicate();gate_ring[4]=gate_site
	var open_ring:=gate_ring.duplicate();open_ring.remove_at(8)
	check(not P.adopt_road_gates(road_plan,open_ring,P.status(road_plan,open_ring)),"A real breach prevents retiring a crossing detour")
	var before_gates:=gate_ring.duplicate(true)
	check(P.adopt_road_gates(road_plan,gate_ring,P.status(road_plan,gate_ring)) and road_plan.gateOpenings==1,"An existing gate supersedes an unbuilt detour crossing its passage")
	check(P.status(road_plan,gate_ring).closed and gate_ring==before_gates,"Adopting a road gate preserves paid buildings and the closed enclosure")
	# A single obstacle on an unbuilt enclosure used to turn the entire ring
	# into a shortcut between the two sides of a gate.
	var unbuilt:=plan.duplicate(true)
	var core:Array=[{"type":"hall","x":0.,"z":0.,"hp":350.,"ready":true},{"type":"lumber","x":0.,"z":-35.,"hp":350.,"ready":true}]
	var far_wall:Dictionary=unbuilt.slots[25].duplicate(true)
	check(P.reroute(unbuilt,core,dry,flat,Defense.crosses),"A fully unbuilt ring can detour around an occupied plot")
	check(far_wall in unbuilt.slots and T.inside(Vector2.ZERO,unbuilt.outlineV176),"Repair keeps the opposite wall and the hall inside the enclosure")
	var completed:=core.duplicate(true)
	completed.append_array(unbuilt.slots.map(func(slot):var built:Dictionary=slot.duplicate(true);built.ready=true;built.hp=350.;return built))
	check(P.status(unbuilt,completed).closed,"The repaired full-length curtain closes on the ground")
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
	var long_wall:=wall.duplicate(true);long_wall.palisadeSpanV167=35.;long_wall.wallAngleV175=PI/3
	var flanks:=preload("res://scripts/ai_road_gates.gd").gate_flanks(long_wall)
	var road_gate:=gate.duplicate(true);road_gate.wallAngleV175=PI/3
	check(flanks.size()==2 and P.covered(long_wall,flanks+[road_gate],true),"Retrofitting a road gate keeps both sides of a long paid curtain")
	if flanks.size()==2:
		check(Wall.point(flanks[0].from).distance_to(Wall.point(flanks[1].to))>30. and is_equal_approx(Wall.point(flanks[0].to).distance_to(Wall.point(flanks[1].from)),7.),"The two outer ends and the central opening remain in curtain order")
	check(flanks.all(func(part):return not Wall.crosses_gate(part,road_gate)),"The two retained flanks leave the road passage open")
	var standing:=long_wall.duplicate(true)
	standing.ready=true
	var paid:=road_gate.duplicate(true)
	paid.progress=0.;paid.materialsRemaining=5.
	var standing_sections:=preload("res://scripts/ai_road_gates.gd").prepare_gate_upgrade(standing,paid,2,1.)
	standing_sections.append(standing)
	check(standing.type==long_wall.type and P.covered(road_gate,standing_sections,true) and P.covered(long_wall,standing_sections,true),"Gate carpentry retains the entire standing curtain during construction")
	preload("res://scripts/building_operations.gd").finish_wall_upgrade(standing)
	check(standing.type==road_gate.type and P.covered(road_gate,standing_sections,true) and P.covered(long_wall,standing_sections,true),"Finished road gate and its flanks preserve the same enclosure")
	var narrow_gate:=gate.duplicate();narrow_gate.palisadeSpanV167=4.
	check(is_equal_approx(Wall.Profile.span(narrow_gate),7.),"A converted short panel retains the full width of the visible gate")
	var projecting:=wall.duplicate(true);projecting.x=3.55;projecting.palisadeSpanV167=4.1
	var flank_plan:Dictionary={"slots":[projecting]}
	check(P.fit_gate_flanks(flank_plan,[narrow_gate],dry,flat,func(_s):return true),"An unfinished panel reaching into a real gate fits against its gatepost")
	check(not Wall.crosses_gate(flank_plan.slots[0],narrow_gate) and P.at(Wall.end_points(flank_plan.slots[0])[0],[narrow_gate],true),"The paid flank can meet the gate without blocking its passage")
	check(not P.fit_gate_flanks({"slots":[projecting]},[narrow_gate],dry,flat,func(_s):return false),"An occupied gate approach cannot receive a refitted panel")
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
	var municipal:Dictionary={"c":2,"r":2,"masonrySupplyWork":true}
	var paid_wall:Dictionary={"ctx":municipal,"index":3,"building":{"type":"stonewall"}}
	var cart:Dictionary={"c":1,"r":2,"status":"Waiting for a way through","job":"0:2:1","materialLoad":24.}
	var local_builder:Dictionary={"c":2,"r":2,"job":"2:2:3"}
	municipal.builderAgents=[cart,local_builder]
	preload("res://scripts/district_builders.gd").local_masonry_shift(municipal,[paid_wall],1)
	check(is_same(municipal.builderAgents[0],local_builder) and cart.materialLoad==24. and cart.job=="0:2:1","An available local mason works the paid wall while a stranded cart keeps its assigned load")
	var depot_hall:Dictionary={"type":"hall","x":0.,"z":0.,"ready":true,"hp":350.}
	municipal.economy={"buildings":[depot_hall]}
	var gate_cart:Dictionary=Nav.door(depot_hall)
	gate_cart.merge({"c":2,"r":2,"status":"Waiting for a way through","job":"1:2:7","materialJob":"1:2:7","materialLoad":9.,"materialDepot":{"c":2,"r":2,"index":0}})
	municipal.builderAgents=[gate_cart]
	var haulers=preload("res://scripts/district_builders.gd")
	haulers.local_masonry_shift(municipal,[paid_wall],1)
	check(gate_cart.materialLoad==9. and gate_cart.job=="1:2:7" and gate_cart.has("returnForMasonry"),"A loaded home cart keeps its original order until it returns to the depot")
	var depot_nav:=Nav.new(-10,-10,21,21,func(_x,_z):return true)
	check(haulers.return_masonry_cart(municipal,gate_cart,2.,func(_city,_worker):return depot_nav) and gate_cart.materialLoad==0. and gate_cart.job=="2:2:3","A cart unloaded at its issuing depot can begin the local wall job")
	var split_nav:=Nav.new(-10,-8,24,17,func(_x,z):return absf(z)>1.)
	var site:Dictionary={"type":"stonewall","x":0.,"z":0.,"wallAngleV175":0.,"palisadeSpanV167":7.}
	var depot:Dictionary={"x":0.,"z":-6.}
	var alternative:=Defense.reachable_work_face(site,split_nav,[depot])
	check(not alternative.is_empty() and split_nav.reachable(depot,alternative),"A stone crew can reach the inner work face when the ordinary approach is cut off")
	site.accessEntry=alternative
	check(Defense.reachable_work_face(site,split_nav,[depot]).is_empty(),"A reachable wall work face is retained on subsequent delivery surveys")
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
	check(Housing.refresh_models(state,player)==1 and player.economy.buildings[0].houseDesignV354.has("siteShape"),"Player stock homes use the same parcel plans as rival homes")
	coast_regressions()
	shore_terminal_regressions()
	print("AI_PERIMETER ",checks," checks, ",failures," failures");quit(1 if failures else 0)
