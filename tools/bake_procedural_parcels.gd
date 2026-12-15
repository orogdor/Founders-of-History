extends SceneTree
## Regenerate after changing generated building art, shell geometry or fits:
## godot --headless --path . -s res://tools/bake_procedural_parcels.gd
const Parcels=preload("res://scripts/urban_building_parcels.gd")
const RECIPES:="res://tools/procedural_parcel_recipes.json"
const OUTPUT:="res://data/procedural_parcel_bounds.json"
func _initialize()->void:
	var rows:Variant=JSON.parse_string(FileAccess.get_file_as_string(RECIPES))
	if not rows is Array or rows.is_empty():
		push_error("Missing parcel atlas recipes")
		quit(1)
		return
	var bounds:Dictionary={}
	var plain_yards:Dictionary={}
	var ambiguous:Dictionary={}
	for row:Array in rows:
		var kind:String=row[0]
		var age:int=row[1]
		var inland:bool=row[2]
		var plan:Dictionary=row[3]
		var id:=Parcels.View.building_design_id(kind,age,plan)
		var signature:=Parcels.geometry_signature(kind,age,id,inland,plan)
		if bounds.has(signature):continue
		var rect:=Parcels.measure_design(kind,age,plan,inland)
		if not rect.has_area():
			push_error("No measurable geometry for %s / %d"%[kind,age])
			quit(2)
			return
		bounds[signature]=[rect.position.x,rect.position.y,rect.size.x,rect.size.y]
		var yard:=Parcels.plain_yard_signature(kind,age,id,inland,plan)
		if yard.is_empty() or ambiguous.has(yard):continue
		if plain_yards.has(yard) and plain_yards[yard]!=bounds[signature]:
			plain_yards.erase(yard)
			ambiguous[yard]=true
		else:plain_yards[yard]=bounds[signature]

	var file:=FileAccess.open(OUTPUT,FileAccess.WRITE)
	if file==null:quit(3);return
	file.store_line(JSON.stringify({"version":Parcels.ATLAS_VERSION,"bounds":bounds,"plainStoneYards":plain_yards},"",true,true))
	print("PROCEDURAL_PARCEL_ATLAS ",bounds.size()," stone yard profiles=",plain_yards.size()," rejected=",ambiguous.size())
	Parcels.View.HousePlanModel.clear_cache()
	quit()
