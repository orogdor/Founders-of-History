extends SceneTree
## godot --headless --path . -s tests/leg_guards.gd
const Humans=preload("res://scripts/human_factory.gd")
const Rules=preload("res://scripts/wardrobe_issue.gd")
const Guards=preload("res://scripts/leg_guards.gd")
const Motion=preload("res://scripts/human_motion.gd")
var checks:=0
var failures:=0
var peak:=0.
var fittings:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",reason)

func inspect(actor: Node3D,pair: MeshInstance3D,kind: String,style: String) -> void:
	var boots:=pair.get_parent() as MeshInstance3D
	var rig:=pair.get_node(pair.skeleton) as Skeleton3D
	check(boots.skin==pair.skin and rig==boots.get_parent(),kind+" follows the same skeleton")
	var shader:=pair.material_override as ShaderMaterial
	check(shader.get_shader_parameter("style")==Guards.STYLES.find(style),kind+" assigned "+style)
	check(shader.get_shader_parameter("stroke_atlas")!=null,kind+" costume brushwork")
	var arrays:=pair.mesh.surface_get_arrays(0)
	var positions: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array=arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
	var valid:=positions.size()>0 and joints.size()==positions.size()*4 and weights.size()==joints.size()
	if valid:
		for i in positions.size():
			var joint:=joints[i*4]
			var bone:="calf_l" if positions[i].x>0. else "calf_r"
			if weights[i*4]!=1. or str(pair.skin.get_bind_name(joint)).to_lower()!=bone or not positions[i].is_finite():
				valid=false;break
	check(valid,kind+" every vertex follows the correct calf")
	check(pair.mesh.get_surface_count()==1 and arrays[Mesh.ARRAY_INDEX].size()<=384*3,kind+" draw and triangle limit")
	check(pair.lod_bias==boots.lod_bias and boots.visibility_range_end==pair.visibility_range_end,kind+" boot distance")
	if not valid:return
	# Measure the actual skinned centre at the lower hem against the foot
	# pivot through a stride. This catches crossed legs or an inverted bind.
	var motion:=Motion.new()
	var worst:=0.
	var swing:=0.
	var start:=Vector3.ZERO
	for frame in 9:
		motion.apply(actor,.10*frame,true,"",1.,.165)
		for side in 2:
			var first:=side*(positions.size()/2)+Guards.SEGMENTS+1
			var centre:=Vector3.ZERO
			for i in Guards.SEGMENTS:centre+=positions[first+i]
			centre/=float(Guards.SEGMENTS)
			var bind:=joints[first*4]
			var calf:=rig.find_bone(pair.skin.get_bind_name(bind))
			var foot:=rig.find_bone("foot_l" if side==0 else "foot_r")
			var cuff: Vector3=rig.get_bone_global_pose(calf)*pair.skin.get_bind_pose(bind)*centre
			worst=maxf(worst,cuff.distance_to(rig.get_bone_global_pose(foot).origin))
			if side==0:
				if frame==0:start=cuff
				swing=maxf(swing,cuff.distance_to(start))
	peak=maxf(peak,worst)
	check(swing>.10 and worst<.095,"%s stride, swing %.3f, cuff distance %.3f"%[kind,swing,worst])

func run() -> void:
	for kind: String in Rules.PATTERNS.data.army:
		var age:=Rules.era_of(kind)
		var actor:=Humans.create("man",age,"",380,0)
		root.add_child(actor)
		actor.set_meta("human_unit",kind)
		var kit:=Rules.generate(kind,416)
		kit.erase("legs")
		actor.set_meta("human_kit",kit)
		Humans.dress(actor,age)
		check(actor.find_child("LegGuards",true,false)==null,kind+" old pattern unchanged")
		for style: String in Rules.style_options(kind,"legs",kit):
			var design:=kit.duplicate()
			design.legs=style
			check(Rules.clean(kind,design)==design and Rules.pattern_cost(kind,design)==Rules.pattern_cost(kind,kit),kind+" cosmetic only")
			actor.set_meta("human_kit",design)
			Humans.dress(actor,age)
			var pair:=actor.find_child("LegGuards",true,false) as MeshInstance3D
			check(pair!=null and actor.find_children("LegGuards","MeshInstance3D",true,false).size()==1,kind+" one pair")
			if pair==null:continue
			inspect(actor,pair,kind,style)
			fittings+=1
			var mesh:=pair.mesh
			var tint:=pair.material_override
			design.edging="ochre" if design.get("edging","")!="ochre" else "undyed"
			Humans.dress(actor,age)
			check(pair==actor.find_child("LegGuards",true,false) and mesh==pair.mesh and pair.material_override!=tint,kind+" dye rebind")
		actor.set_meta("human_kit",kit)
		Humans.dress(actor,age)
		check(actor.find_child("LegGuards",true,false)==null,kind+" clear pair")
		actor.free()
		await process_frame
	check(Guards.shapes.size()<=Guards.CACHE_SIZE and Guards.palettes.size()<=Guards.CACHE_SIZE,"Bounded guards caches")
	print("Leg guards: %d fittings; %d checks; %d failures; max ankle-centre distance %.3f m"%[fittings,checks,failures,peak])
	quit(1 if failures>0 else 0)
