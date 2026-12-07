extends SceneTree
## Rebuild stock building footprints after changing meshes or model fits.
## godot --headless --path . -s tools/bake_parcel_bounds.gd
const Parcels=preload("res://scripts/urban_building_parcels.gd")
const Economy=preload("res://data/economy.json")

func _initialize()->void:
	var bounds:Dictionary={}
	var view:=Parcels.View.new()
	for kind:String in Economy.data.buildings:
		if kind in Parcels.Profile.TYPES or kind in ["bridge","field","road","dock"]:continue
		for age in 7:
			if int(view.BUILD_RULES.data.age.get(kind,0))>age:continue
			var id:=view.building_design_id(kind,age,{})
			if id.is_empty() or bounds.has(id):continue
			var model:=view.create_designed_building(kind,age)
			if model==null:continue
			var box:=Parcels.mesh_bounds(model)
			model.free()
			if box.has_volume():bounds[id]=[box.position.x,box.position.z,box.size.x,box.size.z]
	view.free()
	Parcels.View.HousePlanModel.clear_cache()
	var output:=FileAccess.open("res://data/stock_parcel_bounds.json",FileAccess.WRITE)
	if output==null:
		quit(1)
		return
	output.store_line(JSON.stringify(bounds,"",true,true))
	print("Stock building footprints: ",bounds.size())
	quit()
