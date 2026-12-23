extends SceneTree
## Painted ground and open-country planting of the campaign map: every tile wears a full
## coat of paint, trees stand on dry land clear of towns and roads, the game is untouched.
const Grid:=preload("res://scripts/campaign_grid.gd")
const Terrain:=preload("res://scripts/world_terrain.gd")
const Ground:=preload("res://scripts/atlas_ground.gd")
var failures:=0

func check(value: bool,label: String) -> void:
	if not value:failures+=1;push_error(label)

func _initialize() -> void:run.call_deferred()

func run() -> void:
	check(Ground.SWATCHES.get_layers()==8,"Eight swatches")
	for kind:String in Ground.WEAR:
		var sum:=0.0
		for share:float in Ground.WEAR[kind].values():sum+=share
		check(is_equal_approx(sum,1.0),"Shares of "+kind)
	var main:Node=load("res://main.tscn").instantiate();root.add_child(main);current_scene=main
	for frame in 4:await process_frame
	main.set("autosave_suspended",true)
	var menu=main.game_hud.game_menu
	menu.open_menu();menu.seed.text="3141";menu.size_choice.select(0);menu.start_new()
	var deadline:=Time.get_ticks_msec()+200000
	while (main.generation_thread!=null or not main.pending_load.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	main.set_process(false);menu.close_menu();main.reveal_all=true
	var pictures:=Ground.weights(main)
	for r in Grid.ROWS:
		for c in Grid.COLS:
			var a:=pictures[0].get_pixel(c,r);var b:=pictures[1].get_pixel(c,r)
			check(absf(a.r+a.g+a.b+a.a+b.r+b.g+b.b+b.a-1.0)<.02,"Full coat on %d:%d"%[c,r])
	var nature:Node=main.world_vegetation;nature.set_process(false);nature.seed_value=int(main.game.seed);nature.ensure_towns()
	var before:=hash(main.game);var trees:=0;var open:=0;var wooded:=0;var wet:=0;var built:=0;var snow:=0
	for r in Grid.ROWS:
		for c in Grid.COLS:
			var index:=r*Grid.COLS+c
			if not main.grid[index].land:continue
			var biome:String=str(main.visual_biome(index)).trim_prefix("coastal_")
			if not nature.GROVES.has(biome):continue
			var sets:={"shrub":[]}
			for kind in nature.TREE_KINDS:
				for variant in 5:sets["%s:%d"%[kind,variant]]=[]
			nature.add_groves(sets,biome,c,r,index,[])
			if main.grid[index].get("river",false):nature.add_riverside(sets,biome,c,r,index,[])
			var here:=0
			for kind:String in sets:
				for item:Dictionary in sets[kind]:
					var at:Vector3=item.transform.origin
					if ":" in kind:
						here+=1;wet+=int(at.y<=Terrain.OCEAN_Y);built+=int(nature.near_town(Vector2(at.x/.04+Grid.WORLD_CENTER_X,at.z/.04+Grid.WORLD_CENTER_Z)))
					snow+=int(at.y>2.35)
			trees+=here;open+=1;wooded+=int(here>0)
	check(wet==0,"No tree stands in the sea");check(built==0,"No tree stands in a town");check(snow==0,"No plant stands on the snow")
	check(wooded>open*.35,"Open country is not empty: %d of %d tiles"%[wooded,open])
	check(trees<open*45,"Open country stays open: %d trees"%trees)
	check(hash(main.game)==before,"The planting leaves the game alone")
	print("ATLAS_GROUND tiles=%d wooded=%d trees=%d failures=%d"%[open,wooded,trees,failures])
	quit(1 if failures else 0)
