extends SceneTree
# "4242" (small, inland, one opponent) has a flat 4.75 plateau around
# the first town. Rivers were flagged in the economy but missing in detail.
const Legacy=preload("res://scripts/legacy_world.gd")
const Setup=preload("res://scripts/match_setup.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Coastal=preload("res://scripts/coastal_starts.gd")
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var dim:Vector2i=Setup.SIZES[0]
	Grid.set_size(dim)
	for value in [1598844,927,1234]:
		var data:Dictionary=Legacy.new(value).generate()
		Setup.resize_world(data,dim)
		var starts:=Coastal.choose(dim.x,dim.y,data.heights,data.starts,28.*dim.x/Grid.BASE_COLS,2)
		if starts.size()!=2:starts=Coastal.choose(dim.x,dim.y,data.heights,data.starts,14.*dim.x/Grid.BASE_COLS,2)
		var heights:=Legacy.plateau(data.heights,starts)
		var legacy:=[]
		for i in heights.size():
			var h:float=heights[i]
			legacy.append({"c":i%dim.x,"r":floori(float(i)/dim.x),"h":h,"land":h>=1.,"mountain":h>30.})
		var updated:=legacy.duplicate(true)
		var replay:=legacy.duplicate(true)
		Legacy.legacy_rivers(legacy,value,starts)
		Legacy.legacy_rivers(updated,value,starts,true)
		Legacy.legacy_rivers(replay,value,starts,true)
		check(replay==updated,"Regeneration changed the river course")
		var prior:=0
		var added:=0
		var untouched:=true
		var level:=true
		var cycle:=false
		for i in updated.size():
			var cell:Dictionary=updated[i]
			var old:Dictionary=legacy[i]
			if old.has("riverTo"):
				prior+=1
				untouched=untouched and old.riverTo==cell.get("riverTo")
			elif cell.has("riverTo"):
				added+=1
				var next:Dictionary=updated[int(cell.riverTo.r)*dim.x+int(cell.riverTo.c)]
				level=level and cell.h==next.h and old.get("river",false) and next.get("river",false)
				var at:=cell
				var seen:={}
				while at.has("riverTo"):
					var idx:=int(at.r)*dim.x+int(at.c)
					if seen.has(idx):
						cycle=true
						break
					seen[idx]=true
					at=updated[int(at.riverTo.r)*dim.x+int(at.riverTo.c)]
			var without:=cell.duplicate()
			without.erase("riverTo")
			var before:=old.duplicate()
			before.erase("riverTo")
			untouched=untouched and without==before
		check(untouched,"Existing reaches, land, river flags, crossings and start clearings must not change")
		check(level and not cycle,"New links must be on traced level reaches and cannot loop")
		if value==1598844:check(prior==22 and added>0,"Old saves keep 22 links; new worlds restore missing banks")
		print("INLAND_LINKS ",value," old=",prior," added=",added)
	if "--campaign" in OS.get_cmdline_user_args():await campaign()
	print("INLAND_FISHING ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)

func campaign()->void:
	var host:Node=load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene=host
	await process_frame
	host.autosave_suspended=true
	var menu:Node=host.game_hud.game_menu
	menu.open_menu()
	menu.seed.text="4242"
	menu.size_choice.select(0)
	menu.opponents.select(0)
	for i in menu.world_type.item_count:
		if menu.world_type.get_item_metadata(i)=="inland":
			menu.world_type.select(i)
			break
	menu.difficulty.select(1)
	menu.start_new()
	while host.generation_thread!=null:await process_frame
	menu.close_menu()
	host.set_process(false)
	host.paused=false
	for i in 490:
		if float(host.game.time)>=121.:break
		host._process(.25)
	check(host.game.get("levelRiverLinksV1",false) and host.city_created,"Inland migration failed or regenerated an old map")
	if not host.city_created:return
	var city:Dictionary=host.game.cities[host.active_city_index]
	host.selected=Vector2i(city.c,city.r)
	check(host.selected==Vector2i(41,23),"Map fixture changed; inspect the new river before changing coordinates")
	if host.selected!=Vector2i(41,23):return
	var stock:Dictionary=city.economy.realms[0].resources
	if not host.game.research[0].known.has("fishing"):host.game.research[0].known.append("fishing")
	stock.wood=50.
	host.open_selected_tile()
	for i in host.build_select.item_count:
		if host.build_select.get_item_metadata(i)=="fisher":
			host.build_select.select(i)
			break
	check(host.build_select.get_item_metadata(host.build_select.selected)=="fisher","The fishing hut should be selectable")
	if host.build_select.get_item_metadata(host.build_select.selected)!="fisher":return
	var buildings:Array=city.economy.buildings
	var count:=0
	for site:Vector2 in [Vector2(13,-92),Vector2(21,-80)]:
		var bank:Dictionary=host.ensure_city_runtime(city).river.nearest(site.x,site.y)
		check(not bank.is_empty() and (bank.distance-bank.width)*4.2<=32.,"Missing river geometry, not just a map icon")
		var hit:Dictionary=host.building_site_check(city,"fisher",site,{},"",true)
		check(not hit.has("error"),"Dry, accessible riverbank rejected: "+str(hit.get("error","")))
		if hit.has("error"):return
		host.build_position=site
		host.place_city_building()
		count+=1
		check(buildings.filter(func(b):return b.type=="fisher").size()==count and stock.wood==50.-25.*count,"Each of two nearby huts must be ordered and paid for exactly once")
		var repeat:Dictionary=host.building_site_check(city,"fisher",site,{},"",true)
		check(repeat.has("error"),"Overlapping the previous hut must remain forbidden")
