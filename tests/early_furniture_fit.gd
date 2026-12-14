extends SceneTree
## Inspect the actual Blender bounds on the stock editable layouts. Read-only:
## this test never rearranges user designs or changes a simulation obstacle.
const Model=preload("res://scripts/house_plan_model.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const Catalog=preload("res://data/house_editor_catalog.json")
var doors:=0
var pieces:=0
var plans:=0
var failures:=0

func problem(key:String,detail:String)->void:
	failures+=1
	push_error(key+" "+detail)

func crosses_opening(item:MeshInstance3D,opening:Dictionary,wall:Dictionary,model:Node3D)->bool:
	var centre:=Plan.point(opening.point)
	var half_width:=Plan.opening_width(opening,wall)*.4/Plan.PX_PER_M
	var right:=Vector3(wall.b.x-wall.a.x,0,wall.b.y-wall.a.y).normalized()
	var door:=Transform3D(Basis(right,Vector3.UP,right.cross(Vector3.UP)),model.local(centre))
	var relative:=door.affine_inverse()*item.transform
	# Keep the middle 80% of a door clear across a 25 cm deep threshold.
	var gap:=AABB(Vector3(-half_width,.14,-.125),Vector3(half_width*2,1.10,.25))
	if not gap.intersects(relative*item.get_aabb()):return false
	var triangles:PackedVector3Array=relative*item.mesh.get_faces()
	for i in range(0,triangles.size(),3):
		var face:=AABB(triangles[i],Vector3.ZERO).expand(triangles[i+1]).expand(triangles[i+2])
		if gap.intersects(face):return true
	return false

func inspect(key:String,design:Dictionary,model:Node3D)->void:
	var walls:=Plan.plan_geometry(design).walls as Array
	var spans:=[]
	var solids:=[]
	var entries:=[]
	for wall in walls:
		for span in Plan.split_wall(wall,design):
			if span.get("type","")!="door":spans.append(span)
	for opening in design.get("openings",[]):
		if opening.type!="door":continue
		var search:=Plan.nearest_wall(Plan.point(opening.point),walls,24)
		if search.is_empty():continue
		entries.append([opening,search.edge])
		doors+=1
	for item in model.get_children():
		if not item.has_meta("blender_furniture"):continue
		pieces+=1
		var name_key:=str(item.get_meta("blender_furniture"))
		for entry in entries:
			if crosses_opening(item,entry[0],entry[1],model):problem(key,name_key+" in doorway")
		var box:AABB=item.transform*item.get_aabb()
		if box.end.y<.14:continue # mats and low floor decorations
		var probe:=box.grow(-.016)
		for other in solids:
			var overlap:=probe.intersection(other[0])
			if overlap.size.x>.034 and overlap.size.y>.07 and overlap.size.z>.034:
				problem(key,name_key+" overlaps "+str(other[1]))
		solids.append([probe,name_key])
		# Compare the solid footprint with the wall centre line in plan units.
		# Allow a one-pixel tolerance at abutting edges and test on this floor only.
		var size:=Vector2(box.size.x,box.size.z)*Plan.PX_PER_M*.5-Vector2.ONE
		if size.x<=0 or size.y<=0:continue
		var centre:Vector2=Vector2(box.get_center().x,box.get_center().z)*Plan.PX_PER_M+model.origin
		for span in spans:
			var u:Vector2=(span.a-centre)/size
			var v:Vector2=(span.b-centre)/size
			var closest:=Plan.closest(Vector2.ZERO,u,v)
			if absf(closest.x)<1. and absf(closest.y)<1.:
				problem(key,name_key+" crosses wall")
				break

func _initialize()->void:
	for key:String in Catalog.data.catalog:
		if int(Catalog.data.catalog[key].get("era",0))>1:continue
		var design:=Period.get_plan(key)
		var model:=Model.new()
		model.rebuild(design,1)
		inspect(key,design,model)
		if model.has_node("SecondStorey") and design.get("upper") is Dictionary:
			var upper:Node3D=model.get_node("SecondStorey")
			if upper.has_method("local"):inspect(key+" upper",design.upper,upper)
		model.free()
		plans+=1
	if plans<72 or pieces<362 or doors<92:problem("Catalogue","missing layouts or furnishings")
	print("EARLY_FURNITURE plans=",plans," pieces=",pieces," openings=",doors," failures=",failures)
	Model.clear_cache()
	quit(1 if failures>0 else 0)
