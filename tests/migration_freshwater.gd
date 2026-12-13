extends SceneTree
const Settlement=preload("res://scripts/settlement_rules.gd")
const Water=preload("res://scripts/mythic_water.gd")
const Landscape=preload("res://scripts/migration_landscape.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var band:Dictionary={"team":0,"c":10,"r":10}
	var state:Dictionary={"cities":[]}
	var cell_at:=func(c:int,r:int)->Variant:
		var spring:=c==13 and r==10
		var salty:=c==10 and r==11
		if mini(c,r)<0:return null
		return {"c":c,"r":r,"land":not salty,"mountain":false,"coast":salty,"spring":spring,"deposits":{"wood":c==10 and r==10,"stone":true,"grain":true}}
	var water_at:=func(c:int,r:int)->Dictionary:return {"kind":"spring","walk":0} if c==13 and r==10 else {}
	var choices:=Settlement.site_suggestions(state,band,cell_at,Callable(),Callable(),water_at)
	if choices.is_empty() or int(choices[0].c)!=13 or not choices[0].water:
		push_error("Freshwater should outrank material-only sites for the first hall");quit(1);return
	var fallback:=Settlement.site_suggestions(state,band,cell_at,Callable(),Callable(),func(_c,_r):return {})
	if fallback.is_empty() or fallback[0].water:
		push_error("A dry map still offers a legal fallback, not salt water");quit(1);return
	var unreachable:=Settlement.site_suggestions(state,band,cell_at,Callable(),func(cell):return int(cell.c)<=11,water_at)
	if unreachable.is_empty() or unreachable.any(func(site):return int(site.c)>11):
		push_error("Freshwater preference cannot bypass ground reachability");quit(1);return
	if Water.source_kind({"land":false,"coast":true})!="" or Water.source_kind({"land":true,"spring":true})!="spring":
		push_error("Sea is not freshwater; land springs are");quit(1);return
	Grid.set_size(Vector2i(16,12))
	var geography:Array=[]
	for y:int in Grid.ROWS:
		for x:int in Grid.COLS:
			var woods:=x>=4 and x<=6 and y>=4 and y<=6
			geography.append({"c":x,"r":y,"land":true,"mountain":false,"biome":"forest" if woods else "plains","river":x==10,"riverFlow":100. if x==10 and y>=8 else 1. if x==10 else 0.})
	var landscape:=Landscape.prepare(geography)
	if Landscape.at(geography,landscape,Vector2i(3,5),{"kind":"spring"})!="forest_edge" or Landscape.at(geography,landscape,Vector2i(5,5),{"kind":"spring"})=="forest_edge":
		push_error("A significant woodland edge, not its dense interior, is preferred");quit(1);return
	if Landscape.at(geography,landscape,Vector2i(9,8),{"kind":"river","c":10,"r":8})!="major_river":
		push_error("High-discharge rivers earn the large-river preference");quit(1);return
	print("MIGRATION_FRESHWATER 6 checks, 0 failures")
	quit()
