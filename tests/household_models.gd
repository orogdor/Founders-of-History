extends SceneTree
## Check the imported resources, not just the recipes that produced them.
const Models=preload("res://scripts/household_models.gd")
const Catalog=preload("res://data/house_editor_catalog.json")
const Model=preload("res://scripts/house_plan_model.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const Detail=preload("res://scripts/detail_view.gd")
const Preview=preload("res://scripts/house_plan_preview.gd")
var failures:=0
var checks:=0
var levels:=0
var models:Dictionary={}

func check(ok:bool,reason:String) -> void:
	checks+=1
	if not ok:
		push_error(reason)
		failures+=1

func validate_mesh(kind:String,key:String,mesh:Mesh) -> void:
	var box:=mesh.get_aabb()
	var dims:Array=Catalog.data.itemSizes[kind]
	check(box.position.is_finite() and box.end.is_finite() and box.size.y>0.0,key+" bounds")
	check(box.position.y>=-.002 and box.position.y<.05,key+" floor")
	check(maxf(absf(box.position.x),absf(box.end.x))*146.0<=dims[0],key+" width")
	check(maxf(absf(box.position.z),absf(box.end.z))*146.0<=dims[1],key+" depth")
	check(mesh.get_surface_count()==1,key+" must draw in one surface")
	var data:=mesh.surface_get_arrays(0)
	var count:int=data[Mesh.ARRAY_VERTEX].size()
	check(data[Mesh.ARRAY_COLOR].size()==count and data[Mesh.ARRAY_TEX_UV].size()==count,key+" patina and UVs")
	var valid:=true
	for uv:Vector2 in data[Mesh.ARRAY_TEX_UV]:
		var tile:=uv*8.0
		var cell:=tile-tile.floor()
		if not uv.is_finite() or tile.x<0 or tile.y<0 or tile.x>=8 or tile.y>=8 or minf(cell.x,cell.y)<.019 or maxf(cell.x,cell.y)>.981:
			valid=false
			break
	check(valid,key+" UVs stay inside the swatch gutters")
	var raw:=RenderingServer.mesh_get_surface(mesh.get_rid(),0)
	var previous:int=data[Mesh.ARRAY_INDEX].size()
	var distances:Array=raw.get("lods",[])
	if previous>1200:
		check(not distances.is_empty(),key+" missing distance level")
	for item:Dictionary in distances:
		levels+=1
		var bytes:PackedByteArray=item.index_data
		var stride:=4 if count>65536 else 2
		var elements:=bytes.size()/stride
		check(elements>0 and elements%3==0 and elements<previous,key+" triangle reduction")
		previous=elements
		var max_index:=0
		for i in range(0,bytes.size(),stride):
			max_index=maxi(max_index,bytes.decode_u16(i) if stride==2 else bytes.decode_u32(i))
		check(max_index<count,key+" distance level out of bounds")

func resources() -> void:
	var unique:Dictionary={}
	for group:Array in Models.LIBRARIES.values():
		for kind:String in group:
			check(not unique.has(kind),"Duplicate library entry for "+kind)
			unique[kind]=true
			check(Catalog.data.itemSizes.has(kind),kind+" placement dimensions")
			for age in 7:
				var key:=Models.model_key(kind,age)
				var item:=Models.create(kind,age,age)
				check(item!=null,key+" missing")
				if not item:continue
				check(item.material_override==Models.surface(age%3),key+" shared palette")
				if not models.has(key):
					validate_mesh(kind,key,item.mesh)
					check(ResourceLoader.exists("res://assets/house_designer/web_cards/"+Models.card_key(kind,age)+".png"),key+" missing editor card")
					models[key]=item.mesh
				check(models[key]==item.mesh,key+" mesh must be shared")
				item.free()
	check(Models.meshes.size()==models.size(),"Unmerged or unreachable distance models")
	check(Models.finishes.size()==3,"Unbounded palette cache")
	check(Models.create("tower",3,0)==null,"Unrelated plans retain their own models")
	check(Models.model_key("hearthStove",4)!=Models.model_key("hearthStove",5),"Stove period change")

func integration() -> void:
	var detail:=Detail.new()
	var preview:=Preview.new()
	root.add_child(preview)
	for age in 7:
		var stock:=detail.create_designed_building("house",age)
		var stock_bed:=stock.find_child("Item_norseSleepingBench" if age==3 else "Item_bed",true,false) as MeshInstance3D
		check(stock_bed!=null and stock_bed.material_override is ShaderMaterial,"Furnished default house, age %d"%age)
		stock.free()
		var plan:=Period.get_plan("house" if age==0 else "house@"+str(age)).duplicate(true)
		plan.erase("upper")
		plan.erase("stairs")
		var point:Dictionary=plan.items[0].point
		plan.items=[{"type":"bed","point":point,"turnAround":true}]
		var saved:=JSON.stringify(plan)
		var loaded:Dictionary=JSON.parse_string(saved)
		var shell:=Model.from_design(loaded,2,true)
		var bed:=shell.get_node_or_null("Item_bed") as MeshInstance3D
		check(bed!=null and bed.mesh==models.get(Models.model_key("bed",age)),"Saved bed for age %d"%age)
		if bed:
			check(bed.basis.z.z<-.999,"Turned bed orientation")
		check(not shell.has_node("FurnitureShade"),"No editor effects on map")
		shell.free()
		preview.show_design(plan)
		check(JSON.stringify(plan)==saved,"Viewing furniture changed the plan")
		check(preview.start_walking(),"Enter house")
		check(preview.window_light.visible,"Interior light")
		preview.set_roof_visible(false)
		check(not preview.window_light.visible,"Cutaway light")
		preview.stop_walking()
		preview.set_roof_visible(true)
		check(not preview.window_light.visible,"Exterior light")
	preview.free()
	detail.free()
	Model.clear_cache()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	resources()
	integration()
	print("HOUSEHOLD_MODELS models=",models.size()," distance levels=",levels," checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
