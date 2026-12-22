extends SceneTree
## Render same-actor fixed-light comparisons. For each pair, the camera,
## source unit pose, worn material and all unrelated choices are identical.
const Preview = preload("res://scripts/wardrobe_preview.gd")
const Humans = preload("res://scripts/human_factory.gd")
const Tailor = preload("res://scripts/tailor_outfits.gd")
const Rules = preload("res://scripts/wardrobe_issue.gd")
const KIND := "man_at_arms"
const BASE := {
	"head":"mil_great_helm","helmet_front":"spectacles","body":"mil_plate_cuirass",
	"forge_helmet":{"crown":"dome","brow":"plain","nape":"lames","ornament":"brush","size":34,"angle":53,"wear":26,"polish":40},
	"armour_forge":{"chest_style":"banded","collar_style":"gorget","buckle_style":"round","border_style":"plain","left_width":46,"left_height":43,"left_count":2,"hem_shape":"rider","hem_count":2,"hem_length":50,"cloth_tint":"forest","edge_tint":"natural","polish":28},
}
var out: String
var checked:=0
var failed:=0
var stage: Preview
var before_helmet: Dictionary
var before_armour: Dictionary
func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()
func check(ok: bool, lbl: String) -> void:
	checked+=1
	if not ok:
		failed+=1
		printerr("FAIL: ",lbl)
func arrays(mesh: ArrayMesh) -> Dictionary:
	return {
		"positions":mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],
		"indices":mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX],
		}
func shot(name: String, raw: Dictionary, head: bool) -> void:
	var outfit:=Rules.clean(KIND,raw)
	# Same actor, seed, frame and material throughout each row.
	var actor:=Humans.create("man",3,"",380,0,KIND,"standard","standard",outfit)
	actor.scale=Vector3.ONE*1.66
	stage.pivot.add_child(actor)
	var skeleton:=preload("res://scripts/human_rig.gd").find_skeleton(actor)
	if skeleton!=null and skeleton.has_meta("human_rig"):
		skeleton.get_meta("human_rig").apply_pose({"hip_y":.5,"poses":{"upperArm_L":Vector3(-.06,0,.11),"upperArm_R":Vector3(-.06,0,-.11)}})
		skeleton.force_update_all_bone_transforms()
	stage.forge_height=1.65 if head else 1.16
	stage.distance=1.79 if head else 2.64
	stage.pivot.rotation.y=.27
	stage.frame()
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
	var h:=actor.find_child("HelmetFront",true,false) as MeshInstance3D
	var b:=actor.find_child("ArmourForge",true,false) as MeshInstance3D
	check(h!=null and b!=null,name+" fitted human")
	if h!=null and b!=null:
		if name=="helmet-a":before_helmet=arrays(h.mesh);before_armour=arrays(b.mesh)
		if name=="helmet-b":
			check(arrays(h.mesh)!=before_helmet and arrays(b.mesh)==before_armour,"only face silhouette changes, not chest")
			before_helmet=arrays(h.mesh)
		if name=="helmet-c":
			check(arrays(h.mesh)==before_helmet and arrays(b.mesh)==before_armour,"wear, edge and crest colours keep these shapes")
		if name=="body-a":before_helmet=arrays(h.mesh);before_armour=arrays(b.mesh)
		if name=="body-b":
			check(arrays(h.mesh)==before_helmet and arrays(b.mesh)!=before_armour,"only breast shape changes")
			before_armour=arrays(b.mesh)
		if name=="body-c":
			check(arrays(h.mesh)==before_helmet and arrays(b.mesh)==before_armour,"body surface only, no silhouette movement")
	var image: Image=stage.get_child(0).get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	check(image.save_png(out.path_join(name+".png"))==OK,"wrote "+name)
	actor.queue_free()
	await process_frame
func run() -> void:
	if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().is_empty():quit(2);return
	out=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	Tailor.data()
	root.size=Vector2i(640,640)
	stage=Preview.new()
	root.add_child(stage)
	stage.size=Vector2(640,640)
	stage.set_equipment_stage()
	stage.set_equipment_light("day")
	var v:=BASE.duplicate(true)
	await shot("helmet-a",v,true)
	v.helmet_front="arched"
	await shot("helmet-b",v,true)
	v.forge_helmet.merge({"wear":73,"trim_tone":"aged","crest_dye":"brick"},true)
	await shot("helmet-c",v,true)
	v=BASE.duplicate(true)
	await shot("body-a",v,false)
	v.armour_forge.chest_style="chevron"
	await shot("body-b",v,false)
	v.armour_forge.merge({"border_style":"frets","edge_tint":"ochre","polish":64},true)
	await shot("body-c",v,false)
	print("PRECISION_ONE_CHANGE checked=",checked," failures=",failed)
	quit(0 if failed==0 else 1)
