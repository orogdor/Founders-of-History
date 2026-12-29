extends Node
## Short, deterministic mono Foley for the local listener. A pool of six voices
## prevents a volley or an inventory operation from stealing town ambience.
const RATE:=22050
const GROUPS:={"club":"swing","sword":"swing","axe":"swing","spear":"swing","fist":"swing","dodge":"swing","crossbow":"bow","level":"skill","parry":"impact","gather":"inventory"}
const GAIN:={"step":-17.,"inventory":-14.,"skill":-12.,"impact":-8.,"gun":-6.}
const DURATION:={"gun":.51,"swing":.29,"bow":.31,"step":.17,"inventory":.13,"impact":.26,"hurt":.19,"skill":.46}
static var samples:Dictionary={}
var pool:Array[AudioStreamPlayer]=[]
var cursor:=0

static func foley(kind:String)->AudioStreamWAV:
	if samples.has(kind):return samples[kind]
	var stream:=AudioStreamWAV.new()
	var length:=float(DURATION.get(kind,.16))
	var n:=ceili(RATE*length)
	var buf:=PackedByteArray()
	buf.resize(n*2)
	var rnd:=RandomNumberGenerator.new()
	rnd.seed=407+kind.hash()
	var bass:=0.
	var old:=0.
	for i in n:
		var t:=float(i)/RATE
		var u:=t/length
		var noise:=rnd.randf_range(-1.,1.)
		bass=lerpf(bass,noise,.14)
		var snap:=noise-old
		old=noise
		var v:=0.
		match kind:
			"swing":
				v=(2.3*bass+.09*noise)*pow(sin(PI*u),3.)
			"bow":
				v=(.6*sin(TAU*t*(244.-t*196.))+.25*sin(TAU*675.*t))*exp(-24.*t)+snap*.34*exp(-67.*t)+bass*sin(PI*u)*.27
			"gun":
				v=(bass*2.7+.61*snap)*exp(-25.*t)+.64*sin(TAU*t*(124.-120.*t))*exp(-14.*t)+bass*.5*exp(-5.*t)
			"step":
				v=sin(TAU*t*(105.-200.*t))*.49*exp(-43.*t)+bass*exp(-18.*t)+noise*.12*exp(-13.*t)
			"inventory":
				v=(sin(4350.*t)*.31+sin(7050.*t)*.24+snap*.29)*(exp(-85.*t)+.77*exp(-92.*absf(t-.043)))
			"impact":
				v=.64*sin(TAU*t*(157.-220.*t))*exp(-33.*t)+.27*sin(TAU*1638.*t)*exp(-23.*t)+.84*noise*exp(-71.*t)
			"hurt":
				v=(sin(TAU*t*(89.-120.*t))*.7+.92*bass)*exp(-14.*t)
			"skill":
				v=(sin(3381.*t)*.24+sin(7623.*t)*.2+sin(9758.*t)*.17+bass*.3)*exp(-7.*t)
		var env:=clampf(t*1600.,0.,1.)*clampf((length-t)*62.,0.,1.)
		buf.encode_s16(i*2,roundi(clampf(v*env,-1.,1.)*28000.))
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=RATE
	stream.data=buf
	samples[kind]=stream
	return stream

func play(cue:String)->void:
	var kind:String=GROUPS.get(cue,cue)
	if not DURATION.has(kind):return
	var voice:AudioStreamPlayer
	if pool.size()<6:
		voice=AudioStreamPlayer.new()
		add_child(voice)
		pool.append(voice)
	else:voice=pool[cursor%pool.size()]
	cursor+=1
	voice.stream=foley(kind)
	voice.volume_db=GAIN.get(kind,-10.)
	voice.pitch_scale=.95+.03*(cursor%4)
	if cue in ["club","dodge","crossbow"]:voice.pitch_scale*=.75
	if cue in ["parry","spear"]:voice.pitch_scale*=1.33
	voice.play()
