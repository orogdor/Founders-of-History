extends SceneTree
## Validate rendered surfaces at all four steps, then go through real detail
## view save/reload and incremental construction. No GPU or capture required.
const Detail=preload("res://scripts/detail_view.gd")
const Plans=preload("res://scripts/house_period_styles.gd")
const Model=preload("res://scripts/house_plan_model.gd")
const Build=preload("res://scripts/early_house_build.gd")
const Cat=preload("res://data/house_editor_catalog.json")
const Rules=preload("res://data/build_rules.json")
const Fort=preload("res://scripts/fortification_profile.gd")
const World=preload("res://scripts/world_city_layout.gd")
var failures:=0
var checks:=0
var plans:=0
var jobs:=0
var unique:Dictionary={}
var view:=Detail.new()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func signature(base:Node3D)->Array:
	var result:=[];var children:=base.find_children("*","MeshInstance3D",true,false)
	if base is MeshInstance3D:children.append(base)
	for node:MeshInstance3D in children:
		if node.mesh==null or not node.is_visible_in_tree() or node.name=="TownOverview":continue
		if node.has_meta("blender_furniture"):unique[node.get_meta("blender_furniture")]=true
		var m:=node.mesh
		var bounds:=m.get_aabb()
		check(node.global_transform.is_finite() and bounds.is_finite() and bounds.size.length_squared()>.0000001,"invalid geometry "+node.name)
		if m is ArrayMesh:result.append([node.name,m.get_surface_count(),m.surface_get_array_index_len(0),bounds])
		else:result.append([node.name,bounds])
	return result

func art(id:String,v:int,custom:=false)->void:
	var age:=Plans.age_of(id)
	var plan:=Plans.get_plan(id).duplicate(true)
	var kind:=id.get_slice("@",0)
	var snapshot:=JSON.stringify(plan)
	var node:=view.create_designed_building(kind,age,plan if custom else {},1,v)
	check(node!=null and Build.supported(node),id+" missing "+str(custom))
	if node==null:return
	if not Build.supported(node):node.free();return
	root.add_child(node)
	if id=="mason":
		var blocks:=node.find_child("Item_bronzeBlocks",true,false) as MeshInstance3D
		check(blocks!=null and blocks.mesh.get_meta("blender_town","")=="CutBlocks",id+" missing stonework")
	if kind in ["quarry","claypit"] or id=="mason@1":
		var id_bank:=("Wild" if age==0 else "Cut")+("Clay" if kind=="claypit" else "Stone")
		var bank:=node.find_child(id_bank,true,false) as MeshInstance3D
		check(bank!=null and bank.material_override is ShaderMaterial,id+" missing exposed material")
		if bank!=null:
			check(bank.has_node("TownOverview") and bank.visibility_range_end==bank.get_node("TownOverview").visibility_range_begin,id+" mismatched distance transition")
	var initial:=signature(node)
	var tx:=node.transform
	var state:=Build.prepare(node,plan)
	var previous:=[]
	var phases:=[]
	for pc in [.12,.4,.7,.95]:
		Build.update(state,pc)
		if pc<.85:
			for item in node.find_children("*","MeshInstance3D",true,false):
				if not item.has_meta("blender_furniture"):continue
				var key:=str(item.get_meta("blender_furniture"))
				if key in ["well","kiln","oven"]:continue
				check(not item.is_visible_in_tree(),id+" premature "+key)
		var stage:=signature(node)
		check(stage!=previous and not stage.is_empty(),"%s step %d unchanged (%d visible, custom %s)"%[id,state.stage,stage.size(),custom])
		previous=stage
		phases.append(stage)
		check(node.transform==tx,id+" scaled by progress")
	check(previous==initial,id+" completion differs from ready model")
	for index in [2,0,1,3]:
		Build.update(state,[.0,.2,.55,.85][index])
		check(state.stage==index and signature(node)==phases[index],id+" wrong boundary "+str(index))
	check(snapshot==JSON.stringify(plan),id+" overwrote save")
	node.free()
	plans+=1

func active_site(kind:String,age:int)->void:
	var city_view:=Detail.new()
	root.add_child(city_view)
	var site:={"type":kind,"x":1.0,"z":1.0,"hp":100,"ready":false,"progress":37.0,"buildTimeV1757":100.0,"buildingRotationV228":.47}
	if kind=="watchtower" and age==0:site.woodFortTierV1757=3
	if kind=="field":site.merge({"width":14.,"depth":11.})
	var city:Dictionary=JSON.parse_string(JSON.stringify({"economy":{"buildings":[site]}}))
	site=city.economy.buildings[0]
	city_view.heights=[1.,1.,1.,1.]
	if kind=="hall":
		city_view.person=Node3D.new()
		city_view.add_child(city_view.person)
		city_view.place_hall(1.,1.,age)
	city_view.sync_buildings(city,age)
	var name_key:="%s @%d"%[kind,age]
	check(city_view.construction_models.size()==1,name_key+" missing job")
	if city_view.construction_models.size()==1:
		var job:Dictionary=city_view.construction_models[0]
		var start:Transform3D=job.model.transform
		check(job.early.get("stage",-1)==1,name_key+" missing stage on load")
		for i in [0,1,2,3]:
			site.progress=[.0,41.,71.,89.][i]
			city_view.update_building_animations(.1)
			check(job.model.transform==start and job.early.get("stage",-1)==i,name_key+" incorrect job progress "+str(i))
		site.ready=true
		site.progress=100.
		city_view.sync_buildings(city,age)
		check(city_view.construction_models.is_empty(),name_key+" finished but still tracked")
		if kind=="hall":check(not city_view.hall_model.has_node("Hall/TemporaryFrame") and city_view.hall_model.find_child("TemporaryFrame",true,false)==null,"hall frame remained")
		jobs+=1
	city_view.free()

func map_stages()->void:
	for age in 2:
		for kind in ["house","watchtower","palisade","well","dock","story_circle","hall","stonewall","gatehouse"]:
			if int(Rules.data.age.get(kind,0))>age:continue
			var b:={"type":kind,"x":1.,"z":1.,"team":0,"hp":100,"ready":false,"buildTimeV1757":100.,"fortificationEra":age}
			if kind=="watchtower" and age==0:b.woodFortTierV1757=3
			var before:=""
			var previous:=0
			for i in 4:
				b.progress=[10.,35.,70.,91.][i]
				var stamp:=World.stamp([b],age)
				check(stamp!=before,"stale map stamp "+kind)
				before=stamp
				var town:=World.build([b],Vector3.ZERO,func(_at):return 0.,Vector2i.ZERO,age)
				check(town.get_child_count()>0,kind+" missing on map")
				if town.get_child_count()>0:
					var multi:MultiMesh=town.get_child(0).multimesh
					check(multi.mesh!=null and multi.mesh.get_instance_id()!=previous,kind+" unchanged on map "+str(i))
					previous=multi.mesh.get_instance_id()
					if i<3 or kind=="dock" or kind in Fort.TYPES:check(multi.mesh.has_meta("blender_town"),kind+" missing Blender map step")
				town.free()

func _initialize()->void:
	run.call_deferred()

func run()->void:
	for id:String in Cat.data.catalog:
		if int(Cat.data.catalog[id].get("era",0))>1:continue
		art(id,plans%8)
		art(id,(plans+3)%8,true)
	check(plans==144,"catalogue incomplete")
	for age in 2:
		for kind:String in Rules.data.age:
			if int(Rules.data.age[kind])>age:continue
			active_site(kind,age)
			await process_frame
	map_stages()
	check(jobs==71,"gameplay coverage %d"%jobs)
	view.free()
	Model.clear_cache()
	print("EARLY_TOWN plans=%d jobs=%d furniture_used=%d checks=%d failures=%d"%[plans,jobs,unique.size(),checks,failures])
	quit(1 if failures>0 else 0)
