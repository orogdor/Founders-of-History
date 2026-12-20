extends SceneTree

const Front=preload("res://scripts/fortress_frontage.gd")
const Survey=preload("res://scripts/curtain_stairs.gd")
const Coast=preload("res://scripts/coastal_fortifications.gd")
const Walks=preload("res://scripts/tower_walkways.gd")
const Models=preload("res://scripts/fortification_models.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Siege=preload("res://scripts/battle_siege.gd")
const Defense=preload("res://scripts/ai_stone_defenses.gd")
const Rules=preload("res://scripts/city_build_rules.gd")
const Ops=preload("res://scripts/building_operations.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Builder=preload("res://scripts/builder_sim.gd")
var failures:=0
var checks:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func site(kind:String,x:float,z:float)->Dictionary:
	return {"type":kind,"x":x,"z":z,"team":0,"hp":350.,"ready":true,"fortificationEra":0}

func _initialize()->void:run.call_deferred()

func run()->void:
	var city:={"id":1,"c":1,"r":1,"team":0,"economy":Economy.initial_state(4,"continents",1),"world":{"resources":[]},"builderCount":4,"buildersAssigned":4.}
	var nav:=Nav.new(-60,-60,121,121,func(_x,_z):return true)
	var wall:=site("palisade",0,0)
	wall.drawnWallV175=true
	wall.wallAngleV175=0.
	var other:=site("palisade",7,0)
	var gates:=[site("hall",0,23),wall,other,site("mason",-23,21),site("quarry",23,21)]
	city.economy.buildings=gates
	nav.survey_fortifications=Survey.survey.bind(city)
	nav.rebuild(gates,[])
	check(wall.get("wallStair",false) and not other.has("wallStair"),"One flight serves neighbouring spans")
	var flight:=Front.stair(wall)
	var landing:=Front.passage(wall)
	check(Front.blocks_passage(landing,gates) and not Front.blocks_passage(Front.rectangle(other,2.,1.4,3.),gates),"Only actual flights reserve the inner frontage")
	check(not nav.preserves_tower_paths(landing,gates),"A parcel cannot cut off the foot of the stairs")
	var probe:=nav.clone_for_placement_probe()
	probe.rebuild([wall,site("house",0,4)],[])
	check(wall.has("wallStair"),"A ghost placement cannot change the live staircase")
	var model:=Models.create(wall,0,gates)
	var walks:=Walks.new()
	walks.rebuild(gates,{1:model},0)
	var up:=walks.nearby(Vector3(flight.foot.x,.045,flight.foot.y))
	check(not up.is_empty() and up.route.size()==3 and walks.nearby(up.end).end.is_equal_approx(up.at),"Flight goes up to the actual deck and back down")
	model.free()
	var state:={"ages":[1],"time":1000.,"research":[{"known":["fortifications"]}],"units":[],"cities":[city]}
	var battle:={"fortress":{"hp":1200,"maxHp":1200,"x":0,"z":23,"team":0},"squads":[]}
	Siege.fortify(battle,city,state)
	check(battle.wallStairs.size()==1 and battle.wallStairs[0].index==1 and is_equal_approx(battle.wallStairs[0].groundX,flight.foot.x),"Siege has the same landing as the first person view")
	var realm:Dictionary=city.economy.realms[0]
	realm.pop=24
	for material in Economy.DATA.data.resource_names:realm.resources[material]=180.
	var rule:=func(ctx,t):return Rules.urban_rule(state,ctx,{"mountain":false},t,true,false,[],{"wallUpgrade":true})
	var player_rule:=func(t):return rule.call(city,t)
	check(Ops.wall_upgrade_plan(state,city,wall,"stone",player_rule).has("error") and not Defense.upgrade_old_walls(state,city,rule),"Research is required by both owners")
	state.research[0].known.append("stone_fortifications")
	gates.pop_back()
	check(not Rules.urban_rule(state,city,{"mountain":false},"stonewall",true).is_empty() and player_rule.call("stonewall").is_empty(),"Imported stone is accepted for refacing only")
	gates.back().ready=false
	check(not player_rule.call("stonewall").is_empty(),"A functioning mason is still required")
	gates.back().ready=true
	var stone_before:float=realm.resources.stone
	wall.hp=210.
	check(Ops.upgrade_wall(state,city,wall,"stone",player_rule).has("upgrade"),"The player can commission a stone curtain")
	check(wall.type=="palisade" and realm.resources.stone<stone_before and Ops.upgrade_wall(state,city,wall,"stone",player_rule).has("error"),"An active order retains the old defence and cannot be purchased twice")
	other.outerRingV184=true
	check(Defense.upgrade_old_walls(state,city,rule) and other.has("wallUpgradeV184"),"AI also commissions suburban walls through the normal technology and economy rules")
	var cache:Dictionary={}
	for i in 1200:
		state.time+=.25
		Builder.tick(state,city,nav,.25,cache)
		if wall.type=="stonewall" and other.type=="stonewall":break
	check(wall.type=="stonewall" and other.type=="stonewall","Builders deliver materials and finish both walls")
	check(is_equal_approx(wall.hp,450.) and wall.damageMaxHp==900 and wall.get("wallStair",false),"Damage fraction and public stairs survive conversion")
	print("After work: ",wall.type," ",other.type," HP ",wall.hp," time ",state.time)
	var tower:=site("watchtower",14,0)
	gates.append(tower)
	check(Ops.upgrade_wall(state,city,tower,"stone",player_rule).has("upgrade"),"Tower conversion is offered")
	Ops.finish_wall_upgrade(tower)
	check(tower.type=="stonetower" and Front.Profile.tower_radius(tower)==3.05,"Rebuilt masonry does not consume an adjoining plot")
	var sea_nav:=Nav.new(-40,-40,81,81,func(_x,z):return z>=6.)
	var beach:=func(_x,z):return (z-4.8)*.2
	var allowed:=func(_p):return true
	check(Coast.shallow(Vector2.ZERO,beach) and not Coast.shallow(Vector2(0,-2),beach) and not Coast.shallow(Vector2.ZERO,func(x,_z):return -3.+x),"Six metre shoal limit and deep water rejection")
	var fort:=site("watchtower",0,0)
	check(Coast.tower(fort,beach,func(p):return p.y<2.,sea_nav,null).has("error"),"A forbidden bank still blocks a coastal fort")
	var fit:=Coast.tower(fort,beach,allowed,sea_nav,{"x":0,"z":15})
	check(fit.has("landEntry") and fit.landEntry.z>=6.,"Coastal tower has a connected, dry builder endpoint")
	if fit.has("landEntry"):
		fort.merge(fit,true)
		var view:=Models.create(fort,0)
		view.position.y=fit.baseY
		walks.rebuild([fort],{0:view},0,beach)
		check(view.has_node("CoastalFoundation") and walks.support(Vector2(0,5),.38)!=null,"Piles and walkable pier join the door to shore")
		check(walks.support(Vector2(0,-1.7),.38)!=null and walks.support(Vector2(0,-1.2),5.23)!=null,"Timber ladder and gallery above water stay walkable")
		view.free()
	var first:=site("palisade",0,0)
	var second:=site("stonewall",7,0)
	var low:=Models.create(first,0)
	var high:=Models.create(second,1)
	high.position.x=7
	walks.rebuild([first,second],{0:low,1:high},1)
	var link:=walks.nearby(Vector3(.86,2.445,0))
	check(not link.is_empty() and walks.nearby(link.end).end.is_equal_approx(link.at),"A partially rebuilt wall has a two-way stair between different deck levels")
	low.free()
	high.free()
	var diagonal:=site("watchtower",0,0)
	diagonal.buildingRotationV228=PI*.25
	nav.rebuild([diagonal],[])
	var entrance:=Nav.door(diagonal)
	check(nav.is_open(entrance.x,entrance.z) and not nav.is_open(0,0),"Diagonal door is outside the actual square tower, with a solid core")
	var crossing:=site("palisade",0,4)
	var side_wall:=site("palisade",6,0)
	check(Front.cuts_entry(crossing,fort) and not Front.cuts_entry(side_wall,fort),"A curtain can join a tower on its side but cannot cut across the entrance")
	var shallow_wall:=site("palisade",0,0)
	check(Coast.wall(shallow_wall,beach) and shallow_wall.baseY>0.,"Wall foot is above water")
	var blocked:=site("palisade",20,0)
	city.economy.buildings=[blocked,site("house",20,4)]
	nav.rebuild(city.economy.buildings,[])
	check(not blocked.has("wallStair"),"Stairs cannot occupy an existing home")
	for small in [false,true]:
		var layout:=Front.Profile.timber_tower_layout(small)
		check(layout.base.x==layout.base.y and layout.rim.x==layout.rim.y,"Square footprint and gallery")
		for detail in [false,true]:
			var sample:=site("watchtower",0,0)
			sample.woodFortTierV1757=3 if small else 1
			var visual:=Models.create(sample,0,[],detail)
			var bounds:AABB=visual.get_child(0).mesh.get_aabb()
			check(absf(bounds.size.x-bounds.size.z)<.55 and absf(Front.Profile.floor_height(sample)-(2.1 if small else 4.85))<.001,"Square Blender tower in both LODs and unchanged deck")
			visual.free()
	for detail in [false,true]:
		var tall:=site("palisade",0,0)
		tall.woodFortTierV1757=2
		var tall_model:=Models.create(tall,0,[],detail)
		check(tall_model.get_child(0).mesh.get_aabb().end.z<1.4,"No permanent stair behind the tall stockade")
		tall_model.free()
	print("CURTAIN ACCESS ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
