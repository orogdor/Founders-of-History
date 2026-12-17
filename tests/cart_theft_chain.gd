extends SceneTree
## A goblin ambushes a merchant cart, and a hero may recover the load.
## Checks the three outcomes the design names: the hero catches the thief on
## the road, the hero slips into the hideout later, and nobody steps in.
## Goods are counted at every step: nothing is created or duplicated.
const Thefts=preload("res://scripts/cart_thefts.gd")
const Heroes=preload("res://scripts/roaming_heroes.gd")
const Campaign=preload("res://scripts/hero_campaign.gd")

var failures:=0
var checks:=0

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func line(a: Dictionary,b: Dictionary) -> Array:
	var result: Array=[]
	var p:=Vector2i(int(a.c),int(a.r));var goal:=Vector2i(int(b.c),int(b.r))
	while p!=goal:
		p+=Vector2i(signi(goal.x-p.x),signi(goal.y-p.y))
		result.append({"c":p.x,"r":p.y})
	return result

func world(hero_at: Variant) -> Dictionary:
	var road: Array=[]
	for c in range(3,13):road.append({"c":c,"r":10})
	var members: Array=[]
	for i in 8:members.append({"hp":90.0,"damage":5.0,"variant":0,"duty":"sleep"})
	var state:={"time":0.0,"ages":[2],
		"cities":[{"id":1,"name":"Harbor","team":0,"c":12,"r":10,"economy":{"realms":[{"resources":{"wine":0.0}}]}}],
		"shipments":[{"id":5,"merchantV87":true,"team":0,"from":2,"to":1,"c":2,"r":10,"mode":"road","goods":{"wine":10.0},"path":road,"travelClock":0.0}],
		"mythicWorld":{"sites":[{"id":7,"kind":"goblin","c":6,"r":12,"members":members,"loot":{},"phase":"idle"}],"raids":[]},
		"heroQuestsV1":{"stories":[]},"roamingHeroesV1":{"heroes":[],"origins":["1"]}}
	if hero_at is Vector2i:
		var hero:={"id":0,"name":"Roog","age":2,"c":hero_at.x,"r":hero_at.y,"home":1,"phase":"roam","path":[],"progress":0.0,"ready":0.0,"loyalty":{},"scout":0}
		Campaign.ensure(state,hero)
		state.roamingHeroesV1.heroes.append(hero)
	return state

func wine_total(state: Dictionary) -> float:
	var total:=float(state.cities[0].economy.realms[0].resources.get("wine",0.0))
	for cargo: Dictionary in state.shipments:total+=float(cargo.goods.get("wine",0.0))
	total+=float(state.mythicWorld.sites[0].loot.get("wine",0.0))
	for raid: Dictionary in state.mythicWorld.raids:total+=float(raid.cargo.get("wine",0.0))
	for item: Dictionary in Thefts.incidents(state):
		if item.status=="carried":total+=float(item.recovered.get("wine",0.0))
	return total

## Runs the world for `seconds`. The cart moves one tile every 75 s, as an
## ox cart off the road does in the game.
func run(state: Dictionary,seconds: float,daytime_after:=INF) -> void:
	var site: Dictionary=state.mythicWorld.sites[0]
	var route_fn:=func(a,b):return line(a,b)
	var cart_clock:=float(state.get("testCartClock",0.0))
	var dt:=2.0
	var t:=0.0
	while t<seconds:
		t+=dt;state.time=float(state.time)+dt
		var now:=float(state.time)
		for m: Dictionary in site.members:m.duty="sleep" if now>=daytime_after else "patrol"
		if state.shipments.size()>0:
			var cargo: Dictionary=state.shipments[0]
			cart_clock+=dt
			if cart_clock>=75.0 and not cargo.path.is_empty():
				cart_clock-=75.0
				var step: Dictionary=cargo.path.pop_front();cargo.c=step.c;cargo.r=step.r
			if cargo.path.is_empty():
				var stock: Dictionary=state.cities[0].economy.realms[0].resources
				for key: String in cargo.goods:stock[key]=float(stock.get(key,0.0))+float(cargo.goods[key])
				state.shipments.clear()
		for raid: Dictionary in state.mythicWorld.raids.duplicate():
			if Thefts.advance(state,raid,site,dt,now,route_fn)=="home":
				Thefts.hidden(state,raid)
				for key: String in raid.cargo:site.loot[key]=float(site.loot.get(key,0.0))+float(raid.cargo[key])
				state.mythicWorld.raids.erase(raid);site.phase="idle"
		Heroes.tick(state,dt,true,func(a,b,_team):return line(a,b),func(_p):return true)
		state.testCartClock=cart_clock
		check(is_equal_approx(wine_total(state),10.0),"wine conserved at %.0f s (%.2f)"%[now,wine_total(state)])

func ambush(state: Dictionary) -> Dictionary:
	var site: Dictionary=state.mythicWorld.sites[0]
	var plan:=Thefts.plan_ambush(state,site,float(state.time),14.0,func(a,b):return line(a,b))
	check(not plan.is_empty(),"a goblin finds a road tile to wait on")
	if plan.is_empty():return {}
	var raid:={"id":"theft-test","site":7,"kind":"goblin","c":6,"r":12,"fromC":6,"fromR":12,"path":[],"travel":0.0,"stepTime":14.0,"phase":"outbound","cargo":{},"variant":0,"member":0}
	Thefts.ambush_raid(raid,plan,float(state.time))
	state.mythicWorld.raids.append(raid)
	return raid

func _initialize() -> void:
	# 1. The hero rests on the thief's way home and catches it there.
	var state:=world(null)
	var raid:=ambush(state)
	var way:=line({"c":raid.ambushC,"r":raid.ambushR},state.mythicWorld.sites[0])
	var hero:={"id":0,"name":"Roog","age":2,"c":int(way[0].c),"r":int(way[0].r),"home":1,"phase":"roam","path":[],"progress":0.0,"ready":0.0,"loyalty":{},"scout":0}
	Campaign.ensure(state,hero)
	state.roamingHeroesV1.heroes.append(hero)
	check(way.size()>=2,"the hideout is more than one step from the road")
	run(state,1200.0)
	var items:=Thefts.incidents(state)
	check(items.size()==1,"one theft was recorded")
	if items.size()==1:
		var item: Dictionary=items[0]
		check(item.status=="returned","caught thief: goods returned (%s)"%item.status)
		check(str(item.get("by",""))=="hero","caught thief: the hero returned them")
		check(float(item.goods.wine)>=1.0 and float(item.goods.wine)<=4.0,"the goblin took part of the real load (%.0f)"%float(item.goods.wine))
	check(is_equal_approx(float(state.cities[0].economy.realms[0].resources.wine),10.0),"the buyer received every unit")
	check(state.heroQuestsV1.stories.size()>=1,"the deed became a story")
	# 2. Nobody steps in: the load stays in the hideout and the theft closes.
	state=world(null)
	ambush(state)
	run(state,2200.0)
	items=Thefts.incidents(state)
	check(items.size()==1 and items[0].status=="lost","without a hero the goods are lost (%s)"%(items[0].status if items.size()==1 else "none"))
	if items.size()==1:
		check(is_equal_approx(float(state.mythicWorld.sites[0].loot.get("wine",0.0)),float(items[0].goods.wine)),"the stolen load lies in the hideout")
	check(state.heroQuestsV1.stories.is_empty(),"no story without a deed")
	# 3. The hero arrives after the thief got home and waits for the goblins
	# to sleep before slipping in.
	state=world(null)
	ambush(state)
	for i in 75:
		run(state,20.0)
		items=Thefts.incidents(state)
		if items.size()==1 and items[0].status=="hidden":break
	check(items.size()==1 and items[0].status=="hidden","the load reached the hideout first")
	hero={"id":0,"name":"Saar","age":2,"c":6,"r":8,"home":1,"phase":"roam","path":[],"progress":0.0,"ready":0.0,"loyalty":{},"scout":0}
	Campaign.ensure(state,hero)
	state.roamingHeroesV1.heroes.append(hero)
	state.roamingHeroesV1.next_scan=0.0
	run(state,240.0,INF)
	check(items[0].status=="hidden","the hero waits while the goblins are awake (%s)"%items[0].status)
	run(state,600.0,float(state.time)+20.0)
	check(items[0].status=="returned","the hero slipped in once they slept (%s)"%items[0].status)
	check(is_equal_approx(float(state.cities[0].economy.realms[0].resources.wine),10.0),"the stolen goods reached the buyer")
	check(JSON.parse_string(JSON.stringify(state.cartTheftsV1)) is Dictionary,"theft records are JSON-safe")
	print("CART_THEFT_CHECKS=%d FAILURES=%d" % [checks,failures])
	quit(1 if failures>0 else 0)
