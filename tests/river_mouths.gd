extends SceneTree
## Every river opens into the sea through one shape: both banks curve outward,
## the campaign map and the detail map agree, and tiles meet without a step.
const Mouth=preload("res://scripts/river_mouth.gd")
const Rivers=preload("res://scripts/world_rivers.gd")
const Terrain=preload("res://scripts/world_terrain.gd")
const VisualRiver=preload("res://scripts/visual_river.gd")
const Visual=preload("res://scripts/visual_elevation.gd")
const Landscape=preload("res://scripts/detail_landscape.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
var failures:=0

func check(value: bool,label: String) -> void:
	if not value:failures+=1;push_error(label)

func _initialize() -> void:run.call_deferred()

func run() -> void:
	# 1. The profile itself: an even shore along v, a river of width 6 along u.
	var previous:=0.0
	for u in [-30.0,-20.0,-10.0,-4.0,0.0]:
		var edge:=0.0
		for step in 400:
			var v:=float(step)*.1
			# Land rises inland from the sea at u=0.
			var made:=Mouth.ground(Mouth.SEA_LEVEL-u*Mouth.BANK_RISE,v,6.0,absf(u))
			if lerpf(Mouth.SEA_LEVEL-u*Mouth.BANK_RISE,made.x,made.y)<Mouth.SEA_LEVEL:edge=v
		check(edge>=previous-.001,"The mouth must widen steadily towards the sea")
		if u==-30.0:check(edge>4.5 and edge<8.5,"Upstream the river keeps its own width: %s" % edge)
		if u==-4.0:check(edge>previous+.8,"The corner between bank and shore is rounded")
		previous=edge
	check(is_equal_approx(Mouth.ground(5.0,400.0,6.0,0.0).x,5.0),"Ground far from the river is untouched")
	check(Mouth.ground(5.0,3.0,6.0,200.0).y==0.0,"Inland reaches keep their own shape")
	# 2. A generated world.
	var main:Node=load("res://main.tscn").instantiate();root.add_child(main);current_scene=main
	for frame in 4:await process_frame
	main.set("autosave_suspended",true)
	var menu=main.game_hud.game_menu
	menu.open_menu();menu.seed.text="3141";menu.size_choice.select(0);menu.start_new()
	var deadline:=Time.get_ticks_msec()+200000
	while (main.generation_thread!=null or not main.pending_load.is_empty()) and Time.get_ticks_msec()<deadline:
		await process_frame
	main.set_process(false)
	var mouths:RefCounted=Terrain.mouths
	check(mouths!=null and mouths.outlets.size()>5,"The world has river mouths")
	if mouths==null:quit(1);return
	var heights:PackedFloat32Array=main.world_height_samples;var graph:Dictionary=main.world_river_graph
	var seed:=int(main.game.seed);var checked:=0;var open:=0
	for outlet:Dictionary in mouths.outlets:
		var at:Vector2=outlet.origin
		if mouths.open_water(at.x,at.y,Visual.base(heights,at.x,at.y,seed))>.5:open+=1
		check(mouths.freshness(at.x,at.y)>.55,"The mouth itself carries river water")
		if checked>=12:continue
		checked+=1
		var c:=clampi(floori((at.x-Grid.ORIGIN_X)/50.0),1,Grid.COLS-2);var r:=clampi(floori((at.y-Grid.ORIGIN_Z)/50.0),1,Grid.ROWS-2)
		var here:PackedVector4Array=VisualRiver.color_heights(main.grid,heights,c,r,seed,graph)
		var right:PackedVector4Array=VisualRiver.color_heights(main.grid,heights,c+1,r,seed,graph)
		var below:PackedVector4Array=VisualRiver.color_heights(main.grid,heights,c,r+1,seed,graph)
		for k in 17:
			check(absf(here[k*17+16].z-right[k*17].z)<.02 and absf(here[k*17+16].w-right[k*17].w)<.02,"Tiles meet at %d,%d east" % [c,r])
			check(absf(here[16*17+k].z-below[k].z)<.02 and absf(here[16*17+k].w-below[k].w)<.02,"Tiles meet at %d,%d south" % [c,r])
		# The strip crosses into every tile that its width reaches.
		var tile:=Grid.center(c,r)
		for offset:Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
			var parts:Array=Landscape.build(null,main.grid,c+offset.x,r+offset.y,[],seed,heights,graph,false)
			var middle:=tile+Vector2(offset)*50.0
			for source:Dictionary in Rivers.reaches_at(main.grid,graph,r*Grid.COLS+c):
				for point:Dictionary in Rivers.sample(main.grid,heights,source,graph,12):
					var gap:=(Vector2(point.x,point.z)-middle).abs()-Vector2(25.0,25.0)
					if maxf(gap.x,gap.y)<float(point.width)*.8 and float(point.width)>2.0:
						check(not parts.is_empty(),"River water stops at the tile line by %d,%d" % [c,r]);break
	check(open>=mouths.outlets.size()*.9,"Sea water stands in the mouths: %d of %d" % [open,mouths.outlets.size()])
	# Where a road wades the river near its mouth, the crossing stays shallow.
	var fords:=0
	for source:Dictionary in graph.sources:
		if not source.get("ford",false) or not mouths.touches(Grid.center(int(source.c),int(source.r)).x,Grid.center(int(source.c),int(source.r)).y):continue
		var station:=Rivers.crossing_station(main.grid,heights,source,graph)
		if station.is_empty() or station.get("deck",false):continue
		fords+=1
		var parts:Array=VisualRiver.segments(main.grid,heights,int(source.c),int(source.r),graph)
		var near:=VisualRiver.nearest(station.center.x,station.center.y,parts)
		var flare:=VisualRiver.flare_at(station.center.x,station.center.y,1.0,VisualRiver.mouths_near(main.grid,heights,int(source.c),int(source.r),seed,graph),near)
		check(flare.is_empty() or float(flare.ground)>.3,"The mouth drowns the ford at %d,%d" % [source.c,source.r])
	# 3. Rivers far from the sea do not change.
	for source:Dictionary in graph.sources:
		var point:=Grid.center(int(source.c),int(source.r));var near:=false
		for outlet:Dictionary in mouths.outlets:
			if point.distance_to(outlet.origin)<260.0:near=true;break
		if near:continue
		check(is_equal_approx(mouths.shape(point.x,point.y,3.0),3.0),"Inland river changed at %d,%d" % [source.c,source.r]);break
	print("RIVER_MOUTHS outlets=%d open=%d tiles=%d fords=%d failures=%d" % [mouths.outlets.size(),open,checked,fords,failures])
	quit(1 if failures>0 else 0)
