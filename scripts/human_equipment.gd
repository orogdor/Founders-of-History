extends RefCounted

const Motion=preload("res://scripts/human_motion.gd")
static var scenes: Dictionary={}
const FLIP:={"stone_lumber":-0.18,"stone_forester":-0.18,"stone_worker":-0.18,"stone_miner":-0.18,"stone_builder":-0.15,"stone_fisher":-0.08,"stone_hunter":-0.08,"scout":-0.08}
## Liigutusteegi haardes: kui palju eset rusikas üles nihutada (hoitakse varre otsast, mitte keskelt).
const GRIP:={"stone_lumber":0.2,"stone_forester":0.2,"stone_worker":0.2,"stone_miner":0.2,"stone_builder":0.17,"stone_digger":-0.06,"stone_herder":-0.05,"stone_elder":-0.02,"stone_farmer":-0.12,"stone_fisher":0.15,"stone_hunter":0.15,"scout":0.15}
## What kind of tool it is: decides how it is worked with, carried and leaned on (HumanClips.TOOL_ROUTINES).
const STYLES:={"stone_lumber":"axe","stone_forester":"axe","stone_worker":"axe","stone_miner":"pick","stone_builder":"hammer","iron_smith_hammer":"hammer","stone_digger":"spade","stone_farmer":"hoe",
	"stone_fisher":"spear","stone_hunter":"spear","scout":"spear","stone_herder":"staff","stone_elder":"staff","stone_gatherer":"basket","stone_watercarrier":"jug","iron_fishing_net":"net",
	"pitchfork":"fork","scythe":"scythe","saw_two_man":"saw","chainsaw":"engine_saw","power_drill":"drill","tailor_spindle":"spindle"}
static func style(kind: String) -> String:
	return str(STYLES.get(kind,kind.get_slice("_",1)))   # bronze_axe -> axe, steel_tongs -> tongs

## Modelled hanging down from the hand; turned so that, like every other tool, the head is on the thumb side.
const HEAD_DOWN:=["stone_digger","stone_farmer"]
const WORK:={"lumber":"stone_lumber","forester":"stone_forester","quarry":"stone_miner","mine":"stone_miner","coppermine":"stone_miner","tinmine":"stone_miner","hunter":"stone_hunter","fisher":"stone_fisher","berries":"stone_gatherer","market_woman":"stone_gatherer","well":"stone_watercarrier","farm":"stone_farmer","pasture":"stone_herder","study":"stone_elder","claypit":"stone_digger","mason":"stone_builder","builder":"stone_builder"}

static func attach(model: Node,bone: String,kind: String,offset:=Vector3.ZERO) -> Node3D:
	var skeleton:=Motion.find_skeleton(model)
	if skeleton==null:return null
	var rig: Variant=skeleton.get_meta("human_rig") if skeleton.has_meta("human_rig") else null
	var bone_name: String=rig.bone_name(bone) if rig!=null else bone
	if skeleton.find_bone(bone_name)<0:return null
	var path: String="res://assets/people/equipment/"+kind+".glb"
	if not ResourceLoader.exists(path):return null
	if not scenes.has(kind):scenes[kind]=load(path)
	var attachment:=BoneAttachment3D.new();attachment.bone_name=bone_name;skeleton.add_child(attachment)
	var holder: Node3D=attachment
	var grip:=rig!=null and model.has_meta("human_player")   # liigutusteegi klippidel hoitakse eset rusikas
	if rig!=null:holder=rig.grip_frame(bone) if grip else rig.prop_frame(bone);attachment.add_child(holder)
	var prop: Node3D=scenes[kind].instantiate();prop.position=offset
	if grip:
		prop.position.y+=float(GRIP.get(kind,0.0))
		if kind in ["stone_lumber","stone_forester","stone_worker","stone_miner"]:
			# kirves ja kirka: pea kaldub sõrmede poole (randme kalle löögil)
			var pivot:=Transform3D(Basis(Vector3.BACK,-0.5),Vector3.ZERO)
			prop.transform=pivot*prop.transform
		if kind in HEAD_DOWN:prop.transform=Transform3D(Basis(Vector3.RIGHT,PI),Vector3.ZERO)*prop.transform
		prop.scale*=0.82
	else:
		if FLIP.has(kind):prop.rotation.z=PI;prop.position.y+=float(FLIP[kind])
		if kind=="stone_herder":prop.rotation.x=1.4
	prop.set_meta("tool_style",style(kind))
	holder.add_child(prop);return prop

## Kiviaja tööriista kivitera (glTF materjal "material_2") pronksiks (ajastu 1) või rauaks (2+).
static var metals: Dictionary={}
static func metal_head(prop: Node,era: int) -> void:
	var key:="bronze" if era<=1 else "iron"
	if not metals.has(key):
		var m:=StandardMaterial3D.new();m.resource_name="metal_"+key
		m.albedo_color=Color("a8743a") if key=="bronze" else Color("8a8d92")
		m.metallic=0.85;m.roughness=0.38 if key=="bronze" else 0.45
		metals[key]=m
	for node in [prop]+prop.find_children("*","MeshInstance3D",true,false):
		if not node is MeshInstance3D or node.mesh==null:continue
		for s in node.mesh.get_surface_count():
			var mat: Material=node.mesh.surface_get_material(s)
			if mat!=null and str(mat.resource_name)=="material_2":node.set_surface_override_material(s,metals[key])

static func job(model: Node,kind: String) -> Node3D:
	var tool: String=WORK.get(kind,"stone_worker")
	if kind=="pottery_kiln":return null
	return attach(model,"hand_R",tool)

static func load_for(model: Node,kind: String) -> Node3D:
	var load_kind:="sack"
	match kind:
		"wood","timber","plank","lumber","forester":load_kind="wood"
		"berries","gatherer","berry","fruit","vegetables","apple","fish":load_kind="basket"
		"water":load_kind="jug"
	var prop:=attach(model,"hand_L","load_"+load_kind,Vector3(0,-0.06,0.055))
	if prop!=null:
		prop.visible=false
		var bounds:=AABB()
		for mesh: MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):
			var transform:=mesh.transform
			var parent:=mesh.get_parent() as Node3D
			while parent!=prop:
				transform=parent.transform*transform
				parent=parent.get_parent() as Node3D
			var box:=transform*mesh.get_aabb()
			bounds=bounds.merge(box) if bounds.has_volume() else box
		prop.set_meta("carry_bounds",bounds)
	return prop
