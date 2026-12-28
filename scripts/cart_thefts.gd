extends RefCounted
## A goblin ambushes a real merchant cart on its road and carries part of the
## actual load to its hideout. The merchant may turn to a free roaming hero
## nearby. The hero decides alone: catch the thief on the way, slip into the
## hideout while the goblins sleep, or give up. Only goods actually recovered
## go back, and they go to the cart's owner, never to a town store by default.
## No notice, no order from the player and no payment from a town treasury.
## Every record is JSON-safe and lives in the saved game state.
const Movement=preload("res://scripts/world_movement.gd")
const VillageLife=preload("res://scripts/mythic_village_life.gd")
const RPG=preload("res://scripts/hero_progression.gd")
const HeroLife=preload("res://scripts/hero_life.gd")

## Tiles between the hideout and a road tile where a goblin will lie in wait.
const AMBUSH_RANGE:=5.0
## Road steps ahead of the cart that a goblin considers.
const AMBUSH_LOOKAHEAD:=14
## Longest goblin walk to an ambush point, in map steps.
const AMBUSH_WALK:=6
## A goblin gives up waiting for a cart after this many seconds.
const AMBUSH_PATIENCE:=180.0
## A goblin takes at most this many units of one good, and at most this share.
const THEFT_UNITS:=6.0
const THEFT_SHARE:=.4
## The merchant only asks heroes within this many tiles of the theft.
const ASK_RANGE:=6
## Longest hero route to the thief or the hideout.
const HERO_ROUTE:=12
## A theft that no hero takes up within this time is lost for good.
const OPEN_SECONDS:=900.0
## A hero gives up a search after this long.
const SEARCH_SECONDS:=600.0

static func data(state: Dictionary) -> Dictionary:
	if not state.get("cartTheftsV1") is Dictionary:
		state.cartTheftsV1={"next":1,"incidents":[]}
	return state.cartTheftsV1

static func incidents(state: Dictionary) -> Array:
	return state.get("cartTheftsV1",{}).get("incidents",[])

static func incident(state: Dictionary,id: int) -> Dictionary:
	for item: Dictionary in incidents(state):
		if int(item.id)==id:return item
	return {}

static func tile(value: Dictionary) -> Vector2i:
	return Vector2i(int(value.c),int(value.r))

static func steps(a: Dictionary,b: Dictionary) -> int:
	return maxi(absi(int(a.c)-int(b.c)),absi(int(a.r)-int(b.r)))

static func shipment(state: Dictionary,id: Variant) -> Dictionary:
	for cargo: Dictionary in state.get("shipments",[]):
		if str(cargo.get("id",""))==str(id):return cargo
	return {}

static func town(state: Dictionary,id: int) -> Dictionary:
	for city: Dictionary in state.get("cities",[]):
		if int(city.get("id",-1))==id:return city
	return {}

## Ordinary land carts: a family's material order or a town's purchase.
## Free traders and exchange carts settle differently and are left alone.
static func eligible_cart(cargo: Dictionary) -> bool:
	if not cargo.has("c") or not cargo.has("r") or cargo.get("mode","road")!="road":return false
	if cargo.has("traderId") or cargo.has("exchangeCity") or cargo.get("blocked",false):return false
	if cargo.get("goods",{}).is_empty() or cargo.get("path",[]).is_empty():return false
	return cargo.get("merchantV87",false) or cargo.has("privateFamily")

## Seconds before the cart stands on its path step `index` (0 = the next step).
static func cart_eta(cargo: Dictionary,index: int) -> float:
	var seconds:=float(cargo.get("restLeft",0.0))-float(cargo.get("travelClock",0.0))
	var from:=tile(cargo)
	for i in index+1:
		var step: Dictionary=cargo.path[i]
		seconds+=Movement.duration(from,tile(step),3.0)
		from=tile(step)
	return seconds

## Picks a road tile near the hideout that a cart reaches after the goblin.
## `route_fn(a,b)` returns the goblin's walking path as {c,r} steps.
static func plan_ambush(state: Dictionary,site: Dictionary,now: float,step_time: float,route_fn: Callable) -> Dictionary:
	var best: Dictionary={}
	var best_wait:=INF
	for cargo: Dictionary in state.get("shipments",[]):
		if not eligible_cart(cargo):continue
		if float(site.get("truceUntil",{}).get(str(int(cargo.get("team",0))),0.))>now:continue
		var claimed:=false
		for raid: Dictionary in state.get("mythicWorld",{}).get("raids",[]):
			if str(raid.get("cartTarget",""))==str(cargo.id):claimed=true;break
		if claimed:continue
		var path: Array=cargo.path
		for i in mini(path.size(),AMBUSH_LOOKAHEAD):
			var spot: Dictionary=path[i]
			if Vector2(tile(spot)-tile(site)).length()>AMBUSH_RANGE:continue
			var walk: Array=route_fn.call(site,spot)
			if walk.size()>AMBUSH_WALK or (walk.is_empty() and tile(site)!=tile(spot)):continue
			var wait:=cart_eta(cargo,i)-float(walk.size())*step_time
			if wait<4.0 or wait>AMBUSH_PATIENCE:continue
			if wait<best_wait:
				best_wait=wait
				best={"cart":cargo,"spot":{"c":int(spot.c),"r":int(spot.r)},"path":walk}
			break
	return best

## Fills a goblin raid record for an ambush. The caller adds it to the raid list.
static func ambush_raid(raid: Dictionary,plan: Dictionary,now: float) -> void:
	var cargo: Dictionary=plan.cart
	raid.path=plan.path
	raid.target=-1
	raid.team=int(cargo.get("team",0))
	raid.cartTarget=str(cargo.id)
	raid.ambushC=int(plan.spot.c);raid.ambushR=int(plan.spot.r)
	raid.targetC=int(plan.spot.c);raid.targetR=int(plan.spot.r)
	raid.lurkUntil=now+AMBUSH_PATIENCE

## Advances an ambush raid. Returns "home" when the goblin has reached its
## hideout, "away" while it is travelling or waiting.
static func advance(state: Dictionary,raid: Dictionary,site: Dictionary,dt: float,now: float,route_fn: Callable) -> String:
	if raid.phase=="lurk":
		var cargo:=shipment(state,raid.cartTarget)
		var spot:={"c":int(raid.ambushC),"r":int(raid.ambushR)}
		if not cargo.is_empty() and tile(cargo)==tile(spot):
			strike(state,raid,cargo,now)
			go_home(raid,site,route_fn)
			return "away"
		# The cart took another road, arrived early or is gone.
		var ahead:=false
		if not cargo.is_empty():
			for step: Dictionary in cargo.get("path",[]):
				if tile(step)==tile(spot):ahead=true;break
		if not ahead or now>=float(raid.lurkUntil):
			go_home(raid,site,route_fn)
		return "away"
	raid.travel=float(raid.get("travel",0.0))+dt
	while float(raid.travel)>=float(raid.stepTime) and not raid.path.is_empty():
		raid.travel=float(raid.travel)-float(raid.stepTime);raid.fromC=raid.c;raid.fromR=raid.r
		var next: Dictionary=raid.path.pop_front();raid.c=next.c;raid.r=next.r
	if not raid.path.is_empty():return "away"
	raid.travel=0.0
	if raid.phase=="outbound":
		raid.phase="lurk"
		return "away"
	return "home"

static func go_home(raid: Dictionary,site: Dictionary,route_fn: Callable) -> void:
	raid.phase="returning";raid.travel=0.0
	raid.path=route_fn.call(raid,site)

## Takes part of the cart's real load. One ambush in four fails: the goblin
## is spotted and flees empty-handed.
static func strike(state: Dictionary,raid: Dictionary,cargo: Dictionary,now: float) -> void:
	raid.struckAt=now
	var frontier=preload("res://scripts/mythic_frontier.gd")
	if posmod(hash(str(raid.id)),4)==0 or frontier.patrol(state,cargo,int(cargo.get("team",0)),now) or frontier.escorted(state,cargo,int(cargo.get("team",0))):
		raid.theftFailed=true
		return
	var goods: Dictionary=cargo.goods
	var keys: Array=goods.keys()
	keys.sort()
	var chosen:=""
	for key: String in keys:
		if float(goods[key])>=1.0 and (chosen.is_empty() or float(goods[key])>float(goods[chosen])):chosen=key
	if chosen.is_empty():return
	var amount:=minf(THEFT_UNITS,floorf(float(goods[chosen])*THEFT_SHARE))
	if amount<1.0:amount=1.0
	goods[chosen]=float(goods[chosen])-amount
	if float(goods[chosen])<=0.0000001:goods.erase(chosen)
	raid.cargo[chosen]=float(raid.cargo.get(chosen,0.0))+amount
	var sys:=data(state)
	var id:=int(sys.next);sys.next=id+1
	var owner:={"city":int(cargo.get("to",-1)),"team":int(cargo.get("team",0))}
	if cargo.has("privateFamily"):owner.family=str(cargo.privateFamily)
	raid.theftId=id
	sys.incidents.append({"id":id,"raid":str(raid.id),"site":int(raid.site),"cart":str(cargo.id),"owner":owner,
		"goods":{chosen:amount},"c":int(cargo.c),"r":int(cargo.r),"at":now,"status":"fleeing","hero":-1,
		"expires":now+OPEN_SECONDS,"recovered":{},"returned":{}})

## A goblin raiding a town store may instead take a family's own building
## materials. That loss is the family's, so it stays a private matter: the
## family may turn to a hero, and the town store is untouched. Returns true
## when the goblin took private goods.
static func steal_private(state: Dictionary,raid: Dictionary,city: Dictionary,now: float) -> bool:
	if posmod(hash(str(raid.id)+":private"),2)!=0:return false
	var accounts: Dictionary=city.get("familyAccounts",{})
	var families: Array=accounts.keys()
	families.sort()
	for family in families:
		var held: Dictionary=accounts[family].get("privateMaterials",{})
		var keys: Array=held.keys()
		keys.sort()
		for key: String in keys:
			if float(held[key])<2.0:continue
			var amount:=minf(THEFT_UNITS,floorf(float(held[key])*THEFT_SHARE))
			if amount<1.0:amount=1.0
			held[key]=float(held[key])-amount
			raid.cargo[key]=float(raid.cargo.get(key,0.0))+amount
			var sys:=data(state)
			var id:=int(sys.next);sys.next=id+1
			raid.theftId=id
			sys.incidents.append({"id":id,"raid":str(raid.id),"site":int(raid.site),"cart":"","owner":{"city":int(city.id),"team":int(city.team),"family":str(family)},
				"goods":{key:amount},"c":int(city.c),"r":int(city.r),"at":now,"status":"fleeing","hero":-1,
				"expires":now+OPEN_SECONDS,"recovered":{},"returned":{},"private":"family store"})
			return true
	return false

## A hideout that has hoarded much stolen family and merchant goods is no
## longer a private matter: the nearest town hears of it as an ordinary threat.
const PUBLIC_HOARD:=24.0
static func grown_public(state: Dictionary,site: Dictionary) -> bool:
	if site.get("publicThreatV1",false):return false
	var hoard:=0.0
	for item: Dictionary in incidents(state):
		if int(item.site)!=int(site.id) or item.status not in ["hidden","lost"]:continue
		for amount in item.goods.values():hoard+=float(amount)
	if hoard<PUBLIC_HOARD:return false
	site.publicThreatV1=true
	return true

## The thief reached its hideout with the load.
static func hidden(state: Dictionary,raid: Dictionary) -> void:
	var item:=incident(state,int(raid.get("theftId",-1)))
	if item.is_empty() or item.status!="fleeing":return
	if raid.get("cargo",{}).is_empty():return
	item.status="hidden"

## Defenders stopped the thief and the load went back onto the cart, or to
## its owner when the cart has already gone.
static func give_back(state: Dictionary,raid: Dictionary) -> void:
	var item:=incident(state,int(raid.get("theftId",-1)))
	var goods: Dictionary=raid.get("cargo",{})
	if goods.is_empty():return
	var owner: Dictionary=item.get("owner",{"city":-1})
	var cargo:=shipment(state,raid.get("cartTarget",""))
	deliver(state,cargo,owner,goods)
	raid.cargo={}
	if not item.is_empty():
		item.status="returned";item.returned=goods.duplicate();item.by="defenders"

## Puts goods back on the cart, or into the owner's own store.
static func deliver(state: Dictionary,cargo: Dictionary,owner: Dictionary,goods: Dictionary) -> String:
	if not cargo.is_empty():
		for key: String in goods:cargo.goods[key]=float(cargo.goods.get(key,0.0))+float(goods[key])
		return "cart"
	var city:=town(state,int(owner.get("city",-1)))
	if city.is_empty() or int(city.get("team",-1))!=int(owner.get("team",-2)):return ""
	if owner.has("family"):
		var wallet: Dictionary=city.get("familyAccounts",{}).get(str(owner.family),{})
		if wallet.is_empty():return ""
		if not wallet.has("privateMaterials"):wallet.privateMaterials={}
		for key: String in goods:wallet.privateMaterials[key]=float(wallet.privateMaterials.get(key,0.0))+float(goods[key])
		return "family"
	var realms: Array=city.get("economy",{}).get("realms",[])
	var team:=int(city.team)
	if team<0 or team>=realms.size():return ""
	var stock: Dictionary=realms[team].resources
	for key: String in goods:stock[key]=float(stock.get(key,0.0))+float(goods[key])
	return "town"

static func raid_for(state: Dictionary,id: String) -> Dictionary:
	for raid: Dictionary in state.get("mythicWorld",{}).get("raids",[]):
		if str(raid.id)==id:return raid
	return {}

static func site_for(state: Dictionary,id: int) -> Dictionary:
	for site: Dictionary in state.get("mythicWorld",{}).get("sites",[]):
		if int(site.id)==id:return site
	return {}

## Closes thefts nobody took up in time. Their goods stay in the hideout.
static func expire(state: Dictionary,now: float) -> void:
	for item: Dictionary in incidents(state):
		if item.status in ["fleeing","hidden"] and int(item.hero)<0 and now>=float(item.expires):
			item.status="lost"
	var list: Array=incidents(state)
	while list.size()>60:
		var removed:=false
		for i in list.size():
			if list[i].status in ["lost","returned"]:list.remove_at(i);removed=true;break
		if not removed:break

## Where the hero has to go next for this theft.
static func target(state: Dictionary,item: Dictionary) -> Dictionary:
	if item.status=="carried":
		var cargo:=shipment(state,item.cart)
		if not cargo.is_empty() and cargo.get("mode","road")!="sea":return {"c":int(cargo.c),"r":int(cargo.r)}
		var city:=town(state,int(item.owner.get("city",-1)))
		if city.is_empty():return {}
		return {"c":int(city.c),"r":int(city.r)}
	if item.status=="fleeing":
		var raid:=raid_for(state,str(item.raid))
		if not raid.is_empty() and not raid.get("cargo",{}).is_empty():return {"c":int(raid.c),"r":int(raid.r)}
	var site:=site_for(state,int(item.site))
	if site.is_empty():return {}
	return {"c":int(site.c),"r":int(site.r)}

## A merchant asks the closest free hero. The hero only takes the job when a
## road leads to the thief or the hideout.
static func offer(state: Dictionary,hero: Dictionary,pathfinder: Callable) -> Dictionary:
	var best: Dictionary={}
	var best_length:=INF
	for item: Dictionary in incidents(state):
		if item.status not in ["fleeing","hidden"] or int(item.hero)>=0:continue
		if steps(hero,item)>HeroLife.ask_range(hero,ASK_RANGE):continue
		var goal:=target(state,item)
		if goal.is_empty():continue
		var path: Variant=[] if tile(hero)==tile(goal) else pathfinder.call(hero,goal,int(item.owner.get("team",0)))
		if not path is Array or path.size()>HeroLife.route_limit(hero,HERO_ROUTE):continue
		var length:=float(path.size())+float(int(item.id)%7)*.01
		if length<best_length:
			best_length=length
			best={"incident":item,"path":path.duplicate(true)}
	return best

static func start(hero: Dictionary,item: Dictionary,now: float) -> void:
	item.hero=int(hero.id);item.heroName=str(hero.name);item.searchUntil=now+SEARCH_SECONDS
	hero.phase="recover";hero.recoverId=int(item.id)

## Goblins awake at home. A hero slips in only when few of them are up.
static func awake(state: Dictionary,site: Dictionary) -> int:
	var away: Array=[]
	for raid: Dictionary in state.get("mythicWorld",{}).get("raids",[]):
		if int(raid.site)==int(site.id):away.append(int(raid.get("member",0)))
	var count:=0
	for i in site.get("members",[]).size():
		var member: Dictionary=site.members[i]
		if float(member.get("hp",0))<=0 or i in away:continue
		if str(member.get("duty",""))!="sleep":count+=1
	return count

static func sneak_limit(hero: Dictionary) -> int:
	return HeroLife.sneak_limit(hero)

## Heroes standing at this hideout to help with this theft.
static func helpers(state: Dictionary,item: Dictionary,site: Dictionary) -> Array:
	var found: Array=[]
	for other: Dictionary in state.get("roamingHeroesV1",{}).get("heroes",[]):
		if str(other.get("phase",""))=="assist" and int(other.get("assistIdV1",-1))==int(item.id) and tile(other)==tile(site):found.append(other)
	return found

## The hero is on the thief's or the hideout's tile. Returns a short English
## story line when something happened, or "" while the hero waits.
static func act(state: Dictionary,item: Dictionary,hero: Dictionary,now: float) -> String:
	if item.status=="fleeing":
		var raid:=raid_for(state,str(item.raid))
		if not raid.is_empty() and tile(raid)==tile(hero) and not raid.get("cargo",{}).is_empty():
			item.recovered=raid.cargo.duplicate()
			raid.cargo={}
			item.status="carried"
			HeroLife.deed(hero)
			return TranslationServer.translate("%s caught the goblin thief on the road and took back the stolen load.") % str(hero.name)
		return ""
	if item.status!="hidden":return ""
	var site:=site_for(state,int(item.site))
	if site.is_empty() or tile(site)!=tile(hero):return ""
	if not item.has("waitingSince"):item.waitingSince=now
	var partners:=helpers(state,item,site)
	var limit:=sneak_limit(hero)
	for partner: Dictionary in partners:limit+=sneak_limit(partner)
	var waking:=awake(state,site)
	if waking>limit:
		# A bold hero alone may try one waking goblin too many after a while.
		var risky:=HeroLife.temper(hero)=="bold" and partners.is_empty() and waking==limit+1 and now-float(item.waitingSince)>=60.0
		if not risky:return ""
		if posmod(hash(str(item.id)+":"+str(hero.id)),3)==0:
			HeroLife.wound(state,hero)
			item.hero=-1;item.erase("heroName");item.erase("waitingSince")
			hero.erase("recoverId");hero.phase="roam"
			return TranslationServer.translate("%s was caught sneaking into the goblin hideout and fled wounded.") % str(hero.name)
	var loot: Dictionary=site.get("loot",{})
	var found: Dictionary={}
	for key: String in item.goods:
		var amount:=minf(float(item.goods[key]),float(loot.get(key,0.0)))
		if amount<=0.0:continue
		loot[key]=float(loot[key])-amount
		if float(loot[key])<=0.0000001:loot.erase(key)
		found[key]=amount
	HeroLife.deed(hero)
	var names:=str(hero.name)
	for partner: Dictionary in partners:
		HeroLife.deed(partner)
		RPG.reward(partner,"cart_theft_help:"+str(int(item.id)),"quest",1)
		partner.erase("assistIdV1");partner.phase="roam";partner.ready=now+12.0
		names=TranslationServer.translate("%s and %s") % [names,str(partner.name)]
	if found.is_empty():
		item.status="lost"
		return TranslationServer.translate("%s slipped into the goblin hideout, but the stolen goods were already gone.") % names
	item.recovered=found
	item.status="carried"
	return TranslationServer.translate("%s slipped into the goblin hideout while the goblins slept and carried the goods out.") % names

## A hero waiting at a hideout asks a free hero nearby to come and help.
static func call_partner(state: Dictionary,item: Dictionary,hero: Dictionary,now: float,pathfinder: Callable) -> Dictionary:
	if item.get("partnerAskedV1",false) or not item.has("waitingSince") or now-float(item.waitingSince)<30.0:return {}
	item.partnerAskedV1=true
	var site:=site_for(state,int(item.site))
	if site.is_empty():return {}
	var best: Dictionary={}
	var best_path: Array=[]
	for other: Dictionary in state.get("roamingHeroesV1",{}).get("heroes",[]):
		if int(other.id)==int(hero.id) or str(other.get("phase",""))!="roam" or HeroLife.wounded(state,other) or HeroLife.hungry(other):continue
		if steps(other,site)>HeroLife.ask_range(other,ASK_RANGE):continue
		var path: Variant=[] if tile(other)==tile(site) else pathfinder.call(other,site,int(item.owner.get("team",0)))
		if not path is Array or path.size()>HeroLife.route_limit(other,HERO_ROUTE):continue
		if best.is_empty() or path.size()<best_path.size():best=other;best_path=path
	if best.is_empty():return {}
	best.phase="assist";best.assistIdV1=int(item.id)
	return {"hero":best,"path":best_path.duplicate(true)}

## The hero reached the cart or the owner's town with the recovered goods.
static func hand_over(state: Dictionary,item: Dictionary,hero: Dictionary) -> String:
	if item.status!="carried":return ""
	var cargo:=shipment(state,item.cart)
	if not cargo.is_empty() and tile(cargo)!=tile(hero):cargo={}
	var where:=deliver(state,cargo,item.owner,item.recovered)
	if where.is_empty():
		item.status="lost"
		return TranslationServer.translate("%s could not find the owner of the recovered goods.") % str(hero.name)
	item.returned=item.recovered.duplicate()
	item.status="returned";item.by="hero"
	HeroLife.deed(hero)
	var units:=0.0
	for amount in item.returned.values():units+=float(amount)
	return TranslationServer.translate("%s returned %d stolen goods to the %s.") % [str(hero.name),roundi(units),TranslationServer.translate("merchant" if where=="cart" else "family" if where=="family" else "buyer")]

static func give_up(state: Dictionary,item: Dictionary,hero: Dictionary,reason: String) -> String:
	if item.status in ["fleeing","hidden"]:
		item.hero=-1;item.erase("heroName");item.expires=float(state.get("time",0.0))
		item.status="lost"
	elif item.status=="carried":
		# The goods stay with the cart's story only if they reach the owner.
		item.status="lost"
	hero.erase("recoverId")
	return TranslationServer.translate("%s gave up the search: %s") % [str(hero.name),reason]

static func remember(state: Dictionary,item: Dictionary,text: String,now: float) -> void:
	if text.is_empty():return
	item.story=text
	if item.status=="returned":HeroLife.tale(state,int(item.owner.get("city",-1)),text,now)
	if not state.get("heroQuestsV1") is Dictionary:return
	var stories: Array=state.heroQuestsV1.get("stories",[])
	stories.push_front({"key":"cart_theft","city":int(item.owner.get("city",-1)),"text":text,"time":now})
	if stories.size()>48:stories.pop_back()
