extends RefCounted
## Turns the coarse rock blanks into weathered stone: rounded arrises, chips
## and shallow pits. The outline and the foot of each blank stay in place.
static var grain:FastNoiseLite

static func carve(source:ArrayMesh,rounds:=2,chisel:=.085)->ArrayMesh:
	if source==null or source.get_surface_count()!=1:return source
	if grain==null:
		grain=FastNoiseLite.new()
		grain.noise_type=FastNoiseLite.TYPE_SIMPLEX
		grain.fractal_octaves=3
		grain.frequency=1.
	var a:=source.surface_get_arrays(0)
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var c:PackedColorArray=a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] is PackedColorArray else PackedColorArray()
	var raw:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array(range(v.size()))
	if c.size()!=v.size():
		c.resize(v.size());c.fill(Color.WHITE)
	# One corner for all faces that meet there.
	var points:=PackedVector3Array();var tones:=PackedColorArray();var known:={}
	var ix:=PackedInt32Array()
	for i in raw:
		var key:=Vector3i((v[i]*2048.).round())
		if not known.has(key):
			known[key]=points.size();points.append(v[i]);tones.append(c[i])
		ix.append(known[key])
	var size:=source.get_aabb().size
	var reach:=minf(size.x,minf(size.y*1.4,size.z))
	for step in rounds:
		var middle:={}
		var next:=PackedInt32Array()
		for t in range(0,ix.size(),3):
			var m:=[0,0,0]
			for k in 3:
				var p:=ix[t+k];var q:=ix[t+(k+1)%3]
				var key:=Vector2i(mini(p,q),maxi(p,q))
				if not middle.has(key):
					middle[key]=points.size()
					points.append((points[p]+points[q])*.5)
					tones.append(tones[p].lerp(tones[q],.5))
				m[k]=middle[key]
			next.append_array([ix[t],m[0],m[2],m[0],ix[t+1],m[1],m[2],m[1],ix[t+2],m[0],m[1],m[2]])
		ix=next
		# Weather the arrises: draw every corner towards its neighbours.
		var sum:=PackedVector3Array();var count:=PackedInt32Array()
		sum.resize(points.size());count.resize(points.size())
		for t in range(0,ix.size(),3):
			for k in 3:
				sum[ix[t+k]]+=points[ix[t+(k+1)%3]]+points[ix[t+(k+2)%3]]
				count[ix[t+k]]+=2
		var normals:=normals_of(points,ix)
		for i in points.size():
			if count[i]==0:continue
			var soft:=points[i].lerp(sum[i]/count[i],.17 if step==0 else .12)
			var f:=(1.9 if step==0 else 5.2)/maxf(.35,reach)
			var knock:=grain.get_noise_3dv(soft*f+Vector3.ONE*step*7.)
			# Ridged noise breaks chips from the edges, not bumps onto them.
			points[i]=soft+normals[i]*reach*chisel*(1. if step==0 else .42)*(knock-absf(knock)*.55)
			tones[i]=tones[i]*(1.+.16*knock)
	var smooth:=normals_of(points,ix)
	var out:=SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	out.set_material(source.surface_get_material(0))
	for t in range(0,ix.size(),3):
		var flat:=(points[ix[t+2]]-points[ix[t]]).cross(points[ix[t+1]]-points[ix[t]]).normalized()
		for k in 3:
			var i:=ix[t+k]
			out.set_color(tones[i])
			out.set_normal(smooth[i].lerp(flat,.38).normalized())
			out.add_vertex(points[i])
	return out.commit()

static func normals_of(points:PackedVector3Array,ix:PackedInt32Array)->PackedVector3Array:
	var n:=PackedVector3Array()
	n.resize(points.size())
	for t in range(0,ix.size(),3):
		var f:=(points[ix[t+2]]-points[ix[t]]).cross(points[ix[t+1]]-points[ix[t]])
		for k in 3:n[ix[t+k]]+=f
	for i in n.size():n[i]=n[i].normalized()
	return n
