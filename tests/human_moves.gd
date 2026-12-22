extends SceneTree
## Every movement that the game asks for exists for the body that performs it, every weapon family has
## its own movements (person and simple figure alike), and hands and feet stay where they belong.
## godot --headless --path . -s tests/human_moves.gd
const Clips:=preload("res://scripts/human_clips.gd")
const Moves:=preload("res://scripts/combat_moves.gd")
const Arsenal:=preload("res://scripts/weapon_arsenal.gd")
const Civic:=preload("res://scripts/civic_gestures.gd")
const Crew:=preload("res://scripts/vehicle_crew.gd")
const Humans:=preload("res://scripts/human_factory.gd")
var failures:=0
var checks:=0

func check(ok: bool,what: String) -> void:
	checks+=1
	if not ok:
		failures+=1;print("FAIL: ",what)

func steps(library: AnimationLibrary,rows: Array,who: String) -> void:
	for row in rows:
		if str(row[0])!="":check(library.has_animation(row[0]),"%s has %s"%[who,row[0]])

func _initialize() -> void:
	var bodies: Dictionary={}
	for body in ["man","woman","boy","girl"]:bodies[body]=Clips.library(Clips.library_path(body))
	for body in bodies:
		var library: AnimationLibrary=bodies[body];var child: bool=body in ["boy","girl"]
		check(library!=null,body+" has movements")
		if library==null:continue
		for action in Clips.ROUTINES:
			if child and (action in ["train","reins","reins_fast","ram","wind","gun","belt","drive"]):continue
			if body=="woman" and action=="train":continue   # recruits train with the weapon in hand, below
			steps(library,Clips.routine(action,child),body+" "+action)
		steps(library,Clips.routine("",child),body)
		for clip in Clips.IDLE+Clips.IDLE_WOMAN+Clips.TOOL_IDLE.values()+Clips.TOOL_WALK.values():check(library.has_animation(clip),"%s stands or walks: %s"%[body,clip])
		for clip in Clips.ENTER.values()+Clips.EXIT.values():check(library.has_animation(clip),"%s sits down and gets up: %s"%[body,clip])
		for name in Civic.SECONDS:
			check(library.has_animation("activity_"+name) and is_equal_approx(library.get_animation("activity_"+name).length,Civic.SECONDS[name]),"%s keeps the time of %s"%[body,name])
		if child:continue
		for tool in Clips.TOOL_ROUTINES:
			for action in Clips.TOOL_ROUTINES[tool]:
				if not (body=="woman" and action=="train"):steps(library,Clips.TOOL_ROUTINES[tool][action],"%s %s with %s"%[body,action,tool])
	var man: AnimationLibrary=bodies.man;var figures:=Moves.moves()
	var families: Dictionary={}
	for id in Arsenal.WEAPONS:families[Arsenal.family(id)]=true
	for family in Moves.FAMILIES:
		for action in ["","attack","train","guard","cheer"]:
			if family!="lance":steps(man,Clips.weapon_routine(action,"w_"+family),"%s %s"%[family,action])
		for action in Moves.FAMILIES[family]:
			for i in (Moves.FAMILIES[family][action] as Array).size():
				var clip:=Moves.clip(family,action,i+1).trim_prefix("arms/")
				check(figures.has_animation(clip),"figure has "+clip)
				check(man.has_animation("w_"+clip),"person has w_"+clip)
				if figures.has_animation(clip) and man.has_animation("w_"+clip):check(is_equal_approx(figures.get_animation(clip).length,man.get_animation("w_"+clip).length),clip+" is as long for both")
	for family in families:check(Moves.FAMILIES.has(family),"movements for "+str(family))
	for kind in Crew.LAYOUT:check(Crew.DUTIES.has(kind) and Crew.DUTIES[kind].size()==(Crew.LAYOUT[kind].at as Array).size(),"duties for the crew of "+kind)
	feet_on_the_ground()
	print("HUMAN_MOVES checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)

## Somebody standing, walking or working touches the ground and never sinks into it.
func feet_on_the_ground() -> void:
	for body in ["man","woman"]:
		var person:=Humans.create(body,1,"",5);root.add_child(person)
		var player: AnimationPlayer=person.get_meta("human_player")
		var skeleton:=Humans.Rig.find_skeleton(person)
		var feet:=[skeleton.find_bone("foot_l"),skeleton.find_bone("foot_r")]
		var ankle:=skeleton.get_bone_global_rest(feet[0]).origin.y
		for clip in ["idle","walk","walk_carry","chop","activity_mine","activity_dig","activity_forge","hoe","scythe","talk"]:
			player.play(clip,0.0);var lowest:=INF
			for k in 12:
				player.seek(player.current_animation_length*k/12.0,true)
				for foot in feet:lowest=minf(lowest,skeleton.get_bone_global_pose(foot).origin.y-ankle)
			check(absf(lowest)<0.05,"%s %s: lowest foot %.3f m from the ground"%[body,clip,lowest])
		person.free()
