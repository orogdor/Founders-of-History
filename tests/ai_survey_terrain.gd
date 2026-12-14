extends SceneTree

const Host = preload("res://scripts/main.gd")
const Grid = preload("res://scripts/campaign_grid.gd")
const Height = preload("res://scripts/world_terrain.gd")

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var original:=Vector2i(Grid.COLS,Grid.ROWS)
	Grid.set_size(Vector2i(6,6))
	var host:=Host.new()
	host.game={"seed":42,"terrainRevision":0,"crossingRevision":0,"cities":[]}
	for r in 6:
		for c in 6:
			var h:=float(2+c+2*r)
			host.grid.append({"c":c,"r":r,"h":h,"land":true,"mountain":h>10.})
	host.world_height_samples=Height.samples(host.grid)
	var target:=Vector2i(2,2)
	host.prime_ai_survey_terrain() # establish the single active terrain epoch
	host.ai_survey_surface_queue.append(target)
	for _i in 2048:
		host.prime_ai_survey_terrain()
		if host.detail_visual_cache.has(Host.detail_surface_key(2,2,host.game)):break
	var retained: Dictionary=host.detail_visual_cache.get(Host.detail_surface_key(2,2,host.game),{})
	var reference:=Host.sample_detail_visual(host.grid,host.world_height_samples,2,2,42,host.world_river_graph,host.cliff_ground)
	var equal:bool=retained==reference
	host.ai_survey_surface={"at":Vector2i(-200,-200)}
	host.ai_survey_surface_queue.append(Vector2i(3,3))
	host.ai_survey_surface_seen[Vector2i(3,3)]=true
	host.game.terrainRevision=1
	host.prime_ai_survey_terrain()
	var cancelled:bool=host.ai_survey_surface.is_empty() and host.ai_survey_surface_queue.is_empty() and host.ai_survey_surface_seen.is_empty()
	host.detail_visual_cache.clear()
	for i in 80:host.detail_visual_cache[str(i)]={}
	host.ai_survey_surface_queue.append(target)
	host.prime_ai_survey_terrain()
	var reserved:bool=host.detail_visual_cache.size()==80 and host.ai_survey_surface.is_empty() and host.ai_survey_surface_queue==[target]
	print("AI_SURVEY_TERRAIN equal=",equal," cancelled=",cancelled," reserve=",reserved)
	host.fantasy_sites.free()
	host.mythic_world.free()
	host.free()
	Grid.set_size(original)
	quit(0 if equal and cancelled and reserved else 1)
