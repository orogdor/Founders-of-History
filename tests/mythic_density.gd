extends SceneTree
# New-game generation through the ordinary entry point, plus save/cadence checks.
const Rules=preload("res://scripts/mythic_rules.gd")
const Water=preload("res://scripts/mythic_water.gd")
const Geo=preload("res://scripts/world_geography.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const SEED:=1598844 # Input "4242" after campaign seed hashing.
var failures:=0
func check(ok:bool,label:String)->void:
	if not ok:
		failures+=1
		push_error(label)
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var script:Script=load("res://scripts/main.gd")
	if script==null or not script.can_instantiate():
		push_error("Main scene failed to compile")
		quit(1)
		return
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene=scene
	await process_frame
	scene.pending_size=0
	scene.pending_teams=2
	scene.pending_world_type="inland"
	scene.begin_world_generation(SEED)
	while scene.generation_thread!=null or not scene.pending_load.is_empty():
		await process_frame
	if not scene.game.has("mythicWorld"):
		push_error("A new world did not initialize the mythic simulation")
		quit(1)
		return
	scene.set_process(false)
	var data:Dictionary=scene.game.mythicWorld
	var counts:Dictionary={}
	for i in data.sites.size():
		var a:Dictionary=data.sites[i]
		var kind:=str(a.kind)
		counts[kind]=int(counts.get(kind,0))+1
		var cell:Dictionary=scene.grid[int(a.r)*Grid.COLS+int(a.c)]
		check(cell.get("land",false) and Geo.traversable(cell),"Habitat must be traversable dry land")
		for start:Dictionary in scene.starts:
			check(Rules.distance(a,start)>=5.,"Keep startup exclusion")
		for j in i:
			check(Rules.distance(a,data.sites[j])>=2.5,"Sites must not overlap")
		if Water.tribe(kind):check(not cell.get("river",false) and not Water.bank(scene.grid,Rules.tile(a)).is_empty(),"Tribes need a fresh-water bank")
	for start:Dictionary in scene.starts:
		var raid_range:=Rules.GOBLIN_FRONTIER_RANGE
		var adjacent:Array=data.sites.filter(func(site):return site.kind=="goblin" and site.get("frontierRoutesV1",false) and Rules.distance(site,start)<=raid_range)
		var routed:=adjacent.any(func(site):
			var path:=Rules.route(scene.grid,site,start)
			return not path.is_empty() and path.size()<=Rules.GOBLIN_FRONTIER_ROUTE)
		if not routed:
			var occupied:Array=scene.game.get("landmarks",[])+scene.game.get("fantasySites",[])+data.sites
			var reachable_bank:bool=scene.grid.any(func(cell):
				var d:=Rules.distance(cell,start)
				if d<5. or d>raid_range or cell.get("river",false) or not Geo.traversable(cell):return false
				if scene.starts.any(func(other):return Rules.distance(cell,other)<5.):return false
				if occupied.any(func(other):return Rules.distance(cell,other)<2.5):return false
				if Water.bank(scene.grid,Rules.tile(cell)).is_empty():return false
				var path:=Rules.route(scene.grid,cell,start)
				return not path.is_empty() and path.size()<=Rules.GOBLIN_FRONTIER_ROUTE)
			check(not reachable_bank,"Reachable frontier bank should be used before global fallback")
		print("MYTHIC_FRONTIER_START ",Rules.tile(start)," reachable=",routed," distances=",adjacent.map(func(site):return Rules.distance(site,start)))
	check(int(counts.get("goblin",0))>4 and int(counts.get("orc",0))>3 and data.sites.size()>26,"Change must increase both tribes and total sites on seed 4242")
	check(Rules.expedition_interval(data,"goblin")==270. and Rules.expedition_interval({},"goblin")==360.,"New maps shorten goblin cadence only")
	check(Rules.expedition_interval(data,"dragon")==600.,"Keep dragon retaliation cadence")
	var legacy:Dictionary=scene.game.duplicate(true)
	legacy.mythicWorld.erase("frontierVersion")
	legacy.mythicWorld.sites=legacy.mythicWorld.sites.slice(0,7)
	var ids:Array=legacy.mythicWorld.sites.map(func(site):return site.id)
	Rules.ensure(legacy,scene.grid,scene.starts)
	check(not legacy.mythicWorld.has("frontierVersion") and legacy.mythicWorld.sites.map(func(site):return site.id)==ids,"Existing worlds must not be repopulated or silently switch cadence")
	var raid_data:Dictionary={"frontierVersion":1,"raids":[{"kind":"goblin","target":8,"phase":"outbound"}]}
	check(Rules.goblin_frontier_busy(raid_data,8) and not Rules.goblin_frontier_busy(raid_data,9),"Only one incoming goblin expedition may target a city")
	raid_data.raids[0].phase="returning"
	check(not Rules.goblin_frontier_busy(raid_data,8),"A completed strike must release the city target")
	# Isolate one real goblin template and one player city at walking
	# distance for the cadence comparison; the real generation is above.
	scene.game.time=121.
	scene.end_migration()
	check(scene.game.cities.all(func(city):return city.team!=0),"Research only unlocks founding")
	scene.found_suggested_migration_city()
	var player_cities:Array=scene.game.cities.filter(func(city):return city.team==0)
	check(not player_cities.is_empty(),"Initial player town founded normally")
	if not player_cities.is_empty():
		var fixture:Dictionary=scene.game.duplicate(true)
		var goblin:Dictionary=data.sites.filter(func(site):return site.kind=="goblin")[0].duplicate(true)
		var town:Dictionary=player_cities[0].duplicate(true)
		var bank:=Rules.tile(goblin)
		var neighbor:=bank
		for delta:Vector2i in Water.STEPS:
			var cell:=Water.at(scene.grid,bank+delta)
			if not cell.is_empty() and Geo.traversable(cell):
				neighbor=bank+delta
				break
		check(neighbor!=bank,"The focused dispatch fixture needs a walkable route")
		town.c=neighbor.x;town.r=neighbor.y;town.districts={}
		fixture.cities=[town]
		fixture.mythicWorld.sites=[goblin]
		goblin.clock=0.
		fixture.peaceUntilV276=1200.
		Rules.step(fixture,scene.grid,300.,1198.)
		check(fixture.mythicWorld.raids.is_empty(),"The peace window still prevents an early expedition")
		var old:Dictionary=fixture.duplicate(true)
		old.mythicWorld.erase("frontierVersion")
		Rules.step(fixture,scene.grid,270.,3900.)
		Rules.step(old,scene.grid,270.,3900.)
		check(fixture.mythicWorld.raids.size()==1 and int(fixture.mythicWorld.raids[0].target)==int(town.id),"A new-world goblin can dispatch toward the player at 270s")
		check(old.mythicWorld.raids.is_empty(),"The same old-world trial must not dispatch at 270s")

	print("MYTHIC_DENSITY sites=",data.sites.size()," counts=",JSON.stringify(counts)," failures=",failures)
	quit(0 if failures==0 else 1)
