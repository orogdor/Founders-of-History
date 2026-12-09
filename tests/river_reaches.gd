extends SceneTree
## Run --script res://tests/river_reaches.gd [-- --campaign [--mesh-bench]] to include the Uduoru route.
const Reach=preload("res://scripts/river_reach.gd")
const Rivers=preload("res://scripts/world_rivers.gd")
const Landscape=preload("res://scripts/detail_landscape.gd")
const Visual=preload("res://scripts/visual_river.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const RiverNav=preload("res://scripts/river_navigation.gd")
const Crossing=preload("res://scripts/period_river_crossing.gd")
const Local=preload("res://scripts/local_navigation.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const DETAIL_XZ:=Vector2(4.5,3.9)
var errors:Array[String]=[]
var checks:=0

func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		errors.append(what)
		push_error(what)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var high:=Reach.character({"c":3,"r":3,"land":true,"h":24},{"c":4,"r":3,"h":16},false)
	var marsh:=Reach.character({"c":3,"r":3,"land":true,"h":6,"riverWidth":10},{"c":3,"r":4,"h":5.95},false)
	var beach:=Reach.character({"c":3,"r":3,"land":true,"h":18,"riverWidth":4},{"c":4,"r":3,"h":17},false)
	expect(high.x>.95 and high.y<.1,"Steep reach should be rapids")
	expect(marsh.y>.95 and marsh.x<.1,"Broad low and quiet reach should read as silt")
	expect(beach.x<.2 and beach.y<.3,"Middle reach should retain sand and gravel")
	expect(Reach.character({"h":5,"land":true},{"h":4},true).y>.82,"Lake retains backwater")
	expect(not Reach.open_ford({"ford":true,"floodedFord":true}),"Flooded ford should not carry gravel cue")
	var a:=Vector2(-45,0);var b:=Vector2(45,0)
	var open_row:=[a,b,4.*4.2,4.*4.2,{"center":Vector2.ZERO,"tangent":Vector2.RIGHT},1.,1.,high,marsh]
	var terrain_row:={"a":a/DETAIL_XZ,"b":b/DETAIL_XZ,"wa":4.,"wb":4.,"ha":8.,"hb":8.,"center":Vector2.ZERO,"tangent":Vector2.RIGHT,"ford":true,"reach_a":high,"reach_b":marsh}
	var out:=[Vector3.ZERO]
	var open:=RiverNav.new();open.setup([open_row],false)
	var flooded_row:=open_row.duplicate(true);flooded_row[4]={}
	var flooded:=RiverNav.new();flooded.setup([flooded_row],false)
	var bridge_row:=open_row.duplicate(true);bridge_row[4]["deck"]=true
	var bridge:=RiverNav.new();bridge.setup([bridge_row],true)
	for i in range(-10,11):
		var x:=float(i)*4.5
		Landscape.water_field(Vector2(x,0),[open_row],out)
		var sampled:=Visual.nearest(i,0,[terrain_row]);var profile:Vector2=sampled.reach
		expect(Vector2(out[0].x,out[0].y).distance_to(profile)<.001,"Ground and detail use different reach")
		expect(absf(out[0].z-sampled.fordStrength)<.001,"Depth and rendered gravel have different stations")
		expect(bool(open.passable(x,0))==(sampled.fordStrength>=.75),"Worker path does not match open ford")
		expect(not flooded.passable(x,0),"Flooded bed remained traversable")
		expect(bool(bridge.passable(x,0))==(absf(x)<=2.15),"Bridge opened a stretch of unrelated water")
	Landscape.water_field(Vector2.ZERO,[flooded_row],out)
	expect(is_zero_approx(out[0].z),"Closed ford graphic stayed in detail")
	var low_route:Variant=route(open);var high_route:Variant=route(flooded);var built_route:Variant=route(bridge)
	expect(low_route!=null and low_route.size()>14,"Worker failed to cross real dry ford")
	expect(high_route==null,"Worker crossed flood in a closed test channel")
	expect(built_route!=null and built_route.size()>14,"Worker failed to use the bridge")
	# A segment arriving from upstream must see the same ford as the outgoing
	# one even when it belongs to a different campaign tile.
	var endpoint:Dictionary={"center":Vector2.ZERO,"tangent":Vector2.RIGHT}
	var incoming:=[Vector2(-67.5,0),Vector2.ZERO,4.*4.2,4.*4.2,{},1.,1.,high,marsh,endpoint]
	var upstream:=RiverNav.new();upstream.setup([incoming],false)
	var upstream_sample:Dictionary=terrain_row.duplicate(true);upstream_sample.ford=false;upstream_sample["arrive"]=endpoint
	for i in [3.,5.5,7.,10.5,12.]:
		var station:=Vector2(-i,0)
		var incoming_strength:=Reach.crossing_strength(station,Vector2.ZERO,Vector2.RIGHT,4.)
		Landscape.water_field(station*DETAIL_XZ,[incoming],out)
		expect(is_equal_approx(out[0].z,incoming_strength),"Incoming reach omits visible ford")
		expect(is_equal_approx(Visual.nearest(station.x,station.y,[upstream_sample]).fordStrength,incoming_strength),"Incoming terrain bed disagrees with station")
		expect(upstream.passable(station.x*4.5,0.)==(incoming_strength>=.75),"Incoming worker route disagrees with station")
	var unusual_deck:Dictionary={"center":Vector2.ZERO,"tangent":Vector2.RIGHT,"deck":true,"extent":8.}
	expect(RiverNav.passage(Vector2(0,22),unusual_deck,3.)==0.,"Bridge corridor extends past the abutments")
	var deck:=Node3D.new();deck.transform=Transform3D(Basis(Vector3(15,1.3,0),Vector3(0,.3,0),Vector3(0,0,10)),Vector3(0,4,0))
	for age in [0,1,2]:
		Crossing.set_period(deck,age)
		var center:Variant=Crossing.deck_height(deck,Vector2.ZERO)
		expect(center!=null and center>4.6,"Walker below bridge deck in age %d"%age)
		expect(Crossing.deck_height(deck,Vector2(0,9))==null,"Walker walks along outside railing")
		expect(float(Crossing.deck_height(deck,Vector2(15,0)))>float(Crossing.deck_height(deck,Vector2(-15,0))),"Deck fails to meet higher bank")
	deck.free()
	if "--campaign" in OS.get_cmdline_user_args():await campaign()
	print("RIVER_REACHES ",checks," checks; ",errors.size()," errors")
	quit(0 if errors.is_empty() else 1)

func route(river:RefCounted)->Variant:
	var navigation:=Local.new(-10,-20,21,41,func(x:int,z:int)->bool:return river.passable(x,z))
	return navigation.walk_route({"x":0,"z":-18},{"x":0,"z":18})

func capture(host:Node, tag:String)->void:
	var dir:=""
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):dir=arg.trim_prefix("--capture=")
	if dir.is_empty() or DisplayServer.get_name()=="headless":return
	DirAccess.make_dir_recursive_absolute(dir)
	host.graphics_daylight="day";host.elapsed=121.;host.update_daylight()
	host.zoom=77.;host.camera_target=Vector3.ZERO;host.map_change_time=0.;host.update_camera()
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	expect(image!=null and not image.is_empty() and image.save_png(dir.path_join(tag+".png"))==OK,"Cannot capture "+tag)

func campaign()->void:
	var host=load("res://main.tscn").instantiate()
	root.add_child(host);host.autosave_suspended=true;host.set_process(false)
	host.begin_world_generation(12345)
	while host.generation_thread!=null:await process_frame
	host.game.time=121.;host.end_migration();host.menu_open=false;host.game_hud.opening_guide.dismiss_panel();host.graphics_shadows=false
	host.paused=true;host.reveal_all=true;host.selected=Vector2i(88,140);host.open_selected_tile()
	expect(host.detail_mode,"Code path used to open a live campaign detail tile failed")
	var tile:=Vector2i(88,140);var cell:Dictionary=host.grid[tile.y*Grid.COLS+tile.x]
	expect(Reach.open_ford(cell),"Seed 12345 no longer contains the expected open ford")
	var points:=Rivers.sample(host.grid,host.world_height_samples,cell,host.world_river_graph)
	if points.size()<4:
		expect(false,"Ford has no sampled river");host.free();return
	var frame:Vector2=Grid.center(tile.x,tile.y)
	var origin:Vector2=Vector2(points[0].x,points[0].z)-frame
	var tangent:Vector2=(Vector2(points[1].x,points[1].z)-frame-origin).normalized()
	var span:Vector2=tangent.orthogonal()
	var visual:PackedVector4Array=host.detail_visual_for(tile.x,tile.y);var heights:=Terrain.tile_heights(host.grid,tile.x,tile.y)
	var nav:RefCounted=host.river_navigation_for(tile.x,tile.y,heights)
	var worker:=Local.from_base_mask(-108,-95,217,191,Terrain.walkable_mask(heights,visual,-108,-95,217,191,nav))
	var ends:Array=[]
	for side:float in [-1,1]:
		var edge:Vector2=(origin+span*side*(float(points[0].width)+3.6))*DETAIL_XZ
		ends.append({"x":roundi(edge.x),"z":roundi(edge.y)})
	var walked:Variant=worker.walk_route(ends[0],ends[1])
	expect(walked!=null and walked.size()>12,"Worker could not route between the Uduoru banks")
	var ford_point:=origin*DETAIL_XZ
	expect(not host.fpv_walker.blocked(ford_point.x,ford_point.y),"Walker was blocked inside the open ford")
	var deep:Vector2=(Vector2(points[4].x,points[4].z)-frame)*DETAIL_XZ
	expect(not nav.passable(deep.x,deep.y),"Control point in deep section unexpectedly open for worker")
	expect(host.fpv_walker.blocked(deep.x,deep.y),"Walker accepted deep water away from Uduoru ford")
	var bar:MeshInstance3D=host.detail_root.find_child("FordCrossing",true,false)
	expect(bar!=null and int(bar.get_meta("ford_cobbles",0))>18 and bar.mesh.get_surface_count()==1,"Ford bar needs real batched cobbles without extra draw calls")
	var water:MeshInstance3D=host.detail_root.find_child("RiverWater",true,false)
	expect(water!=null and water.mesh!=null,"Missing actual visible water mesh")
	if water!=null:
		var array:=water.mesh.surface_get_arrays(0);var colors:PackedColorArray=array[Mesh.ARRAY_COLOR]
		var vertices:PackedVector3Array=array[Mesh.ARRAY_VERTEX];var ids:PackedInt32Array=array[Mesh.ARRAY_INDEX]
		var tangents:PackedFloat32Array=array[Mesh.ARRAY_TANGENT];var uv:PackedVector2Array=array[Mesh.ARRAY_TEX_UV]
		expect(ids.size()>vertices.size() and vertices.size()==uv.size() and tangents.size()==vertices.size()*4,"Detail water must share vertices and carry an atlas coordinate + flow tangent per vertex")
		if not vertices.is_empty() and not uv.is_empty():
			var first:=vertices[0]
			expect((frame+Vector2(first.x,first.z)/DETAIL_XZ).distance_to(uv[0])<.007,"Water jumps to a new UV origin at tile edge")
		var strongest:=0.;var darkest:=1.
		for col:Color in colors:
			strongest=maxf(strongest,col.g);darkest=minf(darkest,col.g)
		expect(strongest>.7 and darkest<.11,"Ford does not have a visible contrast in the actual mesh")
		print("UDUORU FORD ",tile," samples ",points.size()," route ",walked.size() if walked!=null else -1," nodes; shallow weight ",strongest," deep weight ",darkest)
	var bank:MeshInstance3D=host.detail_root.find_child("RiverBanks",true,false)
	if bank!=null:
		var bank_data:=bank.mesh.surface_get_arrays(0);var rows:PackedVector2Array=bank_data[Mesh.ARRAY_TEX_UV2]
		var wet_min:=1.;var dry_max:=-1.
		for uv:Vector2 in rows:wet_min=minf(wet_min,uv.x);dry_max=maxf(dry_max,uv.x)
		expect(wet_min<-.4 and dry_max>.3,"Bank shelf should join the submerged bed to the dry bank")
	else:expect(false,"Missing native riverbank mesh")
	# The walker sees river and cliff blockers in the explored neighbour too.
	# Pick a real rim whose dry side immediately behind it is accessible.
	var stone_face:Vector2=Vector2(INF,INF);var dry_side:=Vector2(INF,INF)
	for r in range(tile.y-1,tile.y+2):
		for c in range(tile.x-1,tile.x+2):
			for wall:Dictionary in host.cliff_ground.belts.by_tile.get(Vector2i(c,r),[]):
				if not host.cliff_ground.blocks(wall.at):continue
				var candidate:Vector2=(Vector2(wall.at)-frame)*DETAIL_XZ
				var dry_point:Vector2=(Vector2(wall.at)-Vector2(wall.across)*(float(wall.size.x)+3.)-frame)*DETAIL_XZ
				if absf(candidate.x)>320. or absf(candidate.y)>279.:continue
				if host.fpv_walker.blocked(dry_point.x,dry_point.y):continue
				stone_face=candidate;dry_side=dry_point;break
			if is_finite(stone_face.x):break
		if is_finite(stone_face.x):break
	expect(is_finite(stone_face.x),"No candidate high dry rim for walker regression")
	if is_finite(stone_face.x):
		expect(host.fpv_walker.blocked(stone_face.x,stone_face.y),"Walker climbed up vertical cliff by snapping to the height grid")
		expect(not host.fpv_walker.blocked(dry_side.x,dry_side.y),"Walker cannot approach along dry plateau")
		print("UDUORU CLIFF face ",stone_face," dry approach ",dry_side)
	await capture(host,"ford")
	if "--mesh-bench" in OS.get_cmdline_user_args():benchmark_tiles(host)
	# Exercise the non-rebuild flood path used by the campaign seasonal clock.
	cell["floodedFord"]=true;host.ford_flood_active=true;host.game.crossingRevision=int(host.game.get("crossingRevision",0))+1
	Rivers.set_flood_appearance(host.terrain,true)
	host.refresh_after_bridge("Test: flood",false)
	nav=host.river_navigation_for(tile.x,tile.y,heights)
	expect(not nav.passable(ford_point.x,ford_point.y),"Flood leaves worker ford open")
	expect(host.fpv_walker.blocked(ford_point.x,ford_point.y),"Flood leaves walker ford open")
	expect(host.detail_root.find_child("FordCrossing",true,false)==null or not has_crossing(host.detail_root,"FordCrossing",tile),"Flood still shows the ford stones")
	var river_mat:ShaderMaterial=host.terrain.get_surface_override_material(1)
	expect(river_mat.get_shader_parameter("high_water"),"World ford paint was not told to submerge")
	await capture(host,"flood")
	# Build a bridge on the same station. It must restore the crossing, not the
	# neighbouring reach; walker support must also rise above the river bottom.
	cell["bridge"]=true;host.game.crossingRevision+=1
	host.refresh_after_bridge("Test: bridge",true)
	nav=host.river_navigation_for(tile.x,tile.y,heights)
	expect(nav.passable(ford_point.x,ford_point.y),"Worker cannot use the bridge after flooding")
	expect(not nav.passable(deep.x,deep.y),"Bridge opens an entire river reach")
	expect(host.fpv_walker.bridge_height(ford_point.x,ford_point.y)!=null,"No physical deck under the walker")
	expect(not host.fpv_walker.blocked(ford_point.x,ford_point.y),"Visible bridge rejected by walker")
	expect(host.fpv_walker.blocked(deep.x,deep.y),"Walker wades deep water just because tile has a bridge")
	await capture(host,"bridge")
	host.free()

# Optional diagnostic, not an FPS assertion. Generate the same tiles, warm
# the immutable spline/terrain data once, then time only river/bank assembly.
func benchmark_tiles(host:Node)->void:
	var rows:Array=[]
	for tile:Vector2i in [Vector2i(89,140),Vector2i(88,140),Vector2i(87,142)]:
		var times:Array[float]=[]
		var heights:=Terrain.tile_heights(host.grid,tile.x,tile.y)
		var visual:PackedVector4Array=host.detail_visual_for(tile.x,tile.y)
		for trial in 9:
			var container:=Node3D.new();var start:=Time.get_ticks_usec()
			Landscape.build(container,host.grid,tile.x,tile.y,heights,12345,host.world_height_samples,host.world_river_graph,true,visual)
			var usec:=Time.get_ticks_usec()-start
			if trial>0:times.append(usec*.001)
			container.free()
		times.sort()
		rows.append({"tile":[tile.x,tile.y],"medianMs":(times[3]+times[4])*.5,"minMs":times[0],"maxMs":times[-1]})
	print("UDUORU_RIVER_MESH ",JSON.stringify(rows))

func has_crossing(parent:Node,pattern:String,tile:Vector2i)->bool:
	for child:Node in parent.find_children(pattern+"*","Node3D",true,false):
		if child.get_meta("crossing_tile",Vector2i(-1,-1))==tile:return true
	return false
