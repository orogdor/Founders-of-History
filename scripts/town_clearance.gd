extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Walled towns clear the woodland inside their curtain.
##
## A fortified Bronze or Iron Age town was a built-up place, not a wood with
## houses in it. Settlers felled the trees inside the enclosure and used the
## timber for houses, roofs and the defences themselves; Bulliot describes
## the timber-laced rampart of Bibracte, and Mau the closely built insulae of
## Pompeii. The game clears a few trees per survey inside the planned wall of
## a computer-run town, nearest the centre first. A cleared stump does not
## regrow. Part of the timber goes to the town store. The player's own towns
## are left to the player.

const Layout=preload("res://scripts/historic_city_layout.gd")
const PER_SURVEY:=6
const TIMBER_SHARE:=.25

static func clear(state:Dictionary,city:Dictionary,on_change:=Callable())->int:
	Aside.breathe()
	var team:=int(city.team)
	if team<=0 or int(state.ages[team])<1 or not city.has("world"):return 0
	var layout:=Layout.context(city,int(state.ages[team]))
	var inner:PackedVector2Array=layout.inner
	if inner.size()<3:return 0
	var center:Vector2=layout.center
	var candidates:Array=[]
	for resource:Dictionary in city.world.get("resources",[]):
		if resource.get("kind","")!="tree" or (resource.get("removed",false) and resource.get("cleared",false)):continue
		var at:=Vector2(float(resource.x),float(resource.z))
		if not Geometry2D.is_point_in_polygon(at,inner):continue
		candidates.append(resource)
	if candidates.is_empty():return 0
	candidates.sort_custom(func(a,b):return Vector2(a.x,a.z).distance_squared_to(center)<Vector2(b.x,b.z).distance_squared_to(center))
	var stock:Dictionary=city.economy.realms[team].resources
	var cleared:=0
	for resource:Dictionary in candidates.slice(0,PER_SURVEY):
		if not resource.get("removed",false):
			stock.wood=float(stock.get("wood",0))+floorf(float(resource.get("amount",0))*TIMBER_SHARE)
		resource.removed=true
		resource.cleared=true
		resource.amount=0
		resource.erase("respawnAt")
		cleared+=1
	city.world.revision=int(city.world.get("revision",0))+1
	if on_change.is_valid():on_change.call()
	return cleared
