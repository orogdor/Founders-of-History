extends SceneTree
const Detail=preload("res://scripts/detail_view.gd")
const Foundation=preload("res://scripts/house_foundation.gd")
const Model=preload("res://scripts/house_plan_model.gd")
class Hillside:
	extends Detail
	var slope:=Vector2(.05,-.18)
	func display_height(x:float,z:float)->float:return 3.+slope.dot(Vector2(x,z))

var failures:=0
var checks:=0
func check(ok:bool,reason:String)->void:
	checks+=1
	if not ok:
		push_error(reason)
		failures+=1

func check_terrace(hill:Hillside)->void:
	var plan:Dictionary=preload("res://data/house_default_designs.json").data.house.duplicate(true)
	plan.yard=[]
	for p in [Vector2(210,84),Vector2(750,84),Vector2(750,215),Vector2(680,215),Vector2(680,386),Vector2(750,386),Vector2(750,581),Vector2(210,581)]:
		plan.yard.append(Model.Plan.dict_point(p))
	plan.lotGate=Model.Plan.dict_point(Vector2(420,581))
	plan.lotOrigin=Model.Plan.dict_point(Vector2(480,320))
	var model:=hill.create_designed_building("house",0,plan)
	hill.add_child(model)
	model.position=Vector3(6,0,-4)
	model.position.y=hill.display_height(6,-4)
	model.rotation.y=.39
	model.scale=Vector3(1.2,1.4,.9)
	var raw:Node3D=model.get_child(0)
	var locate:=func(x:float,y:float)->Vector2:
		var at:Vector3=model.transform*raw.transform*(Vector3(x-480,0,y-320)/Model.Plan.PX_PER_M)
		return Vector2(at.x,at.z)
	var gate:Vector2=locate.call(420,581)
	var out:=Vector2.DOWN.rotated(-model.rotation.y)
	var side:=out.orthogonal()*4.
	var across:=gate+out*3.
	var sites:Dictionary={}
	Foundation.index_yard(sites,across+out,PackedVector2Array([across-side,across+side,across+side+out*4.,across-side+out*4.]))
	var yard:MeshInstance3D=model.find_child("WeatheredYard",true,false)
	var original:=yard.mesh
	Foundation.fit(model,plan,hill.display_height,sites)
	hill.conform_designed_yard(model)
	hill.foundation_surfaces.clear()
	hill.register_stair_surfaces(model)
	check(yard.mesh==original,"A fitted yard must retain the flat cached soil mesh")
	var walk:Array=model.get_meta("foundation_walk")
	var height:float=walk[0][1]
	var cap:PackedVector3Array=model.get_node("HouseFoundation").mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	var area:=0.
	for i in range(0,cap.size(),3):
		area+=(cap[i+1]-cap[i]).cross(cap[i+2]-cap[i]).length()*.5
		check(is_equal_approx(cap[i].y,model.position.y),"Entire cap lies at the building base")
	var expected:float=preload("res://scripts/house_free_lot.gd").area(walk[0][0])
	check(absf(area-expected)<.001 and walk[0][0].size()==8,"Triangulated soil covers the concave yard exactly")
	for point:Vector2 in [locate.call(480,320),locate.call(730,540),locate.call(234,104),locate.call(420,570)]:
		check(is_equal_approx(hill.step_support(point.x,point.y,3.),height),"Floor and far corners share a walking height")
	var notch:Vector2=locate.call(720,300)
	check(is_equal_approx(hill.step_support(notch.x,notch.y,3.),hill.display_height(notch.x,notch.y)),"Courtyard recess stays outside the platform")
	check(walk.size()>2,"Downhill gate needs exterior stairs")
	if walk.size()>2:
		var top:Vector2=(walk[1][0][0]+walk[1][0][1])*.5
		var foot:Vector2=(walk.back()[0][2]+walk.back()[0][3])*.5
		check(top.distance_to(gate)<.04 and is_equal_approx(walk[1][1],model.position.y),"Gate opens directly onto a level landing")
		var landing:Vector2=(walk[1][0][0]+walk[1][0][2])*.5
		check(absf((foot-landing).dot(out))<.021 and absf((foot-gate).dot(out.orthogonal()))>.6,"Flight runs parallel to the retaining wall")
		for i in range(1,walk.size()):
			for corner:Vector2 in walk[i][0]:
				check((corner-gate).dot(out)<=1.001,"Keep the full lane clear between two yards")
		check(walk[2][1]<walk[1][1],"First descending step starts at the side of the landing")
		check(absf(walk.back()[1]-hill.display_height(foot.x,foot.y))<=.191,"Bottom tread meets terrain")
	model.position.y=3.
	Foundation.fit(model,plan,func(_x,_z):return 3.)
	check(not model.has_node("HouseFoundation") and not model.has_meta("terraced_yard") and not model.has_meta("foundation_walk"),"Moving preview to flat ground clears all support data")
	model.free()

func check_survey()->void:
	var area:=PackedVector2Array([Vector2(-3,-3),Vector2(4,-3),Vector2(4,4),Vector2(-3,4)])
	var heights:=Foundation.survey(Model.Plan.edges(area),[area],func(x,z):return 5.-absf(x)-absf(z))
	check(is_equal_approx(heights.y,5.),"Interior terrain peak is included in the terrace height")
	var ridge:=Foundation.survey(Model.Plan.edges(area),[area],func(x,z):return 5.-absf(x)+z)
	check(is_equal_approx(ridge.y,9.),"A terrain ridge can cross the boundary between two corners")

func check_city(hill:Hillside,age:int)->void:
	hill.slope=Vector2(.05,-.18)
	var home:={"type":"house","x":0.,"z":0.,"hp":100,"ready":false,"progress":2.}
	var neighbour:={"type":"house","x":0.,"z":11.,"hp":100,"ready":true,"buildingRotationV228":PI}
	var city:={"economy":{"buildings":[home,neighbour]}}
	hill.sync_buildings(city,age)
	var building:Node3D=hill.construction_models[0].model
	var deck:MeshInstance3D=hill.building_root.get_node("HouseFoundation")
	var start:=deck.global_transform
	var walk:Array=building.get_meta("foundation_walk")
	var height:float=walk[0][1]
	var corner:Vector2=walk[0][0][2]*.94
	check(is_equal_approx(hill.step_support(corner.x,corner.y,0.),height),"A builder can stand on the yard during construction")
	var job:Dictionary=hill.construction_models[0]
	var shell_scale:=building.scale
	for stage in 4:
		home.progress=float(job.duration)*[.12,.4,.7,.95][stage]
		hill.update_building_animations(0.)
		check(job.early.get("stage",-1)==stage,"Correct building phase on a hillside")
		check(building.scale.is_equal_approx(shell_scale),"Early houses assemble piece by piece at full scale")
		check(deck.global_transform.is_equal_approx(start),"Construction animation leaves the retaining walls fixed")
		check(is_equal_approx(hill.step_support(corner.x,corner.y,0.),height),"Terrace stays walkable during every phase")
	home.ready=true
	hill.sync_buildings(city,age)
	var done:Node3D=hill.building_root.get_node("Building_0")
	check(done.has_node("HouseFoundation") and is_equal_approx(hill.step_support(corner.x,corner.y,0.),height),"Finished home retains the yard level")
	var finished:Array=done.get_meta("foundation_walk")
	check(finished.size()>2 and finished.back()[0][2].y<5.5,"Steps stay on their side of the street between default homes")
	hill.slope=Vector2.ZERO
	hill.sync_buildings(city,age)
	check(hill.foundation_surfaces.is_empty() and not hill.building_root.get_node("Building_0").has_node("HouseFoundation"),"Reloading flat terrain removes the old walking surfaces")

func check_shallow_yard(hill:Hillside)->void:
	var area:=PackedVector2Array([Vector2(-13,-12),Vector2(13,-12),Vector2(13,12),Vector2(-13,12)])
	for degrees:float in [0.,9.99,10.,10.01,18.]:
		var rise:=tan(deg_to_rad(degrees))
		for axis:Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2(.6,.8)]:
			var sample:=func(x,z):return 3.+Vector2(x,z).dot(axis)*rise
			check(Foundation.yard_needs_terrace(area,sample)==(degrees>=10.),"Terrace threshold %.2f degrees, direction %s"%[degrees,str(axis)])
	# A beach can have a sharp drop at one edge, or a narrow ridge in
	# the middle. Neither represents the slope of the whole yard.
	var bank:=func(x,_z):return 2.-maxf(0.,x-Foundation.CELL.x)*.45
	check(not Foundation.yard_needs_terrace(area,bank),"A steep shoreline touching one end leaves the rest of the yard on grade")
	check(not Foundation.yard_needs_terrace(area,func(x,_z):return absf(x)*.25),"Opposite banks do not form one sustained hillside")
	var coast:=func(x,z):return .1+.025*x+.033*z
	check(not Foundation.yard_needs_terrace(area,coast),"A large coastal plot stays natural despite a drop over half a metre")
	check(Foundation.yard_needs_terrace(area,func(x,z):return .1+.22*x+.12*z),"A real slope can still need a terrace close to sea level")
	hill.slope=Vector2(tan(deg_to_rad(8.)),0.)
	var house:=hill.create_designed_building("house",0)
	hill.add_child(house)
	house.position.y=3.
	var design:=hill.placed_design(house,{})
	check(design.get("yard",[]).size()>=3,"Shallow fixture includes an outdoor yard")
	Foundation.fit(house,design,hill.display_height)
	check(house.has_node("HouseFoundation"),"Shallow yard does not remove the house's own foundation")
	check(not house.has_meta("terraced_yard"),"Shallow yard receives no retaining wall or raised cap")
	footings(hill)
	hill.conform_designed_yard(house)
	house.free()
	hill.slope=Vector2(.05,-.18)

## On a gentle slope every wall goes on in stone, flush with its face, until it is in the ground.
func footings(hill:Hillside)->void:
	hill.slope=Vector2(tan(deg_to_rad(6.)),.03)
	for age in 7:
		var plan:=preload("res://scripts/building_proportions.gd").fresh("house",age,1)
		if plan.is_empty():plan=preload("res://data/house_default_designs.json").data.house if age==0 else preload("res://scripts/house_period_styles.gd").get_plan("house@%d"%age)
		plan=plan.duplicate(true);plan.erase("yard");plan.erase("plot")
		var model:=hill.create_designed_building("house",age,plan)
		hill.add_child(model)
		model.position.y=3.
		Foundation.fit(model,plan,hill.display_height)
		var support:=model.get_node_or_null("HouseFoundation")
		check(support!=null and support.has_node("Heritage_Footing"),"House of age %d hangs over its lower side"%age)
		if support==null or not support.has_node("Heritage_Footing"):model.free();continue
		var level:=model.position.y;var reach:=0.;var open:=0
		var mesh:Mesh=support.get_node("Heritage_Footing").mesh
		for s in mesh.get_surface_count():
			if not mesh.surface_get_material(s).resource_name.get_slice("_",1) in Foundation.STONEWORK+["ashlar"]:continue
			for v:Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				check(v.y<level+.03,"Footing of age %d rises above the floor"%age)
				reach=maxf(reach,level-v.y)
				if v.y<level-.25 and v.y>hill.display_height(v.x,v.z)+.02:open+=1
		check(reach>.3,"Footing of age %d is too shallow: %.2f"%[age,reach])
		check(open<120,"Footing of age %d ends in the air (%d corners)"%[age,open])
		model.free()
	hill.slope=Vector2(tan(deg_to_rad(8.)),0.)

func check_preview(hill:Hillside)->void:
	var plan:=preload("res://scripts/building_proportions.gd").fresh("house",2)
	var model:=hill.create_designed_building("house",2,plan)
	hill.add_child(model)
	model.set_meta("preview_plan",plan)
	var yard:MeshInstance3D=model.find_child("WeatheredYard",true,false)
	var flat_mesh:=yard.mesh
	for grade in [Vector2(.05,.06),Vector2(.06,.05),Vector2(.22,-.13),Vector2(.05,.06)]:
		hill.slope=grade
		model.position=Vector3(0.,3.,0.)
		Foundation.fit(model,plan,hill.display_height)
		hill.conform_designed_yard(model)
		if grade.length()>.2:
			check(model.has_meta("terraced_yard") and yard.mesh==flat_mesh,"Mountain preview restores the original level deck")
			continue
		check(not model.has_meta("terraced_yard") and yard.mesh!=flat_mesh,"Coastal preview drapes the yard after moving off a hillside")
		check(model.has_node("HouseFoundation"),"House still has support on the grading change")
		var points:PackedVector3Array=yard.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vertex in points:
			var at:=hill.to_local(yard.to_global(vertex))
			check(absf(at.y-hill.display_height(at.x,at.z)-.025)<.001,"No hovering yard or accumulated preview offsets")
	model.free()
	hill.slope=Vector2(.05,-.18)

func _initialize():run.call_deferred()
func run()->void:
	var hill:=Hillside.new()
	root.add_child(hill)
	for age in range(7):
		for kind in ["house","hall","hunter"]:
			for rotation in [0.,PI,.64]:
				hill.foundation_surfaces.clear()
				var model:=hill.create_designed_building(kind,age)
				hill.add_child(model)
				model.position=Vector3(0,3,0)
				model.rotation.y=rotation
				var plan:=hill.placed_design(model,{})
				var label:="%s age=%d yaw=%.2f"%[kind,age,rotation]
				Foundation.fit(model,plan,hill.display_height)
				var support:MeshInstance3D=model.get_node_or_null("HouseFoundation")
				check(support!=null,"Missing support "+label)
				if support==null:
					model.free()
					continue
				hill.register_stair_surfaces(model)
				var surface:=support.mesh.surface_get_arrays(0)
				var skirt:PackedVector3Array=surface[Mesh.ARRAY_VERTEX]
				var normals:PackedVector3Array=surface[Mesh.ARRAY_NORMAL]
				for i in range(0,skirt.size(),6):
					var top:=skirt[i]
					var base:=skirt[i+5]
					if normals[i].y>.99:
						check(is_equal_approx(top.y,model.position.y+.009) and is_equal_approx(base.y,top.y) and is_equal_approx(top.distance_to(base),.12),"Stone coping follows the yard rim "+label)
						continue
					var ground:=hill.display_height(top.x,top.z)
					check(top.y>=ground and base.y<ground,"Exposed edge or buried floor "+label)
				var walk:Array=model.get_meta("foundation_walk")
				check(model.get_meta("terraced_yard",false) and walk[0][0].size()==plan.yard.size(),"Support follows the yard "+label)
				var nf:=1
				if walk.size()>nf:
					var steps:=support.get_node_or_null("Heritage_Footing") as MeshInstance3D
					check(steps!=null and range(steps.mesh.get_surface_count()).any(func(i):return steps.mesh.surface_get_material(i).resource_name.ends_with("ashlar")),"Even timber houses use stone exterior stairs "+label)
					check(is_equal_approx(walk[1][1],model.position.y),"Landing must be flush with the yard "+label)
					var axis:Vector2=walk[1][0][0].direction_to(walk[1][0][3])
					var flight:Vector2=walk[2][0][0].direction_to(walk[2][0][3])
					check(absf(axis.dot(flight))<.001,"The first descending tread turns 90 degrees "+label)
				if rotation==0. and kind=="house" and age==0:check(walk.size()>nf+1,"The downhill yard needs several steps")
				for i in range(nf,walk.size()):
					var tread:Array=walk[i]
					var mid:Vector2=(tread[0][0]+tread[0][2])*.5
					check(is_equal_approx(hill.step_support(mid.x,mid.y,tread[1]),maxf(tread[1],hill.display_height(mid.x,mid.y))),"Walk surface follows tread "+label)
					if i>nf and tread[1]<walk[i-1][1]:check(walk[i-1][1]-tread[1]<=.191,"Unsafe riser "+label)
				model.free()
	check_shallow_yard(hill)
	check_preview(hill)
	check_survey()
	check_terrace(hill)
	var bare_plan:Dictionary=preload("res://data/house_default_designs.json").data.house.duplicate(true)
	bare_plan.erase("yard")
	var bare:=hill.create_designed_building("house",0,bare_plan)
	hill.add_child(bare)
	bare.position.y=3.
	Foundation.fit(bare,bare_plan,hill.display_height)
	check(bare.has_node("HouseFoundation") and not bare.has_meta("terraced_yard") and bare.get_meta("foundation_walk",[]).size()>1,"A plan without a yard retains the house foundation and doorstep")
	bare.free()
	for age in 2:check_city(hill,age)
	var flat:=hill.create_designed_building("house",0)
	hill.add_child(flat)
	flat.position.y=3.
	Foundation.fit(flat,hill.placed_design(flat,{}),hill.display_height)
	check(not flat.has_node("HouseFoundation") and flat.position.y==3.,"No foundation mesh on flat ground or in a cached design")
	Model.clear_cache()
	hill.queue_free()
	print("HOUSE_FOUNDATION ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
