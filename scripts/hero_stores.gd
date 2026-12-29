extends RefCounted
## A stop on the road uses the same item definitions, recipes and local
## counters as a visit on foot. Only the hero's own bag can pay a recipe.
const Pack=preload("res://scripts/hero_loadout.gd")
const Kit=Pack.Kit
const Items=Pack.Items
const Vendors=preload("res://scripts/hero_outfitters.gd")
const Journey=preload("res://scripts/player_journey.gd")
const Population=preload("res://scripts/game_population.gd")
const CHECK_EVERY:=24.
const GATHER_EVERY:=48.
const REPAIR_BELOW:=69
const RESERVE:={"wood":3,"flint":2,"game":2,"herb":3,"hide":2,"cloth":2}

static func note(p:Dictionary,action:String,text:String)->void:
	if text.is_empty():return
	p[action]=int(p.get(action,0))+1
	p.lastAction=text

static func accessible(state:Dictionary,hero:Dictionary,city:Dictionary)->bool:
	if city.is_empty() or city.get("besieged",false):return false
	for home:Dictionary in state.get("cities",[]):
		if int(home.id)==int(hero.get("home",-1)):
			return Journey.Diplomacy.merchant_access(state,int(home.team),city)
	return false

static func can_visit(state:Dictionary,hero:Dictionary,city:Dictionary)->bool:
	return not hero.has("passage") and not city.is_empty() and int(city.c)==int(hero.c) and int(city.r)==int(hero.r) and accessible(state,hero,city)

## Share the on-foot search, cooldown, skill yield and pack-capacity checks.
## A tile crossing does not generate a new world or reset its depleted herds.
static func forage(state:Dictionary,hero:Dictionary,now:float)->bool:
	var p:Dictionary=hero.rpg
	if now<float(p.get("gatherAt",0.)) or float(p.stamina)<4.:return false
	p.gatherAt=now+GATHER_EVERY
	var tile:=Vector2i(hero.c,hero.r)
	var world:=Journey.world_at(state,tile)
	if world.get("resources",[]).is_empty():return false
	if not p.has("picked"):p.picked={}
	if not p.has("tallies"):p.tallies={}
	if not p.has("herbs"):p.herbs=0
	p.chapter="roam"
	if float(hero.get("foodV1",0.))<1. and Kit.count(p,"game")==0 and Kit.count(p,"ration")==0:
		if hunt(world,p,now):return true
	var needs:=["herb","wood","flint"]
	needs.sort_custom(func(a,b):return Kit.count(p,a)<Kit.count(p,b))
	for id:String in needs:
		if Kit.count(p,id)>=int(RESERVE[id])+1:continue
		var candidate:=Journey.find_source(state,p,tile,Vector2.ZERO,149.,id)
		if candidate.is_empty():continue
		var weight:=Kit.weight(p)
		var message:=Journey.gather(state,p,tile,candidate.at)
		if Kit.weight(p)<=weight:return false
		note(p,"gathered",message)
		Pack.spend(p)
		return true
	return false

## Hunt only to feed a hungry traveller, never claim a farmer's catch or
## finish a herd already wounded by the player. Keep a breeding reserve.
static func hunt(world:Dictionary,p:Dictionary,now:float)->bool:
	if not Kit.can_add(p,"game") or float(p.stamina)<20.:return false
	var busy:={}
	for worker:Dictionary in world.get("workers",{}).values():
		if worker.has("resourceId"):busy[int(worker.resourceId)]=true
	for animal:Dictionary in world.get("resources",[]):
		if animal.get("kind")!="game" or animal.get("cleared",false) or animal.get("removed",false):continue
		if Population.species(animal) not in ["hare","deer","reindeer","antelope"]:continue
		if busy.has(int(animal.get("id",-1))) or float(animal.get("heroHunt",{}).get("until",0.))>now:continue
		var room:=Population.room(animal)
		var amount:=float(animal.get("amount",0.))
		if amount<maxf(8.,room*.65):continue
		if not Pack.good_weapon(p,Kit.stack(p,int(p.gear.weapon))):return false
		if not Kit.add(p,"game"):return false
		Pack.strike({"rpg":p})
		animal.amount=amount-maxf(4.,room*.25)
		animal.heroHunt={"hp":0.,"until":now+47.}
		note(p,"gathered",Kit.title("game"))
		return true
	return false

static func can_make(p:Dictionary,id:String,sites:Array)->bool:
	if not Items.RECIPES.has(id) or int(Kit.item(id).age)>int(p.age) or not Kit.skill_ready(p,id):return false
	if Vendors.can_craft_at(id,""):return true
	for site:String in sites:
		if Vendors.can_craft_at(id,site):return true
	return false

static func make(p:Dictionary,id:String,sites:Array)->bool:
	if not can_make(p,id,sites) or not Kit.can_craft(p,id,p.age):return false
	var before:=Kit.count(p,id)
	var text:=Kit.craft(p,id,p.age)
	if Kit.count(p,id)<=before:return false
	note(p,"crafted",text)
	Pack.choose(p)
	return true

static func workshop_order(p:Dictionary,hero:Dictionary)->Array:
	var wants:=[]
	var armed:=Kit.equipped(p,"weapon")
	var preferred:=Pack.issued_weapon(hero,int(p.age))
	var ammo:=str(Kit.item(preferred).ammo)
	if float(hero.get("foodV1",0.))<2. and Kit.count(p,"ration")==0:wants.append("ration")
	if ammo!="" and Kit.count(p,ammo)<4:wants.append(ammo)
	if (armed.is_empty() or armed.ammo!="") and Kit.count(p,"knife_flint")==0:wants.append("knife_flint")
	if Kit.count(p,"bandage")==0:wants.append("bandage")
	if armed.get("id","")!=preferred and Kit.count(p,preferred)==0:wants.append(preferred)
	if Kit.equipped(p,"feet").is_empty() and Kit.count(p,"hide_boots")==0:wants.append("hide_boots")
	if Kit.equipped(p,"shield").is_empty() and ammo=="" and int(p.age)<4:wants.append("hide_shield")
	if Kit.equipped(p,"charm").is_empty() and Kit.count(p,"fang")>=2:wants.append("fang_necklace")
	return wants

static func in_field(hero:Dictionary)->void:
	var p:Dictionary=hero.rpg
	for id:String in workshop_order(p,hero):
		if make(p,id,[]):break

static func offer(state:Dictionary,city:Dictionary,p:Dictionary,sites:Array,id:String,quantity:=1)->Dictionary:
	if not Kit.can_add(p,id,quantity):return {}
	var best:={}
	for site:String in sites:
		var q:=Vendors.quote(state,city,p,site,id)
		var price:=int(q.get("price",0))
		if price<=0 or price*quantity>int(p.gold) or int(q.get("available",0))<quantity:continue
		if best.is_empty() or price<int(best.price):best={"site":site,"price":price}
	return best

static func buy(state:Dictionary,city:Dictionary,p:Dictionary,sites:Array,id:String)->bool:
	var deal:=offer(state,city,p,sites,id)
	if deal.is_empty():return false
	var count:=Kit.count(p,id)
	var text:=Vendors.buy(state,city,p,deal.site,id)
	if Kit.count(p,id)<=count:return false
	note(p,"purchases",text)
	return true

## Reserve the whole recipe before the first purchase. The inputs must fit
## together, and the finished batch must fit after the inputs are consumed.
static func supply(state:Dictionary,city:Dictionary,p:Dictionary,sites:Array,id:String)->bool:
	if not can_make(p,id,sites):return false
	var bill:=0
	var missing:=[]
	var preview:Dictionary={}
	for material:String in Items.RECIPES[id]:
		var quantity:=int(Items.RECIPES[id][material])-Kit.count(p,material)
		if quantity<=0:continue
		if int(p.gold)<=0:return false
		var sale:=offer(state,city,p,sites,material,quantity)
		if sale.is_empty():return false
		bill+=int(sale.price)*quantity
		if bill>int(p.gold):return false
		if preview.is_empty():
			preview=p.duplicate()
			preview.bag=p.bag.duplicate(true)
		if not Kit.add(preview,material,quantity):return false
		for i in quantity:missing.append({"id":material,"site":sale.site})
	if not preview.is_empty() and not Kit.can_craft(preview,id,p.age):return false
	for order:Dictionary in missing:
		if not buy(state,city,p,[order.site],order.id):return false
	return make(p,id,sites)

static func repair_offer(state:Dictionary,city:Dictionary,p:Dictionary,sites:Array)->Dictionary:
	var best:Dictionary={}
	for s:Dictionary in p.bag:
		if int(s.wear)>REPAIR_BELOW:continue
		if not best.is_empty() and int(best.item.wear)<=int(s.wear):continue
		for site:String in sites:
			var price:=Vendors.repair_price(state,city,p,site,s.uid)
			if price<=0 or price>int(p.gold):continue
			best={"site":site,"item":s}
			break
	return best

static func mend(state:Dictionary,city:Dictionary,p:Dictionary,sites:Array)->bool:
	var job:=repair_offer(state,city,p,sites)
	if job.is_empty():return false
	var text:=Vendors.repair(state,city,p,job.site,job.item.uid)
	if int(job.item.wear)<100:return false
	note(p,"repairs",text)
	Pack.choose(p)
	return true

## Surplus gathered on this journey can pay for tools on the next one.
## Do not sell the last backup for a ranged weapon or any quest property.
static func surplus(state:Dictionary,city:Dictionary,p:Dictionary,sites:Array,wanted:Array)->bool:
	var reserved:={}
	for id:String in wanted:
		for material:String in Items.RECIPES.get(id,{}):
			reserved[material]=int(reserved.get(material,0))+int(Items.RECIPES[id][material])
	for s:Dictionary in p.bag:
		var item:=Kit.item(s.id)
		if item.kind=="material":
			if not RESERVE.has(s.id) or Kit.count(p,s.id)<=maxi(int(RESERVE[s.id]),int(reserved.get(s.id,0))):continue
		elif item.kind in ["armor","weapon"] and not Kit.is_equipped(p,s.uid):
			var active:=Kit.equipped(p,item.slot)
			if active.is_empty() or int(active.age)<=int(item.age):continue
			if item.kind=="weapon" and (active.ammo=="")!=(item.ammo==""):continue
		else:continue
		for site:String in sites:
			if Vendors.sell_price(state,city,p,site,s.uid)<=0:continue
			var before:=int(p.gold)
			var line:=Vendors.sell(state,city,p,site,s.uid)
			if int(p.gold)<=before:continue
			note(p,"sales",line)
			return true
	return false

static func shop(state:Dictionary,hero:Dictionary,city:Dictionary)->void:
	if not can_visit(state,hero,city):return
	var p:Dictionary=hero.rpg
	var sites:=Vendors.sites(city)
	if sites.is_empty():return
	var wanted:=workshop_order(p,hero)
	surplus(state,city,p,sites,wanted)
	if int(p.gold)>0 and mend(state,city,p,sites):
		hero.wearV1=0
		wanted=workshop_order(p,hero)
	for id:String in wanted:
		if supply(state,city,p,sites,id):break
		if int(p.gold)>0 and buy(state,city,p,sites,id):
			Pack.choose(p)
			break
	if int(p.gold)>0:
		# Use an actual counter for later-era pieces without a field recipe.
		for id:String in [Items.BODY[p.age],Items.HEAD[p.age]]:
			var d:=Kit.item(id)
			var old:=Kit.equipped(p,d.slot)
			if old.get("id","")==id or Kit.count(p,id)>0:continue
			if buy(state,city,p,sites,id):
				Pack.choose(p)
				break
	hero.questGold=int(p.gold)
	p.lastTown=int(city.id)

## No in-flight buying, no empty-wallet wait loop. A stop never cancels
## a journey, assignment, private recovery, or a request for protection.
static func stop(state:Dictionary,hero:Dictionary,city:Dictionary,now:float)->void:
	if not Pack.initialized(hero) or hero.has("passage") or int(hero.get("party",-1))>=0:return
	var p:Dictionary=hero.rpg
	if now<float(p.get("stopAt",0.)) and int(p.get("lastTown",-1))==int(city.get("id",-1)):return
	p.stopAt=now+CHECK_EVERY
	p.lastTown=int(city.get("id",-1))
	if not city.is_empty() and not can_visit(state,hero,city):return
	if hero.phase=="roam" or hero.phase=="commission":
		forage(state,hero,now)
		in_field(hero)
		Pack.mend_wounds(p)
	if not city.is_empty() and hero.phase=="roam":shop(state,hero,city)
