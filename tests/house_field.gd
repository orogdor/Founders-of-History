extends SceneTree
const Model=preload("res://scripts/house_plan_model.gd")
const Defaults=preload("res://data/house_default_designs.json")
const Detail=preload("res://scripts/detail_view.gd")
class SlopedDetail:
 extends Detail
 func display_height(x:float,z:float)->float:return 3.0+absf(x)*.06+z*.07

func _initialize() -> void:run_test.call_deferred()

func run_test() -> void:
 var model=Model.new();root.add_child(model)
 var design:Dictionary=Defaults.data.field.duplicate(true);model.rebuild(design)
 assert(model.find_child("FieldSoil",true,false) is MeshInstance3D)
 assert(model.find_child("FieldPlants",true,false) is MeshInstance3D)
 assert(model.find_child("FieldEars",true,false) is MeshInstance3D)
 assert(model.find_child("FieldBorder",true,false) is MeshInstance3D)
 assert(model.find_child("FieldFurrows",true,false) is MeshInstance3D)
 design.field.crop="fallow";design.field.edge="rail";model.rebuild(design)
 assert(model.find_child("FieldSoil",true,false) is MeshInstance3D)
 assert(model.find_child("FieldPlants",true,false)==null)
 assert(model.find_child("FieldRail",true,false) is MeshInstance3D)
 assert(model.get_children().filter(func(child):return child.get_meta("field_rail",false)).size()==5,"Long field rail must leave an entrance")
 design.field.edge="stones";model.rebuild(design)
 assert(model.find_child("FieldStone",true,false) is MeshInstance3D)
 design.field.crop="beans";model.rebuild(design)
 assert(model.find_child("FieldPlants",true,false) is MeshInstance3D and model.find_child("FieldEars",true,false)==null)
 var detail=Detail.new();var game_model=detail.create_designed_building("field",0,design)
 assert(game_model!=null and game_model.find_child("FieldPlants",true,false)!=null,"Game detail must use the custom field model")
 game_model.free();detail.free()
 var view:=SlopedDetail.new()
 root.add_child(view)
 var field:=view.create_designed_building("field",2,design)
 var copy:=view.create_designed_building("field",2,design)
 for instance:Node3D in [field,copy]:
  view.add_child(instance)
  instance.position=Vector3(8,view.display_height(8,4),4)
  instance.rotation.y=.72
  view.fit_field(instance,48.,32.)
 var soil:MeshInstance3D=field.find_child("FieldSoil",true,false)
 var flat:Mesh=soil.mesh
 var soil_base:float=soil.to_global(Vector3(0,flat.get_aabb().end.y,0)).y-field.position.y
 var furrows:MeshInstance3D=field.find_child("FieldFurrows",true,false)
 var plants:MeshInstance3D=field.find_child("FieldPlants",true,false)
 var stone:MeshInstance3D=field.find_child("FieldStone",true,false)
 var originals:Dictionary={}
 for node:MeshInstance3D in [furrows,plants,stone]:
  originals[node]=node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][0]
 view.conform_field(field)
 assert(copy.find_child("FieldSoil",true,false).mesh==flat,"Another field must keep its shared model until fitted")
 assert(soil.mesh.surface_get_array_len(0)>24,"The whole soil patch must be split along the relief")
 for vertex:Vector3 in soil.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
  var at:=soil.to_global(vertex)
  assert(absf(at.y-view.display_height(at.x,at.z)-soil_base-Detail.FieldTerrain.LIFT)<.001)
 for node:MeshInstance3D in originals:
  var original_height:=node.to_global(originals[node]).y-field.position.y
  var point:=node.to_global(node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][0])
  assert(absf(point.y-view.display_height(point.x,point.z)-original_height-Detail.FieldTerrain.LIFT)<.001,"Raised field details keep their relative height above the slope")
 view.conform_field(copy,false)
 assert(copy.find_child("FieldSoil",true,false).mesh==soil.mesh,"Unchanged fields reuse their fitted ground mesh")
 assert(not copy.find_child("FieldPlants",true,false).visible,"Unfinished fields show bare furrows")
 view.queue_free()
 Model.clear_cache()
 print("HOUSE_FIELD_OK");model.queue_free();quit()
