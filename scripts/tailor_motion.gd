extends RefCounted
## Sewing presentation shares the tailor's normal resident body. No props are
## put into the workshop, house editor, or save; the cloth stays in the hands.
const Workshop=preload("res://scripts/workshop_motion.gd")
const Cloth=preload("res://scripts/clothing_economy.gd")
const Rig=preload("res://scripts/human_rig.gd")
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

static func painted_finish(key: String) -> StandardMaterial3D:
	var finish:=Workshop.finish(key).duplicate() as StandardMaterial3D
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	return finish

static func patch_mesh(period: int) -> ArrayMesh:
	if swatches.has(period):
		return swatches[period]
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(painted_finish("leather" if period==0 else "linen" if period==1 else "blue"))
	var out:=ArrayMesh.new()
	# Pinch the top corner in the left hand; offset each band to give the cloth
	# a small drape rather than the silhouette of a perfectly flat sign.
	var left:=[Vector3(-.055,.052,-.015),Vector3(-.146,-.043,-.067),Vector3(-.128,-.145,-.113),Vector3(-.099,-.225,-.139)]
	var right:=[Vector3(.080,.051,.041),Vector3(.128,-.051,.004),Vector3(.148,-.148,-.052),Vector3(.127,-.236,-.087)]
	for i in 3:
		surface.add_vertex(left[i]);surface.add_vertex(right[i]);surface.add_vertex(right[i+1])
		surface.add_vertex(left[i]);surface.add_vertex(right[i+1]);surface.add_vertex(left[i+1])
	surface.generate_normals()
	surface.commit(out)
	var trim:=Workshop.new()
	for i in 4:
		var x:=-.066+float(i)*.047
		trim.box("warp",Vector3(x,-.216,-.107+.017*i),Vector3(.026,.015,.017))
	for layer: SurfaceTool in trim.batches.values():
		layer.commit(out)
	swatches[period]=out
	return out

static func needle_mesh() -> Mesh:
	if needle==null:
		var shaft:=CylinderMesh.new()
		shaft.radial_segments=6
		shaft.rings=1
		shaft.top_radius=.002
		shaft.bottom_radius=.009
		shaft.height=.154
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

static func show(figure: Node3D, sewing: bool, time: float) -> void:
	if not sewing and not figure.has_meta(SWATCH_META):
		return
	var current: Dictionary=figure.get_meta(SWATCH_META,{})
	var visible:=sewing and Workshop.near_camera(figure,Vector3.UP*.15)
	if not visible:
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
		current={"cloth":fabric,"period":-1}
		var right:=grip(figure,skeleton,"hand_R","SewingNeedleGrip")
		if right!=null:
			var tool:=MeshInstance3D.new()
			tool.name="SewingNeedle"
			tool.mesh=needle_mesh()
			tool.position=Vector3(.021,.055,.009)
			tool.rotation.z=-.29
			tool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			right.add_child(tool)
			current.needle=tool
		figure.set_meta(SWATCH_META,current)
	var cloth:=current.cloth as MeshInstance3D
	var period:=clampi(int(figure.get_meta("human_era",0)),0,2)
	if int(current.period)!=period:
		cloth.mesh=patch_mesh(period)
		if current.has("needle"):
			current.needle.material_override=Workshop.finish(["flint","bronze","steel"][period])
		current.period=period
	var phase:=Workshop.phase_of(figure,"sew",time)
	cloth.rotation.x=.12+sin(phase.x*TAU)*.15 if phase.y>0.0 else .12
	cloth.rotation.z=.20-sin(phase.x*TAU)*.17 if phase.y>0.0 else .20
	cloth.show()
	if current.has("needle"):current.needle.visible=phase.y>0.0
