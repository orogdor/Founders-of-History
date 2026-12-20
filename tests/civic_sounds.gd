extends SceneTree
const Voice=preload("res://scripts/civic_sounds.gd")
const Catalog=preload("res://scripts/civic_catalog.gd")
var checks:=0
var failures:=0

func check(passed:bool,what:String)->void:
	checks+=1
	if not passed:
		failures+=1
		push_error(what)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	for age in 7:
		var action:String=Catalog.MELODY[age]
		var actor:={}
		var strikes:=0
		for i in 121:
			var phase:=float(i%120)/120.
			var cue:=Voice.cue(actor,action,age,phase,.025*i)
			if not cue.is_empty():
				check(cue[0]==Voice.SAMPLES[age] and cue[1]>.6 and cue[1]<2.5,"Instrument and pitch %d"%age)
				strikes+=1
			check(Voice.cue(actor,action,age,phase,.025*i).is_empty(),"No duplicate note on a paused pose")
		check(strikes==int(Voice.STRIKES[action]),"Notes line up with hand contacts")
		check(Voice.cue(actor,action,age,.6,45.).is_empty(),"No accumulated notes after a camera cut")
	for action:String in Voice.CONTACT:
		var at:float=Voice.CONTACT[action]
		var actor:={}
		check(Voice.cue(actor,action,3,at-.05,0.).is_empty(),"No sound before contact")
		var sample:=Voice.cue(actor,action,3,at+.05,.2)
		check(sample.size()==3 and sample[0]==Voice.EFFECT[action],"Hit with a skipped frame")
		check(Voice.cue(actor,action,3,.94,.4).is_empty(),"One sound per contact")
	var bank:=Voice.new()
	var stage:=Node3D.new()
	root.add_child(stage)
	for key:String in Voice.SAMPLES+Voice.EFFECT.values()+["clap","ember"]:
		var clip:AudioStreamWAV=load("res://assets/town_life/sound/"+key+".res")
		check(clip!=null and clip.mix_rate==24000 and clip.get_length()>.1,"Sample "+key)
		var data:=clip.data
		var peak:=0
		for i in range(0,data.size(),2):peak=maxi(peak,absi(data.decode_s16(i)))
		check(peak>8192 and peak<31000 and data.decode_s16(0)==0 and absi(data.decode_s16(data.size()-2))<5,"Level and tails "+key)
		bank.play(stage,Vector3.ZERO,key,1.,-12.)
	check(bank.pool.size()<=Voice.MAX_VOICES,"Local voices are bounded")
	bank.silence()
	check(bank.pool.all(func(source):return not source.playing),"Pause silences the square")
	var camera:=Camera3D.new()
	stage.add_child(camera)
	camera.position=Vector3(0,6,6)
	var body:=Node3D.new()
	var player:=AnimationPlayer.new()
	body.set_meta("human_player",player)
	stage.add_child(body)
	body.add_child(player)
	var library:=AnimationLibrary.new()
	var clip:=Animation.new()
	library.add_animation("activity_drum",clip)
	player.add_animation_library("",library)
	player.play("activity_drum")
	var drummer:={"figure":body}
	camera.position=Vector3(100,50,100)
	bank.follow(stage,drummer,"drum",0,6.)
	check(not drummer.has("soundAt"),"Do not trigger offscreen sound at long range")
	camera.position=Vector3(0,6,6)
	bank.follow(stage,drummer,"drum",0,7.)
	player.seek(.55,true)
	bank.follow(stage,drummer,"drum",0,7.36)
	check(bank.lead==body.get_instance_id(),"Close performance")
	bank.silence()
	stage.free()
	print("CIVIC SOUNDS checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
