extends SceneTree
## Every animal of assets/beasts: skeleton, coats, levels of detail, and movements that hold the ground.
## godot --headless --path . -s tests/livestock_assets.gd
const Motion=preload("res://scripts/animal_motion.gd")
const Beasts=preload("res://scripts/beasts.gd")
const Herd=preload("res://scripts/mythic_livestock.gd")
const KINDS:=["horse","ox","cow","sheep","ram","goat","pig","dog","wolf","fox","bear","polar_bear","tiger","deer","hind","reindeer","moose","antelope","boar","bison","camel","elephant","hare","hen","cock"]
const BIRDS:=["hen","cock"]
var failures:=0
var checks:=0

func _initialize() -> void:run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks+=1
	if not condition:
		failures+=1
		push_error(label);print("  VIGA ",label)

func foot_names(kind: String) -> Array:return ["toe_l","toe_r"] if kind in BIRDS else ["f_toe_l","f_toe_r","h_toe_l","h_toe_r"]

func run() -> void:
	var triangles:=0
	for kind: String in KINDS:
		check(Beasts.has(kind),kind+" is missing");if not Beasts.has(kind):continue
		var animal:=Beasts.make(kind,3);root.add_child(animal)
		var skeleton: Skeleton3D=animal.get_node("Skeleton3D");var player: AnimationPlayer=animal.get_node("AnimationPlayer")
		var count:=[]
		for level in ["Near","Mid","Far"]:
			var mesh: ArrayMesh=(skeleton.get_node(level) as MeshInstance3D).mesh;count.append(mesh.surface_get_array_index_len(0)/3)
			check(mesh.get_aabb().has_volume(),kind+" "+level)
		check(count[0]>count[1] and count[1]>count[2],kind+" levels of detail");triangles+=count[0]
		for clip in ["walk","run","idle","graze"]+(["lie"] if kind in BIRDS else ["trot","lie","lie_down","rise","death","hit","attack","alert"]):check(player.has_animation(clip),kind+" has no "+clip)
		# standing still, the feet are on the ground
		var strides: Dictionary=animal.get_meta("strides")
		var rest: Dictionary={}
		for f in foot_names(kind):
			var b:=skeleton.find_bone(f);check(b>=0,kind+" has no "+f);rest[f]=skeleton.get_bone_global_rest(b).origin
		# walking: a foot on the ground goes back exactly as fast as the body goes forward
		player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		player.play("walk");var a:=player.get_animation("walk");var speed: float=float(strides.walk)/a.length;var n:=48;var worst:=0.0;var held:=0;var last: Dictionary={}
		for i in n+1:
			player.seek(a.length*i/n,true)
			for f in foot_names(kind):
				var p:=skeleton.get_bone_global_pose(skeleton.find_bone(f)).origin
				if absf(p.y-(rest[f] as Vector3).y)>0.006*skeleton.get_bone_global_rest(1).origin.y:last.erase(f);continue
				if not last.has(f):last[f]=[p.z,i]
				held+=1;worst=maxf(worst,absf(p.z-float(last[f][0])+speed*a.length*(i-int(last[f][1]))/n)/float(strides.walk))
		check(held>n,kind+" does not stand on its feet when walking (%d)"%held)
		check(worst<0.03,kind+" slides when walking (%.2f)"%worst)
		# no movement buries a foot
		for clip in player.get_animation_list():
			if clip in ["death","lie","lie_down","rise"]:continue
			player.play(clip);var low:=0.0
			for i in 16:
				player.seek(player.get_animation(clip).length*i/16.0,true)
				for f in foot_names(kind):low=minf(low,skeleton.get_bone_global_pose(skeleton.find_bone(f)).origin.y-(rest[f] as Vector3).y)
			check(low>-0.05*skeleton.get_bone_global_rest(1).origin.y-0.006,"%s %s sinks %.3f"%[kind,clip,low])
		player.stop();animal.free()
		# the game's own clock
		animal=Beasts.make(kind,4);root.add_child(animal);skeleton=animal.get_node("Skeleton3D")
		var foot:=skeleton.find_bone(foot_names(kind)[0])
		Motion.pose(animal,"walk",0.0,0.0);var one:=skeleton.get_bone_global_pose(foot)
		animal.position.z+=speed*0.2;Motion.pose(animal,"walk",0.2,0.0);var two:=skeleton.get_bone_global_pose(foot)
		check(not one.is_equal_approx(two),kind+" legs are still")
		Motion.pose(animal,"walk",0.2,0.0);check(two.is_equal_approx(skeleton.get_bone_global_pose(foot)),kind+" moves while paused")
		animal.free()
	var ox:=Beasts.make("ox",0);root.add_child(ox)
	Motion.pose(ox,"idle",0.0,0.0);Motion.pose(ox,"lie",0.1,0.0);check((ox.get_node("AnimationPlayer") as AnimationPlayer).assigned_animation=="lie_down","ox drops without lying down")
	for i in 60:Motion.pose(ox,"lie",0.2+i*0.1,0.0)
	check((ox.get_node("AnimationPlayer") as AnimationPlayer).assigned_animation=="lie","ox never settles")
	Motion.pose(ox,"graze",6.3,0.0);check((ox.get_node("AnimationPlayer") as AnimationPlayer).assigned_animation=="rise","ox jumps up without rising");ox.free()
	var looks:={}
	for i in 12:
		var horse:=Beasts.make("horse",i);looks[(horse.get_node("Skeleton3D/Near") as MeshInstance3D).material_override]=true;horse.free()
	check(looks.size()>4,"horses all look the same")
	for herd_size: int in [0,2,4,6]:
		var herd:=Herd.build({"mythicHerd":herd_size})
		var seen:=0
		for member: Node3D in herd.get_children():seen+=int(member.visible)
		check(seen==herd_size,"Visible herd differs from saved count")
		herd.free()
	print("LIVESTOCK_ASSETS ",checks," checks, ",triangles," near triangles, failures=",failures)
	quit(int(failures>0))
