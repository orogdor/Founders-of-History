extends RefCounted
## Temporary cloth at the real public approach, never a new building, road
## obstacle, source of culture or a simulated resident.
const SIDE := 2.65
const HEIGHT := 2.62
const PLANK := Color("92704c")
const ROPE := Color("b18c60")
const BRASS := Color("b98b51")
const FAIR := [Color("de943e"),Color("7cb0ae"),Color("b35445"),Color("dec085")]
const SHOW := [Color("963e42"),Color("cc9c58"),Color("834351"),Color("dac091")]
static var finish: StandardMaterial3D

static func draw(at: Vector2, forward: Vector2, kind: String, height_at: Callable, inside: Callable) -> MeshInstance3D:
	if forward.is_zero_approx() or not height_at.is_valid() or not inside.is_valid():return null
	var normal := forward.normalized()
	var across := normal.orthogonal()
	var center := at+normal*3.9
	var a := center + across*SIDE
	var b := center - across*SIDE
	if not inside.call(a) or not inside.call(b):return null
	var ya := float(height_at.call(a.x,a.y))
	var yb := float(height_at.call(b.x,b.y))
	if minf(ya,yb)<.08 or absf(ya-yb)>.8:return null
	var p := Vector3(a.x,ya,a.y)
	var q := Vector3(b.x,yb,b.y)
	if finish==null:
		finish=StandardMaterial3D.new()
		finish.vertex_color_use_as_albedo=true
		finish.cull_mode=BaseMaterial3D.CULL_DISABLED
		finish.roughness=.91
		finish.metallic_specular=.22
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_material(finish)
	for base: Vector3 in [p,q]:
		prism(s,base,base+Vector3.UP*HEIGHT,.061,PLANK,6)
		prism(s,base+Vector3.UP*2.33,base+Vector3.UP*2.49,.082,BRASS,6)
		prism(s,base+Vector3.UP*.08,base+Vector3.UP*.25,.098,PLANK.darkened(.17),6)
	var a_top := p+Vector3.UP*2.46
	var b_top := q+Vector3.UP*2.46
	var palette := FAIR if kind=="fair" else SHOW
	for i in 10:
		var ratio := float(i)/10.0
		prism(s,curve(a_top,b_top,ratio),curve(a_top,b_top,ratio+.1),.012,ROPE,4)
	for i in 7:
		var ratio := .102 + float(i)*.132
		var left := curve(a_top,b_top,ratio-.047)
		var right := curve(a_top,b_top,ratio+.047)
		var middle := (left+right)*.5
		var wind := Vector3(normal.x,0,normal.y)*(.11 if i%2==0 else .19)
		var drop := .39 if kind=="fair" else .48
		var origin := middle-Vector3.UP*drop+wind
		var fold := middle-Vector3.UP*.15+wind*.58
		var color: Color=palette[i%palette.size()]
		tri(s,left,right,fold,color)
		tri(s,left,fold,origin,color.darkened(.095))
		tri(s,right,origin,fold,color.lightened(.09))
		# A narrow hand-painted border catches light at the top of each flag.
		tri(s,left,right,(left+right)*.5-Vector3.UP*.043,color.lightened(.21))
	s.index()
	var marker := MeshInstance3D.new()
	marker.mesh=s.commit()
	marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.visibility_range_end=110.0
	marker.visibility_range_end_margin=12.0
	return marker

static func curve(a: Vector3,b: Vector3,ratio: float) -> Vector3:
	return a.lerp(b,ratio)-Vector3.UP*(.27*sin(PI*ratio))

static func prism(s: SurfaceTool,a: Vector3,b: Vector3,r: float,c: Color,n: int) -> void:
	var axis := a.direction_to(b)
	var ref := Vector3.RIGHT if absf(axis.dot(Vector3.RIGHT))<.8 else Vector3.FORWARD
	var u := axis.cross(ref).normalized()*r
	for i in n:
		var start := u.rotated(axis,TAU*float(i)/n)
		var end := u.rotated(axis,TAU*float(i+1)/n)
		var tint := c.lightened(.06*float(i%3))
		tri(s,a+start,b+start,b+end,tint)
		tri(s,a+start,b+end,a+end,tint)
		tri(s,b+end,b+start,b,tint)

static func tri(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	var normal := (c-a).cross(b-a).normalized()
	if normal.is_zero_approx():return
	for p: Vector3 in [a,b,c]:
		s.set_normal(normal)
		s.set_color(tint)
		s.add_vertex(p)
