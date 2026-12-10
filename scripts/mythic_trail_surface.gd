extends RefCounted
## One terrain-following batch for the square apron and every worn footway.
## Vertex alpha feathers edges into grass. Texture is continuous in tile
## space; individual segments do not restart a repeated dash/stamp pattern.
const Paint=preload("res://scripts/painted_building_materials.gd")
static var materials:Dictionary={}

static func surface(parent:Node3D,survey,orc:bool) -> void:
	var mesh:=SurfaceTool.new();mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var origin:Vector2=survey.base;var y:float=survey.altitude(origin)
	var fire:Vector2=origin+Vector2(survey.layout.fire);var rad:float=float(survey.layout.seat)*1.23
	var dirt:=Color("867653") if orc else Color("857155")
	for i in 28:
		var a:=TAU*i/28.;var b:=TAU*(i+1)/28.
		var dir:=Vector2.from_angle(a);var end:=Vector2.from_angle(b)
		var points:=[fire,fire+end*rad*.72,fire+dir*rad*.72,fire+dir*rad*.72,fire+end*rad*.72,fire+end*rad,fire+dir*rad*.72,fire+end*rad,fire+dir*rad]
		var alpha:=[.46,.40,.40,.40,.40,.0,.40,.0,.0]
		for j in 9:vertex(mesh,points[j],alpha[j],dirt,origin,y,survey)
	for key:String in survey.paths:
		var path:PackedVector2Array=survey.paths[key]
		var pts:=PackedVector2Array([path[0]])
		for i in range(1,path.size()):
			var size:=maxi(1,ceili(path[i-1].distance_to(path[i])/1.5))
			for j in range(1,size+1):pts.append(path[i-1].lerp(path[i],float(j)/size))
		var is_home:=key.begins_with("home")
		var primary:=key=="bank" or key=="service"
		var width:float=(.75 if orc else .64) if primary else (.52 if is_home else .72) if orc else (.43 if is_home else .62)
		var strength:float=.62 if primary else (.35 if is_home else .44)
		var taper:=not primary
		var rows:Array=[]
		for i in pts.size():
			var n:=pts[maxi(0,i-1)].direction_to(pts[mini(i+1,pts.size()-1)]).orthogonal()
			var p:=pts[i];var w:=width*(.95+.13*sin(p.x*1.1+p.y*.57)+.09*cos(p.y*1.3-p.x*.27))
			if taper:w*=lerpf(.55,1.,smoothstep(0.,1.5,p.distance_to(pts[-1])))
			var c:=p+n*.11*sin(p.y*.82+p.x*.72)
			rows.append([c-n*w,c-n*w*.49,c+n*w*.49,c+n*w])
		for i in range(1,rows.size()):
			var a:Array=rows[i-1];var b:Array=rows[i]
			for j in 3:
				var pts6:=[a[j],a[j+1],b[j],b[j],a[j+1],b[j+1]]
				var op:=[0.,strength,strength,0.]
				var draw:=[op[j],op[j+1],op[j],op[j],op[j+1],op[j+1]]
				for n in 6:vertex(mesh,pts6[n],draw[n],dirt,origin,y,survey)
	var result:=MeshInstance3D.new();result.name="WornVillageWays";result.mesh=mesh.commit()
	if not materials.has(orc):
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://scripts/mythic_worn_earth.gdshader")
		mat.set_shader_parameter("soil",Color("7d7567") if orc else Color("776d55"))
		mat.set_shader_parameter("grain",Paint.texture("earth",0))
		mat.render_priority=-3
		materials[orc]=mat
	result.material_override=materials[orc];result.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(result)

static func vertex(mesh:SurfaceTool,p:Vector2,alpha:float,dirt:Color,origin:Vector2,y:float,survey) -> void:
	var tint:=dirt.lightened(.025+.025*sin(p.x*1.93+p.y*.9))
	tint.a=alpha;mesh.set_color(tint);mesh.set_uv(p*.30);mesh.set_normal(Vector3.UP)
	mesh.add_vertex(Vector3(p.x-origin.x,survey.altitude(p)-y+.065,p.y-origin.y))
