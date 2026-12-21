extends SceneTree
const Parcels=preload("res://scripts/urban_building_parcels.gd")
const RECIPES:="res://tools/procedural_parcel_recipes.json"
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)
func _initialize()->void:
	var rows:Variant=JSON.parse_string(FileAccess.get_file_as_string(RECIPES))
	if not rows is Array or rows.is_empty():
		push_error("Missing parcel atlas recipes")
		quit(1)
		return
	var covered:Dictionary={}
	var old_us:=0
	var fast_us:=0
	var shell_us:=0
	var old_calls:=0
	for row:Array in rows:
		var kind:String=row[0]
		var age:int=row[1]
		var inland:bool=row[2]
		var plan:Dictionary=row[3]
		var id:=Parcels.View.building_design_id(kind,age,plan)
		var signature:=Parcels.geometry_signature(kind,age,id,inland,plan)
		if covered.has(signature):continue
		covered[signature]=true
		check(not Parcels.atlas_rectangle(signature).is_empty(),"Exact recipe missing from atlas: "+signature)
		Parcels.model_bounds.clear()
		Parcels.View.HousePlanModel.clear_cache()
		var building:Dictionary={"type":kind,"houseDesignV354":plan,"inlandCoast":inland,"x":17.4,"z":-21.7,"hp":100,"buildingRotationV228":.49}
		var started:=Time.get_ticks_usec()
		var fast:=Parcels.local_bounds(building,age)
		fast_us+=Time.get_ticks_usec()-started
		check(Parcels.View.HousePlanModel.model_cache.is_empty(),"Known blueprint needlessly constructed a procedural model")
		started=Time.get_ticks_usec()
		var exact:=Parcels.measure_design(kind,age,plan,inland)
		old_us+=Time.get_ticks_usec()-started
		started=Time.get_ticks_usec()
		var shell:=Parcels.measure_design(kind,age,plan,inland,true)
		shell_us+=Time.get_ticks_usec()-started
		check(shell.position.distance_to(exact.position)<.001 and shell.size.distance_to(exact.size)<.001,
			"Geometry-only shell differs from the full model: %s %d %s"%[kind,age,signature])
		old_calls+=1
		check(fast.position.distance_to(exact.position)<.001 and fast.size.distance_to(exact.size)<.001,
			"Atlas differs from fitted render geometry, rebake exact plan: %s %d %s"%[kind,age,signature])
		# A stock model needs no saved measurement, its size is in the stock table.
		var stock:bool=plan.is_empty() and not inland and Parcels.STOCK.data.has(id)
		check(stock or building.get("parcelMeasurement",{}).get("signature")==signature,"Save/reload should use the existing exact signature: "+kind)
	check(covered.size()==Parcels.ATLAS.data.bounds.size(),"Every baked recipe must be verified, no orphaned signatures")
	test_unseen(rows)
	test_plain_yard(rows)
	print("PROCEDURAL_PARCEL_ATLAS_CHECKS ",checks," failures=",failures," variants=",old_calls," model_us=",old_us," shell_us=",shell_us," atlas_us=",fast_us)
	Parcels.model_bounds.clear()
	Parcels.View.HousePlanModel.clear_cache()
	quit(0 if failures==0 else 1)

func test_unseen(rows:Array)->void:
	for row:Array in rows:
		if row[0]!="house" or row[3].get("rooms",[]).is_empty():continue
		var age:int=row[1]
		var plan:Dictionary=row[3].duplicate(true)
		plan.roofHeight=float(plan.get("roofHeight",100))+19.375
		var id:=Parcels.View.building_design_id("house",age,plan)
		var signature:=Parcels.geometry_signature("house",age,id,false,plan)
		check(Parcels.atlas_rectangle(signature).is_empty(),"An edited plan must not inherit another plan's footprint")
		Parcels.model_bounds.clear()
		var site:Dictionary={"type":"house","houseDesignV354":plan,"x":-14.,"z":50.,"hp":140,"buildingRotationV228":.78,"shellScale":[1.2,1.0,1.14]}
		var fallback:=Parcels.local_bounds(site,age)
		var raw:=Parcels.measure_design("house",age,plan,false)
		var scale:=Vector2(1.2,1.14)
		check(fallback.is_equal_approx(Rect2(raw.position*scale,raw.size*scale)),"Edited and scaled blueprint must use the exact original path")
		site.erase("parcelMeasurement")
		var translated:=site.duplicate()
		translated.x+=225.
		translated.z-=195.
		Parcels.spatial_index([translated],age,[site])
		check(site.get("parcelMeasurement",{}).get("signature")==signature,
			"An exact translated survey must remember the measurement on the original building")
		var title:=Parcels.record(site,age)
		var sites:Array[Dictionary]=[title]
		var crossing:=site.duplicate()
		crossing.x+=.1
		check(not Parcels.available(crossing,age,sites),"A new structure cannot overlap an edited existing house")
		crossing.x+=120.
		check(Parcels.available(crossing,age,sites),"An edited house must not block a distant parcel")
		return
	check(false,"Test data must contain at least one editable house")


func test_plain_yard(rows:Array)->void:
	var tested:Dictionary={}
	for row:Array in rows:
		var plan:Dictionary=row[3]
		var yard_key:=Parcels.plain_yard_signature(row[0],row[1],str(plan.get("id","")),row[2],plan)
		if yard_key.is_empty() or tested.has(yard_key) or Parcels.atlas_rectangle("",yard_key).is_empty():continue
		tested[yard_key]=true
		var altered:=plan.duplicate(true)
		altered.yard=[{"x":50.,"y":44.},{"x":1060.,"y":80.},{"x":1023.,"y":910.},{"x":75.,"y":890.}]
		altered.lotGate={"x":555.,"y":890.}
		altered.lotArea=258.2
		altered.yardSetting="village"
		var altered_signature:=Parcels.geometry_signature("house",0,"house",false,altered)
		check(Parcels.atlas_rectangle(altered_signature).is_empty(),"Edited yard variant should be a new complete recipe")
		check(Parcels.plain_yard_signature("house",0,"house",false,altered)==yard_key,"An unrelated open yard must not invalidate the shell dimensions")
		Parcels.model_bounds.clear()
		Parcels.View.HousePlanModel.clear_cache()
		var result:=Parcels.local_bounds({"type":"house","houseDesignV354":altered},0)
		check(Parcels.View.HousePlanModel.model_cache.is_empty(),"A recognised shell should not create yard and roof meshes")
		var reference:=Parcels.measure_design("house",0,altered,false)
		check(result.position.distance_to(reference.position)<.001 and result.size.distance_to(reference.size)<.001,
			"Yard equivalence must agree with the full model under a new yard geometry")
		if tested.size()>=8:break
	check(not tested.is_empty(),"At least one known shell should generalise to a new open yard")
