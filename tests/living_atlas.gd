extends SceneTree
# godot --headless -s tests/living_atlas.gd
const Atlas=preload("res://scripts/living_atlas.gd")
const Forms=preload("res://scripts/atlas_forms.gd")
const Fauna=preload("res://scripts/atlas_fauna.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Batch=preload("res://scripts/production_batch.gd")
const Herds=preload("res://scripts/game_population.gd")
const Mines=preload("res://scripts/mineral_sites.gd")
const Naval=preload("res://scripts/naval_rules.gd")
const Forest=preload("res://scripts/forestry.gd")
var checks:=0
var failed:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL ",what)

func make_map()->Dictionary:
	var data:={"seed":4651,"grid":[],"lat":[],"heat":[],"moisture":[]}
	for i in Grid.COLS*Grid.ROWS:
		var c:=i%Grid.COLS;var r:=floori(float(i)/Grid.COLS)
		var h:= -4. if c<4 else 6.
		if c==10 and r==13:h=41.
		if c==9 and r in [9,11]:h=27.
		if c==9 and r==10:h=16.
		var cell:={"c":c,"r":r,"h":h,"land":h>=1.,"mountain":h>30.,"deposits":{"fish":c<4}}
		if r==7 and c in range(4,8):
			cell.river=true;cell.riverTo={"c":c-1,"r":r}
		data.grid.append(cell)
		data.lat.append(.75 if r>=12 else .24)
		data.heat.append(.12 if r>=12 else .82)
		data.moisture.append(.2 if r<=5 else .71)
	return data

func check_map()->void:
	Grid.set_size(Vector2i(16,16))
	var first:=make_map();var second:=make_map()
	Atlas.prepare(first);Atlas.prepare(second)
	check(first.grid==second.grid,"identical seed reproduces atlas")
	var cells:Array=first.grid
	check(cells[4+7*16].ecotype=="delta","river mouth")
	check(cells[4+7*16].region==cells[7+7*16].region,"named river")
	check(cells[10+13*16].ecotype=="glacier","wet ice summit")
	check(cells[9+10*16].ecotype=="pass","saddle")
	check(cells[0].deposits.fish,"retain fisheries")
	for i in cells.size():
		var tile:Dictionary=cells[i]
		if not tile.has("ecotype"):continue
		if tile.ecotype=="reef":check(not tile.land and first.heat[i]>.61,"warm shallow reef")
		if tile.ecotype=="oasis":check(tile.habitat=="desert","arid oasis")
		if tile.land:
			var start:={"wood":true,"water":true,"clay":true,"ore":false,"game":true}
			Atlas.deposits(tile,start,true,4651)
			check(start.wood and start.water and start.copper and start.tin and start.clay,"start protection")
	var game:={"seed":1,"landmarks":[{"kind":"ruins","id":"ruins-1","c":4,"r":7}]}
	Atlas.bind_sites(game,cells,true)
	var loaded:Dictionary=JSON.parse_string(JSON.stringify(game))
	Atlas.bind_sites(loaded,second.grid)
	check(loaded.landmarks[0].relic=="wreck" and second.grid[116].relic==cells[116].relic,"saved coastal discovery")
	var glade:=Atlas.features(cells[116],4651)
	check(glade==Atlas.features(second.grid[116],4651),"matching placement after reload")
	var heights:=PackedFloat32Array()
	heights.resize(16*16);heights.fill(8.)
	heights[12*16+8]=-1.;heights[13*16+8]=-2.
	var inlet:={"heights":heights.duplicate(),"lat":first.lat,"coastal_starts":[]}
	Atlas.fjord_relief(inlet)
	check(inlet.heights[12*16+8]==-10. and inlet.heights[12*16+7]>8.,"fjord depth and relief")
	inlet.heights=heights.duplicate()
	inlet.coastal_starts=[{"c":8,"r":11}]
	Atlas.fjord_relief(inlet)
	check(inlet.heights==heights,"starting plateaus protected")
	var fleet:={"research":[{"known":["shipbuilding","ocean_sailing"]}]}
	var ship:={"c":0,"r":0,"team":0,"path":[{"c":1,"r":0}],"hp":10}
	cells[1].ecotype="reef"
	Naval.advance_ship_movement(fleet,ship,cells,PackedInt32Array(),3.)
	check(ship.c==0,"reef delays navigation")
	Naval.advance_ship_movement(fleet,ship,cells,PackedInt32Array(),.61)
	check(ship.c==1 and ship.path.is_empty(),"reef remains navigable")
	Grid.set_size(Vector2i(Grid.BASE_COLS,Grid.BASE_ROWS))

func check_weather()->void:
	var river:={"ecotype":"river"}
	var weather:=Atlas.Weather.sample(1,Vector2i.ZERO,1800.,"grassland",.5,.6)
	var baseline:=float(weather.harvest)
	Atlas.apply_weather(river,weather)
	check(weather.event=="Spring flood" and weather.harvest<baseline,"flood depresses crop")
	var sample:=func(_p:Vector2i):return weather
	var batch:=Batch.new()
	var city:={"id":1,"c":1,"r":1}
	batch.add_town(city,1800.,1.,1.,sample)
	batch.solve()
	var result:=batch.for_tile(city,city,sample)
	var late:=batch.for_tile(city,{"c":2,"r":1},sample)
	check(absf(result.harvest-weather.harvest)<.00002,"badge and harvested food agree")
	check(is_equal_approx(result.crop,late.crop),"new district same yield")
	var oasis:={"ecotype":"oasis"}
	var dry:=Atlas.Weather.sample(1,Vector2i.ZERO,6000.,"desert",.8,.1)
	var hot:=Atlas.apply_weather({"ecotype":"desert"},dry.duplicate())
	check(hot.water>Atlas.apply_weather(oasis,dry).water,"oasis mitigates drought")
	var vent:={"ecotype":"volcano","region":"Elda"}
	var t:=12600.-Atlas.vent_offset(vent)
	check(Atlas.eruption(vent,t) and not Atlas.eruption(vent,t+250.),"ash has a bounded duration")
	check(Atlas.travel({"ecotype":"plain","vent":vent},t)<1.,"travel near eruption")
	check(Atlas.travel({},t)==1.,"legacy travel unchanged")

func check_life()->void:
	var a:={"habitat":"steppe","resources":[{"kind":"game","species":"bison","amount":96.,"capacity":96.}]}
	var b:=a.duplicate(true);b.resources[0].amount=10.
	var game:={"time":13200.,"tileWorlds":{"1:1":a,"1:2":b}}
	check(Herds.migrate(game,16)>0. and b.resources[0].amount>10.,"winter migration")
	check(is_equal_approx(a.resources[0].amount+b.resources[0].amount,106.),"no duplicated animals")
	check(Herds.migrate(game,16)==0.,"one migration per season")
	var wildlife:=Herds.new()
	var owned_amount:=float(a.resources[0].amount)
	var wild_amount:=float(b.resources[0].amount)
	var owned:=func(tile:Vector2i):return tile.y==1
	wildlife.tick_surveys(game,13200.,owned)
	wildlife.tick_surveys(game,13231.,owned)
	check(a.resources[0].amount==owned_amount,"no double production tick in a town")
	check(b.resources[0].amount>wild_amount,"wild tile reproduction outside camera")
	var prey:=a.duplicate(true)
	var hunt:=a.duplicate(true)
	hunt.resources.append({"kind":"game","species":"wolf","amount":90.,"capacity":96.})
	Herds.tick(prey,1.,15.);Herds.tick(hunt,1.,15.)
	check(hunt.resources[0].amount<prey.resources[0].amount,"predation")
	check(Forest.on_road({"x":0.,"z":0.},{"heat":{"4":9.},"navBounds":{"w":3,"minX":-1,"minZ":-1}},50.),"saved road stays clear")
	check(Mines.byproduct("amber","ore",100.).is_empty(),"amber confined to coastal quarry")
	check(is_equal_approx(Mines.byproduct("gold","ore",2.).gold+Mines.byproduct("gold","ore",8.).gold,Mines.byproduct("gold","ore",10.).gold),"partial cargo")
	var species:Dictionary={}
	for habitat in ["desert","tundra","jungle","steppe","forest","snow"]:
		for n in 16:
			var kind:=Fauna.choose({"habitat":habitat,"seashore":habitat=="snow"},n)
			species[kind]=true
			if habitat=="desert":check(kind in Fauna.ARID,"desert wildlife")
	check(species.size()==Fauna.BODY.size()+2,"all regional species reachable")
	for kind:String in Fauna.BODY:
		var node:=Fauna.model(kind,1)
		Fauna.pose(node,"run",1.,.75)
		check(not node.find_children("*","MeshInstance3D",true,false).is_empty(),kind)
		node.free()
	for kind:String in Forms.KINDS:
		for level in [false,true]:
			var mesh:=Forms.mesh(kind,level)
			check(mesh.get_surface_count()==1 and mesh.get_aabb().has_volume(),kind)

func _initialize()->void:
	check_map()
	check_weather()
	check_life()
	print("LIVING_ATLAS ",checks," checks, ",failed," failures")
	quit(1 if failed>0 else 0)
