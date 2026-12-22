extends RefCounted

var chains: Dictionary={}
var original: Dictionary={}
var skeleton: Skeleton3D

func clear() -> void:
	if not is_instance_valid(skeleton):
		original.clear()
		return
	for bone: int in original:
		skeleton.set_bone_pose_rotation(bone,original[bone])
	original.clear()

func bind(target: Skeleton3D) -> void:
	skeleton=target
	chains.clear()
	var rig: Variant=skeleton.get_meta("human_rig",null) if skeleton.has_meta("human_rig") else null
	for names: Array in [["thigh_L","shin_L","foot_L"],["thigh_R","shin_R","foot_R"],["upperArm_R","forearm_R","hand_R"],["upperArm_L","forearm_L","hand_L"]]:
		var indices:=PackedInt32Array()
		for name: String in names:
			indices.append(skeleton.find_bone(rig.bone_name(name) if rig!=null else name))
		if indices[0]<0 or indices[1]<0 or indices[2]<0:continue
		chains[names.back()]=indices

func adjust(model: Node3D,target: Skeleton3D,support: Callable,carry: bool) -> void:
	if not model.is_inside_tree() or not model.is_visible_in_tree():return
	var camera:=model.get_viewport().get_camera_3d()
	if camera==null:return
	var weight:=1.0-smoothstep(23.0,41.0,camera.global_position.distance_to(model.global_position))
	if weight<=0.01:return
	if target!=skeleton:bind(target)
	if support.is_valid():
		for side in ["foot_L","foot_R"]:
			if chains.has(side):plant(model,chains[side],support,weight)
	if carry and chains.has("hand_R") and chains.has("hand_L"):
		brace(model,weight)

func plant(model: Node3D,chain: PackedInt32Array,support: Callable,weight: float) -> void:
	var bone:=chain[2]
	var ankle:=skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
	var rest:=skeleton.to_global(skeleton.get_bone_global_rest(bone).origin).y-model.global_position.y
	var floor_y: float=support.call(ankle.x,ankle.z,model.global_position.y)
	var clearance:=clampf(rest,0.015,0.28)
	var ground:=floor_y+clearance
	var raise:=ground-ankle.y
	var lifting:=ankle.y-model.global_position.y-clearance
	var contact:=1.0-smoothstep(0.06,0.20,lifting)
	if raise<0.0:weight*=contact   # a foot lifted by the movement itself stays up
	if absf(raise)<0.012 or weight<=0.03:return
	ankle.y+=clampf(raise,-0.23,0.34)*weight
	solve(chain,skeleton.to_local(ankle))

func brace(model: Node3D,weight: float) -> void:
	var prop: Node3D=model.get_meta("job_load",null) if model.has_meta("job_load") else null
	if not is_instance_valid(prop) or not prop.visible:return
	var grip: AABB=prop.get_meta("carry_bounds",AABB())
	if not grip.has_volume():return
	# Compute the prop pose from the hand we just animated. Bone attachments
	# themselves are updated at the end of the skeleton pass.
	var left: PackedInt32Array=chains.hand_L
	var holder:=prop.get_parent() as Node3D
	var prop_pose: Transform3D=skeleton.get_bone_global_pose(left[2])*holder.transform*prop.transform
	if prop.get_parent() is BoneAttachment3D:
		prop_pose=skeleton.get_bone_global_pose(left[2])*prop.transform
	var chain: PackedInt32Array=chains.hand_R
	var hand:=skeleton.get_bone_global_pose(chain[2]).origin
	var hand_in_prop:=prop_pose.affine_inverse()*hand
	var center:=grip.get_center()
	var near:=Vector3(clampf(hand_in_prop.x,grip.position.x,grip.end.x),
		lerpf(grip.position.y,grip.end.y,0.58),clampf(hand_in_prop.z,grip.position.z,grip.end.z))
	var direction:=Vector2(near.x-center.x,near.z-center.z)
	if direction.length_squared()<0.00001:near.x=grip.end.x
	var grip_point:=prop_pose*near
	if skeleton.to_global(hand).distance_to(skeleton.to_global(grip_point))>0.72:return
	solve(chain,hand.lerp(grip_point,weight*0.91))

func solve(chain: PackedInt32Array,target: Vector3) -> void:
	var upper:=skeleton.get_bone_global_pose(chain[0])
	var lower:=skeleton.get_bone_global_pose(chain[1])
	var tip:=skeleton.get_bone_global_pose(chain[2])
	var first:=lower.origin-upper.origin
	var second:=tip.origin-lower.origin
	var a:=first.length()
	var b:=second.length()
	var delta:=target-upper.origin
	if a<0.001 or b<0.001 or delta.length_squared()<0.000001:return
	var axis:=delta.normalized()
	var d:=clampf(delta.length(),absf(a-b)+0.0005,a+b-0.0005)
	var along:=(a*a + d*d - b*b)/(2.0*d)
	var pole:=first-axis*first.dot(axis)
	if pole.length_squared()<0.000001:
		var forward:=skeleton.global_transform.basis.inverse()*Vector3.BACK
		pole=forward-axis*forward.dot(axis)
	if pole.length_squared()<0.000001:return
	var bend:=axis*along+pole.normalized()*sqrt(maxf(0.0,a*a-along*along))
	var upper_delta:=Quaternion(first.normalized(),bend.normalized())
	var after:=upper_delta*second.normalized()
	var lower_delta:=Quaternion(after,(axis*d-bend).normalized())
	var upper_basis:=Basis(upper_delta)*upper.basis
	var lower_basis:=Basis(lower_delta*upper_delta)*lower.basis
	set_global_rotation(chain[0],upper_basis)
	set_global_rotation(chain[1],lower_basis)
	set_global_rotation(chain[2],tip.basis)

func set_global_rotation(bone: int,basis: Basis) -> void:
	if not original.has(bone):original[bone]=skeleton.get_bone_pose_rotation(bone)
	var parent:=skeleton.get_bone_parent(bone)
	var parent_basis:=skeleton.get_bone_global_pose(parent).basis if parent>=0 else Basis.IDENTITY
	skeleton.set_bone_pose_rotation(bone,(parent_basis.inverse()*basis).orthonormalized().get_rotation_quaternion())
