extends Node3D
## Drawn on the ground while a wall, gate or tower is selected or being placed: the
## stretch a manned tower guards, and a marker at every opening of the ring.
const Report=preload("res://scripts/wall_report.gd")
var view:Node3D
var ring:MeshInstance3D
var marks:Array[MeshInstance3D]=[]
var state:=[]
var clock:=0.
static var paints:={}

func _init(owner_:Node3D=null)->void:
	view=owner_
	name="WallOverlay"

static func paint(color:Color,through:=false)->StandardMaterial3D:
	if not paints.has(color):
		var m:=StandardMaterial3D.new()
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo=true
		m.albedo_color=color
		m.render_priority=6
		m.no_depth_test=through
		paints[color]=m
	return paints[color]

func circle(at:Vector2,radius:float,wide:float,color:Color,through:=false)->MeshInstance3D:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n:=clampi(ceili(radius*5.),24,160)
	for i in n:
		# Dashes read as a line on the ground and not as an object.
		if radius>8. and i%4==3:continue
		var q:=[]
		for c:Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
			var p:=at+Vector2.from_angle(TAU*(i+c.x)/n)*(radius-wide*.5+wide*c.y)
			q.append(Vector3(p.x,float(view.display_height(clampf(p.x,-112.,112.),clampf(p.y,-97.,97.)))+.16,p.y))
		for k:int in [0,1,2,0,2,3]:st.set_color(Color.WHITE);st.add_vertex(q[k])
	var node:=MeshInstance3D.new()
	node.mesh=st.commit();node.material_override=paint(color,through)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func clear()->void:
	if state.is_empty():return
	state=[]
	if is_instance_valid(ring):ring.queue_free()
	ring=null
	for mark in marks:mark.queue_free()
	marks.clear()

## `at` and `reach` of a tower, reach 0 for a plain wall; openings from wall_report.gd.
func show_for(at:Vector2,reach:float,manned:bool,openings:Array)->void:
	var next:=[at.snapped(Vector2(.25,.25)),reach,manned,openings.map(func(o):return Vector2(o.at).snapped(Vector2(.5,.5)))]
	if next==state:return
	clear()
	state=next
	if reach>0.:ring=circle(at,reach,.62,Color(.70,.95,.55,.80) if manned else Color(1.,.80,.38,.80))
	for o:Dictionary in openings:
		# A narrow opening is ringed, a wide one is marked at both loose ends.
		if float(o.width)<=9.:marks.append(circle(o.at,maxf(1.7,float(o.width)*.5+.6),.55,Color(1.,.36,.22,.88),true))
		else:
			for tip:Vector2 in o.ends:marks.append(circle(tip,1.7,.55,Color(1.,.36,.22,.88),true))

func _process(delta:float)->void:
	if marks.is_empty():return
	clock+=delta
	for mark in marks:mark.transparency=.12+.38*(.5+.5*sin(clock*3.4))
