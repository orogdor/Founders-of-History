extends SceneTree
# godot --headless --path . -s tests/detail_tile_handoff.gd
const Grid=preload("res://scripts/campaign_grid.gd")
const Roads=preload("res://scripts/world_roads.gd")
var checks:=0
var failures:=0
var host: Node

func _initialize()->void:
	run.call_deferred()

func expect(ok: bool,label: String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("HANDOFF FAIL ",label)

func neighbor(view: Node,at: Vector2i)->Node:
	for tile: Node in view.get_node("NeighborTiles").get_children():
		if tile.get_meta("coords",Vector2i(-1,-1))==at:return tile.get_node_or_null("Nature")
	return null

func obj(node: Node)->int:
	return node.get_instance_id() if is_instance_valid(node) else 0

func snapshot(view: Node)->Array:
	if not is_instance_valid(view):return []
	var trees:=PackedInt64Array()
	for tree in view.tree_instances.values():
		if tree is Node:trees.append(obj(tree))
	trees.sort()
	return [obj(view),obj(view.hall_model),obj(view.building_root),trees]

func wait_canopies()->bool:
	for frame in 600:
		await process_frame
		var view:Node=host.detail_root
		if view.initial_trees_ready() and view.get_node("NeighborTiles").initial_trees_ready():return true
		await create_timer(.004).timeout
	return false

func run()->void:
	host=load("res://main.tscn").instantiate()
	root.add_child(host);current_scene=host
	await process_frame
	host.pending_world_type="inland"
	host.begin_world_generation(4242)
	while host.generation_thread!=null or not host.pending_load.is_empty():await process_frame
	host.game_hud.game_menu.close_menu()
	host.set_process(false)
	host.paused=true
	var start:=Vector2i.ZERO
	for r in range(10,Grid.ROWS-10):
		for c in range(10,Grid.COLS-12):
			var i:=r*Grid.COLS+c
			if host.visual_biome(i)=="forest" and host.visual_biome(i+1)=="forest" and host.grid[i].land and host.grid[i+1].land and Vector2i(c,r).distance_to(host.player)>5:
				start=Vector2i(c,r)
				break
		if start!=Vector2i.ZERO:break
	expect(start!=Vector2i.ZERO,"forest fixture")
	if start==Vector2i.ZERO:quit(1);return
	var finish:=start+Vector2i.RIGHT
	var overlap:=start+Vector2i.DOWN
	var hidden:=finish+Vector2i.RIGHT
	host.reveal_all=false
	var known: Dictionary=host.game.explored[0]
	for tile in [start,finish,overlap]:
		known["%d:%d" % [tile.x,tile.y]]=true
	known.erase("%d:%d" % [hidden.x,hidden.y])
	host.game.landmarks=[]
	for tile in [start,finish]:
		host.game.landmarks.append({"id":"handoff_%d" % tile.x,"kind":"village","c":tile.x,"r":tile.y,"villageType":"settled","claimedBy":null,"villageEconomy":{"profile":"pastoral","stage":0}})
	var a:={"c":start.x,"r":start.y};var b:={"c":finish.x,"r":finish.y}
	for i in 12:Roads.record_step(host.game,a,b,"roadworks",float(host.game.time))
	host.selected=start
	host.open_selected_tile()
	expect(host.detail_mode,"detail entry")
	expect(await wait_canopies(),"both original canopies loaded")
	var first: Node=host.detail_root
	var second:=neighbor(first,finish)
	var third:=neighbor(first,overlap)
	var first_state:=snapshot(first);var second_state:=snapshot(second);var third_state:=snapshot(third)
	print("DETAIL_TILE_FIXTURE ",start," objects=",[first_state.slice(1,3),second_state.slice(1,3)]," tree_batches=",[first_state[3].size(),second_state[3].size()])
	var road: Node3D=first.get_node("DetailRoads")
	expect(road.get_child_count()>0,"road rendered before crossing")
	if second_state.is_empty() or third_state.is_empty() or road.get_child_count()==0:quit(1);return
	expect(first_state[1]!=0 and first_state[2]!=0 and not first_state[3].is_empty(),"first has live hall, houses and trees")
	expect(second_state[1]!=0 and second_state[2]!=0 and not second_state[3].is_empty(),"second has live hall, houses and trees")
	var mesh_id:=obj(road.get_child(0))
	var local_trail:=obj(first.get_node("DetailTrails"))
	var traveller:=obj(first.get_node("DetailTravellers"))
	var timings:=PackedFloat64Array()
	for pass_id in 6:
		var forward:=pass_id%2==0
		var from:=start if forward else finish
		var to:=finish if forward else start
		# The middle of the scene follows ten metres after the border (BORDER_SLACK).
		var dx:=124.0 if forward else -124.0
		host.camera_target=Vector3(dx,0,9)
		var time:=Time.get_ticks_usec()
		host.follow_detail_camera()
		timings.append((Time.get_ticks_usec()-time)/1000.0)
		var now: Node=host.detail_root
		expect(host.detail_mode and now.tree_cell==to,"strategy camera crosses the border")
		expect(snapshot(now)==(second_state if forward else first_state),"destination keeps the same hall, houses, trees and tile")
		expect(snapshot(neighbor(now,from))==(first_state if forward else second_state),"departing tile keeps the same hall, houses, trees and tile")
		expect(snapshot(neighbor(now,overlap))==third_state,"side overlap retains its scene")
		expect(is_equal_approx(host.camera_target.x,dx-(225.0 if forward else -225.0)),"camera coordinates rebase without jump")
		expect(host.map_change_time==0.0 and not host.detail_loading_initial,"no world zoom or loading overlay")
		expect(obj(now.get_node("DetailTravellers"))==traveller,"traveller view stays live")
		if pass_id==0:
			expect(obj(now.get_node("DetailRoads"))==obj(road) and obj(road.get_child(0))==mesh_id and road.position==Vector3(-225,0,0),"first boundary frame keeps the visible world road")
			expect(not host.transition_detail_tile(hidden,Vector2i.RIGHT),"unexplored tile remains blocked")
		if not forward:expect(obj(now.get_node("DetailTrails"))==local_trail,"return preserves the local road layer")
		await process_frame
		expect(is_instance_valid(now) and now.is_visible_in_tree() and is_instance_valid(neighbor(now,from)) and neighbor(now,from).is_visible_in_tree(),"both tiles visible in the next frame")
	# Use the actual walking step on a passable part of the same seam.
	var walker: Node=host.fpv_walker
	var passage:=INF
	for z in range(-85,86,5):
		if not walker.blocked(118.2,z) and not walker.blocked(119.4,z):
			passage=float(z)
			break
	expect(is_finite(passage),"walkable crossing on the fixture")
	if is_finite(passage):
		expect(walker.place_at(118.2,passage),"enter walking mode near the seam")
		walker.yaw=0.0;walker.velocity=Vector3(8,0,0)
		walker.step(0.1,Vector2.RIGHT,true)
		expect(walker.active and walker.tile==finish and walker.pos.x< -104.0,"walking mode and world position survive crossing")
		expect(snapshot(host.detail_root)==second_state and snapshot(neighbor(host.detail_root,start))==first_state,"walking keeps both rendered tiles")
		walker.exit_walking()
	print("DETAIL_TILE_HANDOFF checks=",checks," failures=",failures," boundary_ms=",timings)
	quit(0 if failures==0 else 1)
