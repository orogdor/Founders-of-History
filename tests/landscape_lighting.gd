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
		var day:=clampf((e+.09)/.52,0.,1.)
		var key:=Look.key_energy(e,day,.44)
		var now:=Look.direction(angle,e)
		expect(is_finite(key) and key>=.0 and key<.83 and now.is_normalized(),"invalid key at "+str(i))
		if i>0:expect(direction.dot(now)>.88,"sun/moon jumped at "+str(i))
		direction=now
		var ambient:=Look.ambient_energy(day,.44,"normal")
		low=minf(low,ambient);high=maxf(high,ambient)
		expect(Look.ambient_energy(day,.44,"low")<ambient and Look.ambient_energy(day,.44,"bright")>ambient,"graphics ambient setting is not respected")
	expect(low>=.13 and high<.4,"new fill should be sheltered, not pitch-black or flat")
	expect(Look.exposure(false,"normal")<1. and Look.exposure(true,"normal")<.89,"both views must be less exposed at default")
	expect(Look.key_color(.16).b<Look.key_color(1.).b and Look.key_color(-1.).b>Look.key_color(-1.).r,"warm sunset and cool moon")
	expect(is_equal_approx(Look.key_energy(-1.,0.,.4),.151) and is_equal_approx(Look.ambient_energy(0.,.4,"normal"),.143),"night must retain the previous light budget")
	expect(Look.key_energy(1.,1.,0.)>=.75 and Look.key_energy(1.,1.,0.)<.80,"only a small daytime trim")
	expect(Look.ambient_color(1.).b>Look.ambient_color(1.).r,"daytime shadow fill is cooler than the sun")
	print("LANDSCAPE_LIGHTING ambient=",low,"..",high," failures=",failures)
	quit(1 if failures else 0)
