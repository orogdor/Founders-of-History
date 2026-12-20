extends RefCounted
## One indexed ground surface per district. Build curbs, sloped aprons and
## the coloured courses of paving directly in tile coordinates.
const C=preload("res://scripts/civic_catalog.gd")
const PATH:=["99683e","a87347","a18c71","847b6c","ae9e85","93796a","938f89"]
const EDGE:=["d7ac70","d99a51","d9bf92","c3ae8a","ede0bd","d7b690","ddd7c8"]
const GRID:=8.
var surface:=SurfaceTool.new()
var height_at:Callable
var platforms:Dictionary={}
var has_geometry:=false
var roads:=0
var era:int
var rng:=RandomNumberGenerator.new()

func _init(sample:Callable,age:int)->void:
	height_at=sample
	era=age
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func floor_at(point:Vector2,ground:float)->float:
	var key:=Vector2i((point/GRID).floor())
	var y:=ground
	for pad:Array in platforms.get(key,[]):
		var delta:Vector2=point-pad[0]
		var d:=delta.length() if pad[4]==null else pad_radius(delta.rotated(pad[4])/Vector2(pad[5]))
		if d>=pad[2]:continue
		y=maxf(y,lerpf(pad[3],ground+.025,smoothstep(pad[1],pad[2],d)))
	return y

# The smaller pads are rounded rectangles following the furniture, including
# their orientation. Use the same norm for walking height and apron vertices.
static func pad_radius(d:Vector2)->float:
	var a:=d*d
	return sqrt(sqrt(a.dot(a)))

func add(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color)->void:
	has_geometry=true
	surface.set_color(tint.lightened(.18))
	# Clockwise from above. Use the same metre-scale grain across joins.
	for v:Vector3 in [a,d,c,c,b,a]:
		surface.set_uv(Vector2(v.x,v.z)*.32)
		surface.add_vertex(v)

func draw(parent:Node3D)->void:
	if not has_geometry:return
	surface.generate_normals()
	surface.index()
	var art:=MeshInstance3D.new()
	art.name="StreetAndSquare"
	art.mesh=surface.commit()
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	# This grey soil map has a fine neutral grain, also suitable for stone.
	material.albedo_texture=load("res://assets/ground/soil-rough.webp")
	material.roughness=1.
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	art.material_override=material
	art.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(art)

func pavement(q:Vector2,h:float)->Vector3:
	return Vector3(q.x,h,q.y)

func ground_point(q:Vector2,rise:float)->Vector3:
	return pavement(q,float(height_at.call(q.x,q.y))+rise)

func foundation(p:Dictionary,finished:bool)->float:
	var centre:=C.center(p)
	var h:=float(height_at.call(p.x,p.z))
	if p.kind=="lamp":return h
	var plaza:bool=p.kind=="square"
	var size:=C.half(p)
	if p.kind=="seat":size.y=.61
	if p.kind=="garden":size.y=.78
	var inner:=5.26 if plaza else .84
	var outer:=6.56 if plaza else 1.
	var n:=48 if plaza else 24
	var rim:=PackedVector2Array()
	for i in n:
		var step:=Vector2.RIGHT.rotated(-TAU*i/n)
		if not plaza:step=((step/pad_radius(step))*size).rotated(-C.angle(p))
		rim.append(step)
		var sample:=centre+step*inner
		h=maxf(h,height_at.call(sample.x,sample.y))
	h+=.054
	var reach:=Vector2.ONE*(outer if plaza else size.length())
	var low:=Vector2i(((centre-reach)/GRID).floor())
	var high:=Vector2i(((centre+reach)/GRID).floor())
	for z in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var key:=Vector2i(x,z)
			if not platforms.has(key):platforms[key]=[]
			platforms[key].append([centre,inner,outer,h,null if plaza else C.angle(p),size])
	var earth:=Color(PATH[era]) if finished else Color("896743")
	var border:=Color(EDGE[era])
	rng.seed=hash(centre)
	for i in n:
		var a:=rim[i]
		var b:=rim[(i+1)%n]
		var a0:=pavement(centre+a*inner,h)
		var b0:=pavement(centre+b*inner,h)
		var a1:=ground_point(centre+a*outer,.026)
		var b1:=ground_point(centre+b*outer,.026)
		var mid:=pavement(centre,h)
		add(mid,a0,b0,mid,earth.darkened(.06 if era==0 else .19))
		add(a0,a1,b1,b0,earth.lerp(border,rng.randf_range(.04,.23)))
	if p.kind!="square" or not finished:return h
	# A beaten earth floor becomes a radiating mosaic in later settlements.
	for j in 9:
		var r:=1.154+j*.454
		var stones:=maxi(12,roundi(TAU*r/.72))
		for i in stones:
			var alpha:=(float(i)+.5*(j%2))*TAU/stones
			var a:=Vector2.RIGHT.rotated(-alpha)
			var b:=Vector2.RIGHT.rotated(-alpha-TAU/stones+.019/r)
			var tint:=earth.lerp(border,rng.randf_range(.02,.31))
			if j in [1,8]:tint=border if i%2==0 else Color("86432a")
			if era==0:
				if j!=8 or i%13 in [0,1,2]:continue
				tint=earth.lerp(Color("d4c3a7"),rng.randf_range(.2,.6))
			add(pavement(centre+a*r,h+.014),pavement(centre+a*(r+.435),h+.014),
				pavement(centre+b*(r+.435),h+.014),pavement(centre+b*r,h+.014),tint)
	return h+.014

func street(p:Dictionary)->void:
	rng.seed=hash(C.center(p))
	var n:=ceili(float(p.length)/.58)
	var dx:=float(p.length)/n
	var lift:=.046+.004*(roads%9)
	roads+=1
	var left:=-float(p.length)*.5
	var tint:=Color(PATH[era])
	var edge:=Color(EDGE[era])
	for i in n:
		var x:=left+i*dx
		var end:=x+dx
		for j in 6:
			var z:=-1.05+j*.35
			var paint:=tint.lerp(edge,rng.randf_range(.035,.279))
			if era<2:
				# Foot traffic precedes the first cart ruts.
				if era==1 and j in [1,4]:paint=paint.darkened(.18)
				if era==0 and j in [0,5]:paint=paint.lerp(Color("8e8a56"),.31)
			elif j in [0,5]:paint=paint.lerp(edge,.31)
			var a:=ground_point(C.at(p,Vector2(x,z)),lift)
			var b:=ground_point(C.at(p,Vector2(x,z+.35)),lift)
			var c:=ground_point(C.at(p,Vector2(end,z+.35)),lift)
			var d:=ground_point(C.at(p,Vector2(end,z)),lift)
			add(a,b,c,d,paint if era<2 else tint.darkened(.32))
			if era>=2:
				var center:=(a+b+c+d)*.25
				var up:=Vector3.UP*.009
				add(a.lerp(center,.055)+up,b.lerp(center,.055)+up,c.lerp(center,.055)+up,d.lerp(center,.055)+up,paint)
