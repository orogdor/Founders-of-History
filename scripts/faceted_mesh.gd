extends RefCounted
## Small painted solids for scenery and animals. Bake all parts into one surface.
var surface:=SurfaceTool.new()
var sides:=8
var count:=0

func _init(detail:=true)->void:
	sides=9 if detail else 5
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func triangle(a:Vector3,b:Vector3,c:Vector3,color:Color)->void:
	var cross:=(c-a).cross(b-a)
	if cross.length_squared()<1e-14:return
	var normal:=cross.normalized()
	surface.set_normal(normal)
	surface.set_color(color.srgb_to_linear())
	for point in [a,b,c]:surface.add_vertex(point)
	count+=1

func band(a:PackedVector3Array,b:PackedVector3Array,color:Color)->void:
	for i in a.size():
		var j:=(i+1)%a.size()
		var tint:=color.lightened(.025*float(i%3))
		triangle(a[i],a[j],b[i],tint)
		triangle(b[i],a[j],b[j],tint)

func ring(center:Vector3,u:Vector3,v:Vector3,n:int,phase:=0.)->PackedVector3Array:
	var result:=PackedVector3Array()
	for i in n:
		var t:=phase+TAU*i/n
		result.append(center+cos(t)*u+sin(t)*v)
	return result

func beam(a:Vector3,b:Vector3,r:float,end:float,color:Color,n:=6)->void:
	var w:=(b-a).normalized()
	var u:=(Vector3.RIGHT if absf(w.x)<.8 else Vector3.FORWARD).cross(w).normalized()
	var v:=u.cross(w)
	var bottom:=ring(a,u*r,v*r,n)
	var top:=ring(b,u*end,v*end,n)
	band(bottom,top,color)
	for i in n:
		var j:=(i+1)%n
		triangle(a,bottom[j],bottom[i],color.darkened(.17))
		triangle(b,top[i],top[j],color.lightened(.08))

func oval(center:Vector3,r:Vector3,color:Color,lean:=0.)->void:
	var basis:=Basis(Vector3.BACK,lean)
	var last:=PackedVector3Array()
	var steps:=6 if sides>5 else 4
	for j in steps+1:
		var t:=PI*(float(j)/steps-.5)
		var points:=ring(center+basis.y*r.y*sin(t),basis.x*r.x*cos(t),basis.z*r.z*cos(t),sides)
		if j>0:band(last,points,color.darkened(.19*(1.-float(j)/steps)))
		last=points

func bake()->ArrayMesh:
	var mesh:=surface.commit()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.91
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,mat)
	return mesh
