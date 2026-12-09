extends SceneTree
# A baseline save is opened by the candidate through the real menu methods.
const Grid=preload("res://scripts/campaign_grid.gd")
const Atlas=preload("res://scripts/fantasy_atlas.gd")
const Layout=preload("res://scripts/landform_layout.gd")
const Detail=preload("res://scripts/detail_terrain.gd")
const ID:="legacy-uduoru-test-cave"
const DETAIL_XZ:=Vector2(4.5,3.9)
var host:Node
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var argv:=OS.get_cmdline_user_args()
	if argv.size()>=3 and argv[1]=="legacy-load":
		argv=PackedStringArray([argv[1],argv[2],argv[0]])
	if argv.size()<2:quit(1);return
	host=load("res://main.tscn").instantiate()
	root.add_child(host);current_scene=host
	host.autosave_suspended=true
	host.set_process(false)
	var saved:=argv[1]
	if argv[0] in ["record","legacy-record"]:
		host.begin_world_generation(12345)
		while host.generation_thread!=null:await process_frame
		host.game.time=121.;host.end_migration();host.menu_open=false
		host.selected=Vector2i(89,140)
		host.game.explored[0]["89:140"]=true
		host.game.explored[0]["88:140"]=true
		host.game.explored[0]["90:140"]=true
		if argv[0]=="legacy-record":
			var start:=Atlas.tile(host.starts[0])
			var blocked:Dictionary={}
			for site:Dictionary in host.game.fantasySites:blocked[Atlas.tile(site)]=true
			var legacy:=Atlas.valley_spring(host,start,blocked)
			if legacy.is_empty():quit(5);return
			legacy.kind="cave";legacy.id=ID
			host.game.fantasySites.append(legacy)
			print("LEGACY_ORIGINAL ",legacy)
		if not host.save_partial(false,saved):quit(2);return
	else:
		host.load_partial(saved)
		while host.generation_thread!=null or not host.pending_load.is_empty():
			await process_frame
	if argv[0]=="legacy-load":
		await legacy_check(argv[2] if argv.size()>2 else "")
		return
	var f:Dictionary={}
	for row:Dictionary in host.world_vegetation.layout.local_features(host,89,140,true):
		if row.kind=="cascade":f=row
	if f.is_empty() or int(host.game.get("seed",-1))!=12345 or not host.game.explored[0].has("89:140"):
		printerr("UDUORU_SAVE_FAIL: loaded world lost its coordinate, waterfall, or discovery")
		quit(3)
		return
	var sites:=PackedStringArray()
	for site:Dictionary in host.game.mythicWorld.sites:
		sites.append("%s:%d:%d:%d" % [site.kind,site.id,site.c,site.r])
	sites.sort()
	var data:={"seed":host.game.seed,"cascade":[f.stream.x,f.stream.y],"visionPreserved":true,"tribes":Array(sites),"cities":host.game.cities.size()}
	print("UDUORU_SAVE ",JSON.stringify(data))
	quit()

func legacy_check(out:String)->void:
	var rows:Array=host.fantasy_sites.rows.filter(func(s):return s.id==ID)
	if rows.size()!=1 or rows[0].kind!="waterfall" or not rows[0].has("spring"):
		printerr("UDUORU_LEGACY_FAIL changed or duplicated the pre-grounded spring")
		quit(6)
		return
	var site:Dictionary=rows[0]
	var tile:=Atlas.tile(site)
	for r in range(tile.y-1,tile.y+2):
		for c in range(tile.x-1,tile.x+2):
			host.game.explored[0]["%d:%d"%[c,r]]=true
	host.game.visionRevision=int(host.game.get("visionRevision",0))+1
	host.refresh_fog()
	host.menu_open=false;host.graphics_daylight="day";host.graphics_shadows=false;host.update_daylight()
	host.game_hud.opening_guide.dismiss_panel()
	var bank:=Vector2(site.spring.x,site.spring.z)
	var world:=(bank-Vector2(Grid.WORLD_CENTER_X,Grid.WORLD_CENTER_Z))*.04
	host.camera_target=Vector3(world.x,0.,world.y);host.zoom=11.2;host.map_change_time=0.;host.update_camera()
	await screenshot(out,"legacy-atlas")
	host.selected=tile;host.open_selected_tile()
	if not host.detail_mode:quit(7);return
	var loc:=(bank-Grid.center(tile.x,tile.y))*DETAIL_XZ
	host.camera_target=Vector3(loc.x,0.,loc.y);host.zoom=95.;host.map_change_time=0.;host.update_camera()
	await screenshot(out,"legacy-detail")
	var atlas_bank:=Vector2(INF,INF)
	var detail_bank:=Vector2(INF,INF)
	var has_feeder:=false
	for root_node in get_nodes_in_group("fantasy_landmark_instances"):
		if root_node.get_meta("fantasy_id","")!=ID:continue
		for node in root_node.get_children():
			if not node is MeshInstance3D:continue
			if node.name=="ValleySpringHeadwater":
				has_feeder=node.mesh.get_surface_count()==2
			elif root_node.get_meta("overview",false):
				atlas_bank=Vector2(node.position.x,node.position.z)/.04+Vector2(Grid.WORLD_CENTER_X,Grid.WORLD_CENTER_Z)
			else:
				detail_bank=Vector2(node.position.x,node.position.z)/DETAIL_XZ+Grid.center(tile.x,tile.y)
	var origin_y:float=host.world_vegetation.stream_level(Vector2(site.level.x,site.level.z),site.level.width)+.12
	var frame:=Basis.from_scale(Vector3(4.5,3.8,3.9))*Basis(Vector3.UP,float(site.yaw)).scaled_local(Vector3(7.5,10.5,6.2))
	var shoulder:=frame*Vector3(.026,.973,-1.30)
	var high:float=host.detail_rendered_height(loc.x+shoulder.x,loc.y+shoulder.z)
	var lip:float=origin_y+shoulder.y
	var support_gap:=lip-high
	var offset_error:=maxf(atlas_bank.distance_to(bank),detail_bank.distance_to(bank))
	var stream:=Vector2(site.level.x,site.level.z)
	var at:Vector2i=Grid.cell_at(stream.x,stream.y)
	var p:Vector2=(stream-Grid.center(at.x,at.y))*DETAIL_XZ
	var heights:=Detail.tile_heights(host.grid,at.x,at.y)
	var nav:RefCounted=host.river_navigation_for(at.x,at.y,heights)
	var stream_cell:Dictionary=nav.nearest(p.x,p.y)
	var river_ok:bool=float(stream_cell.width)>.5 and float(stream_cell.distance)<float(stream_cell.width)
	var still_ordinary:bool=river_ok and not nav.passable(p.x,p.y)
	print("UDUORU_LEGACY ",JSON.stringify({"id":ID,"kind":site.kind,"tile":[tile.x+1,tile.y+1],
		"atlasDetailAnchorError":offset_error,"anchor":[bank.x,bank.y],"upperSupportGap":support_gap,
		"newFeederMesh":has_feeder,"ordinaryMainRiverPreserved":still_ordinary}))
	if offset_error>.005 or not has_feeder or not still_ordinary:quit(8);return
	quit()

func screenshot(out:String,label:String)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	DirAccess.make_dir_recursive_absolute(out)
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im!=null:im.save_png(out.path_join(label+".png"))
