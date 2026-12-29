extends SceneTree
## Hero life between jobs: temperament, food, purchases in towns, mending,
## wounds, tavern tales and rumours, retirement with a successor, two heroes
## slipping into a hideout together, and a goblin taking a family's own goods.
const Life=preload("res://scripts/hero_life.gd")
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

func town(id: int,c: int,r: int,stock: Dictionary) -> Dictionary:
	return {"id":id,"name":"Town%d"%id,"team":0,"c":c,"r":r,"economy":{"realms":[{"resources":stock}]},"familyAccounts":{}}

func hero(state: Dictionary,id: int,name: String,c: int,r: int) -> Dictionary:
	var h:={"id":id,"name":name,"age":2,"c":c,"r":r,"home":1,"phase":"roam","path":[],"progress":0.0,"ready":0.0,"loyalty":{},"scout":0}
	Campaign.ensure(state,h)
	return h

func _initialize() -> void:
	var state:={"time":0.0,"ages":[2],"cities":[town(1,10,10,{"bread":10.0,"gold":0.0,"iron":5.0}),town(2,15,10,{"bread":2.0,"gold":0.0}),town(3,40,40,{"bread":2.0})],
		"heroQuestsV1":{"stories":[]},"roamingHeroesV1":{"heroes":[],"origins":["1","2","3"]},"mythicWorld":{"sites":[],"raids":[]},"shipments":[]}
	# Temperament is stable and one of the four.
	var a:=hero(state,0,"Reed",10,10)
	check(Life.temper(a) in Life.TEMPERS and Life.temper(a)==Life.temper(a.duplicate(true)),"temperament is fixed per hero")
	# Time passing alone no longer turns an empty field into a free meal.
	Life.eat(a,0.0,0.0)
	Life.eat(a,Life.START_FOOD*Life.MEAL_SECONDS,1800.0)
	check(Life.hungry(a),"a hero gets hungry")
	Life.eat(a,1.0,1801.0)
	Life.eat(a,1.0,2101.0)
	check(Life.hungry(a),"a hero cannot eat a timer")
	state.cities[0].world={"resources":[{"kind":"game","species":"hare","x":2.,"z":0.,"id":1,"amount":40.},{"kind":"berry","x":3.,"z":2.,"id":2,"amount":4.}]}
	Life.Stores.stop(state,a,state.cities[0],2101.)
	Life.Stores.stop(state,a,state.cities[0],2150.)
	Life.eat(a,1.,2151.)
	check(not Life.hungry(a) and int(a.rpg.meals)==1,"a hungry hero hunts, gathers and makes a ration")
	# A town sale uses a real open counter and the local bread price.
	a.foodV1=0.0;Life.Pack.pay(a,10)
	state.cities[0].economy.buildings=[{"type":"hall","ready":true,"hp":100.}]
	state.cities[0].localQuotes={"bread":3.}
	var stock: Dictionary=state.cities[0].economy.realms[0].resources
	var price:=int(Life.Stores.Vendors.quote(state,state.cities[0],a.rpg,"hall","ration").price)
	var lines:=Life.visit(state,a,10.0)
	check(float(a.foodV1)>=1.0 and int(a.questGold)<10 and float(stock.gold)>0.0 and float(stock.bread)<10.0,"a hero buys bread in town (%s)"%str(lines))
	check(is_equal_approx(float(stock.gold)+float(a.questGold),10.0),"the gold moves from the hero to the town")
	check(int(stock.gold)==int(price) and int(price)>6,"same local ration price as on foot")
	# A poor hero is fed by a friendly town.
	var b:=hero(state,1,"Saar",15,10)
	b.foodV1=0.0;b.questGold=0;b.loyalty={"2":{"rank":1,"reason":""}}
	Life.visit(state,b,10.0)
	check(float(b.foodV1)>0.0 and float(state.cities[1].economy.realms[0].resources.bread)<2.0,"a friendly town feeds a hero without money")
	# Worn gear is mended for gold and the period metal.
	var helmet:=Life.Pack.Kit.stack(a.rpg,a.rpg.gear.head)
	helmet.wear=50
	Life.Pack.refresh(a.rpg)
	Life.Pack.pay(a,20)
	state.cities[0].economy.buildings=[{"type":"tailor","ready":true,"hp":100.}]
	Life.Stores.stop(state,a,state.cities[0],2200.)
	check(helmet.wear==100 and float(stock.iron)<5.0,"worn gear is mended in town")
	# A worn hero in a town without the period metal keeps working instead of
	# waiting there for ever; with the metal back he goes to have it mended.
	var bare:={"time":0.0,"ages":[1],"cities":[town(7,50,50,{"bread":5.0,"gold":0.0,"bronze":0.0})]}
	var w:=hero(bare,7,"Mirt",50,50)
	w.home=7
	bare.ages=[2]
	bare.cities[0].economy.buildings=[{"type":"tailor","ready":true,"hp":100.}]
	Life.Pack.Kit.stack(w.rpg,w.rpg.gear.head).wear=50
	Life.Pack.refresh(w.rpg)
	Life.Pack.pay(w,20);w.foodV1=3.0
	check(not Life.needs_town(bare,w),"a worn hero does not wait in a town that cannot mend his gear")
	bare.cities[0].economy.realms[0].resources.iron=2.0
	check(Life.needs_town(bare,w),"a worn hero heads for a town that can mend his gear")
	w.rpg.gold=1
	check(not Life.needs_town(bare,w),"a worn hero without the repair gold keeps working")
	# Wounds heal faster when a town cares for the hero.
	Life.wound(state,a)
	var before:=float(a.recoverUntil)
	Life.Pack.pay(a,5)
	Life.visit(state,a,0.0)
	check(float(a.recoverUntil)<before,"a town tends a wounded hero")
	# Tales are told where they happen and reach nearby towns as rumours.
	Life.tale(state,1,"Reed found the lost cart.",30.0)
	check(state.cities[0].talesV1[0].text=="Reed found the lost cart.","the town tells the tale")
	check(state.cities[1].get("talesV1",[]).size()==1 and "Reed" in str(state.cities[1].talesV1[0].text),"a nearby town hears the rumour")
	check(not state.cities[2].has("talesV1"),"a far town does not")
	# Retirement: after a long career the hero settles in the friendliest town
	# and a successor with a new name and id takes the road.
	var sys: Dictionary=state.roamingHeroesV1
	sys.heroes=[a,b]
	a.recoverUntil=0.0;a.careerStartV1=0.0;a.loyalty={"2":{"rank":2,"reason":""}}
	var next:=Life.retire_if_due(state,sys,a,Life.CAREER_SECONDS+1.0)
	check(not next.is_empty() and str(next.name)!="Reed" and str(next.name)!="Saar" and int(next.id)>1,"a successor takes the road (%s)"%str(next.get("name","")))
	check(int(next.home)==2 and int(next.loyalty["2"].rank)==2,"the town remembers the mentor")
	check(sys.retiredV1.size()==1 and str(sys.retiredV1[0].name)=="Reed","the retired hero is remembered")
	# Two heroes slip into a hideout that one alone could not.
	state.time=0.0
	var members: Array=[]
	for i in 8:members.append({"hp":90.0,"damage":5.0,"variant":0,"duty":"patrol" if i<2 else "sleep"})
	var site:={"id":7,"kind":"goblin","c":20,"r":20,"members":members,"loot":{"wine":4.0},"phase":"idle"}
	state.mythicWorld.sites=[site]
	var first:=hero(state,10,"Mirt",20,20);first.temperV1="careful"
	var second:=hero(state,11,"Vaher",22,20);second.temperV1="careful"
	sys.heroes=[first,second]
	var item:={"id":1,"raid":"x","site":7,"cart":"","owner":{"city":1,"team":0},"goods":{"wine":4.0},"c":20,"r":20,"at":0.0,"status":"hidden","hero":-1,"expires":900.0,"recovered":{},"returned":{}}
	state.cartTheftsV1={"next":2,"incidents":[item]}
	Thefts.start(first,item,0.0)
	check(Thefts.act(state,item,first,1.0).is_empty(),"one careful hero waits while two goblins are up")
	var help:=Thefts.call_partner(state,item,first,40.0,func(x,y,_t):return line(x,y))
	check(not help.is_empty() and int(help.hero.id)==11,"the waiting hero calls the other one")
	second.c=20;second.r=20
	var story:=Thefts.act(state,item,first,41.0)
	check(item.status=="carried" and "Vaher" in story,"together they slip in (%s)"%story)
	check(Life.renown(first)>=1 and Life.renown(second)>=1 and str(second.phase)=="roam","both earn renown and the helper is free again")
	# A goblin raid on a town store may take a family's own materials instead.
	var family_town: Dictionary=state.cities[0]
	family_town.familyAccounts={"f1":{"gold":0.0,"privateMaterials":{"timber":5.0}}}
	var taken:=false
	var raid: Dictionary={}
	for n in 8:
		raid={"id":"r%d"%n,"site":7,"cargo":{}}
		if Thefts.steal_private(state,raid,family_town,50.0):taken=true;break
	check(taken,"a goblin can take a family's own goods")
	if taken:
		var theft:=Thefts.incident(state,int(raid.theftId))
		check(str(theft.owner.get("family",""))=="f1" and float(family_town.familyAccounts.f1.privateMaterials.timber)<5.0,"the theft belongs to the family")
		var back:=Thefts.deliver(state,{},theft.owner,raid.cargo)
		check(back=="family" and is_equal_approx(float(family_town.familyAccounts.f1.privateMaterials.timber),5.0),"recovered goods go back to the family")
	# A big hoard becomes a public threat once.
	for i in 6:state.cartTheftsV1.incidents.append({"id":100+i,"site":7,"status":"hidden","goods":{"wine":5.0},"owner":{"city":1}})
	check(Thefts.grown_public(state,site),"a large hoard turns into a public threat")
	check(not Thefts.grown_public(state,site),"the warning is given only once")
	check(JSON.parse_string(JSON.stringify(state)) is Dictionary,"hero life records are JSON-safe")
	print("HERO_LIFE_CHECKS=%d FAILURES=%d" % [checks,failures])
	quit(1 if failures>0 else 0)
