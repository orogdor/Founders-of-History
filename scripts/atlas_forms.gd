extends RefCounted

const Atlas=preload("res://scripts/living_atlas.gd")
const KINDS:=["caldera","serac","oasis","bog","coral","rim","paintings","barrow","circle","grove","adit","ruin","wreck","spring","elder","spire","battle","dig"]


static func mesh(kind:String,detail:bool)->ArrayMesh:
	# Baked independently in Blender. World markers and vegetation share the far mesh.
	var suffix := "" if detail else "_far"
	var result := load("res://assets/living_atlas/"+kind+suffix+".res") as ArrayMesh
	if result.surface_get_material(0)!=null:
		return result
	if detail or kind in ["serac","caldera"]:
		var paint:=ShaderMaterial.new()
		paint.shader=preload("res://scripts/atlas_pigment.gdshader")
		paint.set_shader_parameter("grain_map",preload("res://assets/painted/nature/limestone.png"))
		paint.set_shader_parameter("vent",kind=="caldera")
		paint.set_shader_parameter("glacier",kind=="serac")
		paint.set_shader_parameter("wetland",kind in ["oasis","bog","spring"])
		paint.set_shader_parameter("water_tint",Color("528b60") if kind=="bog" else Color("42ccda") if kind=="spring" else Color("27aaac"))
		result.surface_set_material(0,paint)
	else:
		var tint:=StandardMaterial3D.new()
		tint.vertex_color_use_as_albedo=true
		tint.roughness=.91
		result.surface_set_material(0,tint)
	return result

# One draw per visible vent. Simulation time drives the smoke even if the
# camera changes map scale in the middle of an eruption.
static var plume_mesh:ArrayMesh

static func plume(parent:Node3D,frame:Transform3D,cell:Dictionary)->void:
	if plume_mesh==null:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 9:
			for corner:Vector2 in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.RIGHT]:
				st.set_uv(corner);st.set_uv2(Vector2(j/9.,0))
				st.add_vertex(Vector3(corner.x*2.-1.,corner.y*2.-1.,0.))
		plume_mesh=st.commit()
		plume_mesh.custom_aabb=AABB(Vector3(-2,-.25,-2),Vector3(4,4.5,4))
	var node:=MeshInstance3D.new()
	node.name="Vent"
	node.mesh=plume_mesh
	node.transform=frame
	var paint:=ShaderMaterial.new()
	paint.shader=preload("res://scripts/volcanic_plume.gdshader")
	paint.set_shader_parameter("phase_seconds",Atlas.vent_offset(cell))
	node.material_override=paint
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
