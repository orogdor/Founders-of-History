extends SceneTree
## Offline synthesis. Each partial has its own decay and a very short
## percussive onset. No imported samples or runtime signal generation.
const HZ:=24000
const TARGET:="res://assets/town_life/sound/"
const LENGTH:={"drum":.65,"bull":1.09,"kithara":1.18,"psaltery":1.12,"hammer":1.37,
	"piano":1.6,"keys":1.46,"counter":.128,"ring":.3,"pins":.56,"ball":.28,"clap":.158,"ember":.23}
const TIMBRES:={
	"bull":[1.,.28,.25,.16,.04,.06,.02],"kithara":[1.,.53,.28,.19,.09,.04,.04,.08],
	"psaltery":[1.,.61,.12,.19,.32,.02,.13,.05,.024],"hammer":[1.,.56,.42,.12,.28,.21,.08,.05,.1,.07],
	"piano":[1.,.55,.13,.22,.07,.07,.05,.03,.012],"keys":[1.,.13,.061,.041]}
var noise:=RandomNumberGenerator.new()

func string_tone(key:String,t:float)->float:
	var sum:=0.
	var colour:Array=TIMBRES[key]
	var struck:=key in ["hammer","piano"]
	for i:int in colour.size():
		var n:=i+1
		var decay:=3.3/float(LENGTH[key])+(.45 if struck else 1.12)*i
		var frequency:=220.*n*(1.+(.00014 if struck else .000018)*n*n)
		var osc:=sin(TAU*frequency*t)
		if key in ["piano","hammer","psaltery"]:
			osc=osc*.59+.41*sin(TAU*(frequency+n*(.47 if key=="piano" else .89))*t)
		sum+=osc*colour[i]*exp(-t*decay)
	if key=="keys":sum+=.26*sin(TAU*220.*t+.76*sin(TAU*659.2*t)*exp(-6.*t))*exp(-3.2*t)
	return sum*smoothstep(0.,.004 if struck else .002,t)

func impact(f:float,t:float,decay:float)->float:
	if t<0.:return 0.
	return exp(-t*decay)*(sin(TAU*f*t)+.47*sin(TAU*1.73*f*t)+.17*sin(TAU*2.35*f*t))

func make(key:String)->bool:
	var clip:=AudioStreamWAV.new()
	clip.mix_rate=HZ
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	var count:=roundi(HZ*LENGTH[key])
	var samples:=PackedFloat32Array()
	samples.resize(count)
	var peak:=.001
	var soft:=0.
	var last:=0.
	for i in count:
		var t:=float(i)/HZ
		var raw:=noise.randf_range(-1.,1.)
		soft=lerpf(soft,raw,.45)
		var snap:=soft-last
		last=soft
		var x:=0.
		match key:
			"drum","ball":
				var f:=105. if key=="drum" else 83.
				var u:=t+.008*(1.-exp(-t*57.))
				x=impact(f,u,9. if key=="drum" else 22.)+.86*soft*exp(-84.*t)
			"counter":x=impact(1108.,t,74.)+.52*impact(752.,t-.006,88.)+.72*snap*exp(-93.*t)
			"ring":x=impact(674.,t,24.)+.47*impact(841.,t-.056,38.)+.8*soft*exp(-65.*t)
			"pins":
				for pair:Array in [[0.,584.],[.036,445.],[.091,742.],[.137,631.],[.185,528.],[.274,481.],[.337,623.]]:
					var delta:=t-float(pair[0])
					if delta>=0.:x+=(impact(pair[1],delta,37.)+soft*exp(-58.*delta))*exp(-pair[0]*2.7)
			"clap":x=(soft+.35*snap)*exp(-37.*t)+.19*impact(997.,t,96.)
			"ember":x=(.4*soft+.6*snap)*exp(-56.*t)+.21*impact(1710.,t,86.)+.16*soft*exp(-12.*t)
			_:x=string_tone(key,t)+(.025 if key=="keys" else .23)*soft*exp(-107.*t)
		x*=smoothstep(0.,.0004,t)*smoothstep(0.,.035,float(count-i)/HZ)
		samples[i]=x
		peak=maxf(absf(x),peak)
	var pcm:=PackedByteArray()
	pcm.resize(count*2)
	for i in count:pcm.encode_s16(2*i,roundi(samples[i]*27400./peak))
	clip.data=pcm
	if not OS.get_environment("TOWN_WAV").is_empty():
		clip.save_to_wav(OS.get_environment("TOWN_WAV").path_join(key+".wav"))
	return ResourceSaver.save(clip,TARGET+key+".res",ResourceSaver.FLAG_COMPRESS)==OK

func _initialize()->void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TARGET))
	noise.seed=81731
	for key:String in LENGTH:
		if not make(key):push_error("Could not save "+key);quit(1);return
	print("Town life · ",LENGTH.size()," mono samples")
	quit()
