extends SceneTree
const Rules=preload("res://scripts/mythic_rules.gd")
const Catalog=preload("res://scripts/mythic_catalog.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
var failures:=0
var checks:=0
var cells: Array=[]

func check(value: bool,message: String) -> void:
	checks+=1
	if not value:failures+=1;push_error(message)

func state() -> Dictionary:
	return {"seed":789,"ages":[0,0],"time":0.0,"peaceUntilV276":0.0,"cities":[],"armies":[],"units":[],"settlers":[],"explored":[{},{}],"landmarks":[],"events":[],"mythicWorld":{"version":1,"sites":[],"raids":[],"clock":0.0,"time":0.0,"revision":0}}

func town(team:=0) -> Dictionary:
	return {"id":1,"name":"Proovilinn","team":team,"c":12,"r":10,"radius":2,"economy":{"realms":[{"resources":{"gold":100.0,"bread":100.0,"wood":100.0,"iron":100.0,"stone":100.0}},{"resources":{"gold":100.0,"bread":100.0}}],"buildings":[{"type":"hall","ready":true,"hp":1200.0,"team":team,"x":0,"z":0}]}}

func add_site(s: Dictionary,kind: String,p:=Vector2i(10,10)) -> Dictionary:
	var site:=Rules.new_site(kind,s.mythicWorld.sites.size()+1,p,789,int(s.ages[0]));s.mythicWorld.sites.append(site);return site

func army(s: Dictionary,p:=Vector2i(10,10),kind:="infantry",team:=0,count:=1) -> Dictionary:
	var a:={"id":s.armies.size(),"team":team,"c":p.x,"r":p.y,"path":[]};s.armies.append(a)
	for i in count:s.units.append({"team":team,"armyId":a.id,"kind":kind,"hp":350.0})
	return a

func advance(s: Dictionary,seconds: int) -> void:
	for i in seconds:
		s.time+=1.0;Rules.tick(s,cells,1.0)

func tribe_behaviour() -> void:
	var s:=state();var orc:=add_site(s,"orc");var city:=town()
	city.c=11;s.cities.append(city)
	city.world={"resources":[{"kind":"tree","amount":32.},{"kind":"game","amount":32.}]}
	city.economy.buildings.append({"type":"lumber","ready":true,"hp":100,"assigned":1})
	advance(s,34)
	check(Rules.Tribes.nature_level(orc,0)==0.,"A mere lumber crew angered the tribe")
	city.world.resources[1].amount=0.
	advance(s,34)
	check(Rules.Tribes.nature_level(orc,0)==0.,"Non-active hunting was attributed to this team")
	city.world.resources[0].amount=0.;advance(s,34)
	check(Rules.Tribes.range_for(orc,0,1.5)>2. and Rules.Tribes.range_for(orc,1,1.5)==1.5,"Resource depletion was not attributed only to the offending kingdom")
	var visitor:={"id":5,"team":0,"c":12,"r":10};var neighbour:=visitor.merged({"team":1},true)
	s.settlers=[neighbour,visitor];advance(s,16)
	check(visitor.has("mythicHp") and not neighbour.has("mythicHp"),"Orcs did not distinguish neutral and encroaching settlements")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(s))
	check(Rules.Tribes.nature_level(saved.mythicWorld.sites[0],0)>0.,"Save round trip lost nature pressure")
	var reset:=Rules.new_site("orc",3,Vector2i(12,12),789,1)
	orc.settled=true;orc.campStores={"food":22.,"wood":2.}
	reset.campStores={"food":2.,"wood":22.}
	check(Rules.Tribes.barter_orcs(orc,reset,150.) and orc.campStores.food==19. and reset.campStores.wood==19.,"Clans did not exchange real camp stock")
	check(not Rules.Tribes.barter_orcs(orc,reset,151.),"Camp barter ignored its cadence")
	orc.members[0].hp=float(orc.members[0].maxHp)-20.
	orc.members[1].hp=0.
	var before:float=orc.members[0].hp
	Rules.Tribes.sustain_orcs(orc,true,999.)
	check(orc.members[0].hp>before and orc.members[1].hp==0.,"Camp supplies failed to heal the wounded or resurrected the dead")

	s=state();city=town();s.cities.append(city)
	city.economy.buildings.append({"type":"smith","ready":true,"hp":100.})
	var goblin:=add_site(s,"goblin")
	Rules.dispatch(s,cells,goblin,0)
	advance(s,40);var raid: Dictionary=s.mythicWorld.raids[0]
	check(raid.get("craftSample","")=="metalwork" and goblin.get("crafts",[]).is_empty(),"Goblin copied metallurgy before returning or failed to take a sample")
	Rules.hurt(goblin,10000.);advance(s,2)
	check(goblin.get("crafts",[]).is_empty() and Rules.city_stock(city).iron==100.,"An intercepted sample granted knowledge or lost the reclaimed iron")
	s=state();city=town();s.cities.append(city)
	city.economy.buildings.append({"type":"smith","ready":true,"hp":100.})
	goblin=add_site(s,"goblin");Rules.dispatch(s,cells,goblin,0);advance(s,75)
	check(goblin.get("crafts",[])==["metalwork"] and float(goblin.members[0].maxHp)==100.,"A successful theft did not adapt human technology")
	check(not Rules.Tribes.adapt(goblin,"metalwork") and float(goblin.members[0].maxHp)==100.,"Repeated metalwork inflated equipment stats")
	saved=JSON.parse_string(JSON.stringify(s))
	check(saved.mythicWorld.sites[0].crafts==["metalwork"],"Goblin techniques did not survive a save round trip")

	s=state();var protected_city:=town();s.cities.append(protected_city)
	protected_city.economy.buildings.append({"type":"watchtower","ready":true,"hp":100,"assigned":1})
	var weak:=town();weak.id=2;weak.c=14;s.cities.append(weak)
	goblin=add_site(s,"goblin");Rules.dispatch(s,cells,goblin,0)
	check(int(s.mythicWorld.raids[0].target)==2,"Goblin ignored an easier reachable store")
	s=state();city=town();s.cities.append(city);goblin=add_site(s,"goblin")
	city.economy.buildings.append({"id":7,"type":"warehouse","x":11.,"z":0.,"ready":true,"hp":100.})
	Rules.dispatch(s,cells,goblin,0);raid=s.mythicWorld.raids[0]
	check(raid.get("storeType")=="warehouse","Goblin did not pick the physical warehouse")
	city.economy.buildings[1].hp=0.;advance(s,75)
	check(Rules.city_stock(city).gold==100.,"Destroyed target was silently replaced by the hall en route")
	s=state();orc=add_site(s,"orc",Vector2i(13,10));orc.settled=true
	goblin=add_site(s,"goblin")
	goblin.clock=360.;s.time=500.;s.mythicWorld.time=500.
	advance(s,70)
	check(s.mythicWorld.raids.is_empty(),"Goblin began a routine raid in daylight")
	s.time=800.;s.mythicWorld.time=800.;advance(s,2)
	check(s.mythicWorld.raids.size()==1 and int(s.mythicWorld.raids[0].tribeTarget)==int(orc.id),"Night raid could not learn from a nearby orc settlement")
	advance(s,140)
	check(goblin.get("crafts",[])==["orc_tools"] and float(goblin.members[0].damage)==6.,"Orc tools were not taken home and adapted")
	check(float(goblin.loot.get("wood",0.))==1.,"Orc sample was not transported as real cargo")
	# Refusing a stranded sample must return the actual stolen camp wood.
	var old_wood:float=orc.campStores.wood
	orc.campStores.wood-=1.
	Rules.return_cargo(s,{"kind":"goblin","tribeTarget":orc.id,"cargo":{"wood":1.}})
	check(float(orc.campStores.wood)==old_wood,"Recovered cargo from an orc raid did not go back to that camp")


func _initialize() -> void:
	Grid.set_size(Vector2i(40,40))
	for r in 40:
		for c in 40:cells.append({"c":c,"r":r,"land":true,"mountain":false,"river":r in [27,32],"h":15.0,"biome":"forest" if c%3==0 else "plains"})
	last_sentry()
	var a:=state();a.erase("mythicWorld");var b:=a.duplicate(true)
	Rules.ensure(a,cells,[{"c":1,"r":1}]);Rules.ensure(b,cells,[{"c":1,"r":1}])
	check(JSON.stringify(a.mythicWorld)==JSON.stringify(b.mythicWorld),"World generation is not deterministic")
	check(a.mythicWorld.sites.size()>=11,"Missing species on a supported map")
	var before:=JSON.stringify(a.mythicWorld);Rules.ensure(a,cells,[])
	check(before==JSON.stringify(a.mythicWorld),"Loading rerolled the creature world")
	for site: Dictionary in a.mythicWorld.sites:
		check(not site.has("team") and not site.has("owner"),"A creature camp claimed a kingdom")
		check(Rules.distance(site,{"c":1,"r":1})>=5,"Starting camp is unsafe")
	var seeded_orcs: Array=a.mythicWorld.sites.filter(func(site):return site.kind=="orc")
	check(seeded_orcs.size()>=2 and Rules.distance(seeded_orcs[0],seeded_orcs[1])<=4. and not Rules.route(cells,seeded_orcs[0],seeded_orcs[1]).is_empty(),"Seeded clan neighbours cannot interact")
	var variants: Dictionary={}
	for i in 20:variants[Catalog.appearance(12,3,i)]=true
	check(variants.size()==5,"Not all five stable appearances are reachable")
	check(Catalog.orc_stats(2).damage==36.0,"Orc sword damage must be human sword damage x2")
	check(Catalog.orc_stats(2,true).damage==3.0,"Orc stone thrower must be bow damage /3")
	var s:=state();var orc:=add_site(s,"orc")
	advance(s,182)
	check(orc.has("migration"),"Stone Age orcs did not migrate")
	advance(s,16)
	s.ages[0]=1;advance(s,2)
	check(orc.settled and not orc.has("migration") and orc.c==10 and orc.r==10,"Orcs did not settle the last campsite at Bronze Age")
	s.ages[0]=3;advance(s,2)
	check(orc.age==2,"Orcs did not stay one age behind")
	var fixed:=Vector2i(orc.c,orc.r);advance(s,500)
	check(Vector2i(orc.c,orc.r)==fixed,"Settled orcs migrated")
	check(s.mythicWorld.raids.is_empty(),"Orcs launched a distant raid")
	army(s,Vector2i(25,25),"infantry",1)
	var hp: float=s.units[0].hp;advance(s,30)
	check(s.units[0].hp==hp,"Orcs attacked a remote army")
	s.armies[0].c=10;s.armies[0].r=10;advance(s,4)
	check(s.units[0].hp==hp,"Orcs ignored their warning grace period")
	advance(s,10);check(s.units[0].hp<hp,"Orcs did not attack an invading rival army")
	s.armies[0].c=25;hp=s.units[0].hp;advance(s,20)
	check(s.units[0].hp==hp,"Orcs chased beyond their territory")
	s=state();var city:=town();s.cities.append(city);var goblin:=add_site(s,"goblin")
	Rules.dispatch(s,cells,goblin,0)
	check(s.mythicWorld.raids.size()==1,"Goblin did not find storage")
	var start_gold: float=Rules.city_stock(city).gold
	advance(s,10)
	check(Rules.city_stock(city).gold==start_gold,"Goblin stole before reaching the store")
	advance(s,30)
	check(Rules.city_stock(city).gold<start_gold,"Goblin failed to steal at the store")
	var raid: Dictionary=s.mythicWorld.raids[0]
	check(raid.phase=="returning" and not raid.cargo.is_empty(),"Stolen goods were not physical returning cargo")
	Rules.hurt(goblin,10000);advance(s,2)
	check(Rules.city_stock(city).gold==start_gold,"Intercepted goblin cargo was not recovered exactly")
	advance(s,20);check(Rules.city_stock(city).gold==start_gold,"Recovered cargo duplicated")
	s=state();city=town();city.economy.buildings.append({"type":"watchtower","hp":100,"ready":true,"assigned":1})
	s.cities.append(city);goblin=add_site(s,"goblin");Rules.dispatch(s,cells,goblin,0);advance(s,80)
	check(Rules.city_stock(city).gold==100,"Manned watchtower failed to protect storage")
	for kind: String in ["wolf","griffin"]:
		s=state();city=town();s.cities.append(city)
		var pasture:={"type":"pasture","ready":true,"hp":350,"assigned":0,"mythicHerd":6};city.economy.buildings.append(pasture)
		var beast:=add_site(s,kind);Rules.dispatch(s,cells,beast,0);advance(s,90)
		check(pasture.mythicHerd==5,kind+" did not hunt exactly one farm animal")
		pasture.mythicHerd=0;Rules.dispatch(s,cells,beast,100)
		check(s.mythicWorld.raids.is_empty(),kind+" hunted an empty pasture")
		check(Rules.restock(city,pasture) and pasture.mythicHerd==2,"Pasture restocking failed")
		check(Rules.city_stock(city).gold==88,"Restocking did not charge supplies")
	s=state();city=town();city.c=11;s.cities.append(city)
	var guarded_herd:={"type":"pasture","ready":true,"hp":350,"assigned":0,"mythicHerd":6}
	city.economy.buildings.append(guarded_herd)
	var warning_wolf:=add_site(s,"wolf")
	Rules.dispatch(s,cells,warning_wolf,0)
	check(not Rules.incoming_warning(s,city).is_empty(),"An undiscovered predator sends an actionable warning")
	advance(s,24)
	check(guarded_herd.mythicHerd==6,"A nearby predator honors the response window")
	city.shelterHerds=true
	advance(s,30)
	check(guarded_herd.mythicHerd==6,"Sheltering after a warning protects the existing herd")
	Rules.dispatch(s,cells,warning_wolf,100)
	check(s.mythicWorld.raids.is_empty(),"A sheltered herd does not attract a new predator raid")
	s=state();city=town();s.cities.append(city);var dragon:=add_site(s,"dragon")
	army(s,Vector2i(11,10),"infantry");advance(s,700)
	check(s.mythicWorld.raids.is_empty() and s.units[0].hp==350,"Unprovoked dragon attacked")
	var claimed:=Rules.act(s,dragon.id,"loot")
	check(claimed.get("ok",false) and Rules.city_stock(city).gold==220,"Dragon hoard not awarded")
	check(Rules.act(s,dragon.id,"loot").has("error"),"Dragon treasure was duplicated")
	s.armies[0].c=20;advance(s,40)
	check(s.mythicWorld.raids.size()==1,"Provoked dragon failed to retaliate")
	advance(s,80)
	check(city.economy.buildings[0].hp<1200,"Dragon retaliation did not damage the offending city")
	check(dragon.angerTeam==-1,"Dragon did not calm after retaliation")
	var saved: Dictionary=JSON.parse_string(JSON.stringify(s))
	check(saved.mythicWorld.sites[0].members[0].variant==dragon.members[0].variant,"Save/load changed the model variant")
	check(saved.mythicWorld.sites[0].loot.is_empty(),"Save/load restored taken treasure")
	s=state();city=town();s.cities.append(city);var unicorn:=add_site(s,"unicorn");army(s,Vector2i(11,10));s.units[0].hp=100
	check(Rules.act(s,unicorn.id,"offer").get("ok",false) and s.units[0].hp==180,"Unicorn did not heal a nearby army")
	check(Rules.act(s,unicorn.id,"offer").has("error"),"Unicorn healing can be spammed")
	check(Rules.act(s,unicorn.id,"attack").get("ok",false) and unicorn.cleared,"Attacked unicorn did not leave")
	s=state();city=town();s.cities.append(city);var golem:=add_site(s,"stone_golem",Vector2i(11,10))
	city.economy.buildings.append({"type":"quarry","hp":350,"ready":true,"assigned":1});army(s,Vector2i(11,10));advance(s,2)
	check(golem.angerTeam==0,"Mining did not awaken a nearby golem")
	check(Rules.act(s,golem.id,"offer").get("ok",false),"Golem did not accept stone")
	advance(s,30);check(golem.angerTeam==-1,"Pacified golem immediately woke again")
	var initial_time: float=s.mythicWorld.time;Rules.tick(s,cells,200)
	check(is_equal_approx(float(s.mythicWorld.time)-initial_time,64.0) and s.mythicWorld.clock>=136,"Accelerated simulation did not retain excess time credit")
	s=state();orc=add_site(s,"orc");s.ages[0]=1
	var civilian:={"id":99,"team":1,"c":25,"r":25,"path":[]};s.settlers.append(civilian)
	advance(s,30);check(not civilian.has("mythicHp"),"Orcs attacked a remote civilian")
	civilian.c=10;civilian.r=10
	s.migrationV274={"until":120.}
	check(not Rules.territorial_civilians(s,orc,3.,120.) and not civilian.has("mythicHp"),"The last migration frame must not eliminate a founding band")
	s.migrationV274.done=true
	advance(s,6)
	check(not civilian.has("mythicHp"),"Civilian warning gave no retreat time")
	advance(s,6);check(float(civilian.get("mythicHp",60))<60,"Orcs ignored a nearby rival civilian")
	civilian.c=25;hp=civilian.mythicHp;advance(s,15)
	check(civilian.mythicHp==hp,"Orcs chased a retreating civilian")
	s.settlers.clear()
	var caravan:={"id":"caravan-1","team":2,"c":10,"r":10,"mode":"road","goods":{"bread":20.0}}
	s.shipments=[caravan];advance(s,70)
	check(s.shipments.is_empty() and orc.loot.get("bread",0)==20,"Hostile camp failed to stop an unescorted caravan")
	s=state();city=town();s.cities.append(city);var post_army:=army(s,Vector2i(city.c,city.r),"archer")
	s.units[0].garrison={"c":city.c,"r":city.r,"x":0,"z":0}
	check(Rules.army_units(s,post_army).is_empty(),"Garrison also fought in an army")
	check(Rules.guards(s,city,true)==9,"Garrison bowmen were missing from air defence or counted twice")
	s=state();city=town();s.cities.append(city);goblin=add_site(s,"goblin")
	Rules.dispatch(s,cells,goblin,0);advance(s,40);raid=s.mythicWorld.raids[0]
	goblin.members[int(raid.member)].hp=0;advance(s,2)
	check(Rules.alive(goblin) and s.mythicWorld.raids.is_empty(),"Defeated thief kept raiding using absent cave companions")
	check(Rules.city_stock(city).gold==100 and goblin.phase=="idle","Defeated thief did not return stolen supplies")
	# Raid targets are physical district buildings, not the distant city centre.
	s=state();city=town();city.c=30;city.r=30
	var outer_pasture:={"id":81,"type":"pasture","ready":true,"hp":350,"assigned":0,"mythicHerd":6,"x":23,"z":17}
	city.districts={"11:10":{"c":11,"r":10,"economy":{"buildings":[outer_pasture]}}}
	city.economy.buildings.append({"type":"watchtower","hp":100,"ready":true,"assigned":1})
	s.cities.append(city);var wolf:=add_site(s,"wolf");Rules.dispatch(s,cells,wolf,0)
	check(s.mythicWorld.raids.size()==1,"Predator missed an in-range district pasture")
	raid=s.mythicWorld.raids[0]
	check(int(raid.targetC)==11 and int(raid.targetR)==10 and raid.targetX==23,"Raid ignored the actual building location")
	advance(s,60)
	check(outer_pasture.mythicHerd==5,"A distant city-centre tower incorrectly protected the district")
	s=state();city=town();city.c=30;city.r=30;city.districts={"11:10":{"c":11,"r":10,"economy":{"buildings":[{"type":"lumber","ready":true,"hp":350,"assigned":1}]}}}
	s.cities.append(city);var spirit:=add_site(s,"forest_spirit");advance(s,2)
	check(spirit.angerTeam==0,"A logging district failed to alert its local forest guardian")
	# A thief away from home cannot defend the cave or receive its damage.
	s=state();city=town();s.cities.append(city);goblin=add_site(s,"goblin");Rules.dispatch(s,cells,goblin,0)
	raid=s.mythicWorld.raids[0];var thief: Dictionary=goblin.members[int(raid.member)]
	var thief_health: float=thief.hp;army(s,Vector2i(10,10),"infantry",0,2)
	# Keep this test about the cave fight; the thief is already two tiles away.
	raid.c=12;raid.r=10;raid.phase="strike";raid.travel=0;raid.path=[]
	Rules.territorial_encounter(s,goblin,1.0,0);Rules.territorial_encounter(s,goblin,1.0,10)
	check(thief.hp==thief_health,"A travelling thief was also damaged at the cave")
	check(Rules.health(goblin)<270,"Cave defenders did not receive the local fight")
	# A peace offering recalls a provoked dragon already on its way.
	s=state();city=town();s.cities.append(city);dragon=add_site(s,"dragon");army(s,Vector2i(11,10))
	dragon.angerTeam=0;Rules.dispatch(s,cells,dragon,0);raid=s.mythicWorld.raids[0]
	check(Rules.act(s,dragon.id,"offer").get("ok",false),"Angered dragon rejected a valid peace offering")
	check(raid.phase=="returning" and dragon.angerTeam==-1,"Peace offering failed to recall the dragon")
	advance(s,80);check(city.economy.buildings[0].hp==1200,"Pacified dragon still burned the city")
	# Harpies intercept real moving cargo and steal bounded food quantities.
	s=state();var harpy:=add_site(s,"harpy");caravan={"id":5,"team":1,"c":14,"r":10,"mode":"road","goods":{"bread":20.0}}
	s.shipments=[caravan];Rules.dispatch(s,cells,harpy,0)
	for second in 12:
		if second%4==0:caravan.c+=1
		advance(s,1)
	check(caravan.goods.bread==15,"Harpy failed to intercept a moving caravan or stole too much")
	check(not harpy.loot.is_empty() or not s.mythicWorld.raids.is_empty(),"Harpy food disappeared instead of returning to its nest")
	# A demolished store cannot be robbed on arrival.
	s=state();city=town();s.cities.append(city);goblin=add_site(s,"goblin");Rules.dispatch(s,cells,goblin,0)
	city.economy.buildings[0].hp=0;advance(s,90)
	check(Rules.city_stock(city).gold==100,"Goblin stole stock from a demolished store")
	# Night strength includes the hours after midnight, not only the evening.
	var troll_damage: Array=[]
	for at: float in [180.0,840.0,1080.0]:
		s=state();var troll:=add_site(s,"troll");army(s,Vector2i(10,10))
		Rules.territorial_encounter(s,troll,1,at);Rules.territorial_encounter(s,troll,1,at+10)
		troll_damage.append(350.0-float(s.units[0].hp))
	check(troll_damage[1]>troll_damage[0] and is_equal_approx(troll_damage[1],troll_damage[2]),"Troll lost its night strength after midnight")
	tribe_behaviour()
	var frozen:=JSON.stringify(s.mythicWorld);Rules.tick(s,cells,0)
	check(JSON.stringify(s.mythicWorld)==frozen,"Paused simulation changed the creature world")
	print("MYTHIC_WORLD_CHECKS=",checks," FAILURES=",failures)
	quit(0 if failures==0 else 1)

func last_sentry()->void:
	var s:=state()
	var camp:=add_site(s,"goblin")
	s.cities.append(town())
	var raid:={"site":camp.id,"kind":"goblin","phase":"outbound","member":2,"c":12,"r":10,"path":[],"travel":0.,"stepTime":14.,"cargo":{"wood":2.},"team":0,"target":1}
	s.mythicWorld.raids.append(raid)
	camp.angerTeam=0
	camp.phase="away"
	Rules.hurt_members(camp,Rules.home_members(s,camp),180.)
	check(Rules.alive(camp) and Rules.home_members(s,camp).is_empty(),"two casualties cannot kill an absent third guard")
	Rules.advance_raid(s,cells,raid,1.,1.)
	check(raid.phase=="returning" and raid.c==12 and not raid.path.is_empty(),"return by real route")
	advance(s,40)
	check(s.mythicWorld.raids.is_empty() and Rules.home_members(s,camp).size()==1,"surviving guard reached village")
	check(float(camp.loot.get("wood",0))==2.,"carried goods delivered once")
	Rules.dispatch(s,cells,camp,100.)
	check(s.mythicWorld.raids.is_empty(),"last guard cannot leave to raid")
	check(Rules.VillageLife.watch(camp,100.)==2,"survivor takes the watch")
