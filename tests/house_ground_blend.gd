extends SceneTree
## Plants and bare earth at the foot of a house: present, clear of the door, kept on a rebuild.
const View=preload("res://scripts/detail_view.gd")
const Blend=preload("res://scripts/house_ground_blend.gd")
const Prop=preload("res://scripts/building_proportions.gd")
const Period=preload("res://scripts/house_period_styles.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	if not ok:failures+=1;push_error(message)
class Land extends Node3D:
	var ground_cover:Node
	func display_height(_x:float,_z:float)->float:return 3.
func total(b)->int:
	var n:=0
	for cell in b.cells:
		for kind in b.cells[cell]:n+=b.cells[cell][kind].size()/16
	return n
func _initialize()->void:
	var view:=View.new();var land:=Land.new()
	for era in 4:
		var plan:=Prop.fresh("house",era,0)
		if plan.is_empty():plan=Period.get_plan(Period.designer_id("house",era))
		var model:=view.create_designed_building("house",era,plan,1,0)
		var home:={"x":10.,"z":-6.,"type":"house","ready":true}
		model.position=Vector3(10.,3.,-6.)
		var b=Blend.new(land,era)
		b.add(model,home,plan)
		check(total(b)>20 and not b.soil_at.is_empty(),"Era %d house stands on a bare lawn"%era)
		check(absf(b.soil_at[0].y-3.026)<.001,"Earth does not follow the land")
		var again=Blend.new(land,era)
		again.add(model,home,plan)
		check(again.cells==b.cells and again.soil_at==b.soil_at,"Plants change when another building is raised")
		again.add(model,home.merged({"ready":false},true),plan)
		check(total(again)==total(b),"A building site already has plants")
		var walls:Array=b.lines(model,plan)
		for w:Array in walls:check(absf(Vector2(w[2]).length()-1.)<.01 and Vector2(w[2]).is_finite(),"A wall has no outside")
		b.install(land)
		model.free()
	check(land.get_child_count()>8,"Nothing is planted")
	for node in land.get_children():check(node.name.begins_with("HouseEarth") or node is MeshInstance3D or node.visibility_range_end>0.,"%s is drawn at any distance"%node.name)
	land.free();view.free()
	print("HOUSE_GROUND_BLEND failures=",failures);quit(1 if failures else 0)
