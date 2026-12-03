extends RefCounted

## Advance skinned animals with the same clock that moves them through the tile.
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
	model.set_meta("animal_time",time)
	if not player.has_animation(clip):return
	if player.current_animation!=clip:
		var animation:=player.get_animation(clip)
		animation.loop_mode=Animation.LOOP_LINEAR
		player.play(clip,0.16)
		if first:player.seek(fposmod(phase,animation.length),true)
	if frozen:return
	player.advance(clampf(elapsed,0.0,0.3))

static func plough(worker: Dictionary, person: Node3D, time: float) -> void:
	var in_harness: bool=worker.get("equipment","") in ["iron_plough","ox_plough"]
	var ox:=person.get_node_or_null("PloughOx") as Node3D
	if ox==null and in_harness:
		ox=preload("res://assets/livestock/ox.glb").instantiate()
		ox.name="PloughOx"
		ox.scale=Vector3.ONE/person.scale.y
		ox.position.z=2.1/person.scale.y
		person.add_child(ox)
	if ox==null:return
	ox.visible=in_harness
	if in_harness and person.visible:
		pose(ox,"walk" if worker.get("moving",false) else "idle",time,float(worker.get("row",0)))
