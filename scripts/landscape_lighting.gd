extends RefCounted
## Low sun, cool sky bounce and a softer upper exposure. Only the existing
## sun and fill lights are used. Functions are deterministic for the camera
## and inexpensive enough to be sampled by the live day/night cycle.
const MOON:=Color("a3b8ea")
const SUN:=Color("ffebd2")
const LOW_SUN:=Color("ffb278")
const NIGHT_BOUNCE:=Color("a2b3cc")
const DAY_BOUNCE:=Color("bbcdd9")

static func twilight(elevation:float)->float:
	return smoothstep(-.14,.04,elevation)*(1.-smoothstep(.15,.55,elevation))

static func key_energy(elevation:float,daylight:float,cloud:float)->float:
	var low_angle:=lerpf(.69,1.,smoothstep(.02,.66,elevation))
	var moon:=1.-smoothstep(-.21,.18,elevation)
	return (.766-.136*cloud)*pow(daylight,1.18)*low_angle+.151*moon

static func key_color(elevation:float)->Color:
	return SUN.lerp(LOW_SUN,twilight(elevation)*.78).lerp(MOON,1.-smoothstep(-.08,.055,elevation))

static func direction(angle:float,elevation:float)->Vector3:
	var sun:=Vector3(cos(angle)*.94-.36,maxf(.080,elevation)*.72,.71)
	var moon_angle:=angle+PI
	var moon:=Vector3(cos(moon_angle)*.64,maxf(.36,sin(moon_angle)),.55)
	# At night the moon becomes the same budgeted key. Blend around the
	# horizon instead of rotating the light direction in one frame.
	return moon.normalized().lerp(sun.normalized(),smoothstep(-.28,.19,elevation)).normalized()

static func ambient_energy(daylight:float,cloud:float,mode:String)->float:
	var gain:=.74 if mode=="low" else 1.27 if mode=="bright" else 1.
	return (.143+(.202+cloud*.040)*daylight)*gain

static func ambient_color(daylight:float)->Color:
	return NIGHT_BOUNCE.lerp(DAY_BOUNCE,daylight)

static func fill_energy(daylight:float,cloud:float)->float:
	return (.069+.024*cloud)*lerpf(.51,1.0,daylight)

static func exposure(local_view:bool,mode:String)->float:
	var b:=.875 if local_view else .94
	return b*(.94 if mode=="low" else 1.08 if mode=="bright" else 1.)
