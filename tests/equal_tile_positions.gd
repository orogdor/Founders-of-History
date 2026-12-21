extends SceneTree
## Every place on a tile counts the same: the hall may stand anywhere, goods
## from neighbouring tiles never head for the tile centre, and free hands
## gather on the next tile when the home tile has nothing left.
const Settlement=preload("res://scripts/settlement_rules.gd")
const Remote=preload("res://scripts/remote_gathering.gd")
const Lumber=preload("res://scripts/lumber_production.gd")
const Districts=preload("res://scripts/district_context.gd")
const Econ=preload("res://scripts/economy_rules.gd")
var checks:=0
var failures:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(label)

func open_tile(blocked:=Callable())->LocalNavigation:
	return LocalNavigation.new(-109,-94,219,189,func(x,z):return not blocked.is_valid() or not blocked.call(x,z))

func town(trees_at_home:bool)->Dictionary:
	var economy:=Econ.initial_state(7,"continents",2)
	economy.buildings=[{"type":"hall","x":70,"z":-60,"team":0,"hp":1200,"ready":true}]
	economy.cargo=[]
	for key in ["wood","berries","stone","clay"]:economy.realms[0].resources[key]=0.
	economy.realms[0].pop=6
	var resources:=[]
	if trees_at_home:resources.append(tree(1,-80,70))
	return {"id":4,"team":0,"c":10,"r":10,"name":"Test","economy":economy,"world":{"resources":resources},"districts":{},"basicAssigned":{"wood":1.}}

func tree(id:int,x:float,z:float)->Dictionary:
	return {"id":id,"kind":"tree","x":x,"z":z,"amount":400.,"capacity":400.}

func test_hall()->void:
	var band:={"c":10,"r":10,"landed":true,"path":[]}
	var dry:=func(x,z):return absf(x)<109.5 and absf(z)<94.5
	for at:Vector2 in [Vector2.ZERO,Vector2(95,80),Vector2(-95,-80),Vector2(-95,80),Vector2(0,-80)]:
		check(Settlement.site_rule(band,at,[],false,false,dry,[]).is_empty(),"A hall may stand at %s"%at)
	check(not Settlement.site_rule(band,Vector2(108,0),[],false,false,dry,[]).is_empty(),"The hall itself has to fit inside the tile")
	var corner:=func(x,z):return dry.call(x,z) and x>60 and z>50
	var found:=Settlement.hall_site(band,Vector2.ZERO,[],corner,[])
	check(found.x>60 and found.y>50,"A dry corner is found when the middle is water")
	check(Settlement.hall_site(band,Vector2(80,60),[],dry,[])==Vector2(80,60),"The band settles where it stands, not nearer the middle")

func deliver(nav:LocalNavigation,from:Vector2,town_at:Vector2)->Dictionary:
	var parent:=town(false)
	var ctx:=Districts.create(parent,Vector2i(11,10),{"resources":[]},7,0.)
	ctx.townSide={"x":town_at.x,"z":town_at.y}
	ctx.economy.cargo=[{"x":from.x,"z":from.y,"key":"clay","amount":5.,"parent":0,"team":0}]
	var state:={"time":0.,"cities":[parent],"ages":[0,0],"research":[{"known":[]},{"known":[]}]}
	var production:=Lumber.new()
	var load:Dictionary=ctx.economy.cargo[0]
	for i in 4000:
		production.tick(state,ctx,nav,.25,[])
		if ctx.economy.cargo.is_empty():break
	return {"stock":float(parent.economy.realms[0].resources.clay),"x":load.x,"z":load.z}

func test_cargo()->void:
	var result:=deliver(open_tile(),Vector2(60,40),Vector2(-155,-60))
	check(is_equal_approx(result.stock,5.),"A load on open ground reaches the town")
	check(result.x<-100,"It leaves by the side facing the town")
	# The reported case: a river straight through the middle of the tile.
	var river:=func(x,_z):return absf(x)<14
	result=deliver(open_tile(river),Vector2(60,40),Vector2(-155,-60))
	check(is_equal_approx(result.stock,5.),"A river through the centre strands nothing")
	check(result.x>=14,"The load does not cross the river")
	var island:=func(x,z):return Vector2(x-60,z-40).length()>12
	check(is_equal_approx(deliver(open_tile(island),Vector2(60,40),Vector2(-155,-60)).stock,5.),"Enclosed ground hands the load over on the spot")

func gather(parent:Dictionary,neighbour:Array,seconds:float)->Dictionary:
	var state:={"time":0.,"cities":[parent],"ages":[0,0],"research":[{"known":[]},{"known":[]}]}
	var navs:={"10:10":open_tile(),"11:10":open_tile()}
	var runs:={"10:10":Lumber.new(),"11:10":Lumber.new()}
	var tiles:=func(_good)->Array[Vector2i]:return [Vector2i(10,10),Vector2i(11,10)] as Array[Vector2i]
	var at:=func(tile):return Districts.create(parent,tile,{"resources":neighbour},7,0.)
	var used_home:=false
	for i in int(seconds*2.):
		state.time+=.5
		Remote.assign(parent,state.time,tiles,at)
		used_home=used_home or not parent.has("gatherAway")
		for ctx:Dictionary in Districts.contexts(parent):
			ctx.economy.time=state.time
			if ctx.has("districtOf"):ctx.townSide=Remote.town_side(parent,ctx)
			var key:=Districts.key(Vector2i(ctx.c,ctx.r))
			runs[key].tick_basic(ctx,navs[key],ctx.get("basicAssigned",{}),.5,state)
	return {"wood":float(parent.economy.realms[0].resources.wood),"away":parent.has("gatherAway"),"home":used_home}

func test_gathering()->void:
	var home:=gather(town(true),[tree(2,-60,0)],1800.)
	check(home.wood>0. and not home.away,"The far corner of the home tile is within reach without a building")
	var remote:=gather(town(false),[tree(2,-60,0)],1800.)
	check(remote.wood>0. and remote.away,"A treeless home tile sends the gatherer next door")
	check(gather(town(false),[],600.).wood==0.,"No trees anywhere means no timber")
	print("WOOD_IN_30_MIN home=",home.wood," neighbour=",remote.wood)

func _initialize()->void:
	test_hall()
	test_cargo()
	test_gathering()
	print("EQUAL_TILE_POSITIONS checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
