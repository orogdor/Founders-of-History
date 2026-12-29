extends SceneTree
## Original, non-musical Foley. Bake once for all platforms. Mono PCM lets
## the listener place each individual source, including sounds behind them.
const RATE:=16000
const CLIPS:={"surf":3.4,"fire":2.2,"crowd":2.6,"inn":2.4,"gulls":1.5,"birds":1.55,"forge":1.65,"hammer":1.2,"drill":1.6,"wheels":2.2,"hooves":1.65,"rain_soft":2.6,"rain_hard":2.6,"train":2.3,"motor":2.1}
var rng:=RandomNumberGenerator.new()
var samples:PackedFloat32Array

func strike(start:float,hz:float,level:float,decay:float,grit:float,fall:=0.)->void:
	var at:=roundi(start*RATE)
	for j in mini(samples.size()-at,ceili(6.*decay*RATE)):
		var t:=float(j)/RATE
		var wave:=sin(TAU*t*(hz+fall*t))
		samples[at+j]+=level*(wave+grit*rng.randf_range(-1.,1.))*exp(-t/decay)*minf(1.,t/.0011)

func make(kind:String,seconds:float)->AudioStreamWAV:
	rng.seed=kind.hash()
	samples.resize(roundi(RATE*seconds))
	samples.fill(0.)
	var slow:=0.
	var fast:=0.
	var phase:=0.
	for i in samples.size():
		var t:=float(i)/RATE
		var white:=rng.randf_range(-1.,1.)
		slow=lerpf(slow,white,.041)
		fast=lerpf(fast,white,.42)
		match kind:
			"surf":samples[i]=(slow+.22*fast)*(.55+.45*sin(t*2.7-1.))
			"rain_soft":samples[i]=.38*slow+.11*fast
			"rain_hard":samples[i]=.25*fast+.07*white
			"fire":samples[i]=.42*slow+.04*white
			"gulls","birds":
				var gull:=kind=="gulls"
				var gap:=.73 if gull else .31
				var x:=fposmod(t,gap)/gap
				var pitch:=964.+220.*sin(4.6*x)+27.*sin(32.*x) if gull else 2440.+675.*sin(t*16.)+740.*x
				phase+=TAU*pitch/RATE
				var gate:=smoothstep(.05,.13,x)*(1.-smoothstep(.28,.65 if gull else .44,x))
				samples[i]=(sin(phase)+sin(phase*2.)*.23+fast*(.32 if gull else .04))*gate
			"motor","train":
				var train:=kind=="train"
				phase+=TAU*(65.+25.*sin(1.57*t))/RATE
				samples[i]=(.36*slow+.22*fast)*pow(.5+.5*cos(t*20.),3.) if train else (sin(phase)*.34+sin(phase*2.)*.17+slow)*(.6-.42*cos(2.8*t))
	if kind in ["crowd","inn"]:
		for v in 12:
			var start:=rng.randf_range(.02,seconds*.91)
			var pitch:=rng.randf_range(105.,230.)
			for j in 4:
				var p:=pitch*rng.randf_range(.87,1.08)
				for k in [1,2,3,5,7]:strike(start+.13*j,p*k,.4/sqrt(k),.073,.28,rng.randf_range(-40.,40.))
	if kind in ["forge","hammer","drill","inn"]:
		for start:float in [.1,.45,1.03]:
			var pitch:float={"forge":938.,"hammer":193.,"drill":510.,"inn":1420.}[kind]*rng.randf_range(.96,1.04)
			strike(start,pitch,.39,.19 if kind=="forge" else .053,.05)
			strike(start,pitch*2.31,.2,.08,.23)
			strike(start,115.,.8,.031,.61,-142.)
	if kind in ["wheels","hooves","train"]:
		for i in 12:
			var start:=.07+.165*i+.042*(i%2)
			strike(start,167.+54.*(i%3),.65,.029,.86,-280.)
			strike(start+.025,82.,.61,.045,.18)
			if kind=="wheels" and i%3==0:strike(start,571.,.15,.095,.16,-240.)
	if kind in ["fire","rain_soft","rain_hard"]:
		for i in (38 if kind=="fire" else 188):
			strike(rng.randf_range(.01,seconds),rng.randf_range(750.,2040.) if kind=="rain_hard" else rng.randf_range(170.,720.),rng.randf_range(.05,.27),.009 if kind=="rain_hard" else .004,.78)
	var peak:=.001
	for x:float in samples:peak=maxf(peak,absf(x))
	var pcm:=PackedByteArray()
	pcm.resize(samples.size()*2)
	for i in samples.size():
		var edge:=minf(float(i),float(samples.size()-1-i))/RATE
		pcm.encode_s16(i*2,roundi(samples[i]/peak*27500.*smoothstep(0.,.072,edge)))
	var wav:=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=RATE
	wav.data=pcm
	return wav

func _initialize()->void:
	for kind:String in CLIPS:
		var path:="res://assets/town_life/sound/street_"+kind+".res"
		if ResourceSaver.save(make(kind,CLIPS[kind]),path,ResourceSaver.FLAG_COMPRESS)!=OK:
			push_error(path)
			quit(1)
			return
	print("Baked ",CLIPS.size()," mono effects")
	quit()
