extends SceneTree
## Matched portrait, strategy, and atlas captures from the real main scene.
## Usage: godot --path . -s tests/uduoru_terrain_capture.gd -- OUTPUT_DIR c r [seed] [--bench]
const G=preload("res://scripts/campaign_grid.gd")
const R=preload("res://scripts/world_rivers.gd")
const T=preload("res://scripts/detail_terrain.gd")
const Roads=preload("res://scripts/world_roads.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const V=Vector2(4.5,3.9)
var h:Node
var out:String
var evidence:Dictionary={}
var rendered:=true
var limit:=120

func _initialize()->void:
	run.call_deferred()

func fail(reason:String)->void:
	printerr("UDUORU_FAIL ",reason)
	quit(1)

func shot(name:String,wait_frames:=8)->void:
	if not rendered:return
	for i in wait_frames:await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im==null or im.is_empty():
		fail("No pixels for "+name)
		return
	if im.save_png(out.path_join(name+".png"))!=OK:
		fail("Could not save "+name)
	print("SHOT ",name," ",im.get_size())

func to_local(world:Vector2,at:Vector2i)->Vector2:
	return (world-G.center(at.x,at.y))*V

func xyz(p:Vector2,y:=0.)->Vector3:
	return Vector3(p.x,y,p.y)

func show_detail(at:Vector2i,target:Vector2,z:float)->bool:
	if h.detail_mode:h.toggle_detail()
	h.selected=at
	h.open_selected_tile()
	if not h.detail_mode:return false
	h.zoom=z;h.map_change_time=0.;h.camera_target=xyz(target)
	h.update_camera()
	return true

func expose(around:Vector2i,range_:int)->void:
	for r in range(maxi(0,around.y-range_),mini(G.ROWS,around.y+range_+1)):
		for c in range(maxi(0,around.x-range_),mini(G.COLS,around.x+range_+1)):
			h.game.explored[0]["%d:%d"%[c,r]]=true
	h.game.visionRevision=int(h.game.get("visionRevision",0))+1

func terrain_branch(at:Vector2i)->int:
	var count:=0
	var dirs:Array[Vector2i]=[]
	var index:=0
	for delta:Vector2i in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
		var b:=at+delta
		if b.x<0 or b.y<0 or b.x>=G.COLS or b.y>=G.ROWS:continue
		var cell:Dictionary=h.grid[b.y*G.COLS+b.x]
		if not cell.land or cell.mountain:continue
		var first:Dictionary={"c":at.x,"r":at.y}
		var second:Dictionary={"c":b.x,"r":b.y}
		# Deliberate fixed traffic fixture, exact same inputs before and after.
		for passes in [4,9,16,24][index]:
			Roads.record_step(h.game,first,second,"caravan",120.)
		count+=1;index+=1;dirs.append(delta)
	return count

func tree_bases()->Array[Vector3]:
	var tree_root:Node=h.detail_root
	var foliage:Array[Node]=[tree_root]
	var tiles:=tree_root.get_node_or_null("NeighborTiles")
	if tiles!=null:
		for tile in tiles.get_children():
			var nature:=tile.get_node_or_null("Nature")
			if nature!=null:foliage.append(nature)
	var result:Array[Vector3]=[]
	for source:Node in foliage:
		for group:Array in source.tree_transforms.values():
			for pose:Transform3D in group:
				if pose.basis.get_scale().y>.06:
					result.append(source.to_global(pose.origin))
	return result

func candidate_eyes(point:Vector2,front:Vector2)->Array:
	var walker:Node=h.fpv_walker
	var trees:=tree_bases()
	var result:Array=[]
	for d:float in [40.,48.,55.,62.,70.,82.,95.]:
		for side:float in [8.,-8.,12.,-12.,18.,-18.,24.,-24.,32.,-32.,38.,-38.,48.,-48.,58.,-58.]:
			var p:=point+front*d+front.orthogonal()*side
			if absf(p.x)>235.0 or absf(p.y)>205.0 or walker.blocked(p.x,p.y):continue
			var delta:=Vector2i(floori((p.x+112.5)/225.),floori((p.y+97.5)/195.))
			var at:Vector2i=walker.current_tile()+delta
			var at_local:=p-Vector2(delta)*Vector2(225.,195.)
			var heights:=T.tile_heights(h.grid,at.x,at.y)
			var river:RefCounted=h.river_navigation_for(at.x,at.y,heights)
			var near:Dictionary=river.nearest(at_local.x,at_local.y)
			if float(near.distance)<float(near.width)*1.03+.48:continue
			var y:float=walker.ground_height(p.x,p.y)
			var dy:float=y-h.detail_rendered_height(point.x,point.y)
			var score:=absf(d-65.)*.072+absf(side)*.07+absf(dy)*.10
			for i in range(1,7):
				var mid:=p.lerp(point,float(i)/8.)
				if h.detail_rendered_height(mid.x,mid.y)>y+2.:score+=1.2
			var line:=point-p
			for tree:Vector3 in trees:
				var pos:=Vector2(tree.x,tree.z)
				if pos.distance_squared_to(p)<24.:score+=12.
				var along:float=(pos-p).dot(line)/line.length_squared()
				if along<.005 or along>.76:continue
				var distance:float=(p+line*along).distance_to(pos)
				if distance<5.0 and absf(tree.y-(y+along*8.))<13.:
					score+=(5.0-distance)*lerpf(2.0,.38,along)
			result.append({"p":p,"score":score})
	result.sort_custom(func(a,b):return a.score<b.score)
	return result

func river_ford(around:Vector2i)->Dictionary:
	var best:=INF
	var result:Dictionary={}
	for src:Dictionary in h.world_river_graph.sources:
		if not src.get("ford",false) or src.get("bridge",false) or src.get("floodedFord",false):continue
		var at:=Vector2i(src.c,src.r)
		var dist:=around.distance_squared_to(at)
		if dist>=best:continue
		var samples:=R.sample(h.grid,h.world_height_samples,src,h.world_river_graph,12)
		if samples.size()<8:continue
		var mid:=Vector2(samples[0].x,samples[0].z)
		if G.cell_at(mid.x,mid.y)!=at:continue
		best=dist
		result={"at":at,"world":mid,"samples":samples}
	return result

func nav_evidence(fd:Dictionary)->Dictionary:
	var cell:Vector2i=fd.at
	var samples:Array=fd.samples
	var center:=to_local(fd.world,cell)
	var direction:=(to_local(Vector2(samples[1].x,samples[1].z),cell)-center).normalized()
	var heights:Array=T.tile_heights(h.grid,cell.x,cell.y)
	var geometry:PackedVector4Array=h.detail_visual_for(cell.x,cell.y)
	var rv:RefCounted=h.river_navigation_for(cell.x,cell.y,heights)
	var half:=44.
	var box:=Rect2i(Vector2i(floori(center.x-half),floori(center.y-half)),Vector2i(89,89))
	var walk:=T.walkable_mask(heights,geometry,box.position.x,box.position.y,box.size.x,box.size.y,rv)
	var nav:=Nav.from_base_mask(box.position.x,box.position.y,box.size.x,box.size.y,walk)
	var route:Variant=null
	var a:=Vector2.ZERO
	var b:=Vector2.ZERO
	for d:float in [19.,25.,32.,38.]:
		a=center+direction.orthogonal()*d
		b=center-direction.orthogonal()*d
		route=nav.walk_route({"x":a.x,"z":a.y},{"x":b.x,"z":b.y})
		if route!=null and not route.is_empty():break
	var actor:={"x":a.x,"z":a.y}
	var seconds:=0.
	var in_stream:=false
	var mid_pose:Dictionary={}
	var arrived:=false
	if route!=null and not route.is_empty():
		for i in 300:
			arrived=nav.move(actor,{"x":b.x,"z":b.y},.10,3.0,true,true)
			seconds+=.10
			var near:Dictionary=rv.nearest(actor.x,actor.z)
			if float(near.distance)<float(near.width)*.36 and mid_pose.is_empty():
				mid_pose=actor.duplicate()
			if float(near.distance)<float(near.width)*.55:in_stream=true
			if arrived:break
	var upstream:=to_local(Vector2(samples[7].x,samples[7].z),cell)
	for i in range(3,samples.size()-1):
		var next:=to_local(Vector2(samples[i].x,samples[i].z),cell)
		if (next-center).length()>36. and absf(next.x)<109. and absf(next.y)<94.:
			upstream=next
			break
	return {"tile":[cell.x+1,cell.y+1],"routeNodes":0 if route==null else route.size(),"actorReached":arrived,"actorEnteredRiver":in_stream,"actorSeconds":snappedf(seconds,.10),"fordPassable":rv.passable(center.x,center.y),"offFordPassable":rv.passable(upstream.x,upstream.y),"exactAt":[center.x,center.y],"midCrossingPose":mid_pose}

func check_seam(at:Vector2i)->Dictionary:
	var ah:=T.tile_heights(h.grid,at.x,at.y)
	var av:PackedVector4Array=h.detail_visual_for(at.x,at.y)
	var result:Dictionary={}
	for delta:Vector2i in [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]:
		var neighbor:=at+delta
		var bh:=T.tile_heights(h.grid,neighbor.x,neighbor.y)
		var bv:PackedVector4Array=h.detail_visual_for(neighbor.x,neighbor.y)
		var worst:=0.
		for i in 41:
			var u:=float(i)/40.
			var coord:=Vector2(delta)*Vector2(112.5,97.5)
			var along:=Vector2(delta).orthogonal()*Vector2(112.5,97.5)*lerpf(-1.,1.,u)
			var x0:=T.visual_rendered_height(ah,av,coord.x+along.x,coord.y+along.y)
			var x1:=T.visual_rendered_height(bh,bv,-coord.x+along.x,-coord.y+along.y)
			worst=maxf(worst,absf(x1-x0))
		result[str(delta)]=worst
	return result

func cascade_profile(fall:Dictionary,tile:Vector2i)->Dictionary:
	var frame:=Basis.from_scale(Vector3(4.5,3.8,3.9))*Basis(Vector3.UP,fall.yaw).scaled_local(fall.size)
	var origin:=to_local(fall.at,tile)
	var water:float=h.world_vegetation.stream_level(fall.stream,fall.water_width)
	var crown:=frame*Vector3(.026,.973,-.42)
	var crown_y:=water+.12+crown.y
	var upper:=frame*Vector3(.026,.973,-1.29)
	var lower:=frame*Vector3(.026,.020,.61)
	var upper_ground:float=h.detail_rendered_height(origin.x+upper.x,origin.y+upper.z)
	var pool_ground:float=h.detail_rendered_height(origin.x+lower.x,origin.y+lower.z)
	var headwater:Node=h.detail_root.get_node_or_null("CascadeHeadwater")
	var built:bool=headwater is MeshInstance3D and headwater.mesh!=null and headwater.mesh.get_surface_count()==2
	return {"upperGround":upper_ground,"fallLip":crown_y,"poolGround":pool_ground,"waterAtPool":water,"upperSupportGap":crown_y-upper_ground,"headwaterMesh":built}

func write_evidence()->bool:
	var file:=FileAccess.open(out.path_join("evidence.json"),FileAccess.WRITE)
	if file==null:
		fail("Failed to write evidence")
		return false
	file.store_string(JSON.stringify(evidence,"\t"))
	file.close()
	return true

func bench(from:Vector2)->Dictionary:
	if not rendered:return {}
	for i in 12:await RenderingServer.frame_post_draw
	var frames:Array[float]=[]
	var draws:Array[int]=[]
	var start:=Time.get_ticks_usec()
	for i in limit:
		var f:=float(i)/float(limit-1)
		var offset:=Vector2(sin(f*TAU)*28.,cos(f*TAU)*12.)
		h.camera_target=xyz(from+offset);h.update_camera()
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		frames.append((now-start)/1000.);start=now
		draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var mean:=0.
	for t in frames:mean+=t/frames.size()
	frames.sort();draws.sort()
	return {"samples":frames.size(),"meanMs":mean,"p50Ms":frames[int(frames.size()*.50)],"p95Ms":frames[int(frames.size()*.95)],"p99Ms":frames[int(frames.size()*.99)],"maxMs":frames[-1],"drawP50":draws[int(draws.size()*.50)],"drawP95":draws[int(draws.size()*.95)]}

func run()->void:
	var argv:=OS.get_cmdline_user_args()
	if argv.size()<3:
		fail("Output directory and zero-based c r required")
		return
	out=argv[0]
	DirAccess.make_dir_recursive_absolute(out)
	var tile:=Vector2i(int(argv[1]),int(argv[2]))
	var seed_value:=int(argv[3]) if argv.size()>3 else 3141
	rendered=DisplayServer.get_name()!="headless"
	if rendered:DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	h=load("res://main.tscn").instantiate()
	root.add_child(h);current_scene=h
	h.set_process(false);h.autosave_suspended=true
	h.graphics_shadows="--shadows" in argv
	var build_started:=Time.get_ticks_msec()
	h.begin_world_generation(seed_value)
	while h.generation_thread!=null:await process_frame
	var generation_ms:=Time.get_ticks_msec()-build_started
	var falls:Array=h.world_vegetation.layout.local_features(h,tile.x,tile.y,true).filter(func(row):return row.kind=="cascade")
	if falls.is_empty():
		fail("No generated waterfall in selected valley")
		return
	var fall:Dictionary=falls[0]
	var aim:Vector2=fall.get("stream",fall.at)
	var local:=to_local(aim,tile)
	var front:=Vector2(sin(float(fall.yaw)),cos(float(fall.yaw)))*V
	front=front.normalized()
	h.game.time=121.;h.end_migration();h.menu_open=false
	h.game_hud.opening_guide.dismiss_panel()
	h.graphics_daylight="day";h.elapsed=121.;h.update_daylight()
	expose(tile,4)
	h.refresh_visibility();h.refresh_fog()
	if "--road-only" in argv:
		var at:=tile+Vector2i(0,1)
		var count:=terrain_branch(at)
		if count>=3 and show_detail(at,Vector2.ZERO,39.):
			await shot("05-road",22)
			print("UDUORU_ROAD ",count)
			quit()
		else:fail("Failed road coverage fixture")
		return
	h.camera_target=xyz((aim-Vector2(G.WORLD_CENTER_X,G.WORLD_CENTER_Z))*.04)
	h.zoom=12.8;h.map_change_time=0.;h.update_camera()
	if rendered and not "--bench-only" in argv:
		await process_frame
		h.world_vegetation.seed_value=seed_value
		h.world_vegetation.camera_stamp=""
		h.world_vegetation.update_wanted()
		for i in 120:
			await process_frame
			if h.world_vegetation.chunks.size()>0 and not h.world_vegetation.building_chunk and h.world_vegetation.pending.is_empty():break
	if not "--bench-only" in argv:await shot("01-atlas")
	if "--atlas-only" in argv:
		print("UDUORU_ATLAS ",h.world_vegetation.chunks.size())
		quit()
		return
	var detail_started:=Time.get_ticks_msec()
	if not show_detail(tile,local,143.):
		fail("Cannot open detail")
		return
	var detail_open_ms:=Time.get_ticks_msec()-detail_started
	if "--bench-only" in argv:
		for i in 36:await process_frame
	else:
		await shot("02-detail",28)
	evidence={"atlasSceneryChunks":h.world_vegetation.chunks.size(),"seed":seed_value,"tile":[tile.x+1,tile.y+1],"waterfall":[aim.x,aim.y],"waterfallIsSource":bool(fall.get("spring",false)),"terrainSeamMaxGap":check_seam(tile),"cascadeProfile":cascade_profile(fall,tile),"worldBuildWallMs":generation_ms,"detailOpenWallMs":detail_open_ms}
	if "--bench" in argv or "--bench-only" in argv:
		evidence["matchedCameraRoute"]=await bench(local)
	if "--bench-only" in argv:
		h.zoom=72.;h.map_change_time=0.;h.camera_target=xyz(local)
		h.update_camera()
		evidence["nearCameraRoute"]=await bench(local)
		if write_evidence():print("UDUORU_BENCH ",JSON.stringify(evidence));quit()
		return
	var positions:=candidate_eyes(local,front)
	var eye:Vector2=positions[0].p if not positions.is_empty() else Vector2(INF,INF)
	for arg:String in argv:
		if arg.begins_with("--eye="):
			var parts:=arg.substr(6).split(",")
			if parts.size()==2:eye=Vector2(parts[0].to_float(),parts[1].to_float())
	if is_finite(eye.x) and h.fpv_walker.place_at(eye.x,eye.y):
		var face:=(local-eye).normalized()
		h.fpv_walker.yaw=atan2(-face.x,-face.y)
		h.fpv_walker.pitch=.17
		h.update_camera()
		await shot("03-walker")
		evidence["walkCamera"]=[eye.x,eye.y]
		h.fpv_walker.exit_walking()
	else:
		fail("No reachable view at player height")
		return
	if "--scout" in argv and rendered:
		var scouted:=0
		for row:Dictionary in positions:
			if scouted>=8:break
			var p:Vector2=row.p
			if not h.fpv_walker.place_at(p.x,p.y):continue
			var face:=(local-p).normalized()
			h.fpv_walker.yaw=atan2(-face.x,-face.y);h.fpv_walker.pitch=.17;h.update_camera()
			await shot("scout-%02d"%scouted,2)
			print("EYE ",scouted," ",p," score ",row.score)
			h.fpv_walker.exit_walking()
			scouted+=1
		quit()
		return
	var ford:=river_ford(tile)
	if not ford.is_empty():
		expose(ford.at,2)
		if show_detail(ford.at,to_local(ford.world,ford.at),77.):
			await shot("04-ford")
			evidence["workerNavigation"]=nav_evidence(ford)
			if "--worker-shot" in argv and rendered:
				var work_nav:Dictionary=evidence.workerNavigation
				var actor:Dictionary=work_nav.get("midCrossingPose",{}).duplicate(true)
				if not actor.is_empty():
					actor.merge({"kind":"berries","visible":true,"working":false,"action":"","workRate":1.0},true)
					var place:Vector2i=ford.at
					var worksite:={"c":place.x,"r":place.y,"team":0,
						"world":{"workers":{"terrain_fixture":actor}},"economy":{"cargo":[]}}
					h.camera_target=Vector3(actor.x,0.,actor.z);h.zoom=25.;h.map_change_time=0.;h.update_camera()
					for f in 8:
						h.detail_root.update_workers(worksite,2.+f*.04,0)
						await process_frame
					await shot("07-worker-ford",2)
	var road_tile:=tile+Vector2i(0,1)
	for arg:String in argv:
		if arg.begins_with("--road="):
			var parts:=arg.substr(7).split(",")
			if parts.size()==2:road_tile=Vector2i(parts[0].to_int(),parts[1].to_int())
	var road_branches:=terrain_branch(road_tile)
	h.game.time=121.
	if road_branches>=2 and show_detail(road_tile,Vector2.ZERO,39.):
		await shot("05-road",22)
	evidence["roadFixtureBranches"]=road_branches
	var forest_tile:=Vector2i(90,136)
	for arg:String in argv:
		if arg.begins_with("--forest="):
			var parts:=arg.substr(9).split(",")
			if parts.size()==2:forest_tile=Vector2i(parts[0].to_int(),parts[1].to_int())
	expose(forest_tile,2)
	if show_detail(forest_tile,Vector2(4,8),75.):
		await shot("06-forest")
		evidence["forestTile"]=[forest_tile.x+1,forest_tile.y+1]
		var east:=Vector2i.RIGHT
		var before:Vector3=h.camera_target
		var opened:bool=h.transition_detail_tile(forest_tile+east,east)
		var offset:=Vector3(225.,0.,0.)
		var drift:float=(h.camera_target+offset).distance_to(before) if opened else -1.
		var unknown:=forest_tile+east*2
		h.game.explored[0].erase("%d:%d"%[unknown.x,unknown.y])
		evidence["detailStreaming"]={"knownTileOpened":opened,"cameraWorldDrift":drift,
			"unexploredBlocked":not h.transition_detail_tile(unknown,east)}
	if not write_evidence():return
	if "--verify-after" in argv:
		var profile:Dictionary=evidence.cascadeProfile
		var gap:float=profile.upperSupportGap
		# A spring may emerge from a slightly higher bank; the upper
		# feeder adapts uphill. Positive gaps are unsupported water.
		if gap>3. or gap< -5. or not profile.headwaterMesh or float(profile.fallLip)-float(profile.waterAtPool)<12.:
			fail("Waterfall inlet must meet the real high bank and descend to the pool")
			return
	if "--verify" in argv:
		for gap:float in evidence.terrainSeamMaxGap.values():
			if gap>0.0001:fail("A terrain border is visibly lifted");return
		var crossing:Dictionary=evidence.get("workerNavigation",{})
		if not crossing.get("actorReached",false) or not crossing.get("actorEnteredRiver",false) or not crossing.get("fordPassable",false) or crossing.get("offFordPassable",true):
			fail("A worker must cross through the ford, but not through the deep reach")
			return
		var streaming:Dictionary=evidence.get("detailStreaming",{})
		if not streaming.get("knownTileOpened",false) or not streaming.get("unexploredBlocked",false) or float(streaming.get("cameraWorldDrift",-1.))>0.001:
			fail("Streaming must retain the camera and leave unexplored land blocked")
			return
		if rendered and (int(evidence.atlasSceneryChunks)<1 or road_branches<3 or not evidence.has("forestTile")):
			fail("Atlas scenery, hills/road junction, or forest fixture is incomplete")
			return
	print("UDUORU_OK ",JSON.stringify(evidence))
	quit()
