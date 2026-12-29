extends SceneTree
## Autonomous inventory, town orders and real travel through the campaign tick.
const Heroes=preload("res://scripts/roaming_heroes.gd")
const Pack=Heroes.Pack
const Stores=Heroes.Stores
const Kit=Pack.Kit
const Jobs=Heroes.Quests
const Voyages=Heroes.Itinerary
const Ports=preload("res://tests/hero_passage_fixture.gd")

var checked:=0
var failed:=0

func check(ok:bool,what:String)->void:
	checked+=1
	if not ok:
		failed+=1
		push_error(what)

func wanderer(age:int,style:String)->Dictionary:
	var h:={"id":0,"home":1,"name":"Thea","c":2,"r":2,"age":age,"classV1":style,
		"phase":"roam","path":[],"progress":0.,"ready":0.,"loyalty":{},"scout":0,"foodV1":3.}
	Heroes.HeroCampaign.ensure({},h)
	return h

func market(age:int)->Dictionary:
	var town:=Ports.port(1,2,"Sula")
	for kind:String in ["hall","market","smith","hunter","tailor","lumber","archery","powdermill","bronze_foundry","tannery"]:
		town.economy.buildings.append({"type":kind,"ready":true,"hp":100.,"assigned":2})
	var stock:=Heroes.resources(town)
	stock.merge({"iron":30.,"wood":20.,"stone":10.,"raw_hide":5.,"bronze":10.,"cloth":4.,"bread":5.,"meat":12.,"gunpowder":3.})
	town.world={"resources":[{"kind":"tree","id":0,"amount":40.,"x":1.,"z":0.},{"kind":"stone","id":1,"amount":20.,"x":-3.,"z":-3.},{"kind":"berry","id":2,"amount":5.,"x":4.,"z":8.}],"workers":{}}
	return {"time":0.,"cities":[town],"ages":[age],"raidsV276":[],"landmarks":[]}

func supply()->void:
	for age in range(1,7):
		for style:String in Pack.Arms.CLASSES:
			var h:=wanderer(age,style)
			var p:Dictionary=h.rpg
			var stats:=Kit.stats(p)
			check(p.gold==0 and stats.weapon!="" and stats.capacity>=stats.weight and p.points==0,"issued loadout "+str([style,age]))
			check(p.bag.all(func(item):return Kit.item(item.id).age<=age and Kit.item(item.id).kind not in ["supply","material"]),"no free crafting goods or future pieces")
			var copy:Dictionary=JSON.parse_string(JSON.stringify(h))
			Pack.ensure(copy)
			check(copy.rpg.bag==p.bag and copy.rpg.gear==p.gear and Kit.stats(copy.rpg)==stats,"same issue after JSON")
			p.bag.clear()
			Pack.ensure(h)
			check(p.bag.is_empty(),"empty bag never refilled")
	var h:=wanderer(1,"bow")
	var p:Dictionary=h.rpg
	var original:=Kit.stats(p)
	var state:=market(1)
	var town:Dictionary=state.cities[0]
	check(not Stores.buy(state,town,p,["market"],"wood"),"empty purse")
	check(Stores.forage(state,h,0.),"actual on-tile source")
	check(not Stores.forage(state,h,1.),"no repeated foraging on a scan")
	for t in [50.,100.]:
		state.time=t
		check(Stores.forage(state,h,t),"different source after cooldown")
	check(Kit.count(p,"wood")==1 and Kit.count(p,"flint")==1,"both real recipe ingredients collected")
	check(Stores.make(p,"knife_flint",[]) and Kit.count(p,"wood")==0 and Kit.count(p,"flint")==0,"craft exact field recipe")
	check(Kit.stats(p).weapon==original.weapon,"ranger keeps a loaded bow")
	for i in 8:Pack.strike(h)
	check(Kit.count(p,"arrow")==0 and Kit.stats(p).weapon=="knife_flint","last shot switches to real backup")
	var weak:=Heroes.RPG.stats(h)
	Pack.pay(h,80)
	var stock:=Heroes.resources(town)
	var wood:=float(stock.wood)
	var coins:=float(stock.gold)
	var purse:=int(p.gold)
	var sites:=Stores.Vendors.sites(town)
	check(Stores.supply(state,town,p,sites,"arrow"),"order physical arrow materials")
	check(Kit.stats(p).weapon==original.weapon and Kit.ammo(p)==4,"equips newly supplied bow")
	check(stock.wood<wood and int(p.gold)<purse and is_equal_approx(float(stock.gold)+p.gold,coins+purse),"counter transfers resources and conserves gold")
	check(int(Heroes.RPG.stats(h).attack)>int(weak.attack),"current weapon changes campaign attack")
	var bow:=Kit.stack(p,p.gear.weapon)
	bow.wear=2
	Pack.refresh(p)
	check(not Stores.mend(state,town,p,["market"]),"unqualified counter cannot repair")
	check(Stores.mend(state,town,p,sites) and bow.wear==100,"repair at eligible counter")
	var mask:Dictionary=town.duplicate(true)
	mask.besieged=true
	check(not Stores.can_visit(state,h,mask),"besieged town inaccessible")
	mask.besieged=false
	mask.team=1
	check(not Stores.can_visit(state,h,mask),"neutral market inaccessible")
	state.relations={"0:1":{"status":"friendly"}}
	check(Stores.can_visit(state,h,mask),"friendly market")
	mask.blockedMerchants={"0":true}
	check(not Stores.can_visit(state,h,mask),"embargo closes the counter")
	var gain:=Heroes.RPG.reward(h,"field:victory")
	var xp:=int(p.xp)
	check(int(gain.earned)==50 and Heroes.RPG.reward(h,"field:victory").earned==0 and int(p.xp)==xp,"outcome paid once")
	var old:={"age":1,"id":2,"name":"A","questGold":12,"foodV1":1.,"xp":100}
	Pack.ensure(old)
	check(old.rpg.gold==12 and old.rpg.xp==100,"old purse migrated")
	Pack.pay(old,5)
	Pack.ensure(old)
	check(old.rpg.gold==17 and old.questGold==17,"single purse after remigration")

func training()->void:
	var h:=wanderer(1,"axe")
	var p:Dictionary=h.rpg
	Kit.add(p,"wood",2)
	Kit.add(p,"iron",2)
	var items:Array=p.bag.duplicate(true)
	check(not Stores.make(p,"axe_bearded",["smith"]) and items==p.bag,"era gate")
	h.age=2
	Pack.ensure(h)
	check(not Stores.make(p,"axe_bearded",["smith"]) and items==p.bag,"skill gate")
	Pack.earned(h,500)
	check(Kit.skill_ready(p,"axe_bearded"),"earned skills spent by the traveller")
	check(not Stores.make(p,"axe_bearded",["market"]) and items==p.bag,"workshop gate")
	var state:=market(2)
	var city:Dictionary=state.cities[0]
	Stores.shop(state,h,city)
	check(Kit.stats(p).weapon=="axe_bearded" and p.gold==0 and p.crafted==1,"real smith and inventory unlock improved axe while broke")
	check(Kit.count(p,"wood")==1 and Kit.count(p,"iron")==0,"exact components spent once")
	var axe:=Kit.stack(p,p.gear.weapon)
	axe.wear=1
	Pack.strike(h)
	check(axe.wear==0 and Kit.stats(p).weapon=="axe_bronze","broken item replaced by carried spare")
	var dead:=h.duplicate(true)
	dead.rpg.bag=[]
	Pack.ensure(dead)
	check(Heroes.RPG.stats(dead).power<Heroes.RPG.stats(h).power,"empty bag lowers combat strength")
	var stock:=Heroes.resources(city)
	Pack.pay(h,80)
	stock.iron=1.
	var before:Dictionary=stock.duplicate()
	check(not Stores.supply(state,city,p,["smith","market"],"axe_bearded") and stock==before and int(p.gold)==80,"one bar cannot pay for two, no partial charge")
	stock.iron=3.
	while Kit.can_add(p,"wood"):Kit.add(p,"wood")
	before=stock.duplicate()
	check(not Stores.supply(state,city,p,["smith","market"],"axe_bearded") and stock==before and int(p.gold)==80,"combined order cannot overfill backpack")

func voyage(waiting:bool)->void:
	var fx:=Ports.make()
	var state:Dictionary=fx.state
	var h:=wanderer(2,"spear")
	Pack.pay(h,18)
	var owner:Dictionary=state.cities[1]
	var q:=Jobs.spawn(state,owner,Jobs.Catalog.get_quest("granary_rats"),[{"c":7,"r":2,"count":2}],0.,fx.pathfinder)
	var id:=int(q.id)
	Jobs.data(state).nextScan=99999.
	state.roamingHeroesV1={"origins":["1","2"],"heroes":[h]}
	if waiting:
		state.ships=[]
		state.cities[0].training=[{"ship":true,"kind":"transport","team":0}]
	var seen:={}
	var loaded:=false
	var fare:=0
	for tick in range(0,1200):
		state.time=float(tick)
		if waiting and tick==50:
			state.cities[0].training.clear()
			state.ships=[Ports.ship()]
		Ports.Naval.tick_fleet(state,fx.grid,fx.distances,1.)
		Heroes.tick(state,1.,true,fx.pathfinder,func(pos):return pos.c<3 or pos.c>=7,fx.grid,10,fx.distances)
		if h.has("passage"):
			seen[h.passage.phase]=true
			fare=int(h.passage.fare)
			if not loaded and h.passage.phase=="sail":
				state=JSON.parse_string(JSON.stringify(state))
				h=Heroes.heroes(state)[0]
				q=Jobs.quest(state,id)
				loaded=true
		if q.status=="done":break
	check(loaded and seen.has("wait") and seen.has("sail"),"real wait, boarding and saved voyage "+str(seen))
	check(q.status=="done" and h.c==7 and int(h.rpg.get("voyages",0))==1 and not h.has("passage"),"overseas order continues to handover "+str([q.status,h.phase,h.c]))
	check(fare>0 and int(h.rpg.gold)==18-fare+int(q.get("paid",0)) and h.questGold==h.rpg.gold,"one fare, one payout")
	check(state.ships[0].cargo==null and not state.ships[0].has("passageId"),"ship released")
	print("HEROTRIP waited=",waiting," states=",seen," age=",h.age," time=",state.time," fare=",fare," reward=",q.get("paid",0))

func simulation()->void:
	Ports.Grid.set_size(Vector2i(12,9))
	var grid:=[]
	for r in 9:
		for c in 12:
			grid.append({"c":c,"r":r,"land":true,"mountain":false,"forest":c%2==0})
	var finder:=func(a:Dictionary,b:Dictionary,_team:int)->Variant:
		var raw:Variant=Ports.Grid.find_path(grid,Vector2i(a.c,a.r),Vector2i(b.c,b.r))
		if raw==null:return null
		var path:=[]
		for cell:Vector2i in raw:path.append({"c":cell.x,"r":cell.y})
		return path
	var land:=func(point):return int(point.c)>=0 and int(point.c)<12 and int(point.r)>=0 and int(point.r)<9
	# No preallocated hero, fake income, injected quest, or premade equipment.
	# Real resident jobs issue, resolve and pay from their separate wallets.
	for age in range(1,7):
		var state:=market(age)
		var second:Dictionary=state.cities[0].duplicate(true)
		second.c=6
		second.id=2
		second.name="Kivi"
		state.cities.append(second)
		for city:Dictionary in state.cities:
			city.economy.buildings.append({"type":"mill","ready":true,"hp":100.})
			Heroes.resources(city).grain=40.
		var visits:={}
		var h:Dictionary
		for t in range(0,3601,3):
			state.time=float(t)
			Heroes.tick(state,3.,true,finder,land,grid,12)
			h=Heroes.heroes(state)[0]
			var town:=Heroes.HeroLife.town_at(state,h)
			if not town.is_empty():visits[int(town.id)]=true
			if t==1800:state=JSON.parse_string(JSON.stringify(state))
		var completed:=0
		for q:Dictionary in Jobs.rows(state):
			if q.status=="done":completed+=1
		var p:Dictionary=h.rpg
		var counts:=[p.get("gathered",0),p.get("purchases",0),p.get("crafted",0),p.get("sales",0)]
		print("HERO_YEAR age=",age," commissions=",completed," visited=",visits," gathered/bought/made/sold=",counts," gold=",p.gold," level=",p.level)
		check(completed>=3 and visits.size()==2,"autonomous travel and commissions from both towns in age %d"%age)
		check(counts[0]>0 and counts[1]>0 and counts[2]>0,"travellers find, buy and craft in age %d"%age)
		check(int(p.level)>1 and int(p.points)==0,"earned kit levels become trained skills in age %d"%age)
		check(int(p.gold)==int(h.questGold) and p.gold>=0 and Kit.weight(p)<=Kit.stats(p).capacity,"bounded pack and purse in age %d"%age)

func _initialize()->void:
	supply()
	training()
	voyage(false)
	voyage(true)
	simulation()
	print("HERO_LOADOUT ",checked," checks, ",failed," failures")
	quit(1 if failed>0 else 0)
