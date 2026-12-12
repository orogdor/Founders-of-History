extends RefCounted
## Contact shade for the house editor's walk-through. A roof can block the
## entire sun shadow map, so show the feet touching the floor even indoors.
## One unlit surface per furnished floor, never added to the city map.
const Models=preload("res://scripts/household_models.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const STEPS:=16

static func ring(c: Vector3,half: Vector3,scale_factor: float,i: int) -> Vector3:
	var t:=TAU*i/STEPS
	var u:=cos(t)
	var v:=sin(t)
	return c+Vector3(signf(u)*pow(absf(u),.68)*half.x,0,signf(v)*pow(absf(v),.68)*half.z)*scale_factor

static func add_patch(surface: SurfaceTool,bounds: AABB,offset: int) -> void:
	var center:=bounds.get_center()
	center.y=.014
	var half:=bounds.size*.53+Vector3(.034,0,.034)
	for j in 3:
		surface.set_color(Color(0.077,0.038,0.019,[.48,.315,0.][j]))
		for i in STEPS:
			surface.add_vertex(ring(center,half,[.18,.79,1.19][j],i))
	for i in STEPS:
		var next:=(i+1)%STEPS
		if i>0 and i<STEPS-1:
			for k:int in [0,next,i]:surface.add_index(offset+k)
		for j in 2:
			for k:int in [i,next,i+STEPS,next,next+STEPS,i+STEPS]:
				surface.add_index(offset+j*STEPS+k)

static func apply(model: Node3D,design: Dictionary) -> void:
	var upstairs:=model.get_node_or_null("SecondStorey") as Node3D
	if upstairs:
		apply(upstairs,model.upper_plan(design))
	if design.get("rooms",[]).is_empty():
		return
	var polygons:Array=Plan.plan_geometry(design).floors
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offset:=0
	for node in model.get_children():
		if not node is MeshInstance3D or not node.material_override is ShaderMaterial:
			continue
		if node.material_override.shader!=Models.PAINT or node.has_meta("yard_fitting"):
			continue
		var bounds:AABB=node.transform*node.get_aabb()
		if bounds.size.y<.071:
			continue
		var point:Vector2=model.origin+Vector2(node.position.x,node.position.z)*Plan.PX_PER_M
		for floor_polygon:PackedVector2Array in polygons:
			if Plan.inside(point,floor_polygon):
				add_patch(surface,bounds,offset)
				offset+=STEPS*3
				break
	if offset==0:
		return
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	surface.set_material(mat)
	var shade:=MeshInstance3D.new()
	shade.name="FurnitureShade"
	shade.mesh=surface.commit()
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(shade)
