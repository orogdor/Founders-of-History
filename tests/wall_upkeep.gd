extends SceneTree
## Repair of damaged walls, the report on the ring, the gate watch, and yard fences.
const Ops=preload("res://scripts/building_operations.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Builder=preload("res://scripts/builder_sim.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Report=preload("res://scripts/wall_report.gd")
const Watch=preload("res://scripts/gate_watch.gd")
const Models=preload("res://scripts/fortification_models.gd")
const Town=preload("res://scripts/town_parts.gd")
const Yard=preload("res://scripts/yard_enclosure.gd")
const Boundaries=preload("res://scripts/domestic_boundaries.gd")
const Garden=preload("res://scripts/domestic_garden.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	if not ok:failures+=1;push_error(message)
func site(kind:String,x:float,z:float,turn:=0.)->Dictionary:
	return {"type":kind,"x":x,"z":z,"team":0,"hp":350.,"ready":true,"fortificationEra":0,"wallAngleV175":turn}
class Plot extends Node3D:
	func local(p:Vector2,h:=0.)->Vector3:return Vector3(p.x,0,p.y)/Plan.PX_PER_M+Vector3.UP*h

func _initialize()->void:run.call_deferred()

func run()->void:
	repair()
	ring()
	watch()
	yards()
	preload("res://scripts/gate_leaves.gd").release_templates()
	print("WALL_UPKEEP failures=",failures);quit(1 if failures else 0)

func repair()->void:
	var city:={"id":1,"c":1,"r":1,"team":0,"economy":Economy.initial_state(4,"continents",1),"world":{"resources":[]},"builderCount":4,"buildersAssigned":4.}
	var wall:=site("palisade",0,0);var other:=site("palisade",7,0);var fallen:=site("palisade",14,0)
	wall.merge({"hp":105.,"maxHp":420.,"woodFortTierV1757":2},true)
	other.merge({"hp":300.,"maxHp":350.},true)
	fallen.hp=0.
	var list:=[site("hall",0,23),wall,other,fallen]
	city.economy.buildings=list
	var state:={"ages":[1],"time":1000.,"research":[{"known":["fortifications"]}],"units":[],"cities":[city]}
	var realm:Dictionary=city.economy.realms[0]
	realm.pop=24
	for material in Economy.DATA.data.resource_names:realm.resources[material]=0.
	var plan:=Ops.wall_repair_plan(state,city,wall)
	var small:=Ops.wall_repair_plan(state,city,other)
	check(plan.has("cost") and is_equal_approx(plan.share,.75),"A damaged wall has no repair plan")
	var full:Dictionary=Economy.DATA.data.buildings.palisade.cost
	for material in plan.cost:check(plan.cost[material]<=full[material] and plan.cost[material]>0,"Repair costs more than a new wall")
	check(small.total<=plan.total,"A scratch takes longer than a breach")
	check(Ops.wall_repair_plan(state,city,fallen).has("error"),"A fallen wall is repaired rather than rebuilt")
	check(Ops.wall_repair_plan(state,city,site("palisade",0,0)).has("error"),"A wall of nobody can be repaired")
	check(str(Ops.repair_wall(state,city,wall).get("error","")).contains("repair") and not wall.has("wallUpgradeV184"),"Repair begins without materials")
	for material in Economy.DATA.data.resource_names:realm.resources[material]=180.
	var before:float=realm.resources.wood
	var begun:=Ops.repair_all_walls(state,city)
	check(int(begun.get("count",0))==2 and int(begun.left)==0 and realm.resources.wood<before,"Repair of all walls did not start on both sections")
	check(Ops.repair_wall(state,city,wall).has("error"),"The same repair can be paid for twice")
	check(is_equal_approx(wall.hp,105.) and wall.type=="palisade","A wall is whole before the builders come")
	var nav:=Nav.new(-60,-60,121,121,func(_x,_z):return true)
	nav.rebuild(list,[])
	var cache:Dictionary={}
	for i in 1600:
		state.time+=.25
		Builder.tick(state,city,nav,.25,cache)
		if not wall.has("wallUpgradeV184") and not other.has("wallUpgradeV184"):break
	check(is_equal_approx(wall.hp,420.) and is_equal_approx(other.hp,350.),"Builders do not finish the repair: %s %s"%[wall.hp,other.hp])
	check(wall.type=="palisade" and int(wall.woodFortTierV1757)==2,"Repair changes the kind of the wall")
	check(Ops.repair_all_walls(state,city).has("error"),"A whole wall is repaired")
	# A computer town orders the same work, one section at a time.
	const Defense=preload("res://scripts/ai_stone_defenses.gd")
	check(not Defense.mend_walls(state,city),"A computer town mends whole walls")
	for material in Economy.DATA.data.resource_names:realm.resources[material]=400.
	wall.hp=200.;other.hp=40.
	check(Defense.mend_walls(state,city) and other.has("wallUpgradeV184") and not wall.has("wallUpgradeV184"),"A computer town does not mend its worst wall first")
	check(Defense.mend_walls(state,city) and not wall.has("wallUpgradeV184"),"A computer town spends on several repairs at once")

func ring()->void:
	# Three sides of a square; the fourth is open.
	var list:=[]
	for i in 3:
		list.append(site("palisade",-7.+7.*i,-10.5))
		list.append(site("palisade",-10.5,-7.+7.*i,PI*.5))
		list.append(site("palisade",10.5,-7.+7.*i,PI*.5))
	var city:={"id":1,"c":1,"r":1,"team":0,"economy":{"buildings":list}}
	var report:=Report.of(city)
	check(report.sections==9 and report.damaged==0 and report.unfinished==0,"Sections are counted wrongly")
	check(report.openings.size()==1,"Expected one opening, found %d"%report.openings.size())
	if report.openings.size()==1:
		var gap:Dictionary=report.openings[0]
		check(absf(gap.at.x)<1.5 and gap.at.y>8. and absf(gap.width-21.)<3.,"The opening is marked in the wrong place: %s"%gap)
	check(Report.of(city,func(_x,_z):return "river").openings.is_empty(),"A river is no opening")
	list[0].ready=false;list[1].hp=0.
	report=Report.of(city)
	check(report.unfinished==1 and report.ruined==1,"Unfinished and fallen sections are not told apart")
	city.civicWallClosedV2=true
	check(Report.of(city).openings.is_empty(),"A closed ring still shows openings")

func watch()->void:
	check(not Watch.night(0.) and Watch.night(60.*14.) and Watch.night(60.*20.) and not Watch.night(60.*22.),"Gates keep the wrong hours")
	var town:={"id":1,"c":3,"r":4,"team":0}
	var state:={"time":100.,"armies":[],"raidsV276":[]}
	check(not Watch.danger(state,town),"Peace is alarming")
	state.raidsV276=[{"to":1,"start":90.,"eta":300.}]
	check(not Watch.danger(state,town),"A band that is far away shuts the gate")
	state.raidsV276=[{"to":1,"start":90.,"eta":40.}]
	check(Watch.danger(state,town),"The gate stays open for raiders")
	for era in 4:
		var kinds:=["woodgate"] if era==0 else ["woodgate","gatehouse"]
		for kind:String in kinds:
			var b:=site(kind,0,0);b.fortificationEra=era
			var model:Node3D=Models.create(b,era,[b])
			root.add_child(model)
			var leaves:=model.find_child("GateLeaves",true,false)
			check(leaves!=null,"%s of era %d has no leaves to shut"%[kind,era])
			if leaves!=null:
				leaves.pose(0.);var shut:=leaves.get_child(0).transform as Transform3D
				leaves.pose(1.)
				check(not shut.is_equal_approx(leaves.get_child(0).transform),"The leaves of %s do not move"%kind)
			model.free()

func yards()->void:
	var p:=func(x:float,z:float)->Dictionary:return {"x":x*Plan.PX_PER_M,"y":z*Plan.PX_PER_M}
	var spans:=[{"kind":"stoneLine","a":p.call(0.,0.),"b":p.call(3.,0.)},{"kind":"gateLine","gateType":"rail","open":true,"a":p.call(3.,0.),"b":p.call(4.4,0.)},{"kind":"stoneLine","a":p.call(4.4,0.),"b":p.call(9.,0.)}]
	for style:Array in [["osier",true,0],["cedar",true,1],["cedar",true,3],["fieldstone",false,1],["adobe",false,1],["limewash",false,2],["limewash",false,3],["portBrick",false,4]]:
		var spec:={"body":style[0],"timber":style[1],"height":1.,"cap":"wood","paid":false,"roll":2}
		var plot:=Plot.new()
		check(Yard.build(plot,{"id":"yard"},spans,spans.map(func(_f):return spec),style[2],1),"%s fence is not drawn"%style[0])
		var triangles:=0;var box:=AABB()
		for node:MeshInstance3D in plot.get_children():
			check(node.name.begins_with("DomesticBoundary_") and node.mesh is ArrayMesh,"A fence cannot follow the land")
			box=node.get_aabb() if triangles==0 else box.merge(node.get_aabb())
			for s in node.mesh.get_surface_count():triangles+=node.mesh.surface_get_array_len(s)/3
		check(triangles>120 and triangles<9000,"%s fence has %d triangles"%[style[0],triangles])
		check(box.position.x>-.4 and box.end.x<9.4 and box.end.y<3.2 and absf(box.get_center().z)<1.,"%s fence leaves its line: %s"%[style[0],box])
		plot.free()
	var concrete:=Plot.new()
	check(not Yard.build(concrete,{"id":"yard"},spans,spans.map(func(_f):return {"body":"boardConcrete","timber":false,"roll":0}),6,1),"A concrete wall is drawn as an old one")
	concrete.free()
	for kind in ["apple","olive","plum","urn","jars","border","kitchen","beans","vine"]:
		var plant:=Garden.mesh_for(kind)
		var second:=Garden.mesh_for(kind)
		check(plant!=null and plant.mesh==second.mesh,"%s is not shared"%kind)
		second.free()
		var box:=plant.get_aabb()
		check(box.position.y>-.2 and box.end.y<3.6 and maxf(box.size.x,box.size.z)<3.4,"%s outgrows its bed: %s"%[kind,box])
		for s in plant.mesh.get_surface_count():
			for n in plant.mesh.surface_get_arrays(s)[Mesh.ARRAY_NORMAL]:
				if not n.is_finite():check(false,"%s has a broken normal"%kind);break
		plant.free()
