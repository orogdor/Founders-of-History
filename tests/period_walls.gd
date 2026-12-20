extends SceneTree
## Seven metre samples from the previous production meshes (including all
## their surfaces, without detached access stairs or marine footings).
const Models=preload("res://scripts/fortification_models.gd")
const Town=preload("res://scripts/town_parts.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const Art=preload("res://scripts/period_walls.gd")
const NEAR=[[2744,2744,2888],[2744,2744,2888,6024,8652],
	[2133,2287,2766,1604,1864],[2133,2287,2766,1936,2316],
	[2133,2287,2766,388,388],[2133,2287,2766,388,388],[2133,2287,2766,412,412]]
const MAP=[[664,664,704],[664,664,704,588,588],[832,986,1176,228,228],
	[832,986,1176,228,228],[832,986,1176,196,196],[832,986,1176,196,196],[832,986,1176,340,340]]
var checks:=0
var failures:=0
var seen:Dictionary={}

func check(condition:bool,what:String)->void:
	checks+=1
	if not condition:
		push_error(what)
		failures+=1

func validate_geometry(mesh:ArrayMesh,id:String,y:float)->void:
	if seen.has(id):return
	seen[id]=true
	var data:=mesh.surface_get_arrays(0)
	var positions:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var cuts:PackedVector2Array=mesh.get_meta("phases")
	var good:bool=normals.size()==positions.size() and data[Mesh.ARRAY_COLOR].size()==positions.size()
	for n in normals:
		if not n.is_finite() or n.length_squared()<.96:good=false
	for p in positions:
		if not p.is_finite():good=false
	check(good,id+" finite geometry, normals and paint")
	var previous:=Vector2.ZERO
	for cut in cuts:
		check(cut.x>previous.x and cut.y>previous.y and int(cut.y)%3==0,id+" four nonempty stages")
		previous=cut
	check(previous==Vector2(positions.size(),indices.size()),id+" complete final stage")
	# The inner face must stay open to the landing, while the central
	# walking lane needs solid support on both sides of the plank joints.
	var blocked:=false
	var rests:=[false,false,false]
	for i in range(0,indices.size(),3):
		var a:=positions[indices[i]]
		var b:=positions[indices[i+1]]
		var c:=positions[indices[i+2]]
		if maxf(a.y,maxf(b.y,c.y))<y-.21:continue
		if Geometry3D.segment_intersects_triangle(Vector3(2.65,y+.17,1.65),Vector3(2.65,y+.17,0),a,b,c)!=null:
			blocked=true
		if y==0. or minf(a.y,minf(b.y,c.y))>y+.05:continue
		for j in 3:
			if rests[j]:continue
			var x:float=[-2.85,.18,2.63][j]
			if Geometry3D.segment_intersects_triangle(Vector3(x,y+.05,.18),Vector3(x,y-.2,.18),a,b,c)!=null:
				rests[j]=true
	check(not blocked,id+" street stair meets the clear inner side")
	check(y==0. or not rests.has(false),id+" continuous walk at simulation height")

func _initialize()->void:
	for age in 7:
		for i in NEAR[age].size():
			var kind:="palisade" if i<3 else "stonewall" if i==3 else "reinforced_wall"
			var b:={"x":0.,"z":0.,"type":kind,"woodFortTierV1757":i+1 if i<3 else 1,
				"fortificationEra":age,"fortificationFinish":1,"palisadeSpanV167":7.,"hp":300.,"ready":true}
			var obj:=Models.create(b,6)
			var part:MeshInstance3D=obj.get_child(0)
			var proxy:MeshInstance3D=part.get_node("TownOverview")
			var id:String=part.mesh.get_meta("blender_town")
			check(id==Art.design(kind,age,b.woodFortTierV1757),id+" keeps saved construction age")
			check(part.visibility_range_end==proxy.visibility_range_begin and part.visibility_range_end>0.,id+" continuous LOD")
			check(part.visibility_range_end_margin==0. and proxy.visibility_range_begin_margin==0. and proxy.custom_aabb==part.mesh.get_aabb(),id+" no blind zone when opening the city")
			var n:int=part.mesh.surface_get_array_index_len(0)/3
			var m:int=proxy.mesh.surface_get_array_index_len(0)/3
			print("WALL ",age," ",kind," ",id," ",NEAR[age][i]," -> ",n," overview ",MAP[age][i]," -> ",m)
			check(n>=5*NEAR[age][i] and n<60000,id+" fivefold near detail in budget")
			check(m<=MAP[age][i],id+" overview within previous triangle budget")
			var map:=Models.create(b,6,[],false)
			check(map.get_child(0).mesh==proxy.mesh,id+" overview shared with world map")
			for node in [part,proxy]:
				check(node.mesh.get_surface_count()==1,id+" single surface")
				validate_geometry(node.mesh,node.mesh.resource_name,Profile.floor_height(b))
			var original:Mesh=part.mesh
			var prev:=0
			for phase in 4:
				Town.change(obj,phase)
				var amount:int=part.mesh.surface_get_array_index_len(0)
				check(amount>prev and proxy.mesh.surface_get_array_index_len(0)>0,id+" step "+str(phase))
				prev=amount
			check(part.mesh==original,id+" restored after construction")
			obj.free()
			map.free()
	for length:float in [1.71,3.8,7.5,12.,19.2]:
		var form:=Models.create({"type":"stonewall","palisadeSpanV167":length,"x":0,"z":0},3)
		var total:=0.
		for child in form.get_children():
			total+=child.scale.x*7.
			check(child.scale.y==1. and child.scale.z==1.,"Curtain elevation and depth stay fixed")
		check(is_equal_approx(total,length),"Module length fits clipped interval")
		form.free()
	check(seen.size()==42,"All 21 designs at both LODs")
	print("PERIOD WALLS ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
