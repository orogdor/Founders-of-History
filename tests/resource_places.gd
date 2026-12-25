extends SceneTree
## Large resource places: one layout for both maps, clear of water, roads and towns,
## and no trace of them in the game itself.
const Grid:=preload("res://scripts/campaign_grid.gd")
const Terrain:=preload("res://scripts/world_terrain.gd")
const Grounds:=preload("res://scripts/resource_grounds.gd")
const Art:=preload("res://scripts/resource_art.gd")
const Plantation:=preload("res://scripts/plantation.gd")
const View:=preload("res://scripts/resource_ground_view.gd")
var failures:=0

func check(value: bool,label: String) -> void:
	if not value:failures+=1;push_error(label)

func _initialize() -> void:run.call_deferred()

func run() -> void:
	for kind:String in Art.MINERALS:
		for part in ["_wild","_cut"]:check(Art.mesh(kind+part,0,true,true).get_surface_count()==1,"Mesh "+kind+part)
		for age in 5:check(Art.mesh("%s_works_%d"%[kind,age],0,false,false).get_surface_count()==1,"Works "+kind)
	for kind:String in Art.PLANTS:
		check(Grounds.SPACING.has(kind) and Grounds.SOIL.has(kind) and Grounds.NAMES.has(kind),"Table row for "+kind)
		for far:bool in [false,true]:
			if Plantation.has(kind,far):
				var plant:=Plantation.mesh(kind,1,far);var high:=plant.get_aabb().end.y
				check(plant.get_surface_count()>=1 and high>.5 and high<9.,"%s stands %.2f m"%[kind,high])
				var tris:=0
				for surface in plant.get_surface_count():tris+=plant.surface_get_array_index_len(surface)/3
				check(tris<=(420 if far else 2700),"%s has %d triangles"%[kind,tris])
		check(Plantation.has(kind,false),"No plant for a walker: "+kind)
		check(Art.mesh(kind,1,false,false).surface_get_array_len(0)>Art.mesh(kind,1,true,false).surface_get_array_len(0)*.99,"The far plant is not heavier: "+kind)
	check(Art.rise("ore",0,false,0,0)>.2 and Art.rise("ore",0,false,1.2,0)==0.0,"A hill rises in its middle only")
	var main:Node=load("res://main.tscn").instantiate();root.add_child(main);current_scene=main
	for frame in 4:await process_frame
	main.set("autosave_suspended",true)
	var menu=main.game_hud.game_menu
	menu.open_menu();menu.seed.text="3141";menu.size_choice.select(0);menu.start_new()
	var deadline:=Time.get_ticks_msec()+200000
	while (main.generation_thread!=null or not main.pending_load.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	main.set_process(false);menu.close_menu()
	var nature:Node=main.world_vegetation;nature.set_process(false);nature.grounds.host=main
	main.reveal_all=true
	for r in Grid.ROWS:
		for c in Grid.COLS:
			if main.grid[r*Grid.COLS+c].land:main.city_cell_data({"c":c,"r":r})
	var before:=hash(main.game);var deposits:=hash(main.grid.map(func(cell):return cell.get("deposits",{})))
	var land:=0;var found:=[];var kinds:={}
	for r in Grid.ROWS:
		for c in Grid.COLS:
			if not main.grid[r*Grid.COLS+c].land:continue
			land+=1
			for place:Dictionary in nature.grounds.for_tile(c,r):
				found.append(place);kinds[place.kind]=true
				check(main.grid[r*Grid.COLS+c].deposits.get(place.good,false),"%s stands on a tile that has it"%place.kind)
				for i in 8:
					var p:Vector2=place.at+Vector2.from_angle(TAU*i/8.0)*place.radius*.6
					check(Terrain.mesh_elevation(main.world_mesh_samples,p.x,p.y)>Terrain.OCEAN_Y,"Dry ground at %d,%d"%[c,r])
	check(found.size()>land/40 and found.size()<land/6,"Landmarks stay special: %d of %d tiles"%[found.size(),land])
	check(kinds.size()>=12,"Many kinds: %d"%kinds.size())
	for i in found.size():
		for j in range(i+1,mini(i+60,found.size())):
			check(found[i].at.distance_to(found[j].at)>(found[i].radius+found[j].radius)*.6,"Landmarks keep apart")
	check(before==hash(main.game) and deposits==hash(main.grid.map(func(cell):return cell.get("deposits",{}))),"The layout changes nothing in the game")
	# The same place seen from two neighbouring tiles is one place.
	var shared:=0
	for place:Dictionary in found:
		for step in [Vector2i.RIGHT,Vector2i.DOWN]:
			var other:Vector2i=place.tile+step
			if other.x>=Grid.COLS or other.y>=Grid.ROWS:continue
			for seen:Dictionary in nature.grounds.over(other):
				if seen.tile==place.tile and seen.good==place.good:shared+=1;check(seen.at==place.at,"Neighbours agree")
	check(shared>0,"Some landmarks cross a tile line")
	# Detail map: people and trees stand on the hill.
	for place:Dictionary in found:
		if place.good!="ore" or place.size<2:continue
		var tile:Vector2i=place.tile
		var heights:Array=main.DetailTerrainScript.tile_heights(main.grid,tile.x,tile.y)
		var view:=View.new();root.add_child(view);view.setup(main,tile,heights,main.detail_visual_for(tile.x,tile.y))
		var at:Vector2=(place.at-Grid.center(tile.x,tile.y))*Grounds.XZ
		check(view.lift(at.x,at.y)>1.0,"The hill lifts what stands on it")
		check(view.find_child("MineralHill",true,false)!=null,"The hill is drawn in the detail map")
		view.queue_free();break
	print("RESOURCE_PLACES places=%d of %d land tiles, kinds=%d, across tiles=%d, failures=%d"%[found.size(),land,kinds.size(),shared,failures])
	quit(1 if failures>0 else 0)
