extends SceneTree
## Test buildable period models through the native city detail-view factory.
const View=preload("res://scripts/detail_view.gd")
const Rules=preload("res://data/build_rules.json")
const Economy=preload("res://data/economy.json")
const Parcels=preload("res://scripts/urban_building_parcels.gd")
const Navigation=preload("res://scripts/local_navigation.gd")
const Fort=preload("res://scripts/fortification_profile.gd")
const TERRAIN_SITES=["bridge","field","dock","pasture","vegetable_garden","dye_garden"]

var failures:=0

func check(ok:bool,message:String)->void:
	if ok:return
	failures+=1
	push_error(message)

func _initialize()->void:
	var view:=View.new()
	var dry_land:=func(_x,_z):return true
	for age:int in [1,2]:
		var count:=0
		for kind:String in Economy.data.buildings:
			if int(Rules.data.age.get(kind,0))>age:continue
			count+=1
			var label:="%s (age %d)"%[kind,age]
			var id:=View.designer_id(kind,age)
			var custom_venue:=kind in ["story_circle","theater"]
			if not custom_venue:
				check(View.Period.age_of(id)==age,label+" is missing its period plan")
			var model:=view.create_designed_building(kind,age)
			check(model!=null,label+" is missing from the detail view")
			if model==null:continue
			var bounds:=Parcels.mesh_bounds(model)
			if custom_venue:
				var art=preload("res://scripts/culture_venues.gd")
				check(model.has_node("PerformanceVenueAge"+str(art.visual_age(kind,age))),label+" is missing its authored performance venue")
			model.free()
			if kind in Fort.TYPES or kind in TERRAIN_SITES:continue
			check(bounds.size.length_squared()>.001,label+" cannot be seen in the detail view")
			var depot:Dictionary={"type":"hall","x":0.,"z":30.,"ready":true,"hp":350.}
			var workplace:Dictionary={"type":kind,"x":0.,"z":0.,"ready":true,"hp":350.,
				"buildingRotationV228":0.,"houseDesignV354":View.Period.get_plan(id)}
			var walk:=Navigation.new(-50,-45,101,91,dry_land)
			walk.rebuild([depot,workplace],[])
			var from:Variant=walk.nearest(Navigation.door(depot))
			var to:Variant=walk.nearest(Navigation.door(workplace))
			check(from!=null and to!=null and walk.reachable(from,to),label+" does not connect to the city walk network")
		check(count==(48 if age==1 else 63),"Unexpected number of buildable types in age %d: %d"%[age,count])
	for id:String in ["warehouse","tannery@2","dye_garden@2","indoor_tannery"]:
		var plan:Dictionary=preload("res://scripts/building_proportions.gd").fresh("tannery",2) if id=="indoor_tannery" else View.Period.get_plan(id)
		var edit_model:=View.HousePlanModel.from_design(plan,0,false)
		var city_model:=View.HousePlanModel.from_design(plan,0,true)
		if id=="tannery@2":
			# The original plan has six outdoor tubs on independent terrain anchors.
			var outdoor:=city_model.get_children().filter(func(n):return n.has_meta("yard_anchor") and n.get_meta("blender_furniture","")=="tanningVat")
			check(outdoor.size()==6,"Outdoor tanning vats lost individual terrain anchors")
		else:
			check(city_model.find_child("PeriodBatch_historic_fitting*",true,false)!=null,id+" does not batch repeated fittings")
			if id=="indoor_tannery":
				check(city_model.get_children().any(func(n):return n.get_meta("batched_tanning_vats",0)==12),"Expected twelve indoor tanning vats in one mesh")
		check(city_model.find_children("*","MeshInstance3D",true,false).size()<=edit_model.find_children("*","MeshInstance3D",true,false).size(),id+" fittings are not compacted")
		var original_box:=Parcels.mesh_bounds(edit_model)
		var city_box:=Parcels.mesh_bounds(city_model)
		check(original_box.grow(.12).encloses(city_box) and city_box.grow(.12).encloses(original_box),id+" compacted fittings change the model footprint")
		edit_model.free()
		city_model.free()
	view.free()
	View.HousePlanModel.clear_cache()
	if failures==0:print("HISTORICAL_WORLD_MODELS_OK 111 buildable age/type pairs")
	quit(0 if failures==0 else 1)
