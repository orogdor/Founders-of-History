extends RefCounted

static func triangle(builder: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	var normal:=(b-a).cross(c-a).normalized()
	for v in [a,c,b]:
		builder.set_color(tint.srgb_to_linear())
		builder.set_normal(normal)
		builder.add_vertex(v)

static func make(kind: String) -> ArrayMesh:
	var builder:=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=0.98
	builder.set_material(mat)
	match kind:
		"outcrop":
			for i in 9:
				var a:=rim(i);var b:=rim((i+1)%9)
				var top_a:=Vector3(a.x*0.85,a.y,a.z*0.82)
				var top_b:=Vector3(b.x*0.85,b.y,b.z*0.82)
				var foot_a:=Vector3(a.x,-0.45,a.z);var foot_b:=Vector3(b.x,-0.45,b.z)
				var grey:=Color("736f63").lerp(Color("aaa38b"),0.5+0.4*sin(i*5.2))
				triangle(builder,foot_a,top_a,top_b,grey)
				triangle(builder,foot_a,top_b,foot_b,grey.darkened(0.09))
				triangle(builder,Vector3(-0.2,1.17,0),top_b,top_a,Color("929079"))
		"reeds":
			for i in 14:
				var angle:=i*2.4
				var ray:=Vector3(cos(angle),0,sin(angle))
				var foot:=ray*(0.12+0.05*(i%5))
				var tip:=foot+Vector3.UP*(0.8+0.27*sin(i*1.2))+ray*0.14
				var side:=ray.cross(Vector3.UP)*0.045
				triangle(builder,foot-side,foot+side,tip,Color("8f9858"))
				triangle(builder,foot,foot+side*2+Vector3.UP*0.37,foot+ray*0.41+Vector3.UP*0.69,Color("627d4a"))
				var head:=tip-Vector3.UP*0.05
				triangle(builder,head-side,head+side,head+Vector3.UP*0.20,Color("755a38"))
		"pool":
			for i in 9:
				var a:=rim(i);var b:=rim((i+1)%9)
				triangle(builder,Vector3.ZERO,Vector3(b.x,0,b.z),Vector3(a.x,0,a.z),Color("536653").lerp(Color("61766a"),(i%3)*0.1))
		"cascade":
			# The local lip is at y=1, with the plunge pool one unit downstream.
			for i in 7:
				var x:float=float(i)/7.0-0.5;var w:=0.12
				var a:=Vector3(x,1,0);var b:=a+Vector3.RIGHT*w
				var c:=Vector3(x,0.89,0.30);var d:=c+Vector3.RIGHT*w
				var e:=Vector3(x+0.02,0.03,0.85);var f:=e+Vector3.RIGHT*w
				var water:=Color("a7c6bb") if i%3==0 else Color("86ada5")
				triangle(builder,a,c,b,water);triangle(builder,b,c,d,water)
				triangle(builder,c,e,d,water.lightened(0.11));triangle(builder,d,e,f,water)
				triangle(builder,e,e+Vector3(0.04,-0.02,0.15),f,Color("d1ded1"))
	return builder.commit()

static func rim(i: int) -> Vector3:
	var a:=TAU*i/9.0
	var radius:=0.86+0.12*sin(i*5.6)
	return Vector3(cos(a)*radius,0.95+0.16*sin(i*2.7),sin(a)*radius)
