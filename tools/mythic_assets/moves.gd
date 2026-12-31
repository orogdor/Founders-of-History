extends SceneTree
## godot --headless --path . -s tools/mythic_assets/moves.gd [-- kind [clip-name-part]]
## Bakes the movements of the orcs, goblins and trolls on their own bodies: assets/mythic/people/moves_<kind>.res
const Solver:=preload("res://tools/human_moves/solver.gd")
const Moves:=preload("res://tools/human_moves/motion.gd")
const Bake:=preload("res://tools/human_moves/bake.gd")
const Own:=preload("res://tools/mythic_assets/folk_moves.gd")
const Clips:=preload("res://scripts/human_clips.gd")
const WorkPose:=preload("res://scripts/mythic_work_pose.gd")
const RATE:=20.
## A posture in human measure, solved on a body of other proportions.
class Folk extends Solver:
	var man: Solver
	var leg_k:=1.;var arm_k:=1.;var size:=1.
	var knots: Array=[];var style: Dictionary={};var step:=1.
	func _init(target: Skeleton3D,human: Solver,how: Dictionary) -> void:
		super(target);man=human;style=how
		var span:=func(s: Solver,a: String,b: String) -> float:return (s.rest[s.id[b]].origin-s.rest[s.id[a]].origin).length()
		leg_k=(span.call(self,"thigh_l","calf_l")+span.call(self,"calf_l","foot_l"))/(span.call(man,"thigh_l","calf_l")+span.call(man,"calf_l","foot_l"))
		arm_k=(span.call(self,"upperarm_l","lowerarm_l")+span.call(self,"lowerarm_l","hand_l"))/(span.call(man,"upperarm_l","lowerarm_l")+span.call(man,"lowerarm_l","hand_l"))
		size=rest[id.Head].origin.y/man.rest[man.id.Head].origin.y
		for bone in ["foot_l","calf_l","thigh_l","upperarm_l","Head"]:knots.append([man.rest[man.id[bone]].origin,rest[id[bone]].origin])
		knots.append([knots[4][0]+Vector3(0,.22,.06),knots[4][1]+Vector3(0,.22,.06)*size*1.1]);knots.push_front([Vector3(0,0,knots[0][0].z),Vector3(0,0,knots[0][1].z)])
	func place_of(v: Vector3) -> Vector3:
		var i:=0
		while i<knots.size()-2 and v.y>knots[i+1][0].y:i+=1
		var a: Array=knots[i];var b: Array=knots[i+1];var u: float=(v.y-a[0].y)/(b[0].y-a[0].y)
		var from: float=lerpf(a[0].z,b[0].z,clampf(u,0.,1.));var to: float=lerpf(a[1].z,b[1].z,clampf(u,0.,1.))
		var half: float=knots[4][0].x;var mine: float=knots[4][1].x;var x: float=v.x*mine/half if absf(v.x)<half else signf(v.x)*(mine+(absf(v.x)-half)*arm_k)
		return Vector3(x,lerpf(a[1].y,b[1].y,u),to+(v.z-from)*arm_k)
	func carried(p: Dictionary) -> Dictionary:
		var q:=p.duplicate();var free: float=1. if not p.get("lying",false) else 0.
		var wide:=float(style.wide)*free;var dip:=float(style.dip)*free*(1. if v3(p,"hip").y>-.2 else 0.);var stoop:=float(style.stoop)*free
		q.hip=(v3(p,"hip")-Vector3(0,dip,0))*leg_k
		for s in ["l","r"]:
			var side:=1. if s=="l" else -1.;var f:=v3(p,"f"+s);f.z*=step;f.x+=side*wide;q["f"+s]=f*leg_k
			if p.has("h"+s):q["h"+s]=place_of(p["h"+s])
			if p.has("H"+s.to_upper()):q["h"+s]=p["H"+s.to_upper()]
			var a: Vector3=p.get("a"+s,Vector3(side*.06,-.55,.07));a.x+=side*float(style.elbow)*free*clampf(-a.y*2.,0.,1.);q["a"+s]=a*arm_k
			if not p.has("e"+s) and free>0.:q["e"+s]=Vector3(side*.8,-.7,-.45)
		q.sp=v3(p,"sp")+Vector3(stoop,0,0);q.nk=v3(p,"nk")-Vector3(stoop*.85,0,0)
		if p.has("two"):q.two=float(p.two)*size
		if p.has("fore"):q.fore=float(p.fore)*size
		return q
	func solve(p: Dictionary) -> void:super(carried(p))

class Probe extends WorkPose.Arm:
	var goal:=Vector3.INF
	func solve(_s: Skeleton3D,point: Vector3) -> void:goal=point

var skeleton: Skeleton3D;var path:="";var folk: Folk;var man: Solver;var rig: WorkPose;var probes: Array=[]
func _initialize() -> void:run.call_deferred()
func run() -> void:
	var args:=OS.get_cmdline_user_args();var only:=args[1] if args.size()>1 else ""
	var human: Node=(load("res://assets/people/hc/base/base_male.glb") as PackedScene).instantiate();man=Solver.new(human.find_children("*","Skeleton3D",true,false)[0])
	if not Bake.Kimodo.read_layers():
		push_error("Invalid Kimodo motion data");human.free();quit(1);return
	var people:=Bake.collect("man")
	for kind: String in (["orc","goblin","troll"] if args.is_empty() else [args[0]]):
		var scene: Node3D=(load("res://assets/mythic/people/%s_body.glb"%kind) as PackedScene).instantiate();root.add_child(scene);skeleton=scene.find_children("*","Skeleton3D",true,false)[0];path=str(scene.get_path_to(skeleton))
		folk=Folk.new(skeleton,man,Own.STYLE[kind]);var file:="res://assets/mythic/people/moves_%s.res"%kind;var library: AnimationLibrary=load(file) if only!="" and ResourceLoader.exists(file) else AnimationLibrary.new()
		rig=WorkPose.new()
		if rig.attach(scene,kind):
			probes=[Probe.new(skeleton,"R",rig.unit),Probe.new(skeleton,"L",rig.unit)];rig.right=probes[0];rig.left=probes[1]
		var made: Dictionary={}
		var props:=Own.with_props(kind)
		for name: String in props:made[name]=[props[name],name]
		var own:=Own.own(kind)
		for name: String in own:made[name]=[own[name],""]
		for name: String in made:
			made[name][0]=made[name][0].duplicate()
			made[name][0].guide=kind+"/"+name
		for name: String in Own.ALIAS:
			if made.has(name):continue
			var spec: Dictionary=people[Own.ALIAS[name][0]].duplicate()
			if name in ["sleep","slumber","death","get_up"]:spec.lying=true
			made[name]=[spec,""]
		var pace: float=Own.PACE[kind]
		for name: String in Own.GAITS:
			var source: String=Own.GAITS[name];var spec: Dictionary=people[source].duplicate();spec.step=Own.STYLE[kind].step;var stride: float=Clips.STRIDES.get(source,1.4)*folk.leg_k*float(spec.step);spec.len=clampf(stride/pace,.42,3.);made[name]=[spec,{"haul":"haul","shoulder":"shoulder","water_walk":"water_walk"}.get(name,"")]
		for name: String in ["run","run_armed"]:
			var spec: Dictionary=people["jog" if name=="run" else "jog_armed"].duplicate();spec.len=float(spec.len)*sqrt(folk.leg_k);made[name]=[spec,""]
		if kind=="goblin":
			var flee: Dictionary=people.jog_armed.duplicate();flee.len=float(flee.len)*sqrt(folk.leg_k);made.escape=[flee,""]
		var slow:=sqrt(folk.size)
		for family: String in Own.FAMILIES[kind]:
			for action: String in Own.ACTIONS:
				var name:="w_%s_%s"%[family,action]
				if people.has(name):var spec: Dictionary=people[name].duplicate();spec.len=float(spec.len)*slow;made[name]=[spec,""]
		var first: String=Own.FAMILIES[kind][0]
		for pair: Array in [["attack","attack_1"],["spar","attack_2"],["cleave","power_1"],["parry","guard_1"],["lunge","attack_1"]]:
			if not made.has(pair[0]):made[pair[0]]=made["w_%s_%s"%["spear" if pair[0]=="lunge" and kind=="goblin" else first,pair[1]]]
		var worst: Array=[]
		for name: String in made:
			if only!="" and not name.contains(only):continue
			if not Bake.Kimodo.layers.has(made[name][0].guide):
				push_error("Missing Kimodo guide: "+name);scene.free();human.free();quit(1);return
			folk.missed=0.;var clip:=bake(made[name][0],str(made[name][1]),name)
			if library.has_animation(name):library.remove_animation(name)
			library.add_animation(name,clip)
			if folk.missed>.05*folk.size:worst.append("%s %.2f"%[name,folk.missed/folk.size])
		if ResourceSaver.save(library,file,ResourceSaver.FLAG_COMPRESS)!=OK:
			push_error("Cannot save "+file);scene.free();human.free();quit(1);return
		print("MOVES ",kind," clips ",library.get_animation_list().size()," KB ",FileAccess.get_file_as_bytes(file).size()/1024," leg %.2f arm %.2f size %.2f"%[folk.leg_k,folk.arm_k,folk.size])
		if not worst.is_empty():print("  out of reach: ",", ".join(worst))
		scene.free()
	human.free();quit()

func bake(spec: Dictionary,prop: String,name: String) -> Animation:
	var moves:=Moves.new(spec,man);var clip:=Animation.new();clip.length=spec.len;var looped:=bool(spec.get("loop",true)) and name!="death"
	clip.set_meta("motion_source",Bake.Kimodo.SOURCE)
	clip.loop_mode=Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE;folk.step=float(spec.get("step",1.))
	var count:=maxi(6,int(ceil(float(spec.len)*RATE)));var bones: Array=[];var samples: Array=[];var places: Array=[]
	var phases:=Bake.Kimodo.phases(moves,count)
	for i in skeleton.get_bone_count():
		var bone:=skeleton.get_bone_name(i)
		if bone!="root" and not bone.contains("leaf"):bones.append(i)
	if prop!="" and rig!=null:rig.select(skeleton.owner if skeleton.owner!=null else skeleton.get_parent(),WorkPose.KITS.get(prop,"shoulder" if prop=="lift" and rig.unit>1.2 else "logs"))
	for k in count+1:
		var t:=phases[k];var p: Dictionary=Bake.Kimodo.pose(moves,t)
		if spec.get("lying",false):p.lying=true
		folk.solve(p)
		if prop!="":
			# first the body, then the handles where the prop really is, then the arms again
			show_pose();for probe in probes:probe.goal=Vector3.INF
			rig.apply(prop,fposmod(t,1.) if looped else t,name in ["haul","shoulder","water_walk"] or name=="lift")
			for i in 2:
				if (probes[i].goal as Vector3).is_finite():p["HR" if i==0 else "HL"]=probes[i].goal
			folk.solve(p)
		var row: Array=[]
		for b in bones:row.append(folk.local_rotation(b))
		samples.append(row);places.append(folk.pelvis_position())
	if prop!="":rig.stop()
	Bake.Kimodo.stabilize(samples,moves,Bake.Kimodo.limb_tracks(skeleton,bones),phases)
	for i in bones.size():
		var track:=clip.add_track(Animation.TYPE_ROTATION_3D);clip.track_set_path(track,NodePath(path+":"+skeleton.get_bone_name(bones[i])));var kept:=-1
		for k in count+1:
			var needed:=k==0 or k==count
			if not needed:
				var next: Quaternion=samples[k+1][i]
				for j in range(kept+1,k+1):
					if (samples[kept][i] as Quaternion).slerp(next,(phases[j]-phases[kept])/(phases[k+1]-phases[kept])).angle_to(samples[j][i])>.006:needed=true;break
			if needed:clip.rotation_track_insert_key(track,clip.length*phases[k],samples[k][i]);kept=k
	var track:=clip.add_track(Animation.TYPE_POSITION_3D);clip.track_set_path(track,NodePath(path+":pelvis"))
	for k in count+1:clip.position_track_insert_key(track,clip.length*phases[k],places[k])
	return clip
func show_pose() -> void:
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i)!="root":skeleton.set_bone_pose_rotation(i,folk.local_rotation(i))
	skeleton.set_bone_pose_position(folk.id.pelvis,folk.pelvis_position())
