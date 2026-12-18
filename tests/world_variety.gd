extends SceneTree
# Run with godot --headless -s tests/world_variety.gd
const Variety = preload("res://scripts/world_variety.gd")
const Grid = preload("res://scripts/campaign_grid.gd")
const Geography = preload("res://scripts/world_geography.gd")
const Legacy = preload("res://scripts/legacy_world.gd")
const Setup = preload("res://scripts/match_setup.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func counts(data: Dictionary) -> Vector2i:
	var result := Vector2i.ZERO
	for i in data.heights.size():
		if data.heights[i]>30: result.x += 1
		elif data.heights[i]>=1 and data.heat[i]>.72 and data.moisture[i]<Variety.DESERT_WET:
			result.y += 1
	return result

func _initialize() -> void:
	# Keep the exact version 1 expansion checks for saved campaigns.
	var source := Legacy.new(159).generate()
	var original := hash(source)
	for size: Vector2i in Setup.SIZES:
		var old := source.duplicate()
		Setup.resize_world(old,size)
		var fresh := old.duplicate()
		Variety.apply(fresh,size,1)
		var again := old.duplicate()
		Variety.apply(again,size,1)
		check(hash(source)==original,"Cached source mutated")
		check(hash(fresh)==hash(again),"Repeated seed changed")
		Variety.apply(again,size,1)
		check(hash(fresh)==hash(again),"Applied twice")
		var before := counts(old)
		var after := counts(fresh)
		for axis in 2:
			check(absf(float(after[axis])/before[axis]-1.5)<.1,"Mountain or desert coverage")
		var lakes := Variety.regions(old.heights,size,false,PackedByteArray())
		var expanded := Variety.regions(fresh.heights,size,false,PackedByteArray())
		check(expanded.x>lakes.x,"No additional inland lakes")
		check(Setup.map_preview(fresh,size).get_size()==size,"Preview dimensions")
	# Three valleys split by two mountain spines. No valley can satisfy
	# the starting-area threshold alone. An offshore island must stay apart.
	Grid.set_size(Vector2i(16,12))
	var cells := []
	var heights := PackedFloat32Array()
	for y in Grid.ROWS:
		for x in Grid.COLS:
			var mountain := x in [4,9]
			var h := 36. if mountain else -4. if x==13 else 9.
			heights.append(h)
			cells.append({"c":x,"r":y,"land":h>=1.,"h":h,"mountain":mountain})
	var eligible := Variety.starting_land(heights,Vector2i(Grid.COLS,Grid.ROWS))
	check(eligible[2] and not eligible[15],"Tiny island allowed as a start")
	Geography.open_starting_passages(cells,[{"c":1,"r":1}],120,true)
	var regions := Geography.components(cells)
	check(regions.sizes[regions.flags[17]]>=120,"Valleys still isolated")
	check(regions.flags[17]!=regions.flags[15],"Water barrier removed")
	print("WORLD_VARIETY failures=",failures)
	quit(1 if failures else 0)
