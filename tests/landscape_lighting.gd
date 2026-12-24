extends SceneTree
const Look=preload("res://scripts/landscape_lighting.gd")
var failures:=0
func expect(pass_:bool,reason:String)->void:
	if not pass_:failures+=1;printerr("LIGHT_LOOK_FAIL ",reason)
func _initialize()->void:
	var direction:=Vector3.ZERO
	var low:=INF
	var high:=0.
	for i in 145:
		var angle:=(float(i)/6.-6.)*PI/12.
		var e:=sin(angle)
		var day:=Look.daylight(e)
		var key:=Look.key_energy(e,day,.44)
		var now:=Look.direction(angle,e)
		expect(is_finite(key) and key>=.0 and key<1.12 and now.is_normalized(),"invalid key at "+str(i))
		if i>0:expect(direction.dot(now)>.88,"sun/moon jumped at "+str(i))
		direction=now
		var ambient:=Look.ambient_energy(day,.44,"normal")
		low=minf(low,ambient);high=maxf(high,ambient)
		expect(Look.ambient_energy(day,.44,"low")<ambient and Look.ambient_energy(day,.44,"bright")>ambient,"graphics ambient setting is not respected")
	expect(low>=.13 and high<.50,"new fill should be sheltered, not pitch-black or flat")
	expect(Look.exposure(false,"normal")<=1. and Look.exposure(true,"normal")<=.93,"the filmic curve carries the exposure; brightness only trims it")
	expect(Look.key_color(.16).b<Look.key_color(1.).b and Look.key_color(-1.).b>Look.key_color(-1.).r,"warm sunset and cool moon")
	var noon_light:=Look.key_energy(1.,1.,.4)+Look.ambient_energy(1.,.4,"normal")
	var night_light:=Look.key_energy(-1.,0.,.4)+Look.ambient_energy(0.,.4,"normal")
	expect(night_light>=noon_light*.40 and night_light<=noon_light*.52,"a town must be readable at midnight and still look like night")
	# Clock 05:00, one hour after the visual sunrise, already reads as morning.
	var morning:=sin((Look.visual_hour(21.*60.)-6.)*PI/12.)
	expect(Look.daylight(morning)>=.95,"the first morning hour stays dark")
	expect(Look.key_energy(1.,1.,0.)>=1. and Look.key_energy(1.,1.,0.)<1.1,"a clear noon has a strong key that the filmic curve can hold")
	expect(Look.ambient_color(1.).b>Look.ambient_color(1.).r,"daytime shadow fill is cooler than the sun")
	var env:=Environment.new()
	Look.apply_tone(env,true)
	expect(env.tonemap_mode==Environment.TONE_MAPPER_FILMIC and env.tonemap_white>=2.,"white walls need a shoulder")
	Look.apply_tone(env,false,0.);var night_ink:=env.adjustment_saturation
	Look.apply_tone(env,false,1.)
	expect(night_ink<env.adjustment_saturation,"colours fade on the world map at night")
	expect(Look.paper_light(0.,-1.).v<Look.paper_light(1.,1.).v,"the unknown chart darkens with the day")
	print("LANDSCAPE_LIGHTING ambient=",low,"..",high," failures=",failures)
	quit(1 if failures else 0)
