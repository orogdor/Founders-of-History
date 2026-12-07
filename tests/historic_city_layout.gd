extends SceneTree
const Layout=preload("res://scripts/historic_city_layout.gd")
const Parcels=preload("res://scripts/urban_building_parcels.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
const WorldLayout=preload("res://scripts/world_city_layout.gd")
const Urban=preload("res://scripts/historic_urban.gd")
const Models=preload("res://scripts/fortification_models.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const Defense=preload("res://scripts/ai_stone_defenses.gd")
const Operations=preload("res://scripts/building_operations.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const Nav=preload("res://scripts/local_navigation.gd")
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(message)
func _initialize()->void:run.call_deferred()
func run()->void:
	check(load("res://scripts/main.gd").can_instantiate(),"Game compiles with historical layout")
	var boundary:Array=[{"x":-48.,"z":-48.},{"x":48.,"z":-48.},{"x":48.,"z":48.},{"x":-48.,"z":48.}]
	var slots:Array=[{"type":"stonewall","x":48.,"z":0.,"wallAngleV175":PI/2,"palisadeSpanV167":96.},{"type":"gatehouse","x":0.,"z":48.}]
	var city:Dictionary={"id":1,"team":1,"c":3,"r":3,"economy":{"buildings":[{"type":"hall","x":0.,"z":0.,"hp":350}],"realms":[{}, {"pop":25}]},"stoneDefensePlanV166":{"outlineV176":boundary,"slots":slots}}
	for age in 7:
		var layout:=Layout.context(city,age)
		check(Layout.placement_error(layout,{"type":"house","x":47.,"z":8.})=="wall-corridor","Every era reserves the standing curtain")
		check(Layout.placement_error(layout,{"type":"house","x":0.,"z":57.})=="gate-approach","Every era keeps the gate's outside road open")
		check(Layout.placement_error(layout,{"type":"market","x":0.,"z":34.})=="gate-approach","Large market footprint cannot cover a gate approach")
		check(Layout.placement_error(layout,{"type":"field","x":0.,"z":0.,"width":48.,"depth":32.})=="agricultural-land-outside","Large fields stay outside the town")
		check(not Layout.placement_error(layout,{"type":"field","x":65.,"z":15.,"width":48.,"depth":32.}).is_empty(),"Field centre outside is insufficient when its edge crosses the wall")
		check(Layout.placement_error(layout,{"type":"field","x":85.,"z":10.,"width":48.,"depth":32.}).is_empty(),"Whole rural field fits outside")
		for type in ["well","market","warehouse","barracks","archery","study"]:
			check(Layout.priority(layout,type,Vector2(20,20))<Layout.priority(layout,type,Vector2(80,30)),"Water, food stores and first civic services prefer protection")
		check(Layout.placement_error(layout,{"type":"smith","x":22.,"z":20.}).is_empty() and Layout.priority(layout,"smith",Vector2(22,20))<Layout.priority(layout,"smith",Vector2(80,20)),"Craft workshops remain valid inside the town")
		var exchange_near:=Layout.priority(layout,"trading_post",Vector2(0,27))
		var exchange_far:=Layout.priority(layout,"trading_post",Vector2(0,-29))
		check(exchange_near<exchange_far if age in [1,2] else exchange_near==exchange_far,"Only Bronze and Iron Age exchanges add a preference for a nearby gate")
		if age in [1,2]:
			check(Layout.priority(layout,"tannery",Vector2(56,0))<Layout.priority(layout,"tannery",Vector2(0,0)),"Working vats prefer an edge plot over the town centre")
		check(Layout.placement_error(layout,{"type":"quarry","x":25.,"z":-20.}).is_empty(),"Resource-site industries are not forced away from their deposit")
		var flank:=Layout.placement_error(layout,{"type":"house","x":61.,"z":-30.})
		check(flank=="artillery-clearance" if age>=4 else flank.is_empty(),"Artillery-era outer approaches keep a firing strip")
		var positions:=Urban.plots(city,city,"well",123,age==0,{}, {"age":age,"layout":layout})
		check(not positions.is_empty() and Layout.inside_any(layout,positions[0]),"Actual AI plot ranking puts the first well inside")
	var measure:=Urban.core_density(city,boundary)
	check(is_equal_approx(measure,112./(96.*96.)),"Infill counts the hall footprint without measuring its streets as buildings")
	check(Urban.core_density(city,boundary,2.5)>measure,"Suburb surveys account for occupied parcels and their access space")
	var legacy_home:Dictionary={"type":"house","x":-50.5,"z":-4.5,"hp":300.,"ready":true,"houseUpgradeLevelV218":1,"buildingRotationV228":PI*2./3.,"houseDesignV354":Sites.roman_layout(0).plan}
	var legacy_mill:Dictionary={"type":"mill","x":-51.,"z":-9.5,"hp":300.,"ready":true}
	check(Parcels.obstructed_house([legacy_home,legacy_mill],2)==legacy_home,"Detect actual rotated roof overlap found in the pre-change Metsola save")
	var original_bounds:=Parcels.local_bounds(legacy_home,2)
	var restored:Dictionary=JSON.parse_string(JSON.stringify(legacy_home))
	Parcels.model_bounds.clear()
	check(Parcels.local_bounds(restored,2).is_equal_approx(original_bounds),"A saved custom home retains its measured footprint")
	var old_signature:String=restored.parcelMeasurement.signature
	restored.houseDesignV354=Sites.roman_layout(1).plan
	Parcels.local_bounds(restored,2)
	check(restored.parcelMeasurement.signature!=old_signature,"Editing the building invalidates its saved footprint")
	var moved:=legacy_home.duplicate();moved.x=-39.
	check(Parcels.available(moved,2,Parcels.index([legacy_mill],2)),"A nearby row with sufficient measured clearance can take the same house")
	var frontage:=Urban.street_slots({Vector2i.ZERO:[Vector2(5,2),Vector2(6,2),Vector2(7,2)]})
	check(frontage.has(Vector2(6,9)) and frontage.has(Vector2(6,-5)),"A clear lane supplies plots on both sides")
	var roofs:Array=[{"type":"house","x":92.,"z":-80.,"hp":300.},{"type":"house","x":92.,"z":-72.,"hp":300.},{"type":"hall","x":0.,"z":0.,"hp":350.}]
	var mapped:=WorldLayout.layout(roofs,2)
	check(is_equal_approx(mapped.list[1].z-mapped.list[0].z,8./3.9*mapped.scale),"Map compression preserves physical roof spacing near the tile edge")
	var coarse:=Urban.plots(city,city,"house",123,false,{},{"age":2})
	var infill:=Urban.plots(city,city,"house",123,false,{},{"age":2,"infill":true})
	var pitch:=Layout.context(city,2)
	check(infill.size()>coarse.filter(func(pos):return Layout.fits_inner(pitch,{"type":"house","x":pos.x,"z":pos.y})).size()*2,"A fine survey finds more possible plots inside the walls")
	check(infill.all(func(pos):return Layout.fits_inner(pitch,{"type":"house","x":pos.x,"z":pos.y})),"Infill survey rejects plots crossing the curtain")
	var rotated_city:=city.duplicate(true);rotated_city.stoneDefensePlanV166.slots=[{"type":"gatehouse","x":48.,"z":0.,"wallAngleV175":PI/2}]
	check(Layout.placement_error(Layout.context(rotated_city,2),{"type":"house","x":59.,"z":0.})=="gate-approach","Gate approaches rotate with the gate")
	var civic:=Layout.context(city,2)
	check(Layout.needs_inner(civic,"market") and not Layout.fits_inner(civic,{"type":"market","x":42.,"z":0.}),"The entire market square must fit inside the original enclosure")
	var successor:Dictionary={"type":"academy","x":-20.,"z":0.,"hp":350.,"ready":true}
	check(Layout.has_protected_successor(civic,"study",{"x":20.,"z":0.},[successor]),"A working advanced academy can replace an obsolete study")
	check(not Layout.has_protected_successor(civic,"study",{"x":-20.,"z":0.},[successor]),"A successor on the market parcel must not count as fallback service")
	successor.disabled=true
	check(not Layout.has_protected_successor(civic,"study",{"x":20.,"z":0.},[successor]),"An inactive successor cannot justify demolition")
	var conversion:=preload("res://scripts/building_refit.gd")
	var school:Dictionary={"type":"study","x":1.,"z":1.,"team":0,"hp":350,"ready":true}
	var interior:=conversion.quote(school,"tailor",1)
	check(interior.get("reuse",false) and interior.site.shellType=="study" and interior.cost.wood==8 and interior.site.houseDesignV354.rooms==conversion.Period.get_plan("study@1").rooms,"A Bronze Age study keeps its walls when fitted out as a tailor")
	var rebuild:=conversion.quote(school,"house",1)
	check(not rebuild.get("reuse",true) and rebuild.cost==Econ.DATA.data.buildings.house.cost and not rebuild.site.has("shellType") and rebuild.site.houseDesignV354.has("siteShape"),"A larger Bronze Age house needs a full rebuild with the selected house plan")
	var fallback:=Defense.wall_plan(city.economy.buildings,42)
	check(Layout.outline(fallback).size()==4,"Legacy rectangular town plans receive enclosure rules too")
	var modern_state:Dictionary={"ages":[0,5]}
	check(not Defense.outer_survey_eligible(modern_state,city),"Industrial towns do not commission another medieval ring")
	for type in ["woodgate","gatehouse"]:
		var regular:=Models.create({"type":type},2);var extended:=Models.create({"type":type,"extendedPalisadeV166":true},2)
		check(extended.get_child(0).scale.x==2. and regular.get_child(0).scale.x==1.,"Legacy wide gates fill their actual opening")
		regular.free();extended.free()
	var upgraded:Dictionary={"type":"watchtower","fortificationEra":0,"towerGuards":[{"slot":0,"fortificationVisualVersion":1}],"wallUpgradeV184":{"targetType":"stonetower","targetTier":0,"targetEra":3}}
	Operations.finish_wall_upgrade(upgraded)
	check(upgraded.fortificationEra==3 and Profile.floor_height(upgraded)==7.,"Rebuilt fortification uses its upgrade era")
	check(not upgraded.towerGuards[0].has("fortificationVisualVersion"),"Tower upgrade invalidates the previous guard elevation")
	var known=func(_type):return ""
	var timber=func(type):return "" if type in ["palisade","woodgate","watchtower"] else "research"
	var supplied:Dictionary={"wood":100.,"stone":100.,"water":100.,"bread":100.}
	for age in 7:
		check(Defense.eligibility(age,12,3,1,0,supplied).ok==(age<5),"A later-founded pre-industrial town can start its first defense")
		var material:=Defense.initial_material(age,known)
		check(material==("palisade" if age==0 else "stonewall" if age<4 else "reinforced_wall" if age==4 else ""),"Initial curtain chooses the researched material for its era")
		if age<5:
			check(Defense.initial_material(age,timber)=="palisade","Later age alone does not grant masonry technology")
			var initial:=Defense.initial_plan(fallback,material,age)
			check(initial.slots[0].type==("woodgate" if age==0 else "gatehouse") and initial.fortificationEra==age,"New plan preserves gates and records the construction era")
	check(fallback.slots[0].type=="woodgate","Choosing a new material does not mutate the reserved plan")
	var narrow:Dictionary={"age":2,"slots":[],"outlines":[[{"x":-90.,"z":-3.},{"x":90.,"z":-3.},{"x":90.,"z":3.},{"x":-90.,"z":3.}]]}
	check(Layout.placement_error(narrow,{"type":"field","x":0.,"z":15.,"width":20.,"depth":32.})=="agricultural-land-outside","Field edges cannot cross a narrow enclosure even when corners and vertices miss it")
	check(Defense.initial_material(2,func(type):return "wall-first" if type=="gatehouse" else "")=="stonewall","Gatehouse prerequisite must not prevent a town's first masonry wall")
	for age in [0,1,2,3,4,5]:
		var town:Dictionary={"id":9,"name":"QA","team":0,"c":0,"r":0,"economy":Econ.initial_state(4,"continents",1),"world":{"resources":[],"workers":{}}}
		town.economy.realms[0].pop=12
		for key in ["wood","stone","cutstone","plank","water","bread","gold"]:town.economy.realms[0].resources[key]=1000.
		for kind in ["hall","house","house","house","well","lumber","quarry","mason"]:
			var i:int=town.economy.buildings.size();town.economy.buildings.append({"type":kind,"x":-35.+(i%4)*19.,"z":-12.+floori(float(i)/4.)*24.,"team":0,"hp":350.,"ready":true})
		var nav:=Nav.new(-100,-100,201,201,func(_x,_z):return true);nav.rebuild(town.economy.buildings,[])
		var state:Dictionary={"ages":[age],"time":1000.,"seed":4}
		var proposal:Dictionary={"version":177,"outlineV176":boundary,"slots":[{"type":"palisade","x":48.,"z":0.,"wallAngleV175":PI/2,"palisadeSpanV167":14.},{"type":"woodgate","x":0.,"z":48.}]}
		var count:int=town.economy.buildings.size()
		var available=func(type):return Econ.requirement(town.economy,0,type)
		Defense.tick(state,town,{"nav":nav},timber if age==0 else available,func():return proposal)
		check(town.economy.buildings.size()==count+(0 if age==5 else 1),"Real defense tick commissions a paid first wall in era %s: %s" % [age,town.get("aiStoneDefenseStatusV166",{})])
		if age==5:continue
		if town.economy.buildings.size()==count:continue
		var wall:Dictionary=town.economy.buildings.back()
		check(wall.fortificationEra==age and not wall.ready and town.economy.realms[0].resources.wood<1000.,"First curtain consumes materials and uses normal construction")
		if age>0:
			wall.ready=true;state.time+=30
			var repaired:=Defense.repair_old(state,town,func(_parent,_tile):return town,func(_ctx):return {"nav":nav},func(_ctx,kind):return available.call(kind))
			check(repaired and town.economy.buildings.back().type=="gatehouse","Later-era construction resumes through the paid repair system and preserves its gate")
	Parcels.View.HousePlanModel.clear_cache()
	Parcels.View.clear_baked_buildings()
	print("HISTORIC_CITY_LAYOUT ",checks," checks, ",failures," failures");quit(1 if failures else 0)
