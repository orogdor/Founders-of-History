extends RefCounted
const Folk=preload("res://scripts/folk.gd")
const Gear=preload("res://scripts/mythic_equipment.gd")
const Manners=preload("res://scripts/folk_manners.gd")

# The stone leaves the fingers 0.95s into the 2.15s cast_stone clip.
# Run that clip from the same clock as its projectile, even during pause.
const CAST_DURATION:=.61
const RELEASE:=CAST_DURATION*.95/2.15
const FLIGHT:=.39

static func stone_progress(since:float)->float:
	return (since-RELEASE)/FLIGHT

static func cast(model:Node3D,player:AnimationPlayer,since:float)->void:
	var name:="cast_stone"
	if player.current_animation!=name:
		player.play(name,.04)
		model.set_meta("pose_stamp",name)
	player.speed_scale=0.
	player.seek(player.get_animation(name).length*since/CAST_DURATION,true)
	model.get_meta("orc_gear").visible=since<RELEASE

static func fighter(unit:Dictionary,index:int,seed_:int)->Node3D:
	var kind:=str(unit.mythicKind)
	var age:=int(unit.mythicAge)
	var rank:="hunter" if unit.kind=="slinger" else "chief" if index==0 and kind=="orc" else "warrior"
	var model:=Folk.make(kind,rank,age,seed_,posmod(seed_,5),age>=2)
	Gear.equip(model,age,unit.kind=="slinger",rank,seed_)
	model.set_meta("throws_stones",unit.kind=="slinger")
	return model

static func animate(model:Node3D,man:Dictionary,now:float,hurt:bool,paused:bool,won:bool,speed:=0.)->void:
	var player:AnimationPlayer=model.get_meta("player")
	player.speed_scale=0. if paused else 1.
	if paused and not player.current_animation.is_empty():return
	var since:=now-float(man.get("attackTime",-99.))
	var attacking:=since>=0. and since<CAST_DURATION
	if model.get_meta("throws_stones",false) and model.has_meta("orc_gear"):
		if attacking and not won and man.get("projectile")=="stone" and player.has_animation("cast_stone"):
			cast(model,player,since)
			return
		model.get_meta("orc_gear").visible=true
	var kind:=str(model.get_meta("kind"))
	var action:="brace"
	if won:action="cheer"
	elif attacking and speed<1.:action="attack"
	elif speed>.05:
		action="run" if speed>=Manners.gait(kind,"walk",true)*1.5 else "walk"
		player.speed_scale=0. if paused else speed/Manners.gait(kind,action,true)
	elif hurt:action="hit"
	var serial:=int(man.get("duelNumber",0))
	var stamp:=action+str(serial) if action=="attack" else action
	if model.get_meta("pose_stamp","")==stamp:
		if player.is_playing() or action=="attack":return
	model.set_meta("pose_stamp",stamp)
	model.set_meta("stroke",serial+int(man.index))
	if model.get_meta("kind")=="orc":model.set_meta("duel_target",str(man.get("duelStrike","foot")))
	var name:=Manners.shown(model,action,player)
	if not player.has_animation(name):name="idle"
	player.play(name,.07 if attacking else .14)
	if action in ["walk","run"]:player.seek(fposmod(int(man.index)*.147,player.get_animation(name).length),true)
