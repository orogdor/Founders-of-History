extends SceneTree
## Where one material of a house ends and the next begins: stone and plaster, wattle and daub,
## stone and timber. The strips have to close without a gap and the stones to stay in their wall.
const Walls=preload("res://scripts/heritage_walls.gd")
const Mesh_=preload("res://scripts/heritage_mesh.gd")
const Materials=preload("res://scripts/heritage_materials.gd")
const Stones=preload("res://scripts/heritage_stones.gd")
const Types=preload("res://scripts/heritage_types.gd")
const View=preload("res://scripts/detail_view.gd")
const Prop=preload("res://scripts/building_proportions.gd")
const Fittings=preload("res://scripts/heritage_fittings.gd")
var failures:=0
var checks:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if ok:return
	failures+=1
	if failures<30:push_error(message)

func _initialize()->void:run.call_deferred()

func run()->void:
	outlines()
	sections()
	for kind:String in Walls.KINDS:
		for age in 4:seams(kind,age)
	houses()
	later()
	fittings()
	print("WALL_TRANSITIONS checks=",checks," failures=",failures);quit(1 if failures else 0)

## Stones cut out of the coverings lie where the coverings show them.
func outlines()->void:
	for name:String in Stones.CROWN:
		var image:Image=load("res://assets/heritage/%s_surface.webp"%name).get_image()
		if image.is_compressed():image.decompress()
		var size:=image.get_width()
		var list:=Stones.of(name)
		check(list.size()>=15,"%s has lost its stones"%name)
		var on:=0
		for s:Stones.Stone in list:
			check(s.v.size()==s.uv.size() and s.i.size()==s.mirrored.size(),"Broken outline in %s"%name)
			check(s.box.size.x<.8 and s.box.size.y<.45 and s.box.has_point(Vector2.ZERO),"A stone of %s is %s"%[name,s.box])
			for i in s.i:check(i<s.v.size(),"A stone of %s misses a corner"%name)
			var p:=(s.at/Stones.TILE).posmod(1.)*size
			if image.get_pixel(mini(int(p.x),size-1),mini(int(p.y),size-1)).r>.12:on+=1
			# Clockwise as seen from the open air.
			var normal:=(s.v[s.i[1]]-s.v[s.i[0]]).cross(s.v[s.i[2]]-s.v[s.i[0]])
			check(normal.z<=.000001,"A stone of %s is inside out"%name)
		check(on>=list.size()-2,"Stones of %s lie in the joints"%name)

## The shader closes the border exactly where the strip ends.
func sections()->void:
	for kind:String in Walls.SECTIONS:
		var rows:Array=Walls.SECTIONS[kind]
		for i in range(1,rows.size()):check(rows[i][0]>rows[i-1][0],"Section %s runs backwards"%kind)
		var seam:Array=Materials.SEAMS["bed" if kind=="sill" else kind]
		check(absf(seam[0]-rows[0][0])<.001,"Section %s and its border begin apart"%kind)
		if kind not in ["bed","sill","cove"]:check(absf(seam[1]-rows[-1][0])<.001,"Section %s and its border end apart"%kind)
	var tint:=Color8(201,17,250)
	var packed:=int(Mesh_.packed(tint))
	check(Color8(packed>>16,(packed>>8)&255,packed&255).is_equal_approx(tint),"A tint does not survive the way to the shader")

func wall(kind:String,age:int)->Array:
	var m:=Mesh_.new()
	var walls:=Walls.new(m)
	walls.age=age
	var w:=Walls.Wall.new()
	w.a=Vector2(-3.1,2.);w.b=Vector2(3.4,2.);w.out=Vector2(0.,1.);w.kind=kind;w.top=2.7
	var half:float=Walls.KINDS[kind].thick*.5
	w.ends=[half,-half,half,-half]
	w.openings=[{"from":1.,"to":2.1,"sill":0.,"head":2.05,"type":"door","style":"plank"},{"from":3.6,"to":4.4,"sill":1.05,"head":1.8,"type":"window","style":"shutter","shutters":false}]
	walls.build(w)
	return [m,w]

func seams(kind:String,age:int)->void:
	var k:Dictionary=Walls.KINDS[kind]
	var made:=wall(kind,age)
	var m:Mesh_=made[0];var w:Walls.Wall=made[1]
	var label:="%s of age %d"%[kind,age]
	var strips:=0
	for group:String in m.batches:
		for mat:String in m.batches[group]:
			var b:Mesh_.Batch=m.batches[group][mat]
			var seam:=mat.begins_with("seam:")
			check(b.v.size()==b.n.size() and b.v.size()==b.uv.size() and b.v.size()==b.c.size() and b.t.size()==b.v.size()*4,"%s: arrays of %s differ"%[label,mat])
			check(b.uv2.size()==(b.v.size() if seam else 0),"%s: %s does not know its border"%[label,mat])
			for i in b.i:
				if i>=b.v.size():check(false,"%s: %s misses a corner"%[label,mat]);break
			if group in ["walls","footing"] and seam and not mat.contains(":cove:") and not mat.contains(":patch:"):strips+=1
			if group=="stones":
				var high:=-INF
				for v in b.v:
					high=maxf(high,v.y)
					var s:=v.x-w.a.x
					check(s>-w.ends[0]-.05 and s<w.length()+w.ends[2]+.05,"%s: a stone stands out of the corner"%label)
					check(not (s>1.02 and s<2.08),"%s: a stone lies in the doorway"%label)
				check(high<float(k.socle)+.25,"%s: a stone sits %.2f m up in the wall"%[label,high])
	var due:=int(k.has("socle"))+int(k.has("skirt"))
	check(strips>=due,"%s ends in a ruled line"%label)
	check(m.batches.has("stones")==k.has("socle"),"%s: stones of the footing are only painted"%label)
	if k.has("socle"):closed(m,w,k,label)

## Going up the face there is always something in front of the middle of the wall.
func closed(m:Mesh_,w:Walls.Wall,k:Dictionary,label:String)->void:
	var spans:=[]
	for group:String in ["footing","walls","frame"]:
		if not m.batches.has(group):continue
		for mat:String in m.batches[group]:
			var b:Mesh_.Batch=m.batches[group][mat]
			for i in range(0,b.v.size(),3):
				var p:=[b.v[i],b.v[i+1],b.v[i+2]]
				# Faces that cross the line x = 2.6 on the outer side of the wall, clear of its openings.
				var low:=INF;var high:=-INF
				for j in 3:
					var c:Vector3=p[j];var d:Vector3=p[(j+1)%3]
					if minf(c.z,d.z)<w.a.y+.001 or (c.x-2.6)*(d.x-2.6)>0.:continue
					var t:=(2.6-c.x)/(d.x-c.x) if absf(d.x-c.x)>.00001 else 0.
					low=minf(low,lerpf(c.y,d.y,t));high=maxf(high,lerpf(c.y,d.y,t))
				if high>low:spans.append(Vector2(low,high))
	spans.sort_custom(func(a,b):return a.x<b.x)
	var top:=.001
	for s:Vector2 in spans:
		if s.x>top+.004:break
		top=maxf(top,s.y)
	check(top>2.4,"%s: a gap in the wall at %.3f m"%[label,top])

## The faces of two footings meet in one edge at a corner.
func corners(feet:Array,label:String)->void:
	for f:Dictionary in feet:
		var axis:Vector2=f.a.direction_to(f.b)
		for g:Dictionary in feet:
			if is_same(f,g) or absf(f.out.dot(g.out))>.9999 or absf(f.face-g.face)>.0005 or f.b.distance_to(g.a)>.001:continue
			var p:Vector2=f.b+axis*float(f.mitre.y)*f.face+f.out*f.face
			var q:Vector2=g.a-g.a.direction_to(g.b)*float(g.mitre.x)*g.face+g.out*g.face
			check(p.distance_to(q)<.004,"%s: a corner of the footing gapes by %.3f m"%[label,p.distance_to(q)])

## After the Middle Ages the walls come from the older builder and stand on the same masonry.
func later()->void:
	var view:=View.new()
	for age in range(4,7):
		for type:String in ["house","barracks","bakery","hall","farm"]:
			for variant in (3 if type=="house" else 1):
				var plan:=Prop.fresh(type,age,variant)
				if plan.is_empty():continue
				var label:="%s %d/%d"%[type,age,variant]
				var model:=view.create_designed_building(type,age,plan,1,variant)
				var raw:=model.get_child(0)
				if plan.get("build","wall")=="open":model.free();continue
				var feet:Array=raw.get_meta("wall_feet",[])
				check(feet.size()>=4,"%s has no footing"%label)
				corners(feet,label)
				var parts:={}
				for node:Node in raw.get_children():
					if node.has_meta("heritage"):parts[node.get_meta("heritage")]=node
				for need:String in ["footing","stones"]:
					check(parts.has(need),"%s has no %s"%[label,need])
					if parts.has(need):check(parts[need].has_meta("wall_sculpt") and parts[need].get_aabb().end.y>.24 and parts[need].get_aabb().position.y<.02,"%s: %s from %.2f to %.2f m"%[label,need,parts[need].get_aabb().position.y,parts[need].get_aabb().end.y])
				var court:=raw.get_node_or_null("CourtyardPaving") as MeshInstance3D
				if court!=null:
					var laid:=court.mesh.surface_get_material(0) as ShaderMaterial
					check(laid!=null and laid.get_shader_parameter("albedo_map")!=null and laid.get_shader_parameter("normal_map")!=null,"%s: paving without a surface"%label)
				model.free()
	view.free()

## Whole houses keep the places of their walls for the earth and the footing on a slope.
func houses()->void:
	var view:=View.new()
	for age in range(1,4):
		for variant in 4:
			var plan:=Prop.fresh("house",age,variant)
			if plan.is_empty():continue
			var model:=view.create_designed_building("house",age,plan,1,variant)
			var raw:=model.get_child(0)
			var feet:Array=raw.get_meta("wall_feet",[])
			check(feet.size()>=4,"House %d/%d has no feet"%[age,variant])
			corners(feet,"House %d/%d"%[age,variant])
			for f:Dictionary in feet:
				check(f.out.is_normalized() and f.face>.04 and f.face<.5 and f.mitre.is_finite(),"House %d/%d: a wall without a face"%[age,variant])
				check(ResourceLoader.exists("res://assets/heritage/%s.webp"%f.base),"House %d/%d stands on nothing"%[age,variant])
			var stones:=0
			for node:Node in raw.get_children():
				if not node.has_meta("heritage") or node.get_meta("heritage")!="stones":continue
				check(node.visibility_range_end>20. and node.visibility_range_end<60.,"Modelled stones are drawn too far away")
				check(node.has_meta("wall_sculpt"),"Modelled stones widen the plot")
				for s in node.mesh.get_surface_count():stones+=node.mesh.surface_get_array_index_len(s)/3
			check(stones<60000,"House %d/%d carries %d triangles of stones"%[age,variant,stones])
			model.free()
	view.free()

## A loose stone is cut from the middle of a stone, never across a joint.
func fittings()->void:
	for kind:String in Fittings.BARE:
		var name:String=Fittings.PARTS[kind][0]
		var uv:PackedVector2Array=Fittings.mesh(kind).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var box:=Rect2(uv[0],Vector2.ZERO)
		for p in uv:box=box.expand(p)
		check(maxf(box.size.x,box.size.y)*Stones.TILE<.30,"Stone %s shows %.2f m of its covering"%[kind,maxf(box.size.x,box.size.y)*Stones.TILE])
