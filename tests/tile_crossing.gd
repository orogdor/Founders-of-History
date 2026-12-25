extends SceneTree
## Crossing a border of the detail map moves the middle of the scene to the next tile. Nothing
## that the player sees may change with it: ground, plants, people and weather stay as they are.
const Neighbors:=preload("res://scripts/detail_neighbors.gd")
const TILE:=Vector2(225.,195.)
## Shaders of the campaign map, and those that read the matrix for a size or a direction only.
const FREE:=["atlas_pigment","broken_rock","cliff_paint","detail_river_bank","volcanic_plume","weather_precipitation","world_cloud_shadow","world_fog","world_ocean","world_river","world_river_banks","world_road","ambient_life","mineral_hill","early_craft","early_thatch"]
var failures:=0
var scene:Node

func check(value:bool,label:String)->void:
	if not value:failures+=1;push_error(label)

func _initialize()->void:
	# As in the played game: the next tiles are worked out beside the picture.
	OS.set_environment("FOH_ASIDE","1")
	run.call_deferred()

func frames(count:int)->void:
	for i in count:await process_frame

func neighbours_ready()->void:
	for i in 4000:
		var around:Node=scene.detail_root.get_node_or_null("NeighborTiles")
		if around!=null and around.pending_ground.is_empty() and around.pending.is_empty() and around.worker==null and around.active_item.is_empty() and not scene.aside.busy():return
		await process_frame

func shaders()->void:
	for file in DirAccess.get_files_at("res://scripts"):
		if not file.ends_with(".gdshader") or file.get_basename() in FREE:continue
		var code:=FileAccess.get_file_as_string("res://scripts/"+file)
		if not code.contains("MODEL_MATRIX") and not code.contains("INV_VIEW_MATRIX * vec4(VERTEX") and not code.contains("INV_VIEW_MATRIX*vec4(VERTEX"):continue
		check(code.contains("scene_place") or code.contains("founders_wind") or code.contains("roof_weather"),file+" draws its pattern by scene coordinates and would jump at a border")
	check(ProjectSettings.has_setting("shader_globals/founders_origin"),"The shared origin is missing from the project")

func own_town()->Dictionary:
	for city:Dictionary in scene.game.cities:
		if int(city.team)==0:return city
	return {}

func houses()->Dictionary:
	var found:={};var home:=own_town()
	for tile:Node in [scene.detail_root]+scene.detail_root.get_node("NeighborTiles").get_children():
		var view:Node=tile if tile==scene.detail_root else tile.get_node_or_null("Nature")
		if view==null or not is_instance_valid(view.building_root) or view.tree_cell!=Vector2i(int(home.c),int(home.r)):continue
		for model:Node in view.building_root.get_children():
			if str(model.name).begins_with("Building_"):found[str(model.name)]=model.get_instance_id()
	return found

## A town keeps its houses and its streets when the camera leaves it, and a finished house
## does not build the others again.
func town(home:Dictionary)->void:
	var buildings:Array=home.economy.buildings
	var first:=buildings.size()
	var hall:=Vector2(buildings[0].x,buildings[0].z)
	for at:Vector2 in [Vector2(22,0),Vector2(-22,4),Vector2(4,-24)]:
		buildings.append({"type":"house","x":hall.x+at.x,"z":hall.y+at.y,"hp":100.,"ready":true,"buildingRotationV228":0.})
	buildings[first+2].ready=false;buildings[first+2].progress=1.
	scene.selected=Vector2i(int(home.c),int(home.r));scene.open_selected_tile()
	await neighbours_ready()
	var view:Node=scene.detail_root;var age:int=scene.DetailView.Period.campaign_age(scene.game,0)
	var before:=houses()
	check(before.size()>=3,"The town has no houses: "+str(before))
	check(not view.refresh_buildings(home,age),"Unchanged houses were built again")
	buildings[first+2].ready=true
	check(view.refresh_buildings(home,age),"A finished house must be shown")
	await frames(2)
	var after:=houses()
	for i in 2:
		var name_:="Building_%d"%(first+i)
		check(before.get(name_,0)==after.get(name_,1),"%s was built again because another house was finished"%name_)
	check(before.get("Building_%d"%(first+2),0)!=after.get("Building_%d"%(first+2),0),"The finished house still looks unfinished")
	var side:=Vector2i.RIGHT if scene.tile_known(scene.selected+Vector2i.RIGHT) else Vector2i.LEFT
	scene.camera_target=Vector3(124.*side.x,0,0);scene.follow_detail_camera()
	check(scene.detail_root!=view,"The camera did not leave the town")
	# The step that every town in sight takes several times a second.
	var none:Array[Vector2]=[]
	for i in 3:scene.show_town_step(home,true,none);await frames(2)
	check(houses()==after,"The town was built again when the camera left it")
	check(view.has_node("DetailTrails"),"The streets of the town are gone")
	await neighbours_ready()
	scene.toggle_detail();await frames(3)

func run()->void:
	shaders()
	scene=load("res://main.tscn").instantiate();root.add_child(scene)
	await process_frame
	scene.autosave_suspended=true
	scene.pending_world_type="inland";scene.begin_world_generation(4242)
	while scene.generation_thread!=null:await process_frame
	scene.game_hud.game_menu.close_menu()
	scene.game.time=121.;scene.end_migration()
	if not scene.city_created:scene.found_suggested_migration_city()
	scene.reveal_all=true;scene.simulation_paused=true
	# A tile with land on both sides, away from the town.
	var home:Dictionary=scene.game.cities[0];var start:=Vector2i(-1,-1)
	for r in range(3,scene.Grid.ROWS-3):
		for c in range(3,scene.Grid.COLS-4):
			var ok:=true
			for d in range(-1,3):
				if not scene.grid[r*scene.Grid.COLS+c+d].land:ok=false
			if ok and start.x<0 and absi(c-int(home.c))>4:start=Vector2i(c,r)
	check(start.x>=0,"The test world has open land")
	scene.selected=start;scene.open_selected_tile()
	check(scene.detail_mode and scene.detail_inspection,"The tile did not open")
	await neighbours_ready()
	var next:=start+Vector2i.RIGHT
	var around:Node=scene.detail_root.get_node("NeighborTiles")
	var old_view:Node=scene.detail_root;var ahead:Node=around.tile_at(next).get_node("Nature")
	scene.zoom=24.;scene.camera_target=Vector3(109.,0,4.);scene.update_camera()
	await frames(400)
	var meadow:Node=scene.near_meadow
	check(is_instance_valid(meadow) and meadow.cells.size()>40,"No grass around the camera")
	var both:=[0,0]
	for key:Vector2i in meadow.cells:
		for side in 2:
			if meadow.tile_of(key,meadow.CELL)==[start,next][side] and not meadow.cells[key].is_empty():both[side]+=1
	check(both[0]>8 and both[1]>8,"Grass must grow on both sides of a border: "+str(both))
	check(is_equal_approx(ahead.ground_cover.fraction,1.),"The plants of the next tile must be ready before the camera arrives")
	# A camera that rests on the border does not switch the tiles.
	for x in [112.,113.5,111.8,116.,112.4,120.]:
		scene.camera_target.x=x;scene.follow_detail_camera()
		check(scene.detail_root==old_view,"The border switches back and forth at %.1f m"%x)
	var sky_before:Dictionary=scene.weather_in_view(start)
	var tufts:={}
	for key:Vector2i in meadow.cells:
		for node:Node3D in meadow.cells[key]:tufts[node]=node.global_position
	scene.camera_target.x=123.
	var weather_edge:Dictionary=scene.weather_in_view(start)
	scene.follow_detail_camera()
	check(scene.detail_root==ahead and scene.selected==next,"The next tile must take over with the scene it already had")
	check(is_equal_approx(scene.camera_target.x,123.-TILE.x),"The camera jumped")
	var behind:Node=scene.detail_root.get_node("NeighborTiles").tile_at(start)
	check(behind!=null and behind.get_node_or_null("Nature")==old_view,"The tile left behind was rebuilt")
	check(scene.scene_origin==Vector2(TILE.x,0),"Patterns on the ground moved with the scene: "+str(scene.scene_origin))
	check(scene.near_meadow==meadow,"The grass was planted again")
	var stayed:=0;var lost:=0
	for node:Variant in tufts:
		if not is_instance_valid(node) or node.is_queued_for_deletion():lost+=1;continue
		stayed+=int((node.global_position+Vector3(TILE.x,0,0)).distance_to(tufts[node])<.01)
	check(lost==0 and stayed==tufts.size(),"Grass moved or vanished: %d of %d stand, %d gone"%[stayed,tufts.size(),lost])
	var weather_after:Dictionary=scene.weather_in_view(next)
	for key in scene.WEATHER_LOOK:
		check(absf(float(weather_edge[key])-float(weather_after[key]))<.02,"%s jumps at the border: %.3f to %.3f"%[key,weather_edge[key],weather_after[key]])
	check(not sky_before.is_empty(),"No weather")
	# Back over the border a little: still the new tile.
	scene.camera_target.x=-115.;scene.follow_detail_camera()
	check(scene.detail_root==ahead,"The camera must not fall back at once")
	await neighbours_ready()
	# A bridge far away leaves this land alone; one nearby rebuilds only what it touches.
	var kept:Dictionary={}
	for tile:Node in scene.detail_root.get_node("NeighborTiles").get_children():
		if tile.has_node("Nature"):kept[tile.get_meta("coords")]=tile.get_node("Nature")
	scene.note_crossing(start+Vector2i(0,12 if start.y<30 else -12))
	scene.game.crossingRevision=int(scene.game.get("crossingRevision",0))+1
	scene.refresh_after_bridge("",false)
	check(scene.detail_root==ahead,"A bridge far away reopened the map")
	scene.camera_target.x=-124.;scene.follow_detail_camera()
	check(scene.detail_root==old_view,"The tile behind must take over again as it was")
	var same:=0;var shared:=0
	for tile:Node in scene.detail_root.get_node("NeighborTiles").get_children():
		var at:Vector2i=tile.get_meta("coords")
		if at==next or not kept.has(at):continue
		shared+=1;same+=int(tile.get_node_or_null("Nature")==kept[at])
	check(shared>=2 and same==shared,"Tiles in sight were rebuilt after a distant bridge: %d of %d kept"%[same,shared])
	scene.toggle_detail();await frames(3)
	await town(own_town())
	check(not is_instance_valid(scene.near_meadow) and scene.scene_origin==Vector2.ZERO,"The grass outlives the detail map")
	print("TILE_CROSSING tufts=%d failures=%d"%[tufts.size(),failures])
	scene.queue_free();await frames(2)
	quit(1 if failures>0 else 0)
