extends SceneTree
# Use actual animation libraries, including real rig replacement and camera LOD.
# godot --headless --path . -s res://tests/human_smoothness.gd
const Humans=preload("res://scripts/human_factory.gd")
const Motion=preload("res://scripts/human_motion.gd")
const Clips=preload("res://scripts/human_clips.gd")
var checks:=0
var failures:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func person(body:String,seed:int)->Node3D:
	var figure:=Humans.create(body,0,"",seed)
	figure.scale=Vector3.ONE*1.66
	root.add_child(figure)
	return figure

func unit_phase(player:AnimationPlayer)->float:
	return player.current_animation_position/player.current_animation_length

func gait_changes()->void:
	var figure:=person("man",1)
	var motion:=Motion.new()
	var player:AnimationPlayer=figure.get_meta("human_player")
	var clips:=[]
	for i in 300:
		var t:=i/60.
		var speed:=1.6 if t<=1. else 4.5 if t<2. else 6.4 if t<3. else 0. if t<4. else 1.6
		var distance:=speed/60.
		var prior:=motion.current_clip
		var phase:=unit_phase(player) if player.is_playing() else 0.
		motion.apply(figure,t,speed>0.,"",1.,distance)
		if prior!=motion.current_clip:
			if speed>0.:clips.append(motion.current_clip)
			if speed>0. and prior in ["walk","jog"]:
				var expected:=phase+distance/(Clips.stride(motion.current_clip)*motion.person_scale)
				check(absf(wrapf(unit_phase(player)-expected,-.5,.5))<.0001,"Switch gait on the same foot")
	check(clips==["walk","jog","sprint","walk"],"A slow departure after stopping starts at a walk")
	var paused:=unit_phase(player)
	for i in 10:motion.apply(figure,299./60.,true,"",1.,1.6/60.)
	check(is_equal_approx(unit_phase(player),paused),"Resampling a paused step cannot add distance")
	figure.free()
	var replacement:=person("man",1)
	var next:AnimationPlayer=replacement.get_meta("human_player")
	motion.apply(replacement,299./60.,true,"",1.,0.)
	check(next.is_playing() and next.current_animation=="walk" and is_equal_approx(unit_phase(next),paused),"A replacement body keeps the current step")
	replacement.free()
	print("PACE ",clips)

func armed_pace()->void:
	var figure:=person("man",2)
	figure.set_meta("held_style","w_sword")
	var motion:=Motion.new()
	for i in 120:motion.apply(figure,i/60.,true,"guard",1.,4.7/60.)
	check(motion.current_clip=="w_sword_run","A running watchman carries his weapon")
	# Stay just below the walk-to-run threshold for long enough to expose
	# jitter if the armed clips lack the same hysteresis as an unarmed jog.
	for i in range(120,240):motion.apply(figure,i/60.,true,"guard",1.,3.45*motion.person_scale/.9456/60.)
	check(motion.current_clip=="w_sword_run","A small change in pace does not break the run")
	for i in range(240,360):motion.apply(figure,i/60.,true,"guard",1.,2./60.)
	check(motion.current_clip=="w_sword_carry","The watchman walks when slowing down")
	figure.free()

func work_timing()->void:
	var last:=[]
	for fps:float in [60.,30.,10.,5.,2.]:
		var figure:=person("man",1)
		var motion:=Motion.new()
		var player:AnimationPlayer=figure.get_meta("human_player")
		var hits:=0
		for i in int(fps*30.)+1:
			motion.apply(figure,i/fps,false,"chop")
			hits+=int(motion.impact)
		print("CHOP Hz=",fps," hits=",hits," segment=",motion.routine_round," position=",player.current_animation_position)
		check(hits>8,"Chopping makes visible contact")
		if not last.is_empty():
			check(hits==last[0] and motion.current_clip==last[1] and motion.routine_round==last[2] and is_equal_approx(player.current_animation_position,last[3]),"Same work and strikes at %.0f Hz"%fps)
		last=[hits,motion.current_clip,motion.routine_round,player.current_animation_position]
		figure.free()

func camera_lod()->void:
	var near:=person("woman",21)
	var far:=person("woman",21)
	far.position.z=12.
	var every:=Motion.new()
	var sparse:=Motion.new()
	var skipped:=0
	for i in 361:
		var now:=i/12.
		var action:="sit" if i<108 else "talk" if i<204 else "build"
		if i==360:far.position.z=0.
		every.apply(near,now,false,action)
		sparse.apply(far,now,false,action)
		if sparse.last_time!=now:skipped+=1
	check(skipped>240,"The offscreen actor actually skips poses")
	var a:AnimationPlayer=near.get_meta("human_player")
	var b:AnimationPlayer=far.get_meta("human_player")
	check(every.current_clip==sparse.current_clip and absf(a.current_animation_position-b.current_animation_position)<.0001,"Returning to view keeps the correct work cycle")
	print("CAMERA_LOD skipped=",skipped," near=",every.current_clip," distant=",sparse.current_clip," phase_delta=",absf(a.current_animation_position-b.current_animation_position))
	near.free();far.free()

func audience_gaze()->void:
	for body:String in ["man","girl"]:
		var figure:=person(body,21)
		var motion:=Motion.new()
		motion.look_point=Vector3(0.,1.4,1.)
		for i in 60:motion.apply(figure,i/30.,false,"talk")
		var upright:=motion.head_pitch
		check(upright<0. if body=="man" else upright>0.,body+" looks toward a speaker at 1.4 m")
		var activity:="sit" if body=="man" else "school"
		motion.apply(figure,2.,false,activity)
		check(motion.current_clip=="activity_sit_ground_down",body+" lowers into the seated pose")
		for i in range(61,210):motion.apply(figure,i/30.,false,activity)
		check(motion.head_pitch>.1,body+" looks up from ground level")
		print("GAZE ",body," standing=",upright," seated=",motion.head_pitch)
		motion.apply(figure,7.,false,"talk")
		check(motion.current_clip=="activity_sit_ground_up",body+" stands up after listening")
		figure.free()

class Tread extends Node3D:
	var wrong_tile:=false
	func height(x:float,z:float,y:float)->float:
		if absf(x)>2. or absf(z)>2. or absf(y)>.01:wrong_tile=true
		return .20

# Exercise the reachable top of a 20 cm tread through the full loaded gait.
# A pole flip folds the knee backward even with a perfectly level support.
func step_contact(body:String,yaw:float)->void:
	var figure:=person(body,1)
	var tread:=Tread.new()
	root.add_child(tread)
	var camera:=figure.get_viewport().get_camera_3d()
	if body=="boy":tread.position=Vector3(225.,0.,-195.)
	camera.position+=tread.position
	figure.reparent(tread,false)
	figure.rotation.y=yaw
	var player:AnimationPlayer=figure.get_meta("human_player")
	var skeleton:=Humans.Rig.find_skeleton(figure)
	var contact:=preload("res://scripts/human_contact_pose.gd").new()
	contact.bind(skeleton)
	player.play("walk_carry",0.)
	var jump:=0.
	var backward:=0.
	var lowest:=INF
	for chain:PackedInt32Array in [contact.chains.foot_L,contact.chains.foot_R]:
		var previous:=Vector3.ZERO
		for i in 241:
			contact.clear()
			player.seek(player.current_animation_length*i/240.,true)
			contact.adjust(figure,skeleton,tread.height,false)
			var hip:=skeleton.to_global(skeleton.get_bone_global_pose(chain[0]).origin)
			var knee:=skeleton.to_global(skeleton.get_bone_global_pose(chain[1]).origin)
			var ankle:=skeleton.to_global(skeleton.get_bone_global_pose(chain[2]).origin)
			var axis:=(ankle-hip).normalized()
			var bend:=knee-hip-axis*(knee-hip).dot(axis)
			backward=minf(backward,bend.dot(figure.global_basis.z.normalized()))
			lowest=minf(lowest,ankle.y)
			if i>0:jump=maxf(jump,knee.distance_to(previous))
			previous=knee
	print("TREAD ",body," max_knee_delta=",jump," backward=",backward," lowest_ankle=",lowest)
	check(backward>-.015 and jump<.04,body+" keeps the knee forward throughout a loaded step")
	check(lowest>=.20,body+" reaches the raised support")
	check(not tread.wrong_tile,body+" uses local ground samples on the correct tile")
	camera.position-=tread.position
	tread.free()

func run()->void:
	gait_changes()
	armed_pace()
	work_timing()
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(0,1.5,6)
	camera.current=true
	camera_lod()
	audience_gaze()
	step_contact("man",0.)
	step_contact("woman",PI*.5)
	step_contact("boy",PI)
	camera.free()
	print("HUMAN_SMOOTHNESS checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
