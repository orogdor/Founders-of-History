extends RefCounted
## Low alluvial bar at a real navigable crossing. Local-space single mesh; no
## per-stone nodes/collision. There are deliberately breaks in the visible bar:
## the route is shallow water and gravel, not a row of giant dry stepping stones.
const SCALE:=Vector2(4.5,3.9)
static var pigment:StandardMaterial3D

static func material()->StandardMaterial3D:
	if pigment==null:
		pigment=StandardMaterial3D.new()
		pigment.vertex_color_use_as_albedo=true
		pigment.roughness=.92
	return pigment

static func triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,color:Color)->void:
	var normal:Vector3=(c-a).cross(b-a).normalized()
	if normal.length_squared()<.5:return
	st.set_color(color)
	for point:Vector3 in [a,b,c]:
		st.set_normal(normal);st.add_vertex(point)

static func pebble(st:SurfaceTool,at:Vector3,size:Vector3,yaw:float,rng:RandomNumberGenerator,color:Color)->void:
	var edge:=PackedVector3Array();var rim:=PackedVector3Array()
	var turns:=rng.randi_range(5,8);var grain:=rng.randf_range(.62,.85)
	for i in turns:
		var theta:=TAU*float(i)/turns+rng.randf_range(-.12,.12)
		var d:=Vector2(cos(theta)*size.x,sin(theta)*size.z)*rng.randf_range(.78,1.12)
		d=d.rotated(yaw)
		edge.append(at+Vector3(d.x,-size.y*.46,d.y))
		rim.append(at+Vector3(d.x*grain,size.y*rng.randf_range(.23,.48),d.y*grain))
	var cap:=at+Vector3(rng.randf_range(-.15,.15)*size.x,size.y*.63,rng.randf_range(-.14,.14)*size.z)
	for i in turns:
		var j:=(i+1)%turns
		var tint:=color.lerp(Color.WHITE,rng.randf_range(.002,.021))
		triangle(st,rim[i],rim[j],cap,tint)
		triangle(st,edge[i],edge[j],rim[j],color.darkened(.13))
		triangle(st,edge[i],rim[j],rim[i],color.darkened(.10))


static func build(tile:Vector2i,center:Vector2,direction:Vector2,width:float,terrain_y:Callable,water_y:Callable)->MeshInstance3D:
	var rng:=RandomNumberGenerator.new()
	rng.seed=(tile.x+941)*6700417+(tile.y+97)*7919
	var span:Vector2=direction.orthogonal()
	var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES);surface.set_material(material())
	var count:=0
	var stone_colors:=[Color("a7a28b"),Color("89998d"),Color("b8ad91"),Color("98a59b"),Color("909784")]
	var reach:=width*1.50
	var stations:=clampi(ceili(reach*2.35),10,38)
	var phase:=rng.randf_range(-PI,PI)
	for i in stations+1:
		var u:=float(i)/stations
		var along:float=lerpf(-reach,reach,u)
		var bend:=sin(u*5.2+phase)*.90+sin(u*10.+phase)*.44+rng.randf_range(-.75,.75)
		var main:=center+(span*along+direction*bend)*SCALE
		var shape:=rng.randf_range(.48,1.24)
		if i%6==2:shape*=1.24
		var color:Color=stone_colors[rng.randi_range(0,stone_colors.size()-1)]
		# Slabs form two broken, overlapping shoals rather than a row of markers.
		main+=direction*rng.randf_range(-1.,1.)
		var bank_height:float=terrain_y.call(main);var water_level:float=water_y.call(main)
		var base:=maxf(bank_height,water_level-.11)
		var point:=Vector3(main.x,base+.008,main.y)
		pebble(surface,point,Vector3(shape*1.35,shape*rng.randf_range(.30,.49),shape*.86),rng.randf()*TAU,rng,color);count+=1
		for j in rng.randi_range(3,6):
			var q:Vector2=main+span*rng.randf_range(-2.2,2.2)+direction*rng.randf_range(-3.3,4.2)
			var gravel:=rng.randf_range(.14,.46);var ground:float=terrain_y.call(q);var water:float=water_y.call(q)
			var wet:=ground<water+.12
			var y:=maxf(ground+.012,water-rng.randf_range(.035,.18))
			var tint:=color.darkened(.18 if wet else .05)
			pebble(surface,Vector3(q.x,y,q.y),Vector3(gravel*1.7,gravel*.55,gravel*.85),rng.randf()*TAU,rng,tint);count+=1
	var instance:=MeshInstance3D.new();instance.name="FordCrossing";instance.mesh=surface.commit()
	instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.set_meta("crossing_tile",tile);instance.set_meta("ford_cobbles",count)
	return instance
