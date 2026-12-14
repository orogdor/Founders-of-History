extends SceneTree

const DetailView = preload("res://scripts/detail_view.gd")
const Terrain = preload("res://scripts/detail_terrain.gd")

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var view:=Node3D.new()
	view.set_script(DetailView)
	var legacy:Array=[]
	for i in 81:legacy.append(1.0+sin(float(i)*.07))
	view.heights=legacy
	var visual:=PackedVector4Array()
	for i in 289:visual.append(Vector4(sin(i*.17),cos(i*.31),sin(i*.46)*5.,cos(i*.13)))
	var edited:=visual.duplicate()
	edited[129]=Vector4(.1,.2,9.,.3)
	var rng:=RandomNumberGenerator.new()
	rng.seed=16094
	var points:Array[Vector2]=[Vector2.ZERO,Vector2(-112.5,97.5),Vector2(112.5,-97.5),Vector2(112.5,97.5)]
	for i in 2000:points.append(Vector2(rng.randf_range(-140.,140.),rng.randf_range(-120.,120.)))
	var checks:=0
	var failures:=0
	for grid:PackedVector4Array in [visual,edited,PackedVector4Array(),visual]:
		view.visual_heights=grid
		for point in points:
			var expected:=Terrain.visual_rendered_height(legacy,grid,point.x,point.y)
			if view.display_height(point.x,point.y)!=expected:failures+=1
			checks+=1
		var expected_size:=1089 if not grid.is_empty() else 0
		if view.rendered_height_grid.size()!=expected_size:failures+=1
		checks+=1
	view.free()
	print("DETAIL_HEIGHT_CACHE ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
