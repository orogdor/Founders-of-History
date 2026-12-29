extends RefCounted
## Moves every animal (assets/beasts and the few older ones) with the same clock that moves it through the tile.
## Legs follow the ground: a step takes as long as the animal needs to cover its stride, so hooves never slide.
const Beasts=preload("res://scripts/beasts.gd")
const GAITS:=["walk","pull","trot","run"]
const FAR:=45.0          # beyond this the pose is renewed less often

static func pose(model: Node3D, clip: String, time: float, phase: float, frozen:=false) -> void:
	var player: AnimationPlayer
	if model.has_meta("animal_player"):
		player=model.get_meta("animal_player")
	else:
		player=model.find_child("AnimationPlayer",true,false) as AnimationPlayer
		if player==null:return
		player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		model.set_meta("animal_player",player)
	var first:=not model.has_meta("animal_time")
	var elapsed:=time-float(model.get_meta("animal_time",time))
	# Repeated draws while paused must keep the actual speed-selected gait
	# (e.g. trot), even if the caller still asks for "run".
	if not first and elapsed==0. and model.get_meta("animal_request","")==clip:return
	if elapsed<0.:
		first=true
		player.stop()
		if model.has_meta("animal_speed"):model.remove_meta("animal_speed")
	var at:=model.global_position if model.is_inside_tree() else model.position
	var way: Vector3=at-(model.get_meta("animal_at",at) as Vector3);way.y=0.0
	if elapsed>0.0 and elapsed<0.4 and not first and too_far(model,at,elapsed):return
	model.set_meta("animal_request",clip)
	model.set_meta("animal_time",time);model.set_meta("animal_at",at)
	var rate:=1.0
	if model.has_meta("strides"):
		var size:=model.global_basis.get_scale().x if model.is_inside_tree() else model.scale.x
		var speed:=way.length()/elapsed if elapsed>0.0 else 0.0
		if elapsed>0.0 and speed<14.0*maxf(size,0.2):
			speed=lerpf(float(model.get_meta("animal_speed",speed)),speed,1.-exp(-25.85*elapsed))
			model.set_meta("animal_speed",speed)
			var steps:=stepping(player,model.get_meta("strides"),clip,speed/maxf(size,0.01))
			clip=steps[0];rate=steps[1]
		if not first:clip=between(player,clip)
	if not player.has_animation(clip):
		if clip!="lie" or not player.has_animation("idle"):return
		clip="idle"
	if first or (player.current_animation!=clip and player.assigned_animation!=clip):
		var animation:=player.get_animation(clip)
		if not model.has_meta("strides"):animation.loop_mode=Animation.LOOP_LINEAR
		player.play(clip,0.0 if first else 0.22)
		if first and animation.loop_mode!=Animation.LOOP_NONE:player.seek(fposmod(phase,animation.length),true)
		elif first:player.seek(animation.length,true)   # seen for the first time: already down
	if frozen:return
	player.advance(clampf(elapsed*rate,0.0,0.3))

## The gait that suits the real speed, and how fast to play it.
static func stepping(player: AnimationPlayer,strides: Dictionary,clip: String,speed: float) -> Array:
	if clip not in GAITS or speed<0.02:return [clip,1.0]
	var natural:=func(gait: String) -> float:return float(strides[gait])/player.get_animation(gait).length
	if clip!="pull" and strides.has("walk") and strides.has("run"):
		var walk: float=natural.call("walk");var run: float=natural.call("run")
		if clip=="walk" and speed>walk*1.75:clip="trot"
		elif clip=="run" and speed<run*0.55:clip="trot"
		if clip=="trot" and not strides.has("trot"):clip="run" if speed>(walk+run)*0.5 else "walk"
		if clip=="trot" and speed<walk*1.2:clip="walk"
	if not strides.has(clip):return [clip,1.0]
	return [clip,clampf(speed/maxf(0.01,float(natural.call(clip))),0.35,2.4)]

## Lying down and getting up are movements of their own.
static func between(player: AnimationPlayer,clip: String) -> String:
	var now:=player.assigned_animation
	if now=="" or not player.has_animation("lie_down"):return clip
	var ended:=not player.is_playing() or player.current_animation_position>=player.current_animation_length-0.02
	if clip=="lie" and now!="lie" and now!="death":return "lie_down" if now!="lie_down" or not ended else "lie"
	if clip in ["idle","graze","alert","sit","sniff"]:
		if now=="lie" or now=="lie_down":return "rise"
		if now=="rise" and not ended:return "rise"
	return clip

static func too_far(model: Node3D,at: Vector3,elapsed: float) -> bool:
	if not model.is_inside_tree():return false
	var camera:=model.get_viewport().get_camera_3d()
	if camera==null:return false
	var d:=camera.global_position.distance_to(at)/maxf(0.2,model.global_basis.get_scale().x)
	return d>FAR and elapsed<(0.06 if d<FAR*2.0 else 0.14)

static func plough(worker: Dictionary, person: Node3D, time: float) -> void:
	var in_harness: bool=worker.get("equipment","") in ["iron_plough","ox_plough"]
	var ox:=person.get_node_or_null("PloughOx") as Node3D
	if ox==null and in_harness:
		ox=Beasts.make("ox",int(worker.get("row",0)))
		ox.name="PloughOx"
		ox.scale=Vector3.ONE/person.scale.y
		ox.position.z=2.1/person.scale.y
		person.add_child(ox)
	if ox==null:return
	ox.visible=in_harness
	if in_harness and person.visible:
		pose(ox,"pull" if worker.get("moving",false) else "idle",time,float(worker.get("row",0)))
