extends SceneTree
## No art change may move doors, change a saved plan or bleed into later periods.
const Detail=preload("res://scripts/detail_view.gd")
const Model=preload("res://scripts/house_plan_model.gd")
const Plans=preload("res://scripts/house_period_styles.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
const Collision=preload("res://scripts/house_plan_collision.gd")
const Kit=preload("res://scripts/early_house_kit.gd")
const Stages=preload("res://scripts/early_house_build.gd")
var checks:=0
var failures:=0
var view:=Detail.new()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		push_error(what)
		failures+=1

func validate(plan:Dictionary,age:int,variation:int)->void:
	var text:=JSON.stringify(plan)
	var walls:=Collision.walls(plan)
	var wrapper:=view.create_designed_building("house",age,plan,1,variation)
	check(Stages.supported(wrapper),"kit skipped "+str(plan.id))
	if not Stages.supported(wrapper):
		wrapper.free()
		return
	var model:=wrapper.get_child(0) as Node3D
	var previous:=model.transform
	var native:=wrapper.transform
	var total:=0
	var pieces:=0
	for part:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not part.get_meta("early_parts",false):continue
		pieces+=1
		check(part.get_aabb().size.is_finite() and part.mesh.get_surface_count()==1,"invalid piece")
		var arr:=part.mesh.surface_get_arrays(0)
		total+=part.mesh.surface_get_array_index_len(0)/3
		check(arr[Mesh.ARRAY_VERTEX].size()==arr[Mesh.ARRAY_TEX_UV].size(),"lost UV")
		if part.name=="EarlyThatch":check(part.get_meta("house_roof",false),"roof visibility")
	check(pieces>=2 and pieces<=5,"draw groups "+str(pieces))
	var data:=Stages.prepare(wrapper,plan)
	check(data.frame!=null,"missing frame")
	var job:={"progress":0.0}
	view.construction_models=[{"model":wrapper,"duration":100.0,"building":job,"early":data,"base_scale":wrapper.scale.y}]
	for pair in [[0,0],[19.9,0],[20,1],[54.9,1],[55,2],[84.9,2],[85,3],[100,3],[40,1],[0,0]]:
		job.progress=pair[0]
		view.update_building_animations(1.0)
		check(data.stage==pair[1],"threshold "+str(pair))
		check(data.frame.visible==(pair[1]==1),"frame stage "+str(pair))
		check(model.transform==previous and wrapper.transform==native,"height changed")
		for c in model.get_children():
			if c.has_meta("house_roof") and c.get_meta("house_roof"):
				check(c.visible==(pair[1]>=2),"roof too early")
			if c.name.begins_with("Item_"):check(c.visible==(pair[1]==3),"furnishings too early")
	Stages.update(data,1.0)
	var twin:=view.create_designed_building("house",age,plan,1,variation)
	check(twin.find_child("TemporaryFrame",true,false)==null,"frame leaked into cached house")
	check(JSON.stringify(plan)==text and Collision.walls(plan)==walls,"modified plan or collision")
	view.construction_models.clear()
	wrapper.free()
	twin.free()
	print(plan.id," ",plan.get("siteShape","base")," ",plan.get("wallStyle")," extra_triangles=",total," kit_batches=",pieces)

func verify_city(age:int)->void:
	var city_view:=Detail.new()
	root.add_child(city_view)
	var site:={"type":"house","x":0.0,"z":0.0,"hp":100,"ready":false,"progress":40.0,"buildTimeV1757":100.0}
	var city:={"economy":{"buildings":[site]}}
	city_view.heights=[1.0,1.0,1.0,1.0]
	city_view.sync_buildings(city,age)
	check(city_view.construction_models.size()==1,"missing city job")
	if city_view.construction_models.size()==1:
		var job:Dictionary=city_view.construction_models[0]
		check(job.early.get("stage",-1)==1,"city did not restore its frame")
		check(is_instance_valid(job.early.get("frame")),"city frame missing from default plan")
		site.progress=75.0
		city_view.update_building_animations(.1)
		check(job.early.get("stage",-1)==2,"city roof missing")
		site.ready=true
		site.progress=100.0
		city_view.sync_buildings(city,age)
		check(city_view.construction_models.is_empty(),"finished city job retained")
		var home:=city_view.building_root.get_node_or_null("Building_0")
		check(home!=null and Stages.supported(home) and not home.find_child("TemporaryFrame",true,false),"completed model")
	city_view.free()

func _initialize()->void:
	# The shells of the later periods and of --classic-houses; the houses up to
	# the Middle Ages have their own test, heritage_houses.gd.
	preload("res://scripts/heritage_types.gd").active=false
	run.call_deferred()

func run()->void:
	for age in 2:verify_city(age)
	Kit.init_sources()
	check(Kit.sources.size()==23,"Blender library incomplete")
	for id in ["house","house@1"]:
		var age:=Plans.age_of(id)
		validate(Plans.get_plan(id),age,1)
		for shape in 3:
			for finish in 4:
				validate(Sites.design(id,shape,finish),age,shape+finish)
	var old:=Plans.get_plan("house").duplicate(true)
	old.rooms[0].r=146
	old.openings[0].point={"x":626,"y":310}
	validate(old,0,6)
	var regular:=view.create_designed_building("house",2)
	check(not Stages.supported(regular),"Iron Age was affected")
	regular.free()
	view.free()
	Model.clear_cache()
	print("EARLY_HOUSES checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
