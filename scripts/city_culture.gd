extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## One saved record per city. No visual or UI callback advances culture.
const Clothes=preload("res://scripts/clothing_economy.gd")
const VENUES={"story_circle":4,"theater":12,"guildhall":4,"library":3}
const STORIES={"founding":3,"growth":4,"bridge":8,"defence":8,"first_fair":5,"first_order":6}
const MAX_GROWTH=.20
const FAIR_LENGTH=180.
const FAIR_COOLDOWN=420.
const SHOW_LENGTH=240.
const SHOW_COOLDOWN=420.
const ORDER_UNITS=10
const ORDER_PRICE=24.
const ORDER_WORK=90.
const ORDER_LIFETIME=720.

static func record(city: Dictionary)->Dictionary:
	if not city.has("cultureV1"):city.cultureV1={"stories":{}}
	return city.cultureV1

static func remember(city:Dictionary,key:String,now:float)->bool:
	if not STORIES.has(key):return false
	var c:=record(city)
	if c.stories.has(key):return false
	c.stories[key]=now
	return true

static func update_stories(city:Dictionary,now:float)->void:
	var realm:Dictionary=city.economy.realms[int(city.team)]
	remember(city,"founding",float(city.get("foundedAt",now)))
	if float(realm.pop)>=8.:remember(city,"growth",now)

static func staffed(building:Dictionary)->bool:
	return Clothes.productive(building) and float(building.get("assigned",0.))>=.5

static func open_venue(buildings:Array,kind:String)->bool:
	for b:Dictionary in buildings:
		if b.get("type","")==kind and staffed(b):return true
	return false

static func performance_venue(buildings:Array)->String:
	for kind:String in ["theater", "story_circle"]:
		if open_venue(buildings,kind):return kind
	return ""

static func score(city:Dictionary,buildings:Array)->Dictionary:
	Aside.breathe()
	var c:Dictionary=city.get("cultureV1",{})
	var story_points:=0
	var venue_points:=0
	var festival:=0
	for key:String in c.get("stories",{}):story_points+=int(STORIES.get(key,0))
	for venue:String in VENUES:
		if open_venue(buildings,venue):venue_points+=int(VENUES[venue])
	if float(c.get("fairLeft",0.))>0. and open_venue(buildings,"market"):festival+=8
	if float(c.get("showLeft",0.))>0. and open_venue(buildings,c.get("showVenue","theater")):festival+=6
	var total:=story_points+venue_points+festival
	return {"total":total,"stories":story_points,"venues":venue_points,"events":festival,"growth":clampf(float(total-3)*.005,0.,MAX_GROWTH)}

static func growth_bonus(city:Dictionary,buildings:Array,supplied:bool,free_homes:float)->float:
	if not supplied or free_homes<1.:return 0.
	return float(score(city,buildings).growth)

static func reason_fair(city:Dictionary,buildings:Array)->String:
	var c:Dictionary=city.get("cultureV1",{})
	if not open_venue(buildings,"market"):return "A ready, staffed market is required."
	if float(c.get("fairCooldown",0.))>0.:return "The market is not ready to host another fair yet."
	var realm:Dictionary=city.economy.realms[int(city.team)]
	if realm.get("needsShortage",false) or float(realm.resources.get("bread",0.))<2.+float(realm.pop)*preload("res://scripts/food_rations.gd").PER_RESIDENT_MINUTE:
		return "Keep one minute of bread for residents, plus 2 bread for the fair."
	return ""

static func tailor(buildings:Array)->Dictionary:
	var selected:Dictionary={}
	for b:Dictionary in buildings:
		if b.get("type","")!="tailor" or not staffed(b):continue
		if selected.is_empty() or int(b.get("tailorOrderV1",0))>int(selected.get("tailorOrderV1",0)):selected=b
	return selected

static func host_fair(city:Dictionary,buildings:Array,age:int,now:float,buyer:Dictionary)->Dictionary:
	Aside.breathe()
	var reason:=reason_fair(city,buildings)
	if not reason.is_empty():return {"error":reason}
	var c:=record(city)
	var stock:Dictionary=city.economy.realms[int(city.team)].resources
	stock.bread=float(stock.get("bread",0.))-2.
	c.fairLeft=FAIR_LENGTH;c.fairCooldown=FAIR_COOLDOWN
	remember(city,"first_fair",now)
	var worker:=tailor(buildings)
	if age<1 or buyer.is_empty() or worker.is_empty() or c.has("order"):return {"order":false}
	var wallet:Dictionary=buyer.get("villageEconomy",{}).get("stock",{})
	if float(wallet.get("gold",0.))<ORDER_PRICE:return {"order":false}
	var era:=clampi(age,0,6)
	var design:Dictionary={}
	var saved:Dictionary=worker.get("tailorOutfits",{})
	for key:String in saved:
		if key.begins_with("%d_"%era):design[key]=saved[key].duplicate(true)
	var recipe:=Clothes.recipe(era,int(worker.get("tailorQualityV1",0)),design,ORDER_UNITS)
	Clothes.add_cost(recipe.cost,"wool_cloth",float(ORDER_UNITS)*.22)
	c.order={"buyer":str(buyer.id),"cost":recipe.cost,"quality":recipe.quality,"units":ORDER_UNITS,
		"price":ORDER_PRICE,"progress":0.,"left":ORDER_LIFETIME,"priority":false,"status":"local_first"}
	return {"order":true}

static func reason_show(city:Dictionary,buildings:Array)->String:
	var c:Dictionary=city.get("cultureV1",{})
	if performance_venue(buildings).is_empty():return "A ready, staffed Story Circle or Theater is required."
	if c.get("stories",{}).is_empty():return "The city has no story to perform."
	if float(c.get("showCooldown",0.))>0.:return "The next performance is still being prepared."
	if float(city.economy.realms[int(city.team)].resources.get("gold",0.))<4.:return "A performance costs 4 gold."
	return ""

static func perform(city:Dictionary,buildings:Array,story:String)->String:
	Aside.breathe()
	var reason:=reason_show(city,buildings)
	if not reason.is_empty():return reason
	var c:=record(city)
	if not c.stories.has(story):return "This story is not recorded here."
	var stock:Dictionary=city.economy.realms[int(city.team)].resources
	stock.gold=float(stock.get("gold",0.))-4.
	c.showVenue=performance_venue(buildings)
	c.showStory=story;c.showLeft=SHOW_LENGTH;c.showCooldown=SHOW_COOLDOWN
	return ""

static func export_priority(city:Dictionary,buildings:Array)->bool:
	var o:Dictionary=city.get("cultureV1",{}).get("order",{})
	if o.is_empty() or not o.get("priority",false) or float(o.get("progress",0.))>=ORDER_WORK:return false
	if not open_venue(buildings,"market") or tailor(buildings).is_empty():return false
	var stock:Dictionary=city.economy.realms[int(city.team)].resources
	return Clothes.can_pay(stock,o.cost)

# Returns an event key only when work is transferred or an order expires.
# The path callable is the real road planner; no gold or clothes are created.
static func tick(city:Dictionary,buildings:Array,dt:float,now:float,lookup:Callable,path:Callable,revision:int)->String:
	Aside.breathe()
	if dt<=0.:return ""
	update_stories(city,now)
	var c:=record(city)
	if not c.stories.has("bridge"):
		for b:Dictionary in buildings:
			if b.get("type","")=="bridge" and b.get("ready",false) and float(b.get("hp",0.))>0.:
				remember(city,"bridge",now);break
	for k:String in ["fairLeft","fairCooldown","showLeft","showCooldown"]:
		if c.has(k):c[k]=maxf(0.,float(c[k])-dt)
	var o:Dictionary=c.get("order",{})
	if o.is_empty():return ""
	o.left=float(o.left)-dt
	var buyer:Dictionary=lookup.call(str(o.buyer))
	if float(o.left)<=0. or buyer.is_empty():
		c.erase("order");return "order_expired"
	if not o.get("priority",false):o.status="local_first";return ""
	if not open_venue(buildings,"market"):o.status="market";return ""
	var stock:Dictionary=city.economy.realms[int(city.team)].resources
	if not Clothes.can_pay(stock,o.cost):o.status="materials";return ""
	if float(o.progress)<ORDER_WORK:
		var b:=tailor(buildings)
		if b.is_empty():o.status="tailor";return ""
		o.status="work"
		o.progress=minf(ORDER_WORK,float(o.progress)+dt*clampf(float(b.get("efficiency",b.assigned)),0.,1.))
	if float(o.progress)<ORDER_WORK:return ""
	if int(o.get("routeRevision",-1))!=revision or now>=float(o.get("nextRouteCheck",0.)):
		var connection:Variant=path.call(buyer,city,int(city.team))
		o.routeOpen=connection is Array and connection.size()<=25
		o.routeRevision=revision;o.nextRouteCheck=now+15.
	if not o.get("routeOpen",false):o.status="route";return ""
	var wallet:Dictionary=buyer.get("villageEconomy",{}).get("stock",{})
	if float(wallet.get("gold",0.))<float(o.price):o.status="buyer_gold";return ""
	Clothes.spend(stock,o.cost)
	wallet.gold=float(wallet.gold)-float(o.price)
	stock.gold=float(stock.get("gold",0.))+float(o.price)
	buyer.fairOutfitsV1=int(buyer.get("fairOutfitsV1",0))+int(o.units)
	c.lastTrade={"buyer":o.buyer,"units":o.units,"gold":o.price,"time":now}
	c.erase("order");remember(city,"first_order",now)
	return "order_done"
