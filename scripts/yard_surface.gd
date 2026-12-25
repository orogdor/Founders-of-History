extends RefCounted
## A common ground skin for editable, street-fitted and paved plots.
## The per-instance terrain pass in DetailView moves these samples vertically.

## Paving laid on the ground: the same stones, with grass and earth in their joints at the rim.
static func paving(source:StandardMaterial3D)->ShaderMaterial:
	if source.has_meta("yard_paving"):return source.get_meta("yard_paving")
	var finish:=ShaderMaterial.new()
	finish.shader=preload("res://scripts/yard_paving.gdshader")
	finish.set_shader_parameter("albedo_map",source.albedo_texture)
	finish.set_shader_parameter("normal_map",source.normal_texture)
	finish.set_shader_parameter("height_map",source.heightmap_texture)
	finish.set_shader_parameter("tint",source.albedo_color)
	finish.set_shader_parameter("by_place",source.uv1_triplanar)
	finish.set_shader_parameter("repeats",Vector2(source.uv1_scale.x,source.uv1_scale.z if source.uv1_triplanar else source.uv1_scale.y))
	finish.set_shader_parameter("offset",Vector2(source.uv1_offset.x,source.uv1_offset.y))
	finish.set_shader_parameter("rough",source.roughness)
	finish.set_shader_parameter("relief",source.normal_scale if source.normal_enabled else 0.)
	source.set_meta("yard_paving",finish)
	return finish

static func surface(outline:PackedVector2Array,paved:bool)->ArrayMesh:
	var triangles:=Geometry2D.triangulate_polygon(outline)
	if triangles.is_empty():return null
	var bounds:=Rect2(outline[0],Vector2.ZERO)
	for p in outline:bounds=bounds.expand(p)
	# Split longest edges down to a common spacing. Both sides of a
	# diagonal request exactly the same samples, including on a slope.
	var limit:=maxf(.91,maxf(bounds.size.x,bounds.size.y)/21.)
	var limit_squared:=limit*limit
	var pts:=outline.duplicate()
	var halves:Dictionary={}
	var stack:Array[Vector3i]=[]
	var indices:=PackedInt32Array()
	for i in range(0,triangles.size(),3):
		stack.append(Vector3i(triangles[i],triangles[i+1],triangles[i+2]))
	while not stack.is_empty():
		var tri:Vector3i=stack.pop_back()
		var a:=tri.x
		var b:=tri.y
		var c:=tri.z
		var ab:=pts[a].distance_squared_to(pts[b])
		var bc:=pts[b].distance_squared_to(pts[c])
		var ca:=pts[c].distance_squared_to(pts[a])
		if maxf(ab,maxf(bc,ca))<=limit_squared:
			indices.append(a)
			indices.append(b)
			indices.append(c)
			continue
		if bc>ab and bc>=ca:
			a=tri.y;b=tri.z;c=tri.x
		elif ca>ab:
			a=tri.z;b=tri.x;c=tri.y
		var edge:=Vector2i(mini(a,b),maxi(a,b))
		if not halves.has(edge):
			halves[edge]=pts.size()
			pts.append((pts[a]+pts[b])*.5)
		var mid:int=halves[edge]
		stack.append(Vector3i(a,mid,c))
		stack.append(Vector3i(mid,b,c))

	var colours:=PackedColorArray()
	var uv:=PackedVector2Array()
	var vertices:=PackedVector3Array()
	var strongest:=0
	var width:=minf(.53 if paved else 1.24,minf(bounds.size.x,bounds.size.y)*.27)
	for p in pts:
		# Only property lines weather away. A concave notch must remain
		# empty and internal triangulation must never leave visible seams.
		var nearest:=width*width
		for i in outline.size():
			nearest=minf(nearest,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,outline[i-1],outline[i])))
		var patches:=sin(p.x*1.23-p.y*.52)*cos(p.x*.51+p.y*.97)
		var pigment:=Color.WHITE if paved else Color("b69c7b").lerp(Color("907c61"),.5+.45*patches)
		# Feet keep the middle of a yard bare; grass creeps back along the walls and in the corners.
		var trodden:=smoothstep(.15,.95,sqrt(nearest)/width-.22+.42*patches)
		pigment.a=smoothstep(0.,width,sqrt(nearest))*(1. if paved else lerpf(.10,.90,trodden))
		if colours.is_empty() or pigment.a>colours[strongest].a:strongest=colours.size()
		colours.append(pigment)
		uv.append(p*(.81 if paved else .47))
		vertices.append(Vector3(p.x,.003,p.y))
	# Keep the editor's centre-to-rim sample convention.
	for data in [vertices,uv,colours]:
		data.reverse()
	var peak:=pts.size()-1-strongest
	for data in [vertices,uv,colours]:
		var swap=data[peak]
		data[peak]=data[0]
		data[0]=swap
	for i in indices.size():
		var offset:=pts.size()-1-indices[i]
		indices[i]=peak if offset==0 else 0 if offset==peak else offset
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	var normals:=PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_COLOR]=colours
	arrays[Mesh.ARRAY_INDEX]=indices
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result

# Scattered low plants, grit and tufts at the transition into the field.
# One close-range batch per yard. Sampling the outline keeps this bounded
# even on large titles and leaves the path to the gate untouched.
const Craft=preload("res://scripts/domestic_craft.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Garden=preload("res://scripts/domestic_garden.gd")

static func verge(outline:PackedVector2Array,design:Dictionary,floors:Array,origin:Vector2,variant:int,routes:Array)->MeshInstance3D:
	if design.get("pier") is Dictionary or design.get("upperLevel",false):return null
	var climate:=str(design.get("regionalArchitectureV1",{}).get("climate","temperate"))
	var dry:=climate=="dry"
	var angles:=Geometry2D.is_polygon_clockwise(outline)
	var kit:=Craft.new()
	var count:=0
	var blocked:Array[Vector2]=[]
	for opening in design.get("openings",[]):
		if opening.type=="door":blocked.append(Plan.point(opening.point))
	if design.get("lotGate") is Dictionary:blocked.append(Plan.point(design.lotGate))
	var seed_value:=hash([design.get("id",""),variant,design.get("lotOrigin",{})])
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var measure:=Plan.units_per_m(design)
	var size:=measure/Plan.PX_PER_M
	# Randomise the starting edge too, so no side is systematically bare.
	var start:=rng.randi_range(0,outline.size()-1)
	for i in outline.size():
		var j:=(start+i)%outline.size()
		var a:=outline[j]
		var b:=outline[j-1]
		var inside:=(a-b).normalized().orthogonal()*(1. if angles else -1.)
		var n:=clampi(floori(a.distance_to(b)/(size*1.63)),1,7)
		for k in n:
			if rng.randf()<.31:continue
			var p:=b.lerp(a,(k+rng.randf_range(.15,.85))/n)+inside*size*rng.randf_range(.22,.51)
			if not clear_of_edges(p,outline,.19*size):continue
			var point:=origin+p*Plan.PX_PER_M
			if blocked.any(func(pt):return point.distance_to(pt)<1.17*measure):continue
			if routes.any(func(r):return point.distance_to(Geometry2D.get_closest_point_to_segment(point,r.start,r.end))<.86*measure):continue
			if floors.any(func(poly):return not outside_room(point,poly,.19*measure)):continue
			var at:=Vector3(p.x,-.012,p.y)
			var tone:=Color("ba9b57") if dry else Color("82954a") if climate=="cold" else Color("687d33")
			if rng.randf()<(.66 if dry else .29):
				for t in 3:
					var v:=at+Vector3(rng.randf_range(-.09,.09),0.,rng.randf_range(-.08,.08))*size
					var r:=rng.randf_range(.032,.077)*size
					var top:=v+Vector3.UP*r
					var stone:=Color("ae9267") if dry else Color("81745c")
					for side in 5:
						var x:=Vector3(r*cos(TAU*side/5.),0.,r*sin(TAU*side/5.)*.74)
						var z:=Vector3(r*cos(TAU*(side+1)/5.),0.,r*sin(TAU*(side+1)/5.)*.74)
						kit.tri(v+x,v+z,top,stone.darkened(.045*side))
			else:
				for t in 9:
					var phi:=t*2.39996+rng.randf_range(-.16,.16)
					var axis:=Vector3(cos(phi),0.,sin(phi))
					var half:=axis.cross(Vector3.UP)*.018*size
					var root:=at+axis*.046*size
					var tip:=root+axis*rng.randf_range(.045,.126)*size+Vector3.UP*rng.randf_range(.105,.235)*size
					var elbow:=root.lerp(tip,.60)+Vector3.UP*.021*size
					var green:=tone.lightened(rng.randf_range(.0,.13))
					kit.face(root-half,root+half,elbow+half*.7,elbow-half*.7,green.darkened(.22))
					kit.tri(elbow-half*.7,elbow+half*.7,tip,green)
			count+=1
			if count>=12:break
		if count>=12:break
	if count==0:return null
	var fringe:=MeshInstance3D.new()
	fringe.name="YardVerge"
	fringe.mesh=kit.finish()
	fringe.mesh.surface_set_material(0,Garden.outdoor_material())
	fringe.visibility_range_end=16. if OS.has_feature("mobile") else 29.
	fringe.visibility_range_end_margin=3.
	fringe.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return fringe

static func clear_of_edges(p:Vector2,polygon:PackedVector2Array,margin:float)->bool:
	if not Geometry2D.is_point_in_polygon(p,polygon):return false
	return separated(p,polygon,margin)

static func outside_room(p:Vector2,polygon:PackedVector2Array,margin:float)->bool:
	return not Geometry2D.is_point_in_polygon(p,polygon) and separated(p,polygon,margin)

static func separated(p:Vector2,polygon:PackedVector2Array,margin:float)->bool:
	for i in polygon.size():
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,polygon[i-1],polygon[i]))<margin*margin:return false
	return true
