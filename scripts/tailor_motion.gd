extends RefCounted
## Sewing presentation shares the tailor's normal resident body. No props are
## put into the workshop, house editor, or save; the cloth stays in the hands.
const Workshop=preload("res://scripts/workshop_motion.gd")
const Cloth=preload("res://scripts/clothing_economy.gd")
const Rig=preload("res://scripts/human_rig.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
const CuttingTools=preload("res://scripts/human_equipment.gd")
const SWATCH_META:=&"sewing_swatch"
static var swatches: Dictionary={}
static var needle: Mesh

static func active_building(producer: Dictionary, person: Dictionary, tile_buildings: Array, tile: Vector2i, activity: String, moving: bool, remaining: float, visible: bool) -> Dictionary:
	if producer.is_empty() or activity!="work" or moving or remaining>.58 or not visible or person.get("jobKind","")!="tailor":
		return {}
	var at: Array=person.get("workTile",[])
	if at.size()!=2 or Vector2i(int(at[0]),int(at[1]))!=tile:
		return {}
	var building:=Workshop.building_for(str(person.get("workerKey","")),tile_buildings)
	if building.is_empty() or not is_same(building,producer) or str(building.get("type",""))!="tailor" or not Cloth.productive(building):
		return {}
	return building

## A raw front panel, a joined sleeve and a bound hem have different outlines.
## Geometry is shared by all shops; dyes and cloth use the garment renderer.
static func patch_mesh(stage: int) -> ArrayMesh:
	if swatches.has(stage):return swatches[stage]
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var widths: Array=[
		[.075,.115,.120,.137], [.067,.148,.096,.106], [.092,.152,.125,.129]
	][stage]
	for band in 3:
		for column in 4:
			for corner: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				var row:=band+corner.y
				var fraction:=row/3.
				var u:=(column+corner.x)/4.
				var x: float=lerpf(-widths[row],widths[row],u)-.028
				var y:=.025-fraction*(.245 if stage==0 else .30)-.030*absf(u-.80)
				var z:=.027*sin((u*1.65+fraction*.20)*TAU)*(.45+.55*fraction)
				var edge:=.006 if row in [0,3] or u in [0.,1.] else .06
				surface.set_uv(Vector2(x,y))
				surface.set_uv2(Vector2(absf(x)-.038,y))
				surface.set_color(Color(edge/.25,1.,1.,1.-fraction))
				surface.add_vertex(Vector3(x,y,z))
	surface.generate_normals()
	var mesh:=surface.commit()
	swatches[stage]=mesh
	return mesh

static func needle_mesh() -> Mesh:
	if needle==null:
		var shaft:=CylinderMesh.new()
		shaft.radial_segments=6
		shaft.rings=1
		shaft.top_radius=.002
		shaft.bottom_radius=.0035
		shaft.height=.080
		shaft.material=Workshop.finish("flint")
		needle=shaft
	return needle

static func grip(figure: Node3D, skeleton: Skeleton3D, name: String, mark: String) -> Node3D:
	var rig: Variant=Rig.of(skeleton)
	var bone: String=rig.bone_name(name) if rig!=null else name
	if skeleton.find_bone(bone)<0:
		return null
	var hold:=BoneAttachment3D.new()
	hold.name=mark
	hold.bone_name=bone
	skeleton.add_child(hold)
	if rig==null:
		return hold
	var frame: Node3D=rig.grip_frame(name) if figure.has_meta("human_player") else rig.prop_frame(name)
	hold.add_child(frame)
	return frame

static func show(figure: Node3D, sewing: bool, time: float, workpiece: Dictionary={}) -> void:
	if not sewing and not figure.has_meta(SWATCH_META):
		return
	var current: Dictionary=figure.get_meta(SWATCH_META,{})
	var visible:=sewing and Workshop.near_camera(figure,Vector3.UP*.15)
	if not visible:
		if current.get("working",false):
			var job_tool: Node3D=figure.get_meta("job_tool") if figure.has_meta("job_tool") else null
			if is_instance_valid(job_tool):job_tool.visible=current.get("tool_was_visible",true)
			current.working=false
		if current.has("cutter"):current.cutter.hide()
		if current.has("cloth"):current.cloth.hide()
		if current.has("needle"):current.needle.hide()
		return
	if current.is_empty():
		var skeleton:=Rig.find_skeleton(figure)
		if skeleton==null:
			return
		var left:=grip(figure,skeleton,"hand_L","SewingClothGrip")
		if left==null:
			return
		var fabric:=MeshInstance3D.new()
		fabric.name="SewingCloth"
		fabric.position=Vector3(.028,.026,.004)
		fabric.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		left.add_child(fabric)
		current={"cloth":fabric,"period":-1,"stage":-1}
		var right:=grip(figure,skeleton,"hand_R","SewingNeedleGrip")
		if right!=null:
			var tool:=MeshInstance3D.new()
			tool.name="SewingNeedle"
			tool.mesh=needle_mesh()
			tool.position=Vector3(.015,.033,.007)
			tool.rotation.z=-.29
			tool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			right.add_child(tool)
			current.needle=tool
		figure.set_meta(SWATCH_META,current)
	var cloth:=current.cloth as MeshInstance3D
	var period:=clampi(int(figure.get_meta("human_era",0)),0,6)
	if workpiece.is_empty():workpiece=Cloth.Construction.workpiece({},period,.5)
	if not current.get("working",false):
		var job_tool: Node3D=figure.get_meta("job_tool") if figure.has_meta("job_tool") else null
		if is_instance_valid(job_tool):
			current.tool_was_visible=job_tool.visible
			job_tool.hide()
		current.working=true
	var stage:=int(workpiece.stage)
	var fabric: Dictionary=workpiece.fabric
	if current.stage!=stage:
		cloth.mesh=patch_mesh(stage)
		current.stage=stage
	if current.get("fabric",{})!=fabric:
		cloth.material_override=Tailor.material_for(fabric)
		current.fabric=fabric
	if int(current.period)!=period:
		if current.has("cutter"):
			current.cutter.queue_free()
			current.erase("cutter")
		var cutter_name: String=["tailor_flake","tailor_bronze_edge","tailor_spring_shears","tailor_spring_shears","tailor_shears","tailor_shears","tailor_shears"][period]
		var cutter:=CuttingTools.attach(figure,"hand_R",cutter_name)
		if cutter!=null:current.cutter=cutter
		if current.has("needle"):
			current.needle.material_override=Workshop.finish("warp" if period==0 else "bronze" if period==1 else "steel")
		current.period=period
	var phase:=Workshop.phase_of(figure,"sew",time)
	# The hand holds one point. Gravity keeps the free end hanging even as
	# the palm turns. Preserve the resident's scale and body-facing direction.
	var sway:=sin(phase.x*TAU) if phase.y>0.0 else 0.
	var stretch:=cloth.get_parent_node_3d().global_basis.get_scale().abs()
	var drape:=Basis.from_euler(Vector3(-.14+.09*sway,.25,.12-.11*sway))
	cloth.global_basis=figure.global_basis.orthonormalized()*drape*Basis.from_scale(stretch)
	cloth.show()
	if current.has("needle"):current.needle.visible=phase.y>0.0 and stage!=0
	if current.has("cutter"):current.cutter.visible=phase.y>0.0 and stage==0
