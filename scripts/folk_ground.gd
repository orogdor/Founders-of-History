extends RefCounted
## Ground worn by the feet of a camp: the square, the doors, the work places and the ways between them.
## The same field thins the grass (detail_ground_cover.gd) and shows the trampled earth of the yards.
const CELL:=.9
const Yard=preload("res://scripts/house_domestic_yard.gd")
const Camp=preload("res://scripts/folk_camp.gd")
var box: Rect2
var wide:=0
var deep:=0
var field: PackedFloat32Array
var base:=Vector2.ZERO
static func of(site: Dictionary,place: Dictionary,survey: Variant) -> RefCounted:
	var g=load("res://scripts/folk_ground.gd").new();g.lay(site,place,survey);return g
func lay(site: Dictionary,place: Dictionary,survey: Variant) -> void:
	var kind:=str(site.kind);var orc:=kind=="orc";base=survey.base if survey!=null else Vector2.ZERO
	var discs:=[[place.fire,float(place.seat)+(2.6 if orc else 1.7),2.8,1.],[place.wood,1.7,2.,.85],[place.rack,1.6,1.8,.85],[place.lookout,.8,1.4,.7]]
	for key: String in ["craft","dummy"]:
		if place.has(key):discs.append([place[key],1.5,1.6,.9])
	if place.has("grove"):discs.append([place.grove,1.4,1.5,.6])
	if kind=="troll":discs.append_array([[Vector2(0,.6),2.6,2.4,1.],[Vector2(0,3.4),2.2,2.2,.9],[place.wood,2.4,2.2,.95]])
	var ways:=[]
	for p: Dictionary in place.get("plots",[]):
		discs.append([p.entry,1.0,1.7,.9]);ways.append([PackedVector2Array([p.at,p.entry]),.75,.95,1.])
		var foot: Vector2=Camp.FOOT.get("%s_%s"%[kind,p.role],Vector2(1.7,1.3));discs.append([p.at,maxf(foot.x,foot.y)*float(p.scale)*.82,1.6,.95])
	var named: Dictionary=survey.paths if survey!=null else {}
	for key: String in named:
		var own:=PackedVector2Array()
		for p: Vector2 in named[key]:own.append(p-base)
		var main:=key in ["bank","service"] or key.begins_with("hall");ways.append([own,.62 if main else .45,1.25 if main else 1.05,.92 if main else .80])
	if ways.is_empty():ways=[[PackedVector2Array([Vector2(0,1),place.fire]),1.1,1.6,.95],[PackedVector2Array([place.fire,place.wood]),.9,1.4,.85],[PackedVector2Array([place.fire,place.rack]),.9,1.4,.85],[PackedVector2Array([place.fire,place.lookout]),.7,1.3,.8]]
	box=Rect2(place.fire,Vector2.ZERO)
	for d: Array in discs:box=box.merge(Rect2(d[0]-Vector2.ONE*(d[1]+d[2]),Vector2.ONE*2.*(d[1]+d[2])))
	for w: Array in ways:
		for p: Vector2 in w[0]:box=box.merge(Rect2(p-Vector2.ONE*(w[1]+w[2]),Vector2.ONE*2.*(w[1]+w[2])))
	wide=ceili(box.size.x/CELL)+2;deep=ceili(box.size.y/CELL)+2;field.resize(wide*deep)
	for d: Array in discs:
		for c in cells(d[0],d[0],d[1]+d[2]):raise(c,d[3]*(1.-smoothstep(d[1],d[1]+d[2],spot(c).distance_to(d[0]))))
	for w: Array in ways:
		var line: PackedVector2Array=w[0]
		for i in range(1,line.size()):
			for c in cells(line[i-1],line[i],w[1]+w[2]):raise(c,w[3]*(1.-smoothstep(w[1],w[1]+w[2],spot(c).distance_to(Geometry2D.get_closest_point_to_segment(spot(c),line[i-1],line[i])))))
	box.position+=base
func cells(a: Vector2,b: Vector2,r: float) -> Array:
	var lo:=((a.min(b)-Vector2.ONE*r-box.position)/CELL).floor();var hi:=((a.max(b)+Vector2.ONE*r-box.position)/CELL).ceil();var list:=[]
	for z in range(maxi(0,int(lo.y)),mini(deep-1,int(hi.y))+1):
		for x in range(maxi(0,int(lo.x)),mini(wide-1,int(hi.x))+1):list.append(z*wide+x)
	return list
func spot(i: int) -> Vector2:return box.position+Vector2(i%wide,i/wide)*CELL
func raise(i: int,v: float) -> void:field[i]=maxf(field[i],v)
## Wear from 0 to 1 at a point of the tile.
func at(p: Vector2) -> float:
	var q:=(p-box.position)/CELL;var x:=floori(q.x);var z:=floori(q.y)
	if x<0 or z<0 or x>=wide-1 or z>=deep-1:return 0.
	var i:=z*wide+x;return lerpf(lerpf(field[i],field[i+1],q.x-x),lerpf(field[i+wide],field[i+wide+1],q.x-x),q.y-z)
static var earth: ShaderMaterial
static func soil() -> ShaderMaterial:
	if earth==null:earth=Yard.soil_material(false).duplicate();earth.set_shader_parameter("soil",Color("7f6749"));earth.set_shader_parameter("earth_tone",.40)
	return earth
## Trampled earth laid over the land; `height` gives the ground, `origin` the place of the parent.
func surface(parent: Node3D,height: Callable,origin: Vector3) -> MeshInstance3D:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_normal(Vector3.UP);var index:={};var count:=0
	for z in deep-1:
		for x in wide-1:
			var i:=z*wide+x
			if maxf(maxf(field[i],field[i+1]),maxf(field[i+wide],field[i+wide+1]))<.02:continue
			for k: int in [i,i+1,i+wide,i+1,i+wide+1,i+wide]:
				if not index.has(k):
					var p:=spot(k);var w:=field[k];st.set_color(Color(.5,.5+.30*smoothstep(.7,1.,w),.5,clampf(w*1.02,0.,1.)));st.set_uv(p*.5)
					st.add_vertex(Vector3(p.x-origin.x,float(height.call(p))-origin.y+.045,p.y-origin.z));index[k]=count;count+=1
				st.add_index(index[k])
	if count==0:return null
	st.generate_normals();var node:=MeshInstance3D.new();node.name="WornVillageWays";node.mesh=st.commit();node.material_override=soil();node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(node);return node
