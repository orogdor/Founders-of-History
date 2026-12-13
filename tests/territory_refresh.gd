extends SceneTree
# Test only the territory pass, not map generation or the renderer.
var errors:=0
func check(ok:bool,why:String)->void:
	if not ok:
		errors+=1
		push_error(why)
func sample(id:int,c:int,pop:int)->Dictionary:
	return {"id":id,"team":1,"c":c,"r":15,"districts":{},"economy":{"realms":[{},{"pop":pop}]}}
func _initialize()->void:
	var host=load("res://scripts/main.gd").new()
	var grid=load("res://scripts/campaign_grid.gd")
	grid.set_size(Vector2i(68,40))
	host.grid.resize(grid.COLS*grid.ROWS)
	host.grid.fill({"land":true,"deposits":{"clay":true}})
	var a:=sample(2,27,37);var b:=sample(1,38,42)
	host.game={"seed":4242,"cities":[a,b],"explored":[{},{}],"landmarks":[]}
	host.refresh_city_territory()
	var samples:Array=[]
	var same:=0
	for i in 8:
		var old:Dictionary=host.territory_allocation
		a.economy.realms[1].pop=38+(i%3)
		var t:=Time.get_ticks_usec()
		host.refresh_city_territory()
		samples.append(Time.get_ticks_usec()-t)
		if is_same(old,host.territory_allocation):same+=1
	print("COUNTY_REFRESH reuse=",same,"/8 us=",samples)
	check(same==8,"No effective boundary change on ordinary growth")
	var before:Dictionary=host.territory_allocation
	a.economy.realms[1].pop=43
	host.refresh_city_territory()
	check(not is_same(before,host.territory_allocation),"Overtake changes claim priority")
	before=host.territory_allocation
	a.economy.realms[1].pop=42
	host.refresh_city_territory()
	check(not is_same(before,host.territory_allocation),"Tie reverts to lower city id")
	before=host.territory_allocation
	b.districts["37:16"]={"economy":{"buildings":[{"hp":100}]}}
	host.refresh_city_territory()
	check(not is_same(before,host.territory_allocation),"A new active district invalidates allocation")
	before=host.territory_allocation
	b.team=2
	b.economy.realms.append({"pop":42})
	host.game.explored.append({})
	host.refresh_city_territory()
	check(not is_same(before,host.territory_allocation),"Ownership change invalidates allocation")
	before=host.territory_allocation
	host.game.terrainRevision=1
	host.refresh_city_territory()
	check(not is_same(before,host.territory_allocation),"Terrain change invalidates allocation")
	before=host.territory_allocation
	var c:=sample(3,60,8)
	host.game.cities.append(c)
	host.refresh_city_territory()
	check(not is_same(before,host.territory_allocation),"New city invalidates allocation")
	before=host.territory_allocation
	c.economy.realms[1].pop=9
	host.refresh_city_territory()
	check(not is_same(before,host.territory_allocation) and c.radius==3,"Growing city radius invalidates allocation")
	# Disjoint map districts cannot hold a parcel wholly inside the old centre.
	var centre:={"inner":PackedVector2Array([Vector2(-45,-45),Vector2(45,-45),Vector2(45,45),Vector2(-45,45)]),"core_counts":{}}
	check(host.outside_required_core(centre,"market",Vector2i.RIGHT),"Skip a district outside the core")
	check(host.outside_required_core(centre,"study",Vector2i.LEFT),"First study belongs inside")
	check(not host.outside_required_core(centre,"farm",Vector2i.RIGHT),"Rural sites remain eligible")
	check(not host.outside_required_core(centre,"market",Vector2i.ZERO),"Keep the home district")
	centre.core_counts.study=1
	check(not host.outside_required_core(centre,"study",Vector2i.LEFT),"Subsequent study may be outside")
	centre.inner=PackedVector2Array([Vector2(-40,-20),Vector2(175,-20),Vector2(175,30),Vector2(-40,30)])
	check(not host.outside_required_core(centre,"market",Vector2i.RIGHT),"Keep districts bisected by the wall")
	centre.inner=PackedVector2Array()
	check(not host.outside_required_core(centre,"market",Vector2i.DOWN),"No restriction in an open town")
	# The host is never added to a tree, so _exit_tree cannot own cleanup.
	host.fantasy_sites.free()
	host.mythic_world.free()
	host.free()
	print("COUNTY_ERRORS ",errors)
	quit(0 if not errors else 1)
