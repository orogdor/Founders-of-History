extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Local patrols are service capacity, not trainable armies or map units.
const HOUSE := "civic_watch_house"
const NEARBY_RANGE := 2
const LATE_STONE_AT := 32.0 * 60.0
const CAPITAL_PREP_AT := 24.0 * 60.0
const CAPITAL_RAID_RANGE := 34
const NEW_TOWN_GRACE := 4.0 * 60.0

static func distance(a:Dictionary,b:Dictionary)->int:
	return absi(int(a.c)-int(b.c))+absi(int(a.r)-int(b.r))

static func usable(building:Dictionary)->bool:
	return bool(building.get("ready",false)) and float(building.get("hp",0))>0.0 and not building.get("disabled",false) and not building.get("virtual",false)

static func rural_contexts(town:Dictionary)->Array:
	Aside.breathe()
	var out:Array=[town]
	for tile:Dictionary in town.get("districts",{}).values():
		var inhabited := false
		for building:Dictionary in tile.get("economy",{}).get("buildings",[]):
			if usable(building) and building.type=="house":
				inhabited=true
				break
		if inhabited:out.append(tile)
	return out

static func source_at(state:Dictionary,context:Dictionary)->Dictionary:
	if not context.has("districtOf"):return context
	for town:Dictionary in state.get("cities",[]):
		if town.id==context.districtOf and town.team==context.team:return town
	return context

static func local_posts(town:Dictionary,site:Dictionary)->Array:
	Aside.breathe()
	var posts:Array=[]
	var hall:Dictionary={}
	for building:Dictionary in town.get("economy",{}).get("buildings",[]):
		if usable(building) and building.type=="hall":
			hall=building
			break
	if not hall.is_empty() and distance(town,site)<=NEARBY_RANGE:posts.append({"kind":"hall","count":2,"c":town.c,"r":town.r,"x":hall.x,"z":hall.z})
	var best:=NEARBY_RANGE+1
	var watch:Dictionary={}
	for context:Dictionary in rural_contexts(town):
		var span:=distance(context,site)
		if span>=best:continue
		for building:Dictionary in context.get("economy",{}).get("buildings",[]):
			if building.type==HOUSE and usable(building) and float(building.get("assigned",0.0))>=0.95:
				watch={"kind":"post","count":2,"c":context.c,"r":context.r,"x":building.x,"z":building.z}
				best=span
				break
	if not watch.is_empty():posts.append(watch)
	return posts

static func patrol_strength(town:Dictionary,site:Dictionary)->int:
	var count:=0
	for post:Dictionary in local_posts(town,site):count+=int(post.count)
	if count>0 and town.get("townPolicy","")=="watch":count+=3
	return count

# Same capital selection as national research: first surviving city of the faction.
static func is_capital(state:Dictionary,city:Dictionary)->bool:
	for candidate:Dictionary in state.get("cities",[]):
		if int(candidate.team)==int(city.team) and not candidate.has("districtOf"):
			return int(candidate.id)==int(city.id) and distance(candidate,city)==0
	return false

static func capital_alarm(state:Dictionary,city:Dictionary)->bool:
	return is_capital(state,city) and float(state.time)>=CAPITAL_PREP_AT and float(state.time)-float(city.get("foundedAt",0.0))>=8.0*60.0

static func capital_assault(state:Dictionary,city:Dictionary,site:Dictionary)->bool:
	return capital_alarm(state,city) and distance(city,site)==0 and float(state.time)>=LATE_STONE_AT

static func raid_pressure(state:Dictionary,town:Dictionary,age:int)->int:
	var now:=float(state.time)
	var settled:=now-float(town.get("foundedAt",0.0))
	if settled<8.0*60.0:return 3
	if age>=1:return mini(8,5+age)+riches(town)
	return (5 if now>=LATE_STONE_AT else 3)+riches(town)

# A large, wealthy town draws a larger band. A village of twenty draws none
# extra, a town of eighty faces about three times the usual number.
const RICH_FROM:=24.0
const RICH_STEP:=4.5
const RICH_MOST:=18

static func riches(town:Dictionary)->int:
	var realm:Variant=town.get("economy",{}).get("realms",[])
	if realm is Array:realm=realm[int(town.team)] if int(town.team)<realm.size() else {}
	elif realm is Dictionary:realm=realm.get(town.team,realm.get(str(int(town.team)),{}))
	return clampi(floori((float(realm.get("pop",0))-RICH_FROM)/RICH_STEP),0,RICH_MOST)

static func nearby_route(state:Dictionary,town:Dictionary)->Dictionary:
	var event:Dictionary=town.get("civicRaidV1",{})
	if event.is_empty() or float(state.time)-float(event.at)>900.0:return {}
	return event

static func remember(town:Dictionary,event:Dictionary,now:float,landed:=false)->void:
	var old:Dictionary=town.get("civicRaidV1",{})
	var hits:=int(old.get("hits",0)) if now-float(old.get("at",-10000))<=900.0 else 0
	town.civicRaidV1={"at":now,"hits":hits+(1 if landed else 0),"fc":event.fc,"fr":event.fr,"target_c":event.get("target_c",town.c),"target_r":event.get("target_r",town.r),"pressure":event.get("pressure",3),"capital_assault":event.get("capital_assault",false)}


# Each source patrol occupies at most one visible district at a time.
static func display_posts(town:Dictionary,site:Dictionary,now:float)->Array:
	Aside.breathe()
	var roster:Array=[]
	var towns:=rural_contexts(town)
	for post:Dictionary in local_posts(town,site):
		var assigned:Array=towns.filter(func(tile):
			return distance(post,tile)<=NEARBY_RANGE and local_posts(town,tile).any(func(candidate):return candidate==post)
		)
		assigned.sort_custom(func(a,b):
			var da:=distance(post,a)
			var db:=distance(post,b)
			return da<db if da!=db else int(a.c)<int(b.c) if int(a.c)!=int(b.c) else int(a.r)<int(b.r)
		)
		if assigned.is_empty():continue
		# A fortified town keeps its hall watch at the gates. The staffed
		# watchhouse can still send its own pair through the rural circuit.
		if post.kind=="hall" and town.economy.buildings.any(func(b):return b.type in ["woodgate","gatehouse"] and usable(b)):
			if distance(town,site)==0:roster.append(post)
			continue
		var stage:=posmod(floori(now/72.0)+(1 if post.kind=="post" else 0),assigned.size())
		if distance(assigned[stage],site)==0:roster.append(post)
	return roster
