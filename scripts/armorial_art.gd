extends RefCounted
## Show the same shared props used by the battle renderer in a relaxed stance.
## A mixed unit previews a representative sword, not a change to its loadout.
const Rules=preload("res://scripts/wardrobe_issue.gd")
const Rig=preload("res://scripts/human_rig.gd")
const Arsenal=preload("res://scripts/weapon_arsenal.gd")
const Shields=preload("res://scripts/armorial_shields.gd")

static func preview(actor: Node3D,kind: String,team: int,draft: Dictionary) -> void:
	var skeleton:=Rig.find_skeleton(actor)
	if skeleton==null:return
	for attachment in ["ArmorialLeft","ArmorialRight","ArmorialCuff"]:
		var old:=skeleton.get_node_or_null(attachment)
		if old!=null:old.free()
	if actor.has_meta("armorial_wrist"):actor.remove_meta("armorial_wrist")
	var rig: Variant=Rig.of(skeleton)
	if rig==null:return
	var board:=Shields.visual(kind,team,draft)
	if board!=null:
		var frame:=holder(skeleton,rig,"hand_L","ArmorialLeft")
		frame.add_child(board)
		board.position=Vector3(.066,-.073,.143)
		board.rotation=Vector3(.26,.06,.02)
		curl(skeleton,"l")
	if kind in Rules.SWORD_UNITS:
		for id: String in Arsenal.LOADOUTS[kind].melee:
			if Arsenal.family(id)!="sword":continue
			var frame:=holder(skeleton,rig,"hand_R","ArmorialRight")
			var blade:=MeshInstance3D.new()
			blade.name="ArmorialSword"
			blade.mesh=Arsenal.static_mesh(id,"R",str(draft.get("sword","")))
			frame.add_child(blade)
			if frame.name=="GripFrame":
				# The detailed rig exposes a palm and fingers. Point the relaxed
				# wrist down and out, then lay the item across the palm.
				var bone:=skeleton.find_bone(rig.bone_name("hand_R"))
				var palm:=frame.basis.orthonormalized()
				var tilt:=Basis(Vector3.BACK,-.81)*Basis(Vector3.RIGHT,.26)
				var local:=skeleton.get_bone_rest(bone).basis*palm*tilt*palm.inverse()
				actor.set_meta("armorial_wrist",[skeleton,bone,local.orthonormalized().get_rotation_quaternion()])
				pose(actor)
				curl(skeleton,"r")
				Arsenal.fitted_cuff(rig,id,0.,local*frame.position)
				var spread:=.035 if id=="sabre" else .18
				blade.basis=Basis(Vector3.BACK,-.55)*Basis(Vector3.RIGHT,spread)*Basis(Vector3.UP,-.25)*Basis(Vector3.BACK,PI)
				blade.position=blade.basis*Vector3(0,.055,-.01)
			else:
				blade.basis=Basis(Vector3.BACK,-.48)*Basis(Vector3.UP,-1.37)
			break

## The preview idle animation updates the wrist every frame, not the fingers.
## Keep this local to the mannequin; the battle animation owns the soldier.
static func pose(actor: Node3D) -> void:
	if not actor.has_meta("armorial_wrist"):return
	var wrist: Array=actor.get_meta("armorial_wrist")
	var skeleton: Skeleton3D=wrist[0]
	skeleton.set_bone_pose_rotation(wrist[1],wrist[2])

static func curl(skeleton: Skeleton3D,side: String) -> void:
	for digit in ["index","middle","ring","pinky"]:
		for i in 3:
			var bone:=skeleton.find_bone("%s_0%d_%s"%[digit,i+1,side])
			if bone<0:continue
			var rest:=skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
			var angle: float=[1.17,1.30,.83][i]
			skeleton.set_bone_pose_rotation(bone,rest*Quaternion(Vector3.RIGHT,angle))
	for i in 3:
		var bone:=skeleton.find_bone("thumb_0%d_%s"%[i+1,side])
		if bone<0:continue
		var rest:=skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		var angle: float=[.26,.45,.60][i]
		skeleton.set_bone_pose_rotation(bone,rest*Quaternion(Vector3.RIGHT,angle))

static func holder(skeleton: Skeleton3D,rig: Variant,canonical: String,id: String) -> Node3D:
	var attachment:=BoneAttachment3D.new()
	attachment.name=id
	attachment.bone_name=rig.bone_name(canonical)
	skeleton.add_child(attachment)
	var frame: Node3D=rig.grip_frame(canonical) if canonical=="hand_R" else rig.prop_frame(canonical)
	frame.scale/=1.66
	attachment.add_child(frame)
	return frame
