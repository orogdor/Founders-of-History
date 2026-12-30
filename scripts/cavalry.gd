extends RefCounted
## Puts a soldier of the mounted units on the horse of assets/beasts: the old painted horse is cut out of his
## figure, the new one carries the saddle, bridle or barding of its age (horse_tack.gd) and has gaits of its own.
const Beasts=preload("res://scripts/beasts.gd")
const Tack=preload("res://scripts/horse_tack.gd")
const AnimalMotion=preload("res://scripts/animal_motion.gd")
const KINDS:=["bronze_cavalry","cavalry","knight","heavy_cavalry","cuirassier","dragoon"]
const SEAT_Z:=.08
static var cut: Dictionary={}

static func mount(model: Node3D,kind: String,team: int,seed: int) -> bool:
	if kind not in KINDS or model.has_node("Mount"):return false
	var source: Skeleton3D
	for node in model.find_children("*","Skeleton3D",true,false):
		if (node as Skeleton3D).find_bone("horse")>=0:source=node;break
	if source==null:return false
	for node in source.find_children("*","MeshInstance3D",true,false):
		if (node as MeshInstance3D).skin!=null and String(node.name).begins_with("Soldier"):without_horse(node,source)
	var horse:=Beasts.make("horse",seed);horse.name="Mount";horse.scale=Vector3.ONE*(1.05 if kind in ["knight","heavy_cavalry","cuirassier"] else 1.0)
	model.add_child(horse);Tack.dress(horse,kind,preload("res://scripts/war_machines.gd").dye(team))
	model.set_meta("mount",horse);model.set_meta("mount_source",source);model.set_meta("mount_clock",float(posmod(seed,97))*.13)
	update(model,0.);return true

static func without_horse(node: MeshInstance3D,source: Skeleton3D) -> void:
	var mesh:=node.mesh as ArrayMesh
	if mesh==null:return
	if not cut.has(mesh):
		var own:={}
		for i in node.skin.get_bind_count():
			var bone:=node.skin.get_bind_bone(i)
			if bone<0:bone=source.find_bone(node.skin.get_bind_name(i))
			if bone>=0 and source.get_bone_name(bone).begins_with("horse"):own[i]=true
		var out:=ArrayMesh.new()
		for s in mesh.get_surface_count():
			var a:=mesh.surface_get_arrays(s);var bones=a[Mesh.ARRAY_BONES];var weights=a[Mesh.ARRAY_WEIGHTS];var index: PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array();var keep:=PackedInt32Array()
			if bones!=null and not index.is_empty():
				var per:=int(bones.size()/maxi(1,(a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
				for t in range(0,index.size(),3):
					var horse:=0
					for k in 3:
						var best:=0
						for q in per:
							if weights[index[t+k]*per+q]>weights[index[t+k]*per+best]:best=q
						if own.has(int(bones[index[t+k]*per+best])):horse+=1
					if horse<2:keep.append_array([index[t],index[t+1],index[t+2]])
			else:keep=index
			if keep.is_empty():keep=PackedInt32Array([0,0,0])
			a[Mesh.ARRAY_INDEX]=keep;out.add_surface_from_arrays(mesh.surface_get_primitive_type(s),a);out.surface_set_material(s,mesh.surface_get_material(s))
		cut[mesh]=out
	node.mesh=cut[mesh]

## Gait of the horse and the rise and fall of the saddle under the rider.
static func update(model: Node3D,dt: float) -> void:
	if not model.has_meta("mount"):return
	var horse: Variant=model.get_meta("mount")
	if not is_instance_valid(horse):return
	var clock:=float(model.get_meta("mount_clock",0.))+dt;model.set_meta("mount_clock",clock)
	var state:=str(model.get_meta("soldier_anim","idle"));var clip:="alert" if state=="idle" else "run" if state in ["walk","run","march"] else "death" if state=="death" else "hit" if state=="hit" else "alert"
	if state=="march":clip="walk"
	# The rider can swing, brace or take a hit while the mount keeps moving.
	if model.has_meta("battle_speed") and state!="death":
		var speed:=float(model.get_meta("battle_speed"))
		clip="run" if speed>=5.6 else "trot" if speed>=2.2 else "walk" if speed>.05 else "alert"
	AnimalMotion.pose(horse,clip,clock,clock)
	var skeleton: Skeleton3D=horse.get_node("Skeleton3D");var chest:=skeleton.find_bone("chest");var rest:=skeleton.get_bone_global_rest(chest).origin;var at:=skeleton.get_bone_global_pose(chest)
	var seat:=Vector3(0,1.55,SEAT_Z);var lift: Vector3=(at.origin+at.basis*(seat-rest)-seat)*horse.scale.x+Vector3(0,1.55*(horse.scale.x-1.),0)
	var fallen:=0.
	if state=="death":
		fallen=minf(1.,float(model.get_meta("mount_fall",0.))+dt/.75);model.set_meta("mount_fall",fallen);lift=Vector3(0,.0,0)
	var place:=Transform3D(Basis(Vector3.BACK,-fallen*1.45),lift+Vector3(.95,-.10,0)*fallen) if fallen>0. else Transform3D(Basis.IDENTITY,lift)
	if fallen>0.:   # thrown to the side the horse does not fall on
		place=Transform3D(Basis(Vector3.BACK,-1.45*fallen),Vector3(-.35*fallen,.95*fallen*(1.-fallen)*.6,0))
	for rider in [rig(model),model.get_node_or_null("SoldierHuman")]:
		if rider==null:continue
		if not rider.has_meta("seat_home"):rider.set_meta("seat_home",(rider as Node3D).transform)
		(rider as Node3D).transform=place*(rider.get_meta("seat_home") as Transform3D)

## The figure's own armature node just under the model.
static func rig(model: Node3D) -> Node3D:
	var node: Node=model.get_meta("mount_source")
	while node.get_parent()!=null and node.get_parent()!=model:node=node.get_parent()
	return node as Node3D
