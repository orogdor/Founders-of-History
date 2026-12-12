extends RefCounted
## Small timber, ceramic and textile pieces share one vertex-coloured mesh.
## All measures are in the same local metres as the house editor.
var st:=SurfaceTool.new()
static var painted:StandardMaterial3D

func _init()->void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

func finish()->ArrayMesh:
	if painted==null:
		painted=StandardMaterial3D.new()
		painted.roughness=.91
		painted.vertex_color_use_as_albedo=true
		painted.vertex_color_is_srgb=true
		painted.cull_mode=BaseMaterial3D.CULL_DISABLED
	st.generate_normals()
	st.index()
	st.set_material(painted)
	return st.commit()

func tri(a:Vector3,b:Vector3,c:Vector3,tint:Color)->void:
	st.set_color(tint)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color)->void:
	tri(a,b,c,tint)
	tri(a,c,d,tint)

func board(center:Vector3,size:Vector3,col:Color,pose:=Basis.IDENTITY)->void:
	var x:=pose.x*size.x*.5
	var y:=pose.y*size.y*.5
	var z:=pose.z*size.z*.5
	var a:=center-x-y-z
	var b:=center+x-y-z
	var c:=center+x-y+z
	var d:=center-x-y+z
	var h:=2.*y
	face(a,b,b+h,a+h,col)
	face(b,c,c+h,b+h,col.darkened(.08))
	face(c,d,d+h,c+h,col)
	face(d,a,a+h,d+h,col.darkened(.08))
	face(a+h,b+h,c+h,d+h,col.lightened(.08))
	face(a,d,c,b,col.darkened(.22))

func stick(a:Vector3,b:Vector3,w:float,col:Color)->void:
	var axis:=a.direction_to(b)
	var side:=axis.cross(Vector3.UP if absf(axis.y)<.98 else Vector3.BACK).normalized()
	board((a+b)*.5,Vector3(a.distance_to(b),w,w),col,Basis(axis,side.cross(axis),side))

# Handle-shaped necks, rolled rims and painted bands from a turned profile.
func turned(at:Vector3,profile:Array,colors:Array,steps:=10)->void:
	for i in steps:
		var u:=Vector3(cos(TAU*i/steps),0,sin(TAU*i/steps))
		var v:=Vector3(cos(TAU*(i+1)/steps),0,sin(TAU*(i+1)/steps))
		for k in range(1,profile.size()):
			var r0:float=profile[k-1][0]
			var r1:float=profile[k][0]
			var p:=at+Vector3.UP*float(profile[k-1][1])
			var q:=at+Vector3.UP*float(profile[k][1])
			var hue:Color=colors[mini(k-1,colors.size()-1)]
			if r0==0.:tri(p,q+v*r1,q+u*r1,hue)
			elif r1==0.:tri(p+u*r0,p+v*r0,q,hue)
			else:face(p+u*r0,p+v*r0,q+v*r1,q+u*r1,hue)

func spray(at:Vector3,h:float,spread:float,seed_value:int,herb:=false)->void:
	var tones:=[Color("315334"),Color("558047"),Color("799047"),Color("8da954")]
	if herb:tones=[Color("344e3a"),Color("538259"),Color("839858"),Color("a5b674")]
	for i in 9:
		var theta:=i*2.39996+seed_value*.68
		var axis:=Vector3(cos(theta),0,sin(theta))
		var dx:=axis.cross(Vector3.UP)*spread*.22
		var middle:=at+axis*spread*.46+Vector3.UP*h*(.41+i*.067)
		var tip:=middle+axis*spread*.45+Vector3.UP*h*(.09 if i%2 else -.15)
		var tint:Color=tones[posmod(i+seed_value,4)]
		tri(at,middle-dx,middle,tint)
		tri(at,middle,middle+dx,tint.lightened(.08))
		tri(middle-dx,tip,middle,tint)
		tri(middle,tip,middle+dx,tint.lightened(.16))
