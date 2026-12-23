extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Unskilled gathering beyond the town hall's own map tile. When a hall
## stands where there are no trees, berries, stone or clay left, the free
## hands walk to the nearest tile of the town's land that still has some.
## The long way home makes this far slower than any real workplace.
const Districts=preload("res://scripts/district_context.gd")
const KINDS:={"berries":"berry","wood":"tree","stone":"stone","clay":"clay"}
const TILE:=Vector2(225.,195.)
# Seconds before a party looks at home again, before a barren tile is tried
# once more, and before the next survey when nothing was found.
const TERM:=600.
const TILE_REST:=900.
const SURVEY_REST:=60.

static func has_source(world:Dictionary,kind:String,now:float)->bool:
	for r:Dictionary in world.get("resources",[]):
		if r.kind==kind and not r.get("removed",false) and not r.get("cleared",false) and float(r.amount)>0. and float(r.get("matureAt",0))<=now:return true
	return false

# own_tiles(key) lists the town's tiles that may hold the good, context_at(tile)
# opens one of them. Opening a tile adds it to the save, so only likely ones are.
static func assign(parent:Dictionary,now:float,own_tiles:Callable,context_at:Callable)->void:
	Aside.breathe()
	var assigned:Dictionary=parent.get("basicAssigned",{})
	var away:Dictionary=parent.get("gatherAway",{})
	for ctx:Dictionary in parent.get("districts",{}).values():
		if ctx.has("basicAssigned"):ctx.basicAssigned={}
	var workers:Dictionary=parent.world.get("workers",{})
	for key:String in KINDS:
		var count:=float(assigned.get(key,0))
		if count<=0.:continue
		var id:="basic:"+key
		if away.has(key):
			var ctx:Variant=parent.get("districts",{}).get(str(away[key].tile))
			var worker:Dictionary=ctx.world.get("workers",{}).get(id,{}) if ctx!=null else {}
			var underway:bool=worker.get("phase","seek")!="seek" or (ctx!=null and ctx.get("basicHaul",{}).has(key))
			if ctx!=null and not worker.get("empty",false) and (underway or now<float(away[key].until)):
				if not ctx.has("basicAssigned"):ctx.basicAssigned={}
				ctx.basicAssigned[key]=count
				continue
			if ctx!=null:
				if worker.get("empty",false):rest(parent,key,str(away[key].tile),now)
				ctx.world.get("workers",{}).erase(id)
			away.erase(key)
			if away.is_empty():parent.erase("gatherAway")
			if workers.has(id):
				workers[id].erase("empty")
				workers[id].retry=0.
			continue
		if not workers.get(id,{}).get("empty",false) or now<float(parent.get("gatherSurvey",{}).get(key,0.)):continue
		var tile:Variant=survey(parent,key,now,own_tiles,context_at)
		if tile==null:
			if not parent.has("gatherSurvey"):parent.gatherSurvey={}
			parent.gatherSurvey[key]=now+SURVEY_REST
			continue
		if not parent.has("gatherAway"):
			away={}
			parent.gatherAway=away
		away[key]={"tile":tile,"until":now+TERM}

static func rest(parent:Dictionary,key:String,tile:String,now:float)->void:
	if not parent.has("gatherRest"):parent.gatherRest={}
	parent.gatherRest[key+"@"+tile]=now+TILE_REST

static func survey(parent:Dictionary,key:String,now:float,own_tiles:Callable,context_at:Callable)->Variant:
	Aside.breathe()
	var hall:=town_point(parent)
	var tiles:Array=[]
	for tile:Vector2i in own_tiles.call(key):
		var step:=tile-Vector2i(int(parent.c),int(parent.r))
		if step==Vector2i.ZERO or now<float(parent.get("gatherRest",{}).get(key+"@"+Districts.key(tile),0.)):continue
		tiles.append({"tile":tile,"distance":hall.distance_to(Vector2(step)*TILE)})
	tiles.sort_custom(func(a,b):return a.distance<b.distance if a.distance!=b.distance else (a.tile.y<b.tile.y if a.tile.y!=b.tile.y else a.tile.x<b.tile.x))
	for entry:Dictionary in tiles:
		var ctx:Variant=context_at.call(entry.tile)
		if ctx==null:continue
		if has_source(ctx.world,KINDS[key],now):return Districts.key(entry.tile)
		rest(parent,key,Districts.key(entry.tile),now)
	return null

static func town_point(parent:Dictionary)->Vector2:
	for b:Dictionary in parent.economy.buildings:
		if b.type=="hall" and not b.get("virtual",false):return Vector2(b.x,b.z)
	return Vector2.ZERO

# The town hall in the coordinates of a neighbouring tile.
static func town_side(parent:Dictionary,ctx:Dictionary)->Dictionary:
	var at:=town_point(parent)+Vector2(int(parent.c)-int(ctx.c),int(parent.r)-int(ctx.r))*TILE
	return {"x":at.x,"z":at.y}
