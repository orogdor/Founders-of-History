extends SceneTree
# godot --headless -s tests/planet_relief.gd
# Add -- --sweep to cover the 27-seed comparison set (243 maps).
const SEEDS := [
	159,4651,7921,0,1,42,439,888,9906,17139,17471,27482,31579,46321,54321,
	81925,89241,93576,163845,341178,574257,1051692,1234567,7831459,8030124,
	20260405,2147483647
]
const Variety = preload("res://scripts/world_variety.gd")
const Setup = preload("res://scripts/match_setup.gd")
const Starts = preload("res://scripts/coastal_starts.gd")
const Tectonic = preload("res://scripts/tectonic_world.gd")
const Continents = preload("res://scripts/continent_world.gd")
const Inland = preload("res://scripts/legacy_world.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

# Verify the largest empty sea using an independent eight-way flood.
func farthest_water(heights: PackedFloat32Array, size: Vector2i) -> int:
	var queue := PackedInt32Array()
	var steps := PackedInt32Array()
	steps.resize(heights.size())
	steps.fill(-1)
	for i in heights.size():
		if heights[i]<1.: continue
		steps[i] = 0
		queue.append(i)
	var n := 0
	var farthest := 0
	while n<queue.size():
		var i := queue[n]
		n += 1
		var x := i%size.x
		var y := floori(float(i)/size.x)
		if y>=size.y*.08 and y<size.y*.92:
			farthest = maxi(farthest,steps[i])
		for dy in range(-1,2):
			for dx in range(-1,2):
				if x+dx<0 or y+dy<0 or x+dx>=size.x or y+dy>=size.y: continue
				var j := i+dy*size.x+dx
				if steps[j]>=0: continue
				steps[j] = steps[i]+1
				queue.append(j)
	return farthest

func verify(source: Dictionary, size: Vector2i) -> void:
	var label := "%s seed %d %s " % [source.get("world_type","tectonic"),source.seed,size]
	var d := source.duplicate()
	Setup.resize_world(d,size)
	var other := d.duplicate()
	Variety.apply(d,size)
	Variety.apply(other,size)
	check(d.landscapeVersion==Variety.VERSION,label+"missing landscape version")
	check(hash(other)==hash(d),label+"seed changed")
	Variety.apply(other,size)
	check(hash(other)==hash(d),label+"applied twice")
	check(Setup.map_preview(other,size).get_size()==size,label+"preview")
	var eligible := Variety.starting_land(d.heights,size)
	var starts := Starts.choose(size.x,size.y,d.heights,d.starts,28.*size.x/220.,6,eligible)
	check(starts.size()==6,label+"not enough starting land")
	var land := 0
	var peaks := 0
	var desert := 0
	var trees := 0
	var ice := 0
	for i in d.heights.size():
		check(is_finite(d.heights[i]) and d.heat[i]>=0. and d.heat[i]<=1. and d.moisture[i]>=0. and d.moisture[i]<=1.,label+"invalid climate")
		if d.heights[i]<1.: continue
		land += 1
		if d.heights[i]>30.: peaks += 1
		elif d.lat[i]>.86: ice += 1
		elif d.heat[i]>.72 and d.moisture[i]<Variety.DESERT_WET: desert += 1
		elif d.moisture[i]>.66: trees += 1
	var far := farthest_water(d.heights,size)
	check(far<=ceili(size.y*.34),label+"endless ocean")
	check(source.get("world_type","")!="tectonic" or far>=ceili(size.y*.12),label+"open sea filled with islets")
	# A version 2 save keeps its old archipelagos exactly.
	var legacy: Dictionary = (Continents.new(source.seed).generate() if source.get("world_type","")=="continents" else source).duplicate()
	Setup.resize_world(legacy,size)
	Variety.apply(legacy,size,2)
	check(legacy.landscapeVersion==2 and farthest_water(legacy.heights,size)<=ceili(size.y*.14),label+"version 2 archipelagos changed")
	check(land>size.x*size.y*.21 and land<size.x*size.y*.73,label+"land/ocean balance")
	check(peaks>land*.06 and peaks<land*.36,label+"mountain coverage")
	check(desert>0 and trees>0 and ice>0,label+"missing climate zones")
	check(Variety.regions(d.heights,size,false,PackedByteArray()).x>0,label+"no freshwater lakes")
	print(label,"land=",land," peaks=",peaks," desert=",desert," ocean radius=",far)

func _initialize() -> void:
	var seeds := SEEDS if "--sweep" in OS.get_cmdline_user_args() else [159]
	var open_layout: Dictionary = Continents.new(159,true).generate().layout
	var old_layout: Dictionary = Continents.new(159).generate().layout
	check(open_layout.islands.size()<=6 and old_layout.islands.size()>open_layout.islands.size(),"Continents keep the sea open, older saves keep their islands")
	check(old_layout.count!=2 or open_layout.polygons.slice(0,2)==old_layout.polygons.slice(0,2),"Open sea leaves two-continent shapes unchanged")
	for seed_value: int in SEEDS:
		var open_world: Dictionary=Continents.new(seed_value,true).generate().layout
		check(open_world.count==2 and open_world.bridges==0,"Seed %d has two continents without a land bridge"%seed_value)
	for generator in [Tectonic,Continents,Inland]:
		for seed_value: int in seeds:
			var source: Dictionary=(generator.new(seed_value,true) if generator==Continents else generator.new(seed_value)).generate()
			var original := hash(source)
			for size: Vector2i in Setup.SIZES:
				verify(source,size)
				check(hash(source)==original,"Edited the cached generator fields")
	print("PLANET_RELIEF failures=",failures)
	quit(1 if failures else 0)
