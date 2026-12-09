extends SceneTree
# Seeded landscape profile: water/river protection, spatial character and
# continuity. Full-world seam/save/ford checks use the Uduoru fixture.
const Visual=preload("res://scripts/visual_elevation.gd")
const River=preload("res://scripts/visual_river.gd")
const World=preload("res://scripts/world_terrain.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
var failures:=0
var checks:=0

func check(result:bool,label:String)->void:
	checks+=1
	if not result:
		failures+=1
		printerr(label)

func _initialize()->void:
	var hill_max:=-INF
	var swale_min:=INF
	var plains:=0
	var same_seed:=true
	var seed_difference:=0.
	var smallest:=INF
	var largest:=-INF
	var cross_slope:=0.
	var under_water:=true
	var near_stream:=true
	var inland:=true
	var change:=0.
	var nominal:=PackedFloat32Array();nominal.resize(Grid.COLS*Grid.ROWS);nominal.fill(14.)
	var interior:=PackedByteArray();interior.resize(nominal.size())
	for j in 35:
		for i in 39:
			var x:=float(i)*17.0;var z:=float(j)*17.0
			var sample:=Visual.lowland_folds(x,z,19.,12345)
			var dry:=River.detail_relief(x,z,6.,{},12345)
			hill_max=maxf(hill_max,sample);swale_min=minf(swale_min,sample)
			if absf(sample)<.17:plains+=1
			same_seed=same_seed and sample==Visual.lowland_folds(x,z,19.,12345)
			seed_difference+=absf(sample-Visual.lowland_folds(x,z,19.,3141))
			smallest=minf(smallest,dry);largest=maxf(largest,dry)
			cross_slope=maxf(cross_slope,absf(dry-River.detail_relief(x,z+3.125,6.,{},12345))/12.1875)
			under_water=under_water and Visual.lowland_folds(x,z,4.,12345)==0. and River.detail_relief(x,z,.65,{},12345)==0.
			near_stream=near_stream and River.detail_relief(x,z,6.,{"distance":9.2,"width":5.},12345)==0.
			inland=inland and is_equal_approx(River.detail_relief(x,z,6.,{"distance":35.,"width":5.},12345),dry)
			var at:=Grid.center(Grid.COLS/2,Grid.ROWS/2)+Vector2(x,z)
			change=maxf(change,absf(World.coast_height(nominal,at.x,at.y,12345,interior)-World.height_at(nominal,at.x,at.y)))
	check(same_seed and seed_difference>100.,"Relief must repeat on its seed and differ across seeds")
	check(hill_max>2.7 and swale_min<-.23 and plains>90,"The surface needs both rising ground and quieter plains")
	check(cross_slope<.20 and smallest<-.30 and largest>1.8,"Fine relief must show swales without unrealistically steep new inclines")
	check(under_water and near_stream and inland,"Terrain relief must fade cleanly at water")
	check(change>.40,"Broad hills must appear on the atlas, not just close up")
	print("DRY_LAND_RELIEF checks=",checks," failures=",failures," peak=",hill_max," swale=",swale_min," quiet=",plains," detail_min=",smallest," detail_max=",largest," max_added_cross_grade=",cross_slope," atlas_delta=",change)
	quit(0 if failures==0 else 1)
