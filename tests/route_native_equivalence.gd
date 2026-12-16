extends SceneTree
## The native route grid must find routes exactly as cheap as the original
## GDScript search, with roads preferred, avoided or ignored.

const Navigation = preload("res://scripts/local_navigation.gd")
var failures:=0

func fail(message:String)->void:
	failures+=1
	push_error(message)

func cost(nav,path:Array,avoid:bool,use_roads:bool)->float:
	var inverse:Array=[1.0,3.8,8.0] if avoid else [1.0,1.0/Navigation.ROAD_SPEEDS[1],1.0/Navigation.ROAD_SPEEDS[2]]
	var total:=0.0
	for i in range(1,path.size()):
		var a:Dictionary=path[i-1];var b:Dictionary=path[i]
		var step:=Navigation.DIAGONAL_COST if int(a.x)!=int(b.x) and int(a.z)!=int(b.z) else 1.0
		var level:=Navigation.road_level(nav.road_strength(nav.index(b.x,b.z))) if use_roads else 0
		total+=step*float(inverse[level])
	return total

func _initialize() -> void:
	var rng:=RandomNumberGenerator.new();rng.seed=4242
	var blocked:={}
	for i in 260:blocked[Vector2i(rng.randi_range(-40,39),rng.randi_range(-30,29))]=true
	var nav:=Navigation.new(-40,-30,80,60,func(x,z):return not blocked.has(Vector2i(x,z)))
	nav.trail_time=500.0
	# Two worn roads and a dirt track; a few cells are older than timestamps.
	for x in range(-38,38):
		var main:=nav.index(x,0);if main>=0 and nav.mask[main]==1:nav.heat[str(main)]=80.0;nav.heat_last[str(main)]=490.0
	for z in range(-28,28):
		var side:=nav.index(10,z);if side>=0 and nav.mask[side]==1:nav.heat[str(side)]=20.0;nav.heat_last[str(side)]=495.0
	for x in range(-20,0):
		var track:=nav.index(x,-12);if track>=0 and nav.mask[track]==1:nav.heat[str(track)]=6.0
	nav.herd_fences[str(nav.index(-5,5))]=true
	var checked:=0
	for mode in [[true,false],[false,false],[false,true]]:
		for i in 120:
			var a:={"x":rng.randi_range(-39,39),"z":rng.randi_range(-29,29)}
			var b:={"x":rng.randi_range(-39,39),"z":rng.randi_range(-29,29)}
			var native:Variant=nav.route(a,b,mode[0],mode[1])
			var scan:Variant=nav.route_scan(a,b,mode[0],mode[1])
			if (native==null)!=(scan==null):
				fail("Route found by only one search: %s -> %s mode %s"%[a,b,mode]);continue
			if native==null:continue
			var use_roads:bool=(mode[0] or mode[1])
			var c1:=cost(nav,native,mode[1],use_roads);var c2:=cost(nav,scan,mode[1],use_roads)
			if absf(c1-c2)>0.0005:fail("Native route costs %.4f, original %.4f (%s -> %s mode %s)"%[c1,c2,a,b,mode])
			if native[0]!=nav.nearest(a) or native.back()!=nav.nearest(b):fail("Native route must start and end at the nearest open cells")
			checked+=1
	# A copy for one worker shares the native grid of its source.
	var worker:=nav.clone_for_agent()
	var shared:Variant=worker.route({"x":-30,"z":0},{"x":30,"z":0})
	if shared==null or not worker.route_grids.is_empty():fail("A worker copy should reuse its source's route grid")
	print("ROUTE_NATIVE_EQUIVALENCE checked=%d failures=%d"%[checked,failures])
	quit(1 if failures>0 else 0)
