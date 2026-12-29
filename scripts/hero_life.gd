extends RefCounted
## The life of a roaming hero between jobs: temperament, renown, food, worn
## gear, wounds, the tales towns tell and, at the end of a career, a successor.
## Everything is deterministic and saved on the hero, the town or the hero
## roster. Prices come from the family market so heroes are ordinary customers.
const RPG=preload("res://scripts/hero_progression.gd")
const Budget=preload("res://scripts/house_family_budget.gd")
const Fine=preload("res://scripts/fine_goods.gd")
const Arms=preload("res://scripts/hero_arms.gd")
const Pack=preload("res://scripts/hero_loadout.gd")
const Stores=preload("res://scripts/hero_stores.gd")

## Temperaments and what they change:
## bold - slips past one more waking goblin and walks farther for a job,
##        and may try a risky sneak rather than wait;
## careful - takes only nearer jobs and never risks a sneak;
## greedy - takes a paid commission before an unpaid call for help;
## honourable - answers calls for help from farther away.
const TEMPERS:=["bold","careful","greedy","honourable"]
## Seconds of travel one loaf feeds a hero.
const MEAL_SECONDS:=600.0
const START_FOOD:=3.0
## Gear needs mending after this many hard deeds.
const WORN_AT:=3
const REPAIR_GOLD:=3
## A wounded hero rests this long, half of it when a town cares for him.
const WOUND_SECONDS:=240.0
const CARE_GOLD:=2
## Seconds of a career before a hero settles in a friendly town.
const CAREER_SECONDS:=14400.0
## Towns this many map tiles from a deed hear the tale from travellers.
const RUMOUR_RANGE:=8
const TALES_KEPT:=6
const NAME_POOL:=["Roog","Saar","Reed","Mirt","Vaher","Tamm","Kask","Laas","Ilves","Paju","Rand","Kuld"]

static func temper(hero: Dictionary) -> String:
	if not str(hero.get("temperV1","")) in TEMPERS:
		hero.temperV1=TEMPERS[posmod(hash(str(hero.get("name",""))+":"+str(int(hero.get("id",0)))),TEMPERS.size())]
	return str(hero.temperV1)

static func renown(hero: Dictionary) -> int:
	return int(hero.get("renownV1",0))

## Called for every deed that really happened.
static func deed(hero: Dictionary,points:=1) -> void:
	hero.renownV1=renown(hero)+points
	hero.wearV1=int(hero.get("wearV1",0))+1

static func worn(hero: Dictionary) -> bool:
	if Pack.initialized(hero):return hero.rpg.get("needsRepair",false)
	return int(hero.get("wearV1",0))>=WORN_AT

## Tiles a call for help reaches this hero.
static func ask_range(hero: Dictionary,base: int) -> int:
	return base+(2 if temper(hero)=="honourable" else 0)+mini(4,renown(hero)/2)

## Longest route this hero walks for a job.
static func route_limit(hero: Dictionary,base: int) -> int:
	var extra:=(2 if owns(hero,"travel_cloak") else 0)+Arms.road(hero)
	match temper(hero):
		"bold":return maxi(4,base+4+extra)
		"careful":return maxi(4,base-2+extra)
	return maxi(4,base+extra)

static func owns(hero: Dictionary,item: String) -> bool:
	return bool(hero.get("fineGearV1",{}).get(item,false))

## Waking goblins a hero can slip past.
static func sneak_limit(hero: Dictionary) -> int:
	return maxi(0,1+int(RPG.stats(hero).level)/3+(1 if temper(hero)=="bold" else 0)-(1 if worn(hero) else 0))

static func hungry(hero: Dictionary) -> bool:
	return float(hero.get("foodV1",START_FOOD))<=0.0

static func wounded(state: Dictionary,hero: Dictionary) -> bool:
	return float(hero.get("recoverUntil",0.0))>float(state.get("time",0.0))

static func wound(state: Dictionary,hero: Dictionary) -> void:
	var now:=float(state.get("time",0.0))
	Pack.injured(hero)
	# A good cloak keeps a wounded hero warm and dry: rest is a quarter shorter.
	hero.recoverUntil=now+WOUND_SECONDS*(.75 if owns(hero,"travel_cloak") else 1.0)
	hero.ready=float(hero.recoverUntil)
	hero.woundsV1=int(hero.get("woundsV1",0))+1

static func eat(hero: Dictionary,delta: float,now: float) -> void:
	if not hero.has("foodV1"):hero.foodV1=START_FOOD
	if not hero.has("careerStartV1"):hero.careerStartV1=now
	hero.foodV1=maxf(0.0,float(hero.foodV1)-delta/MEAL_SECONDS)
	if hero.has("rpg"):
		var p:Dictionary=hero.rpg
		# Bread and a crafted trail ration both cover the next leg. Empty
		# packs must actually gather supplies or reach a seller.
		if hero.foodV1<=0. and not p.get("hungry",false):
			p.stamina=maxf(0.,float(p.stamina)-42.)
		p.hungry=hero.foodV1<=0.
		if p.hungry and Pack.Kit.count(p,"ration")>0:
			if Pack.use_supply(p,"ration"):
				hero.foodV1=1.
				p.meals=int(p.get("meals",0))+1
				p.hungry=false
		if int(p.get("restAt",0))<=now:
			# Keep enough energy for foraging even after a hard fight.
			var ceiling:=42. if p.hungry else float(Pack.Kit.stats(p).stamina)
			p.stamina=minf(ceiling,float(p.stamina)+12.)
			p.restAt=now+4.
		return

static func town_at(state: Dictionary,hero: Dictionary) -> Dictionary:
	for city: Dictionary in state.get("cities",[]):
		if city.get("districtOf")!=null:continue
		if int(city.c)==int(hero.c) and int(city.r)==int(hero.r):return city
	return {}

static func stock(city: Dictionary) -> Dictionary:
	var realms: Array=city.get("economy",{}).get("realms",[])
	var team:=int(city.get("team",-1))
	if team<0 or team>=realms.size():return {}
	return realms[team].resources

static func friend(hero: Dictionary,city: Dictionary) -> bool:
	return int(hero.get("loyalty",{}).get(str(int(city.id)),{}).get("rank",0))>=1

static func repair_material(state: Dictionary,city: Dictionary) -> String:
	var ages: Array=state.get("ages",[])
	var team:=int(city.get("team",0))
	var age:=int(ages[team]) if team>=0 and team<ages.size() else 0
	return ["raw_hide","bronze","iron","steel","steel","iron","iron"][clampi(age,0,6)]

## A hero standing in a town buys bread, mends gear and has wounds seen to.
## Returns a list of English lines describing what happened.
static func visit(state: Dictionary,hero: Dictionary,now: float) -> Array:
	var lines: Array=[]
	var city:=town_at(state,hero)
	if city.is_empty() or (Pack.initialized(hero) and not Stores.can_visit(state,hero,city)):return lines
	var store:=stock(city)
	if store.is_empty():return lines
	var packed:=Pack.initialized(hero)
	var gold:=int(hero.rpg.gold) if packed else int(hero.get("questGold",0))
	if packed and hungry(hero):
		var p:Dictionary=hero.rpg
		if Pack.Kit.count(p,"ration")>0 or Stores.buy(state,city,p,Stores.Vendors.sites(city),"ration"):
			gold=int(p.gold)
			eat(hero,0.,now)
		elif friend(hero,city) and float(store.get("bread",0.))>=1.:
			# Food from a friend is an actual gift of local bread, not a sale.
			var given:=mini(2,floori(float(store.bread)))
			store.bread=float(store.bread)-given
			hero.foodV1=given
			lines.append(TranslationServer.translate("%s was fed by friends in %s.") % [str(hero.name),str(city.name)])
	elif not packed and float(hero.get("foodV1",START_FOOD))<2.0 and float(store.get("bread",0.0))>=1.0:
		var price:=maxi(1,ceili(Budget.price({"bread":1.0})))
		var loaves:=mini(mini(3,floori(float(store.bread))),gold/price)
		if loaves>0:
			store.bread=float(store.bread)-loaves;store.gold=float(store.get("gold",0.0))+loaves*price
			gold-=loaves*price;hero.foodV1=float(hero.get("foodV1",0.0))+loaves
			lines.append(TranslationServer.translate("%s bought %d bread in %s.") % [str(hero.name),loaves,str(city.name)])
		elif friend(hero,city):
			var given:=mini(2,floori(float(store.bread)))
			store.bread=float(store.bread)-given;hero.foodV1=float(hero.get("foodV1",0.0))+given
			lines.append(TranslationServer.translate("%s was fed by friends in %s.") % [str(hero.name),str(city.name)])
	if worn(hero) and not packed:
		var material:=repair_material(state,city)
		if float(store.get(material,0.0))>=1.0 and gold>=REPAIR_GOLD:
			store[material]=float(store[material])-1.0;store.gold=float(store.get("gold",0.0))+REPAIR_GOLD
			gold-=REPAIR_GOLD;hero.wearV1=0
			lines.append(TranslationServer.translate("%s had worn gear mended in %s.") % [str(hero.name),str(city.name)])
	# Better arms: one tier up per slot and visit, when the hero's level allows
	# it, paid in gold plus one master-made piece from the town's stock.
	var level:=RPG.level_for_xp(int(hero.get("xp",0)))
	for slot: String in ["weapon","armour"]:
		var next:=Arms.tier(hero,slot)+1
		var piece:="fine_weapon" if slot=="weapon" else "fine_armour"
		var cost:=Arms.price(slot,next)
		if next>mini(level,Arms.MAX_TIER) or float(store.get(piece,0.0))<1.0 or gold<cost+(2 if hungry(hero) else 0):continue
		store[piece]=float(store[piece])-1.0;store.gold=float(store.get("gold",0.0))+cost;gold-=cost
		Arms.set_tier(hero,slot,next)
		var item:=Arms.weapon_name(Arms.class_of(hero),int(hero.get("age",0)),next) if slot=="weapon" else Arms.armour_name(next)
		lines.append(TranslationServer.translate("%s bought: %s, %d gold, in %s.") % [str(hero.name),item,cost,str(city.name)])
		tale(state,int(city.id),lines[-1],now)
	# A fine travelling cloak from the tailor.
	var cloak:=int(Fine.HERO_PRICE.travel_cloak)
	if not owns(hero,"travel_cloak") and float(store.get("travel_cloak",0.0))>=1.0 and gold>=cloak+(2 if hungry(hero) else 0):
		store.travel_cloak=float(store.travel_cloak)-1.0;store.gold=float(store.get("gold",0.0))+cloak;gold-=cloak
		var gear: Dictionary=hero.get("fineGearV1",{})
		gear["travel_cloak"]=true;hero.fineGearV1=gear
		lines.append(TranslationServer.translate("%s bought: %s, %d gold, in %s.") % [str(hero.name),TranslationServer.translate(str(Fine.NAMES.travel_cloak)),cloak,str(city.name)])
		tale(state,int(city.id),lines[-1],now)
	var free_care:bool=friend(hero,city) or city.get("localDeeds",{}).has("trapped_healer")
	if wounded(state,hero) and not hero.get("caredV1",false) and (free_care or gold>=CARE_GOLD):
		if not free_care:
			gold-=CARE_GOLD;store.gold=float(store.get("gold",0.0))+CARE_GOLD
		hero.recoverUntil=now+(float(hero.recoverUntil)-now)*.5;hero.ready=float(hero.recoverUntil)
		hero.caredV1=true
		lines.append(TranslationServer.translate("%s's wounds were tended in %s.") % [str(hero.name),str(city.name)])
	if not wounded(state,hero):hero.erase("caredV1")
	hero.questGold=gold
	if packed:hero.rpg.gold=gold
	return lines

## The nearest town a hungry, worn or wounded hero should head for.
static func needs_town(state: Dictionary,hero: Dictionary) -> bool:
	if Pack.initialized(hero):
		var city:=nearest_town(state,hero)
		if city.is_empty():return false
		if hungry(hero):
			if friend(hero,city) and float(stock(city).get("bread",0.))>=1.:return true
			if not Stores.offer(state,city,hero.rpg,Stores.Vendors.sites(city),"ration").is_empty():return true
		return wants_gear(state,hero) or wants_mending(state,hero)
	return hungry(hero) or wants_mending(state,hero) or wants_gear(state,hero)

## Worn gear sends a hero to town only when that town can mend it: he has
## the gold and the town holds the period material. Otherwise he keeps
## working with worn gear (one fewer goblin he can slip past) instead of
## waiting in a town that has nothing to mend it with.
static func wants_mending(state: Dictionary,hero: Dictionary) -> bool:
	if not worn(hero):return false
	var shop:=nearest_town(state,hero)
	if shop.is_empty():return false
	if Pack.initialized(hero):
		return int(hero.rpg.gold)>0 and not Stores.repair_offer(state,shop,hero.rpg,Stores.Vendors.sites(shop)).is_empty()
	if int(hero.get("questGold",0))<REPAIR_GOLD:return false
	return float(stock(shop).get(repair_material(state,shop),0.0))>=1.0

## True when the nearest town has something this hero can buy: the next
## weapon or armour tier his level allows, or a travelling cloak.
static func wants_gear(state: Dictionary,hero: Dictionary) -> bool:
	var gold:=int(hero.get("rpg",{}).get("gold",hero.get("questGold",0)))
	if gold<mini(Arms.price("weapon",2),int(Fine.HERO_PRICE.travel_cloak)):return false
	var store:=stock(nearest_town(state,hero))
	if store.is_empty():return false
	var level:=RPG.level_for_xp(int(hero.get("xp",0)))
	for slot: String in ["weapon","armour"]:
		var next:=Arms.tier(hero,slot)+1
		if next<=mini(level,Arms.MAX_TIER) and float(store.get("fine_weapon" if slot=="weapon" else "fine_armour",0.0))>=1.0 and gold>=Arms.price(slot,next):return true
	return not owns(hero,"travel_cloak") and float(store.get("travel_cloak",0.0))>=1.0 and gold>=int(Fine.HERO_PRICE.travel_cloak)

static func nearest_town(state: Dictionary,hero: Dictionary) -> Dictionary:
	var best: Dictionary={}
	var best_d:=INF
	for city: Dictionary in state.get("cities",[]):
		if city.get("districtOf")!=null:continue
		if hero.has("rpg") and not Stores.accessible(state,hero,city):continue
		var d:=float(maxi(absi(int(city.c)-int(hero.c)),absi(int(city.r)-int(hero.r))))-(0.5 if friend(hero,city) else 0.0)
		if d<best_d:best_d=d;best=city
	return best

## A tale told in the town where it happened and, as a rumour, in towns nearby.
static func tale(state: Dictionary,city_id: int,text: String,now: float) -> void:
	if text.is_empty():return
	var home: Dictionary={}
	for city: Dictionary in state.get("cities",[]):
		if int(city.get("id",-1))==city_id:home=city
	if home.is_empty():return
	for city: Dictionary in state.get("cities",[]):
		if city.get("districtOf")!=null:continue
		var d:=maxi(absi(int(city.c)-int(home.c)),absi(int(city.r)-int(home.r)))
		if d>RUMOUR_RANGE:continue
		var tales: Array=city.get("talesV1",[])
		var told:=text if int(city.id)==city_id else TranslationServer.translate("Travellers tell: %s") % text
		tales.push_front({"text":told,"time":now,"town":city_id})
		while tales.size()>TALES_KEPT:tales.pop_back()
		city.talesV1=tales

## A long career ends in the friendliest town; a successor takes the road.
## Returns the successor, or {} when the hero keeps going.
static func retire_if_due(state: Dictionary,sys: Dictionary,hero: Dictionary,now: float) -> Dictionary:
	if hero.has("passage") or int(hero.get("party",-1))>=0:return {}
	if now-float(hero.get("careerStartV1",now))<CAREER_SECONDS:return {}
	if str(hero.get("phase",""))!="roam" or not hero.get("path",[]).is_empty() or wounded(state,hero):return {}
	var settle: Dictionary={}
	var best:=-1
	for city: Dictionary in state.get("cities",[]):
		if city.get("districtOf")!=null:continue
		var rank:=int(hero.get("loyalty",{}).get(str(int(city.id)),{}).get("rank",-1))
		if int(city.id)==int(hero.get("home",-1)):rank=maxi(rank,0)
		if rank>best:best=rank;settle=city
	if settle.is_empty():return {}
	var retired: Array=sys.get("retiredV1",[])
	retired.append({"id":int(hero.id),"name":str(hero.name),"town":int(settle.id),"time":now,"renown":renown(hero),"level":int(RPG.stats(hero).level)})
	sys.retiredV1=retired
	tale(state,int(settle.id),TranslationServer.translate("%s hung up the sword in %s after %d deeds.") % [str(hero.name),str(settle.name),renown(hero)],now)
	var used: Array=[]
	for other: Dictionary in sys.get("heroes",[]):used.append(str(other.name))
	for old: Dictionary in retired:used.append(str(old.name))
	var name:=""
	for candidate: String in NAME_POOL:
		if not candidate in used:name=candidate;break
	if name.is_empty():name="%s %d" % [str(hero.name),retired.size()+1]
	var next_id:=int(sys.get("nextIdV1",0))
	for other: Dictionary in sys.get("heroes",[]):next_id=maxi(next_id,int(other.id)+1)
	for old: Dictionary in retired:next_id=maxi(next_id,int(old.id)+1)
	sys.nextIdV1=next_id+1
	var successor:={"id":next_id,"name":name,"age":int(hero.get("age",1)),"c":int(settle.c),"r":int(settle.r),"home":int(settle.id),
		"phase":"roam","path":[],"progress":0.0,"ready":now+30.0,"scout":0,"careerStartV1":now,"foodV1":START_FOOD,"mentorV1":str(hero.name),
		"loyalty":{str(int(settle.id)):{"rank":maxi(0,best),"reason":"The town remembers the hero's mentor."}}}
	return successor
