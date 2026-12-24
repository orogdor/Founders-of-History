extends RefCounted
## Low sun, cool sky bounce and a softer upper exposure. Only the existing
## sun and fill lights are used. Functions are deterministic for the camera
## and inexpensive enough to be sampled by the live day/night cycle.
const MOON:=Color("9ab6fa")
const SUN:=Color("fff0da")
const LOW_SUN:=Color("ff9c58")
## Shade is lit by the sky, not by the sun: blue at noon, violet while the low sun is
## orange, deep blue at night. The warm key against it is what makes the light glow.
const GOLDEN_BOUNCE:=Color("b3b2d8")
const NIGHT_BOUNCE:=Color("7391dc")
const DAY_BOUNCE:=Color("b6cce4")

# Preserve the simulation's 1440-second day and the existing solar/look
# curves. A smooth monotone phase warp moves their visual sunrise (6) to
# clock hour 4 and sunset (18) to 20 without changing any economy clocks.
const DAYLIGHT_WARP:=4./sqrt(3.)

static func visual_hour(elapsed:float,mode:="dynamic")->float:
	match mode:
		"day":return 12.0
		"evening":return 17.4 # Fixed golden-hour photo setting.
		"night":return 0.0
	var clock:=fposmod(8.0+elapsed/60.0,24.0)
	return clock+DAYLIGHT_WARP*sin(clock*TAU/24.)

## Share of daylight at a solar elevation. The sky is bright soon after sunrise.
static func daylight(elevation:float)->float:
	return clampf((elevation+.13)/.41,0.,1.)

static func twilight(elevation:float)->float:
	return smoothstep(-.14,.04,elevation)*(1.-smoothstep(.15,.55,elevation))

static func key_energy(elevation:float,daylight:float,cloud:float)->float:
	# madal päike on nõrgem, aga kuldsel tunnil mitte nii tuhm, et pilt hallistuks
	var low_angle:=lerpf(.82,1.,smoothstep(.02,.66,elevation))+.46*golden(elevation)*(1.-cloud)
	var moon:=1.-smoothstep(-.21,.18,elevation)
	return (1.06-.26*cloud)*pow(daylight,1.18)*low_angle+.42*moon*(1.-.35*cloud)

## Kuldne tund: päike 0..~20° kõrgusel (enne loojangut / pärast tõusu).
static func golden(elevation:float)->float:
	return smoothstep(.0,.08,elevation)*(1.-smoothstep(.22,.42,elevation))

static func key_color(elevation:float)->Color:
	return SUN.lerp(LOW_SUN,minf(1.,twilight(elevation)*.78+golden(elevation)*.35)).lerp(MOON,1.-smoothstep(-.08,.055,elevation))

static func direction(angle:float,elevation:float)->Vector3:
	var sun:=Vector3(cos(angle)*.94-.36,maxf(.080,elevation)*.72,.71)
	var moon_angle:=angle+PI
	var moon:=Vector3(cos(moon_angle)*.64,maxf(.36,sin(moon_angle)),.55)
	# At night the moon becomes the same budgeted key. Blend around the
	# horizon instead of rotating the light direction in one frame.
	return moon.normalized().lerp(sun.normalized(),smoothstep(-.28,.19,elevation)).normalized()

static func ambient_energy(daylight:float,cloud:float,mode:String)->float:
	var gain:=.74 if mode=="low" else 1.27 if mode=="bright" else 1.
	return (.36+(.06+cloud*.070)*daylight)*gain

static func ambient_color(daylight:float,elevation:=1.0)->Color:
	return NIGHT_BOUNCE.lerp(DAY_BOUNCE,daylight).lerp(GOLDEN_BOUNCE,golden(elevation)*.80)

static func fill_energy(daylight:float,cloud:float)->float:
	return (.069+.024*cloud)*lerpf(.80,1.0,daylight)

static func exposure(local_view:bool,mode:String)->float:
	var b:=.93 if local_view else 1.0
	return b*(.94 if mode=="low" else 1.08 if mode=="bright" else 1.)

## A film-like shoulder: bright walls keep their colour instead of turning into white
## patches, and the shade under trees stays readable.
static func apply_tone(environment:Environment,local_view:bool,daylight:=1.0)->void:
	environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white=3.0
	environment.tonemap_exposure=1.30 if local_view else 1.06
	environment.adjustment_contrast=1.02 if local_view else 1.04
	environment.adjustment_saturation=.98 if local_view else lerpf(.66,.95,daylight)

## The old chart over unknown land is lit by the same day, only much more gently.
static func paper_light(daylight:float,elevation:float)->Color:
	return Color("7f8fb8").lerp(Color.WHITE,daylight).lerp(Color("ffd9b0"),golden(elevation)*.55)

## Ajastu värvitoon (ainult detail- ja lahinguvaates): kerge kanalikõver, mis soojendab või
## jahutab varje ja heledaid toone. Kiviaeg mullasoe, pronksiaeg kuldsem, rauaaeg jahedam,
## hilisemad peaaegu neutraalsed. [varjude toon, keskmine, heledate toon] iga kanali jaoks.
const ERA_GRADE:=[
	[Color(.030,.020,.006),Color(.515,.500,.470),Color(1.0,.985,.945)],
	[Color(.034,.022,.004),Color(.522,.503,.462),Color(1.0,.982,.930)],
	[Color(.012,.018,.026),Color(.495,.500,.512),Color(.975,.990,1.0)],
	[Color(.016,.016,.020),Color(.502,.500,.500),Color(.995,.995,.985)],
]
static var _grades: Dictionary={}
static func era_grade(age:int)->GradientTexture1D:
	var i:=clampi(age,0,ERA_GRADE.size()-1)
	if not _grades.has(i):
		var g:=Gradient.new();var row:Array=ERA_GRADE[i]
		g.offsets=PackedFloat32Array([0.0,.5,1.0]);g.colors=PackedColorArray([row[0],row[1],row[2]])
		var t:=GradientTexture1D.new();t.gradient=g;t.width=128;_grades[i]=t
	return _grades[i]

## Sära: ainult väga heledad kohad (tuli, aknad öösel, päike veel) helenduvad.
static func apply_glow(environment:Environment,local_view:bool)->void:
	environment.glow_enabled=local_view
	if not local_view:return
	environment.glow_intensity=.55
	environment.glow_strength=.9
	environment.glow_bloom=0.0
	environment.glow_hdr_threshold=1.05
	environment.glow_hdr_scale=1.6
	environment.glow_blend_mode=Environment.GLOW_BLEND_MODE_SOFTLIGHT
	environment.set_glow_level(0,0.0);environment.set_glow_level(1,.6);environment.set_glow_level(2,.8);environment.set_glow_level(3,.4)
