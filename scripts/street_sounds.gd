extends RefCounted
## Audio is tied to the focused tile. The strategy camera hears a mix around
## its ground target, while a walker hears sources at their true positions.
const MAX_VOICES:=4
const INTERVAL:={"rain_hard":2.52,"rain_soft":2.52,"surf":3.35,"fire":4.3,"birds":6.2,"gulls":7.8,"forge":3.4,"hammer":2.9,"drill":4.2,"wheels":6.3,"hooves":5.7,"crowd":3.8,"inn":4.1,"motor":6.8,"train":8.4}
const OUTSIDE:=["birds","gulls","forge","hammer","wheels","crowd","hooves","train","motor"]
static var samples:={}
var voices:Array[AudioStreamPlayer3D]=[]
var next:={}
var clock:=0.
var sample_at:=0.
var variation:=0

static func sample(kind:String)->AudioStreamWAV:
	if not INTERVAL.has(kind):return null
	if not samples.has(kind):samples[kind]=load("res://assets/town_life/sound/street_"+kind+".res")
	return samples[kind]

func stop()->void:
	for voice in voices:
		if is_instance_valid(voice) and voice.playing:voice.stop()
	next.clear()
	sample_at=clock

func voice_for(parent:Node3D)->AudioStreamPlayer3D:
	for voice in voices:
		if not voice.playing:return voice
	if voices.size()>=MAX_VOICES:return null
	var player:=AudioStreamPlayer3D.new()
	player.max_distance=66.
	player.unit_size=10.
	player.max_db=-9.
	parent.add_child(player)
	voices.append(player)
	return player

static func candidates(list:Array,roofs:Array,at:Vector2,wet:float,night:bool,alert:bool)->Array:
	var closest:={}
	var distances:={}
	var nearest:=[]
	var pool:=list+roofs if wet>.08 else list
	for row:Array in pool:
		var kind:String=row[0]
		if night and kind in OUTSIDE:continue
		if wet>.45 and kind in ["birds","crowd","gulls"]:continue
		if kind=="drill" and not alert:continue
		var distance:=at.distance_to(row[1])
		if distance>50. or distance>=float(distances.get(kind,INF)):continue
		if kind.begins_with("rain_"):
			if distance>13.:continue
			if not nearest.is_empty() and distance>=float(nearest[2]):continue
			nearest=[kind,row[1],distance]
		else:
			distances[kind]=distance
			closest[kind]=[kind,row[1],distance]
	var chosen:=closest.values()
	chosen.sort_custom(func(a,b):return a[2]<b[2])
	if not nearest.is_empty():chosen.push_front(nearest)
	return chosen

func tick(parent:Node3D,host:Node,delta:float)->void:
	if host.paused or host.simulation_paused or host.menu_open:
		stop()
		return
	clock+=delta
	if clock<sample_at:return
	sample_at=clock+.28
	var camera:Camera3D=host.camera
	if not is_instance_valid(camera):return
	var walk:bool=is_instance_valid(host.fpv_walker) and host.fpv_walker.active
	var target:=parent.to_local(camera.global_position if walk else host.camera_target)
	var at:=Vector2(target.x,target.z)
	var wet:=float(host.current_weather.get("amount",0.))*(1.-float(host.current_weather.get("snow",0.)))
	var night:bool=host.daylight_hour()<6. or host.daylight_hour()>=20.
	for row:Array in candidates(parent.sources,parent.roof_points,at,wet,night,parent.alert):
		var kind:String=row[0]
		if float(next.get(kind,0.))>clock:continue
		var voice:=voice_for(parent)
		if voice==null:break
		var point:Vector2=row[1]
		var y:=float(parent.get_parent().display_height(point.x,point.y))+1.2
		var local:=Vector3(point.x,y,point.y)
		# Project the source towards the listener in overview mode so camera
		# altitude does not completely mute the town at an ordinary zoom.
		voice.position=local if walk else parent.to_local(camera.global_position)+local-target+camera.global_basis.z*(-7.)
		voice.volume_db=-17.-float(row[2])*.17-(0. if walk else clampf((float(host.zoom)-40.)*.13,0.,15.))
		if kind.begins_with("rain_"):voice.volume_db-=7.*(1.-wet)
		if kind=="drill":voice.volume_db-=6.
		variation+=1
		voice.pitch_scale=1. if kind.begins_with("rain_") else .94+.024*posmod(variation*7,6)
		voice.stream=sample(kind)
		voice.play()
		next[kind]=clock+float(INTERVAL[kind])+(0. if kind in ["rain_soft","rain_hard","surf"] else posmod(variation,5)*.24)
		break
