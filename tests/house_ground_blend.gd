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
## Earth runs out level with the land and lies higher against the wall, except in a doorway.
func earth(mesh:ArrayMesh,model:Node3D,plan:Dictionary,b)->void:
	var lowest:=INF;var highest:=-INF
	var arrays:=mesh.surface_get_arrays(0)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var feet:Array=b.feet(model,plan)
	for p in points:lowest=minf(lowest,p.y);highest=maxf(highest,p.y)
	check(absf(lowest-3.026)<.001,"Earth does not follow the land")
	check(highest>3.10 and highest<3.40,"Earth against the wall is %.2f m high"%(highest-3.))
	for f:Dictionary in feet:
		var axis:Vector2=f.a.direction_to(f.b)
		for gap:Vector2 in f.gaps:
			for p in points:
				var q:Vector2=Vector2(p.x,p.z)-f.a
				if q.dot(axis)>gap.x+.05 and q.dot(axis)<gap.y-.05 and q.dot(f.out)>f.face and q.dot(f.out)<f.face+.5:check(p.y<3.05,"Earth lies in a doorway")
	for up:Vector3 in arrays[Mesh.ARRAY_NORMAL]:
		if not up.is_finite() or up.y<-.001:check(false,"Earth has a broken normal");break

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
		check(total(b)>20 and b.earths.size()==1,"Era %d house stands on a bare lawn"%era)
		earth(b.earths[0],model,plan,b)
		var again=Blend.new(land,era)
		again.add(model,home,plan)
		check(again.cells==b.cells and again.earths==b.earths,"Plants change when another building is raised")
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
