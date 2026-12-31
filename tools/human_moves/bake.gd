extends SceneTree
## Bakes every described movement into the game's animation libraries.
##   godot --headless --path . -s tools/human_moves/bake.gd [-- clip-name-part]
const Kimodo:=preload("res://tools/human_moves/kimodo_layer.gd")
const Solver:=preload("res://tools/human_moves/solver.gd")
const Moves:=preload("res://tools/human_moves/motion.gd")
const SOURCES:=["gaits","rest","work","life","arms","crew"]
const PEOPLE:={"man":"male","woman":"female","child":"male"}
const Battle:=preload("res://scripts/combat_moves.gd")
const Arms:=preload("res://tools/human_moves/arms.gd")
const OUT:="res://assets/people/hc/animations/moves_%s.res"
const RATE:=24.0

func _init() -> void:
	if not Kimodo.read_layers():
		push_error("Invalid Kimodo motion data");quit(1);return
	var only:="";var args:=OS.get_cmdline_user_args()
	if args.size()>0:only=args[0]
	var figures: AnimationLibrary=load(Battle.MOVES) if only!="" and ResourceLoader.exists(Battle.MOVES) else AnimationLibrary.new()
	for who in PEOPLE:
		var scene: Node=(load("res://assets/people/hc/base/base_%s.glb"%PEOPLE[who]) as PackedScene).instantiate()
		var skeleton: Skeleton3D=scene.find_children("*","Skeleton3D",true,false)[0]
		var solver:=Solver.new(skeleton)
		var clips:=collect(who)
		var path: String=OUT%who
		var library: AnimationLibrary=load(path) if only!="" and ResourceLoader.exists(path) else AnimationLibrary.new()
		var worst: Array=[]
		for name in clips:
			if only!="" and not name.contains(only):continue
			if not Kimodo.layers.has(name):
				push_error("Missing Kimodo guide: "+name);scene.free();quit(1);return
			var clip:=bake(solver,clips[name])
			if library.has_animation(name):library.remove_animation(name)
			library.add_animation(name,clip)
			if name.begins_with("w_"):
				var short: String=name.substr(2)
				if figures.has_animation(short):figures.remove_animation(short)
				figures.add_animation(short,bake_figure(solver,clips[name],short.get_slice("_",0)))
			if solver.missed>0.03:worst.append("%s %.2f %s"%[name,solver.missed,solver.miss_note])
		if ResourceSaver.save(library,path,ResourceSaver.FLAG_COMPRESS)!=OK:
			push_error("Cannot save "+path);scene.free();quit(1);return
		print(who," clips ",library.get_animation_list().size()," size ",FileAccess.get_file_as_bytes(path).size()/1024," KB")
		if not worst.is_empty():print("  out of reach: ",", ".join(worst))
		scene.free()
	if ResourceSaver.save(figures,Battle.MOVES,ResourceSaver.FLAG_COMPRESS)!=OK:
		push_error("Cannot save "+Battle.MOVES);quit(1);return
	print("soldier figures ",figures.get_animation_list().size()," size ",FileAccess.get_file_as_bytes(Battle.MOVES).size()/1024," KB")
	quit()

static func collect(who: String) -> Dictionary:
	var all: Dictionary={}
	for source in SOURCES:
		var path: String="res://tools/human_moves/%s.gd"%source
		if source=="crew" and who=="child":continue
		all.merge(load(path).clips(who),true)
	# Several actions intentionally share a base description. Each has
	# its own generated performance, so never tag the shared dictionary.
	for name in all:
		all[name]=all[name].duplicate()
		all[name].guide=name
	return all

static func bake(solver: Solver,spec: Dictionary) -> Animation:
	var moves:=Moves.new(spec,solver)
	solver.missed=0.0
	var clip:=Animation.new();clip.length=spec.len
	clip.set_meta("motion_source",Kimodo.SOURCE)
	clip.loop_mode=Animation.LOOP_LINEAR if spec.get("loop",true) else Animation.LOOP_NONE
	var count:=maxi(2,int(ceil(float(spec.len)*float(spec.get("rate",RATE)))))
	var skeleton:=solver.skeleton
	var bones: Array=[]
	for i in skeleton.get_bone_count():
		var name:=skeleton.get_bone_name(i)
		if name!="root" and not name.contains("leaf"):bones.append(i)
	var samples: Array=[];var places: Array=[]
	var phases:=Kimodo.phases(moves,count)
	for k in count+1:
		solver.solve(Kimodo.pose(moves,phases[k]))
		var row: Array=[]
		for b in bones:row.append(solver.local_rotation(b))
		samples.append(row);places.append(solver.pelvis_position())
	Kimodo.stabilize(samples,moves,Kimodo.limb_tracks(skeleton,bones),phases)
	for i in bones.size():
		var track:=clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track,NodePath("Armature/Skeleton3D:"+skeleton.get_bone_name(bones[i])))
		var kept:=-1
		for k in count+1:
			# Straight stretches need no keys in between.
			var needed:=k==0 or k==count
			if not needed:
				var next: Quaternion=samples[k+1][i]
				for j in range(kept+1,k+1):
					var u:=(phases[j]-phases[kept])/(phases[k+1]-phases[kept])
					if (samples[kept][i] as Quaternion).slerp(next,u).angle_to(samples[j][i])>0.004:needed=true;break
			if needed:
				clip.rotation_track_insert_key(track,clip.length*phases[k],samples[k][i]);kept=k
	var track:=clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(track,NodePath("Armature/Skeleton3D:pelvis"))
	for k in count+1:clip.position_track_insert_key(track,clip.length*phases[k],places[k])
	return clip

static func bake_figure(solver: Solver,spec: Dictionary,family: String) -> Animation:
	var moves:=Moves.new(spec,solver)
	var clip:=Animation.new();clip.length=spec.len
	clip.set_meta("motion_source",Kimodo.SOURCE)
	clip.loop_mode=Animation.LOOP_LINEAR if spec.get("loop",true) else Animation.LOOP_NONE
	# The left hand of a bowman aims; so do both hands of a man with a gun or a crossbow, and the hand on the arrow.
	var aimed: Array=["L","R"] if family in Arms.AIMED else []
	var count:=int(ceil(float(spec.len)*30.0))
	for short in Solver.FIGURE:
		clip.track_set_path(clip.add_track(Animation.TYPE_ROTATION_3D),NodePath("Moves:"+short))
	var lift:=clip.add_track(Animation.TYPE_POSITION_3D);clip.track_set_path(lift,NodePath("Moves:B"))
	var pelvis: int=solver.id["pelvis"]
	var samples:=[]
	var phases:=Kimodo.phases(moves,count)
	for k in count+1:
		solver.solve(Kimodo.pose(moves,phases[k]))
		samples.append(solver.figure(aimed))
		clip.position_track_insert_key(lift,clip.length*phases[k],solver.at[pelvis]-solver.rest[pelvis].origin)
	Kimodo.stabilize(samples,moves,Solver.FIGURE.keys(),phases)
	for k in count+1:
		var i:=0
		for short in Solver.FIGURE:
			clip.rotation_track_insert_key(i,clip.length*phases[k],samples[k][short])
			i+=1
	return clip
