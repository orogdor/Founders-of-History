extends SceneTree
# Confirm local landforms are continuous, bounded, and do not reach the
# river/coast. Distances below are expressed in atlas units, grades in scene m/m.
const Surface=preload("res://scripts/visual_river.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
var failures:=0
func check(ok:bool,what:String)->void:
	if not ok:
		failures+=1
		printerr("FAIL: ",what)
func _initialize()->void:
	var high:=-INF;var low:=INF;var still:=0;var total:=0
	var max_grade:=0.;var shifted:=0.;var seed_consistent:=true
	var banks_unchanged:=true;var crossed_edge:=0.
	const STEP:=3.125
	for seed_value:int in [3141,12345]:
		var origin:=Grid.center(88,142) if seed_value==12345 else Vector2(-650,-550)
		for j in 128:
			for i in 128:
				var p:=origin+Vector2(i,j)*STEP
				var sample:=Surface.knoll_and_hollow(p.x,p.y,seed_value)
				seed_consistent=seed_consistent and sample==Surface.knoll_and_hollow(p.x,p.y,seed_value)
				shifted+=absf(sample-Surface.knoll_and_hollow(p.x,p.y,seed_value+11))
				high=maxf(high,sample);low=minf(low,sample);total+=1
				if absf(sample)<.01:still+=1
				var gx:=absf(sample-Surface.knoll_and_hollow(p.x+STEP,p.y,seed_value))/(STEP*4.5)
				var gz:=absf(sample-Surface.knoll_and_hollow(p.x,p.y+STEP,seed_value))/(STEP*3.9)
				max_grade=maxf(max_grade,Vector2(gx,gz).length())
				if i%16==0 or j%16==0:
					# Neighboring samples 0.0002 atlas units apart straddle
					# detail-tile boundaries, including at a negative origin.
					var before:=Surface.knoll_and_hollow(p.x-.0001,p.y-.0001,seed_value)
					var after:=Surface.knoll_and_hollow(p.x+.0001,p.y+.0001,seed_value)
					crossed_edge=maxf(crossed_edge,absf(before-after))
				if i%16==0 and j%16==0:
					banks_unchanged = banks_unchanged and Surface.detail_relief(p.x,p.y,8.,{"distance":12.,"width":5.},seed_value)==0.
					banks_unchanged = banks_unchanged and Surface.detail_relief(p.x,p.y,.72,{},seed_value)==0.
	var quiet_ratio:=float(still)/float(total)
	check(seed_consistent and shifted/total>.12,"Repeatable fields must vary across seeds.")
	check(high>1.8 and low<-.60,"Landform must include crowns and hollows.")
	check(quiet_ratio>.5 and quiet_ratio<.95,"Leave plenty of quiet ground without removing the feature.")
	check(max_grade<.24,"The added compact form must have a playable grade.")
	check(crossed_edge<.001,"No jump across tile boundaries.")
	check(banks_unchanged,"Sea edge, river banks and fords must exclude the additional shape.")
	print("GLACIAL_LANDFORMS samples=",total," high=",high," low=",low," quiet=",quiet_ratio," max_added_grade=",max_grade," seam=",crossed_edge," failures=",failures)
	quit(1 if failures else 0)
