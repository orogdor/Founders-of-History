extends RefCounted
## Collects the shell of one house in metres and commits it as a few nodes.
## Corners run counter-clockwise when the face is seen from outside.
const Materials=preload("res://scripts/heritage_materials.gd")
const Fittings=preload("res://scripts/heritage_fittings.gd")

class Batch:
	var v:=PackedVector3Array()
	var n:=PackedVector3Array()
	var t:=PackedFloat32Array()
	var uv:=PackedVector2Array()
	var c:=PackedColorArray()

var batches:Dictionary={}
var group:="walls"
## Position offset and turn applied to everything that follows.
var pose:=Transform3D.IDENTITY

## Instances of the modelled fittings: kind -> [[pose, colour], ...]
var near:Dictionary={}

func place(kind:String,at:Transform3D,color:=Color.WHITE)->void:
	if not near.has(kind):near[kind]=[]
	near[kind].append([pose*at,color])

## Pose of a part on a surface: x runs along, z points out of it.
static func seat(at:Vector3,out:Vector3,up:=Vector3.UP,size:=Vector3.ONE,roll:=0.)->Transform3D:
	var z:=out.normalized()
	var y:=(up-z*up.dot(z)).normalized()
	var x:=y.cross(z)
	var basis:=Basis(x,y,z)
	if roll!=0.:basis=basis.rotated(z,roll)
	return Transform3D(basis*Basis.from_scale(size),at)

func batch(mat:String)->Batch:
	if not batches.has(group):batches[group]={}
	var store:Dictionary=batches[group]
	if not store.has(mat):store[mat]=Batch.new()
	return store[mat]

func face(points:PackedVector3Array,uvs:PackedVector2Array,mat:String,color:=Color.WHITE,normals:=PackedVector3Array(),shades:=PackedColorArray())->void:
	var b:=batch(mat)
	var scale:float=Materials.density(mat)
	var p:=PackedVector3Array()
	for q in points:p.append(pose*q)
	# Alpha tells the surface shader whether rain and snow reach this face.
	var open:=0. if group=="ceiling" else 1.
	for i in range(1,p.size()-1):
		var e1:=p[i]-p[0]
		var e2:=p[i+1]-p[0]
		var flat:=e1.cross(e2)
		if flat.length_squared()<1e-12:continue
		flat=flat.normalized()
		var d1:=uvs[i]-uvs[0]
		var d2:=uvs[i+1]-uvs[0]
		var det:=d1.x*d2.y-d2.x*d1.y
		var along:Vector3=(e1*d2.y-e2*d1.y)/det if absf(det)>1e-9 else e1
		var up:Vector3=(e1*d2.x-e2*d1.x)/det if absf(det)>1e-9 else Vector3.UP
		for k:int in [0,i+1,i]:
			var normal:=(pose.basis*normals[k]).normalized() if normals.size()>0 else flat
			var tangent:=(along-normal*along.dot(normal)).normalized()
			b.v.append(p[k])
			b.n.append(normal)
			b.uv.append(uvs[k]*scale)
			var tone:=shades[k] if shades.size()>0 else color
			tone.a=open
			b.c.append(tone)
			b.t.append_array([tangent.x,tangent.y,tangent.z,1. if normal.cross(tangent).dot(up)>0. else -1.])

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,mat:String,color:=Color.WHITE,uv_from:=Vector2.ZERO,shades:=PackedColorArray())->void:
	var w:=a.distance_to(b)
	var h:=a.distance_to(d)
	var skew:=(d-a).dot((b-a).normalized())
	h=sqrt(maxf(0.,h*h-skew*skew))
	var top:=(c-a).dot((b-a).normalized())
	face(PackedVector3Array([a,b,c,d]),PackedVector2Array([uv_from,uv_from+Vector2(w,0),uv_from+Vector2(top,-h),uv_from+Vector2(skew,-h)]),mat,color,PackedVector3Array(),shades)

## A squared timber or stone between two points. `side` is the direction of
## its width; the depth follows from the axis. Grain runs along the piece.
func beam(a:Vector3,b:Vector3,side:Vector3,width:float,depth:float,mat:="timber",color:=Color.WHITE,ends:=true)->void:
	var axis:=(b-a)
	var length:=axis.length()
	if length<.01:return
	axis/=length
	side=(side-axis*side.dot(axis)).normalized()*width*.5
	var out:=axis.cross(side).normalized()*depth*.5
	var ring:=[side+out,-side+out,-side-out,side-out]
	var shift:=Vector2(absf(a.x*3.1+a.z*5.7+a.y),absf(a.y*2.3+b.x+b.z*1.7))
	for i in 4:
		var p:Vector3=ring[i]
		var q:Vector3=ring[(i+1)%4]
		var w:=width if i%2==0 else depth
		face(PackedVector3Array([a+p,a+q,b+q,b+p]),PackedVector2Array([shift,shift+Vector2(0,w),shift+Vector2(length,w),shift+Vector2(length,0)]),mat,color)
	if ends:
		face(PackedVector3Array([a+ring[3],a+ring[2],a+ring[1],a+ring[0]]),PackedVector2Array([Vector2.ZERO,Vector2(width,0),Vector2(width,depth),Vector2(0,depth)]),mat,color.darkened(.18))
		face(PackedVector3Array([b+ring[0],b+ring[1],b+ring[2],b+ring[3]]),PackedVector2Array([Vector2.ZERO,Vector2(width,0),Vector2(width,depth),Vector2(0,depth)]),mat,color.darkened(.18))

## A hand-hewn timber lying on a wall: chamfered arrises and a slight wander.
func hewn(a:Vector3,b:Vector3,out:Vector3,width:float,depth:float,color:Color,wander:=.0,ends:=true,seed_:=0)->void:
	var axis:=b-a
	var length:=axis.length()
	if length<.01:return
	axis/=length
	var side:=out.cross(axis).normalized()
	var c:=minf(.022,width*.16)
	var steps:=1 if length<.9 or wander<=0. else clampi(ceili(length/.8),2,6)
	var last:=[]
	var shift:=Vector2(absf(a.x*3.1+a.z*5.7+a.y),absf(a.y*2.3+b.x+b.z*1.7))
	for k in steps+1:
		var t:=float(k)/steps
		var off:=side*sin(t*PI)*sin(seed_*1.7+k*2.1)*wander
		var w:=width*(1.+.05*sin(seed_*3.1+k*1.9))*.5
		var p:=a.lerp(b,t)+off
		var row:=[p-side*w,p-side*w+out*(depth-c),p-side*(w-c)+out*depth,p+side*(w-c)+out*depth,p+side*w+out*(depth-c),p+side*w]
		if k>0:
			var u0:=length*(k-1)/steps
			var u1:=length*t
			for i in 5:
				var v0:float=[0.,depth,depth+c,depth+c+width-2.*c,depth+2.*c+width-2.*c][i]
				var v1:float=[depth,depth+c,depth+c+width-2.*c,depth+2.*c+width-2.*c,2.*depth+width][i]
				face(PackedVector3Array([last[i],row[i],row[i+1],last[i+1]]),PackedVector2Array([shift+Vector2(u0,v0),shift+Vector2(u1,v0),shift+Vector2(u1,v1),shift+Vector2(u0,v1)]),"timber",color.lightened(.07) if i in [1,3] else color)
		last=row
		if ends and (k==0 or k==steps):
			var cap:=PackedVector3Array(row)
			var uv:=PackedVector2Array()
			for q:Vector3 in row:uv.append(Vector2((q-p).dot(side),(q-p).dot(out)))
			if k==steps:
				cap.reverse()
				uv.reverse()
			face(cap,uv,"timber",color.darkened(.16))

## Upright box on the ground plane, `turn` radians about its centre.
func box(center:Vector3,size:Vector3,mat:String,color:=Color.WHITE,turn:=0.,bottom:=false)->void:
	var x:=Vector3(cos(turn),0,-sin(turn))*size.x*.5
	var z:=Vector3(sin(turn),0,cos(turn))*size.z*.5
	var y:=Vector3.UP*size.y*.5
	var at:=Vector2(center.x+center.z,-center.y)
	quad(center-x+z-y,center+x+z-y,center+x+z+y,center-x+z+y,mat,color,at)
	quad(center+x-z-y,center-x-z-y,center-x-z+y,center+x-z+y,mat,color,at+Vector2(.31,0))
	quad(center+x+z-y,center+x-z-y,center+x-z+y,center+x+z+y,mat,color,at+Vector2(.77,0))
	quad(center-x-z-y,center-x+z-y,center-x+z+y,center-x-z+y,mat,color,at+Vector2(1.13,0))
	quad(center-x+z+y,center+x+z+y,center+x-z+y,center-x-z+y,mat,color.lightened(.03),at)
	if bottom:quad(center-x-z-y,center+x-z-y,center+x+z-y,center-x+z-y,mat,color.darkened(.2),at)

## Round pole, column or log with smooth sides. Radii at both ends.
func pole(a:Vector3,b:Vector3,ra:float,rb:float,mat:="timber",color:=Color.WHITE,sides:=8,caps:=true)->void:
	var axis:=b-a
	var length:=axis.length()
	if length<.005:return
	axis/=length
	var x:=axis.cross(Vector3.UP if absf(axis.y)<.9 else Vector3.RIGHT).normalized()
	var y:=axis.cross(x)
	var turns:=TAU/sides
	var girth:=TAU*maxf(ra,rb)/sides
	var shift:=absf(a.x*2.3+a.z*1.9+a.y)
	var first:=PackedVector3Array()
	var last:=PackedVector3Array()
	for i in sides:
		var p:=x*cos(i*turns)+y*sin(i*turns)
		var q:=x*cos((i+1)*turns)+y*sin((i+1)*turns)
		first.append(a+p*ra)
		last.append(b+p*rb)
		var g:=i*girth
		face(PackedVector3Array([a+p*ra,a+q*ra,b+q*rb,b+p*rb]),
			PackedVector2Array([Vector2(shift,g),Vector2(shift,g+girth),Vector2(shift+length,g+girth),Vector2(shift+length,g)]),mat,color,PackedVector3Array([p,q,q,p]))
	if caps:
		var uv:=PackedVector2Array()
		for i in sides:uv.append(Vector2(cos(i*turns),sin(i*turns))*ra)
		if rb>.002:face(last,uv,mat,color.lightened(.12))
		if ra>.002:
			first.reverse()
			face(first,uv,mat,color.lightened(.12))

## Surface of revolution about a vertical axis. profile = [[radius,height],..] from the ground up.
func turned(at:Vector3,profile:Array,mat:String,color:=Color.WHITE,sides:=12,from:=0.,sweep:=TAU)->void:
	for k in range(1,profile.size()):
		var r0:float=profile[k-1][0]
		var y0:float=profile[k-1][1]
		var r1:float=profile[k][0]
		var y1:float=profile[k][1]
		var lean:=Vector2(y1-y0,r0-r1).normalized()
		for i in sides:
			var a:=from+sweep*i/sides
			var b:=from+sweep*(i+1)/sides
			var p:=Vector3(cos(a),0,-sin(a))
			var q:=Vector3(cos(b),0,-sin(b))
			var m:=maxf(r0,r1)*sweep/sides
			face(PackedVector3Array([at+p*r0+Vector3.UP*y0,at+q*r0+Vector3.UP*y0,at+q*r1+Vector3.UP*y1,at+p*r1+Vector3.UP*y1]),
				PackedVector2Array([Vector2(i*m,-y0),Vector2((i+1)*m,-y0),Vector2((i+1)*m,-y1-absf(r0-r1)),Vector2(i*m,-y1-absf(r0-r1))]),mat,color,
				PackedVector3Array([p*lean.x+Vector3.UP*lean.y,q*lean.x+Vector3.UP*lean.y,q*lean.x+Vector3.UP*lean.y,p*lean.x+Vector3.UP*lean.y]))

func triangles()->int:
	var sum:=0
	for g in batches:
		for m in batches[g]:sum+=batches[g][m].v.size()/3
	return sum

## Building stages follow the site: footing, frame, envelope, fittings.
const STAGE:={"footing":0,"frame":1,"walls":2,"upper":2,"roof":2,"detail":3,"marks":3,"signs":3,"near":3,"ceiling":2}

func install(parent:Node3D,unit:float)->void:
	Fittings.install(parent,near,unit)
	# Solid walls have no carcass: they rise where a timber house shows its frame.
	var solid:=not batches.has("frame")
	for g:String in batches:
		var mesh:=ArrayMesh.new()
		for m:String in batches[g]:
			var b:Batch=batches[g][m]
			if b.v.is_empty():continue
			var arrays:=[]
			arrays.resize(Mesh.ARRAY_MAX)
			for i in b.v.size():b.v[i]*=unit
			arrays[Mesh.ARRAY_VERTEX]=b.v
			arrays[Mesh.ARRAY_NORMAL]=b.n
			arrays[Mesh.ARRAY_TANGENT]=b.t
			arrays[Mesh.ARRAY_TEX_UV]=b.uv
			arrays[Mesh.ARRAY_COLOR]=b.c
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			mesh.surface_set_material(mesh.get_surface_count()-1,Materials.surface(m))
		if mesh.get_surface_count()==0:continue
		var node:=MeshInstance3D.new()
		node.name="Heritage_"+g.to_pascal_case()
		node.mesh=mesh
		node.set_meta("heritage",g)
		node.set_meta("early_stage",1 if solid and g=="walls" else STAGE.get(g,2))
		if g in ["roof","ceiling","marks"]:node.set_meta("house_roof",true)
		# Signs, awnings, cloth and open doors hang over the kerb. They do not
		# widen the plot a house needs.
		if g in ["signs","detail","near"]:node.set_meta("wall_sculpt",0)
		if g=="near":
			node.visibility_range_end=48.
			node.visibility_range_end_margin=4.
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif g=="detail":
			# Pegs, rafters' ends and lashings are invisible from the overview.
			node.visibility_range_end=70.
			node.visibility_range_end_margin=6.
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif g in ["roof","walls","upper"]:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		parent.add_child(node)
