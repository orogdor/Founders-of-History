extends RefCounted
## Short local sounds follow the hands and the games' physical contacts.
## The city simulation never stores notes or advances a second music clock.
const Gestures=preload("res://scripts/civic_gestures.gd")
const SAMPLES:=["drum","bull","kithara","psaltery","hammer","piano","keys"]
const STRIKES:={"drum":2,"lyre":8,"psaltery":8,"dulcimer":4,"piano":8,"clap":2}
const CONTACT:={"play_table":.566,"hoop_toss":Gestures.LAND,"ball_kick":Gestures.RELEASE,"skittles":.641}
const EFFECT:={"play_table":"counter","hoop_toss":"ring","skittles":"pins","ball_kick":"ball"}
# Steps in semitones, repeated at the start of the next phrase.
const AIRS:=[
	[0,-5,0,4,0,-5,0,2],
	[0,7,3,7,5,7,3,2,0,7,3,7,5,10,7,5],
	[5,7,8,7,5,3,2,0,3,5,7,5,3,2,0,-2],
	[0,7,12,10,7,5,3,2,0,7,8,7,5,2,3,5],
	[0,4,7,12,11,7,9,5,4,7,12,14,12,9,7,4],
	[-5,4,7,12,-2,5,9,12,0,4,7,9,-5,2,5,7],
	[0,7,12,14,3,10,12,7,5,12,15,12,7,14,10,7]]
const MAX_VOICES:=5
const HEARING:=43.
var pool:Array[AudioStreamPlayer3D]=[]
var cache:Dictionary={}
var lead:int=0
var lead_at:=-INF
var next_ember:=-INF

# Read the clip itself. Staying on the same frame (including a pause) or
# skipping several beats on slow devices must not queue a pile of notes.
static func cue(actor:Dictionary,action:String,age:int,phase:float,now:float)->Array:
	var new_action:bool=actor.get("soundAction","")!=action or now-float(actor.get("soundAt",-INF))>.65
	var before:=float(actor.get("soundPhase",phase))
	actor.soundAt=now
	actor.soundPhase=phase
	actor.soundAction=action
	if new_action:
		actor.melodyStep=0
		return []
	if before==phase:return []
	if action in CONTACT:
		var hit:float=CONTACT[action]
		if before<hit and phase>=hit:return [EFFECT[action],1.,-17. if action=="play_table" else -11.]
		return []
	if not STRIKES.has(action):return []
	var count:int=STRIKES[action]
	var offset:=.5 if action=="clap" else 0.
	if floori(before*count+offset)==floori(phase*count+offset):return []
	if action=="clap":return ["clap",1.,-19.]
	var notes:Array=AIRS[age]
	var index:=int(actor.melodyStep)
	actor.melodyStep=(index+1)%notes.size()
	var ratio:=pow(2.,float(notes[index])/12.)
	return [SAMPLES[age],ratio,-10. if index%4==0 else -13.]

func silence()->void:
	for voice in pool:
		if voice.playing:voice.stop()
	lead_at=-INF

func play(parent:Node3D,at:Vector3,sample:String,pitch:float,level:float)->void:
	var voice:AudioStreamPlayer3D
	for source in pool:
		if not source.playing:
			voice=source
			break
	if voice==null:
		if pool.size()>=MAX_VOICES:return
		voice=AudioStreamPlayer3D.new()
		voice.unit_size=8.5
		voice.max_distance=HEARING
		parent.add_child(voice)
		pool.append(voice)
	if not cache.has(sample):cache[sample]=load("res://assets/town_life/sound/"+sample+".res")
	voice.stream=cache[sample]
	voice.global_position=at
	voice.volume_db=level
	voice.pitch_scale=pitch
	voice.play()

func follow(parent:Node3D,actor:Dictionary,action:String,age:int,now:float)->void:
	if action not in CONTACT and action not in STRIKES:return
	var body:Node3D=actor.figure
	if not body.is_visible_in_tree() or not body.has_meta("human_player"):return
	var camera:=parent.get_viewport().get_camera_3d()
	var at:=body.global_position+Vector3.UP
	if camera==null or camera.global_position.distance_squared_to(at)>HEARING*HEARING:return
	var player:AnimationPlayer=body.get_meta("human_player")
	if player.current_animation!="activity_"+action:return
	var note:=cue(actor,action,age,player.current_animation_position/maxf(.001,player.current_animation_length),now)
	if note.is_empty():return
	if action in STRIKES and action!="clap":
		# Allow harmony from one performance at a time even between two stages.
		var id:=body.get_instance_id()
		if lead!=id and now-lead_at<1.:return
		lead=id
		lead_at=now
	play(parent,at,note[0],note[1],note[2])

func hearth(parent:Node3D,point:Vector3,now:float)->void:
	if now<next_ember:return
	next_ember=now+.19+.78*absf(sin(now*2.81+point.x))
	play(parent,point,"ember",.88+.23*sin(now*7.6),-21.)
