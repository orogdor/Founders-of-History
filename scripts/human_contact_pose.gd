extends RefCounted

var chains: Dictionary={}
var original: Dictionary={}
var skeleton: Skeleton3D
var forward:=Vector3.BACK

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
	forward=rig.space*Vector3.BACK if rig!=null else Vector3.BACK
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
		# step_support accepts tile-local coordinates. A neighbour is translated
		# as one scene, while bone positions and IK targets use world space.
		var tile:=support.get_object() as Node3D
		var origin:=tile.global_position if tile!=null and tile.is_inside_tree() else Vector3.ZERO
		for side in ["foot_L","foot_R"]:
			if chains.has(side):plant(model,chains[side],support,weight,origin)
	if carry and chains.has("hand_R") and chains.has("hand_L"):
		brace(model,weight)

func plant(model: Node3D,chain: PackedInt32Array,support: Callable,weight: float,origin: Vector3) -> void:
	var bone:=chain[2]
	var ankle:=skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
	var rest:=skeleton.to_global(skeleton.get_bone_global_rest(bone).origin).y-model.global_position.y
	var floor_y:float=support.call(ankle.x-origin.x,ankle.z-origin.z,model.global_position.y-origin.y)+origin.y
	var clearance:=clampf(rest,0.015,0.28)
	var ground:=floor_y+clearance
	# Follow the terrain change, preserving the lift authored into the step.
	# During the swing only prevent the foot from intersecting the ground.
	var lifting:=ankle.y-model.global_position.y-clearance
	var contact:=1.0-smoothstep(0.06,0.20,lifting)
	var raise:=maxf(ground-ankle.y,(floor_y-model.global_position.y)*contact)
	# Ease a small correction in rather than snapping at the edge of contact.
	if absf(raise)<=.01:return
	weight*=smoothstep(.01,.026,absf(raise))
	if weight<=0.025:return
	ankle.y+=clampf(raise,-0.23,0.34)*weight
	solve(chain,skeleton.to_local(ankle),true)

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

func solve(chain: PackedInt32Array,target: Vector3,knee:=false) -> void:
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
	if knee:
		# Preserve the animated hip-knee-ankle plane. Using the old thigh
		# alone flips the knee behind the shin as a raised step moves the
		# ankle past the thigh axis. A straight leg has no reliable plane.
		pole=axis.cross(first.cross(second))
		var guide:=forward-axis*forward.dot(axis)
		var bent:=smoothstep(.005,.05,pole.length()/(a+b))
		if bent<1.0: pole=guide.normalized().lerp(pole.normalized(),bent)
	if pole.length_squared()<0.000001:
		pole=forward-axis*forward.dot(axis)
	if pole.length_squared()<0.000001:return
	var bend:=axis*along+pole.normalized()*sqrt(maxf(0.0,a*a-along*along))
	var upper_delta:=Quaternion(first.normalized(),bend.normalized())
	var after:=upper_delta*second.normalized()
	var lower_delta:=Quaternion(after,(axis*d-bend).normalized())
	var upper_basis:=Basis(upper_delta)*upper.basis
	var lower_basis:=Basis(lower_delta*upper_delta)*lower.basis
	set_global_rotation(chain[0],upper_basis)
	# Reuse the solved parent for a direct chain. A rig with extra twist
	# bones still needs the actual intermediate transform.
	set_global_rotation(chain[1],lower_basis,chain[0],upper_basis)
	set_global_rotation(chain[2],tip.basis,chain[1],lower_basis)

func set_global_rotation(bone:int,basis:Basis,known_parent:=-1,known_basis:=Basis.IDENTITY) -> void:
	if not original.has(bone):original[bone]=skeleton.get_bone_pose_rotation(bone)
	var parent:=skeleton.get_bone_parent(bone)
	var parent_basis:=known_basis if parent==known_parent else skeleton.get_bone_global_pose(parent).basis
	skeleton.set_bone_pose_rotation(bone,(parent_basis.inverse()*basis).orthonormalized().get_rotation_quaternion())
