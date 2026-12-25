extends RefCounted

const Plan=preload("res://scripts/house_plan_geometry.gd")
const Collision=preload("res://scripts/house_plan_collision.gd")
const Facade=preload("res://scripts/house_facade_details.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
static var outlines: Dictionary={}
static var finish: StandardMaterial3D

static func band(surface: SurfaceTool,a: Vector2,b: Vector2,outward: Vector2,depth: float,opacity: float,height_at: Callable) -> void:
	var length:=a.distance_to(b)
	if length<0.05 or outward.is_zero_approx():
		return
	var steps:=maxi(1,ceili(length/0.85))
	var points:=[0.0,0.28,1.0]
	var tints:=[opacity,opacity*0.52,0.0]
	for step in steps:
		var start:=a.lerp(b,float(step)/steps)
		var end:=a.lerp(b,float(step+1)/steps)
		for strip in 2:
			for corner: Vector2i in [Vector2i.ZERO,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE]:
				var row:=strip+corner.y
				var p: Vector2=(start if corner.x==0 else end)+outward*depth*float(points[row])
				surface.set_color(Color(0.012,0.017,0.012,tints[row]))
				surface.set_normal(Vector3.UP)
				surface.add_vertex(Vector3(p.x,height_at.call(p.x,p.y)+0.044,p.y))

static func building_edges(design: Dictionary) -> Array:
	var key:=JSON.stringify(design)
	if outlines.has(key):
		return outlines[key]
	if outlines.size()>160:
		outlines.clear()
	var origin:=Collision.origin(design)
	var walls:=Plan.plan_geometry(design)
	var segments: Array=[]
	for wall: Dictionary in walls.walls:
		if wall.group=="outer":
			var outward:=Facade.exterior(wall,walls.floors)
			segments.append([(wall.a-origin)/Plan.PX_PER_M,(wall.b-origin)/Plan.PX_PER_M,outward])
	outlines[key]=segments
	return segments

static func add_building(surface: SurfaceTool,view: Node3D,model: Node3D,building: Dictionary,design: Dictionary) -> int:
	if not building.get("ready",true):
		return 0
	if building.type in Profile.WALLS:
		var at:=Vector2(building.x,building.z)
		var axis:=Vector2.from_angle(-Profile.angle(building))
		var across:=axis.orthogonal()
		var half:=Profile.span(building)*0.5
		var thickness:=0.75 if building.type=="palisade" else 1.12
		for side: float in [-1.0,1.0]:
			var edge:=at+across*side*thickness
			band(surface,edge-axis*half,edge+axis*half,across*side,0.88,0.20,view.display_height)
		return 2
	if design.is_empty() or model.get_child_count()==0 or not model.get_child(0) is Node3D:
		return 0
	var pose: Transform3D=model.transform*model.get_child(0).transform
	var count:=0
	for edge: Array in building_edges(design):
		var a: Vector3=pose*Vector3(edge[0].x,0.0,edge[0].y)
		var b: Vector3=pose*Vector3(edge[1].x,0.0,edge[1].y)
		var outward: Vector3=pose.basis*Vector3(edge[2].x,0.0,edge[2].y)
		if a.y-view.display_height(a.x,a.z)>1.6 and b.y-view.display_height(b.x,b.z)>1.6:
			continue
		var size:=0.80 if building.type in ["hall","market","warehouse"] else 0.62
		band(surface,Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(outward.x,outward.z).normalized(),size,0.31,view.display_height)
		count+=1
	return count

static func install(parent: Node3D,points: PackedVector3Array,tints: PackedColorArray) -> void:
	if finish==null:
		finish=StandardMaterial3D.new()
		finish.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		finish.cull_mode=BaseMaterial3D.CULL_DISABLED
		finish.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		finish.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
		finish.vertex_color_use_as_albedo=true
		finish.render_priority=3
	var node:=MeshInstance3D.new()
	node.name="BuildingContactShades"
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_COLOR]=tints
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	node.mesh=mesh
	node.material_override=finish
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

