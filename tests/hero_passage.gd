extends SceneTree

const Passage=preload("res://scripts/hero_passage.gd")
const F=preload("res://tests/hero_passage_fixture.gd")
const Fleet=preload("res://scripts/naval_rules.gd")
const Party=preload("res://scripts/hero_campaign.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
var checks:=0
var errors:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(what)

func ticket(f:Dictionary,ship_id:int=-1)->Dictionary:
	return Passage.plan(f.state,f.state.playerHero,f.goal,0,f.grid,f.distances,f.pathfinder,ship_id)

func start(f:Dictionary)->bool:
	return Passage.book(f.state,f.state.playerHero,ticket(f))

func advance(f:Dictionary,dt:float)->String:
	f.state.time+=dt
	Fleet.tick_fleet(f.state,f.grid,f.distances,dt)
	return Passage.tick(f.state,f.state.playerHero,f.grid,f.distances,dt)

func sailing()->Dictionary:
	var f:=F.make()
	check(start(f),"Reserve transport before leaving")
	advance(f,50.)
	advance(f,4.)
	check(f.state.playerHero.passage.phase=="sail","Board after reaching port")
	advance(f,3.)
	return f

func crossing()->void:
	var f:=F.make()
	var state:Dictionary=f.state
	var p:Dictionary=state.playerHero
	var ship:Dictionary=state.ships[0]
	var q:=ticket(f)
	check(q.ship==7 and q.fromId==1 and q.toId==2 and q.fare>0,"Specific ship, ports and fare")
	check(q.eta==113. and q.sea.size()==3 and q.walk.size()==1 and q.land.size()==1,"Walking, mooring and fleet times")
	var fake:=q.duplicate(true)
	fake.fare=0
	check(not Passage.book(state,p,fake) and p.gold==20,"Reprice tickets before charging")
	p.gold=q.fare-1
	check(not start(f) and not ship.has("passageId"),"No debt or partial reservation")
	p.gold=20
	check(start(f) and ship.has("passageId") and p.gold==20-q.fare,"Hold fare exactly once")
	check(not Passage.book(state,p,q),"No duplicate reservation")
	var ai:={"id":3,"rpg":{"gold":20},"c":1,"r":2}
	check(not Passage.book(state,ai,q) and ai.rpg.gold==20,"Exclusive reservation survives stale quotes")
	check(not Fleet.embark_settler(state,ship).is_empty() and not Fleet.embark_army(state,ship,0,f.grid).is_empty(),"No army or settler can steal a reserved berth")
	check(advance(f,0.)=="travel" and p.location==F.point(1),"Pause has no side effects")
	advance(f,49.)
	check(p.location==F.point(1) and p.passage.phase=="walk","No instant arrival at the pier")
	advance(f,1.)
	check(p.location==F.point(2) and p.passage.phase=="wait" and ship.cargo==null,"Wait on the quay")
	advance(f,4.)
	check(ship.cargo.kind=="hero" and p.location==F.point(3) and not Passage.cancel(state,p),"Cannot leave at sea")
	advance(f,3.5)
	check(ship.c==4 and p.location.c==ship.c and ship.path.size()==2,"Travel follows fleet clock")
	f.state=JSON.parse_string(JSON.stringify(state))
	p=f.state.playerHero
	ship=f.state.ships[0]
	check(advance(f,5.5)=="travel" and p.location.c==7 and p.passage.phase=="land","Resume exact mid-sea progress after save")
	check(not ship.has("passageId") and ship.cargo==null and ship.c==6,"Return the empty hull at its actual position")
	check(advance(f,50.)=="arrived" and p.location.c==8 and not p.has("passage"),"Complete the second walk")
	check(f.state.cities[0].economy.realms[0].resources.gold==20+q.fare and p.gold==20-q.fare,"Settle a single fare in the port economy")
	check(F.Journey.destination(f.state,p)==Vector2i(8,2),"The camera can resume from newly explored ground")
	check(advance(f,1.)=="idle","No repeated arrival")

func waiting()->void:
	var f:=F.make()
	var p:Dictionary=f.state.playerHero
	f.state.ships=[]
	check(ticket(f).ship==-1 and start(f),"A navigable connection can be booked before a ship is built")
	advance(f,50.)
	advance(f,5.)
	check(p.passage.phase=="wait" and p.location.c==2 and f.state.ships.is_empty(),"A ticket never spawns a vessel")
	f.state.ships.append(F.ship(6,5))
	advance(f,4.)
	var ship:Dictionary=f.state.ships[0]
	check(p.passage.ship==6 and ship.path.size()==2 and p.location.c==2,"Dispatch a real empty ship to collect the waiting passenger")
	advance(f,3.)
	check(ship.c==4 and p.location.c==2,"Passenger still on shore during the approach")
	check(Passage.cancel(f.state,p) and p.gold==20 and not ship.has("passageId") and ship.path.is_empty(),"Cancel before boarding and release the vessel")
	check(not Passage.cancel(f.state,p) and p.gold==20,"No duplicate refunds")
	f.state.ships=[]
	check(start(f),"Rebook from the actual position")
	check(advance(f,Passage.WAIT_SECONDS)=="failed" and p.gold==20 and p.location.c==2,"Timeout safely on shore")
	f=F.make()
	f.state.ships.append(F.ship(11,5))
	check(ticket(f,11).ship==11 and ticket(f,11).pickup.size()==2,"Book a particular transport")
	f.state.ships[1].cargo={"kind":"settler","id":9}
	check(ticket(f,11).is_empty() and ticket(f).ship==7,"No cargo replacement")
	f.state.ships[0].autoSurvey=true
	check(ticket(f).ship==-1,"Do not interrupt exploration")
	f.state.ships[0].autoSurvey=false
	f.state.ships[0].hp=0.
	check(ticket(f).ship==-1,"Wrecks cannot sell tickets")

func restrictions()->void:
	var f:=F.make()
	var state:Dictionary=f.state
	state.ages[0]=0
	check(ticket(f).is_empty(),"Stone Age cannot charter a seagoing ship")
	state.ages[0]=1
	state.research[0].known=["shipbuilding"]
	check(ticket(f).is_empty(),"Respect distance from the coast")
	state.research[0].known=["shipbuilding","navigation"]
	check(not ticket(f).is_empty(),"Second coastal belt after navigation")
	var dock:Dictionary=state.cities[0].economy.buildings[0]
	dock.disabled=true
	check(ticket(f).is_empty(),"No disabled dock")
	dock.disabled=false
	dock.channelDepth=.1
	check(ticket(f).is_empty(),"Draft exceeds depth")
	dock.channelDepth=2.
	dock.type="harbor"
	dock.shipyardOnly=true
	check(ticket(f).is_empty(),"Shipbuilding slip alone is not a dock")
	dock.type="quay"
	dock.berth=true
	check(not ticket(f).is_empty(),"Operational quay is a valid berth")
	state.cities[1].team=1
	state.relations={"0:1":{"status":"friendly"}}
	check(ticket(f).is_empty(),"Undiscovered foreign ports remain hidden")
	F.Campaign.reveal(state,0,7,2)
	check(not ticket(f).is_empty(),"Friendly known ports accept a traveller")
	state.relations["0:1"].embargo=true
	check(ticket(f).is_empty(),"Embargo closes the ticket desk")
	state.relations["0:1"].embargo=false
	state.cities[1].besieged=true
	check(ticket(f).is_empty(),"No crossing into a siege")
	state.cities[1].besieged=false
	state.relations["0:1"].status="war"
	check(ticket(f).is_empty(),"Enemy ports are closed")
	f=F.make()
	f.state.cities[1].economy.buildings[0].landEntry={"x":17.,"z":22.}
	f.goal=F.point(7)
	check(start(f),"Destination can be the berth itself")
	advance(f,50.)
	advance(f,4.)
	check(advance(f,9.)=="arrived" and f.state.playerHero.location.x==17. and f.state.playerHero.location.z==22.,"Use the dry end of the pier")

func berths()->void:
	var f:=F.make()
	var state:Dictionary=f.state
	var p:Dictionary=state.playerHero
	var town:Dictionary=state.cities[0]
	var dock:Dictionary=town.economy.buildings.pop_front()
	town.c=1
	town.districts={"2:2":{"c":2,"r":2,"economy":{"buildings":[dock]}}}
	var q:=ticket(f)
	check(q.fromId==1 and q.origin==F.point(2),"District berth belongs to the parent town")
	dock.unloadId=61
	dock.unloadUntil=90.
	check(start(f),"Reserve while cargo unloads")
	advance(f,50.)
	advance(f,4.)
	check(p.passage.phase=="wait" and dock.unloadId==61,"Do not displace a real shipment")
	town.districts["2:2"].economy.buildings.append({"type":"quay","berth":true,"ready":true,"hp":70.})
	advance(f,4.)
	check(p.passage.phase=="sail" and dock.unloadId==61,"Use another available berth")
	f=F.make()
	dock=f.state.cities[0].economy.buildings[0]
	dock.channelDepth=1.1
	dock.tide=-.2
	check(start(f),"Low tide can be waited out at a deep enough dock")
	advance(f,50.)
	advance(f,4.)
	check(f.state.playerHero.passage.phase=="wait","Insufficient depth stops boarding")
	dock.tide=.1
	advance(f,4.)
	check(f.state.playerHero.passage.phase=="sail","Rising tide opens the channel")
	f=F.make()
	f.goal=F.point(7)
	f.state.ships.append(F.ship(8,6))
	f.state.ships[0].cargo={"kind":"army","team":0,"armyId":3}
	q=ticket(f)
	check(q.ship==8 and q.pickup==[F.point(5),F.point(4),F.point(3)],"Approach course runs from the selected hull to the dock")
	check(Passage.book(f.state,f.state.playerHero,q),"Book a transport across the channel")
	advance(f,3.)
	check(f.state.ships[1].c==5 and f.state.playerHero.location.c==1,"On-foot approach and empty hull travel concurrently")
	advance(f,47.)
	advance(f,4.)
	check(advance(f,9.)=="arrived" and f.state.ships[0].cargo.kind=="army","No other hull or cargo was reassigned")

	f=F.make()
	p=f.state.playerHero
	p.location={"c":2,"r":2,"x":1.,"z":2.}
	f.state.cities[0].economy.buildings[0].landEntry={"x":46.,"z":2.}
	check(start(f) and p.passage.phase=="walk","Reach the departure pier even on the current town tile")
	advance(f,9.)
	check(p.location.x==1. and f.state.ships[0].cargo==null,"A hero at the hall cannot instantly board a distant boat")
	advance(f,1.)
	check(p.location.x==46. and p.passage.phase=="wait","The hero reaches the actual dry landing")
	check(Passage.cancel(f.state,p) and p.location.x==46.,"Cancellation at the pier retains the hero's actual location")

func narrow_strait()->void:
	var f:=F.make()
	var p:Dictionary=f.state.playerHero
	for cell:Dictionary in f.grid:cell.land=cell.c!=3
	f.distances=Fleet.sea_distances(f.grid)
	p.location=F.point(2)
	f.state.cities[1].c=4
	f.goal=F.point(4)
	check(start(f),"One navigable tile between opposing banks is a ferry route")
	advance(f,4.)
	check(p.location.c==3 and p.passage.phase=="sail" and f.state.ships[0].cargo.kind=="hero","Actual ferry occupied between banks")
	advance(f,2.)
	check(p.location.c==3 and not Passage.cancel(f.state,p),"Crossing takes real sailing time")
	check(advance(f,1.)=="arrived" and p.location.c==4,"Arrive at the opposite landing")

func interruptions()->void:
	var f:=sailing()
	var p:Dictionary=f.state.playerHero
	var ship:Dictionary=f.state.ships[0]
	f.state.cities[1].team=1
	f.state.relations={"0:1":{"status":"war"}}
	advance(f,.1)
	check(p.location.c==4 and ship.path==[F.point(3)],"War forces a return voyage, no instant jump")
	check(advance(f,3.)=="failed" and p.location.c==2 and p.gold==20 and ship.cargo==null,"Return in same ship and refund")
	f=sailing()
	p=f.state.playerHero
	ship=f.state.ships[0]
	Fleet.sink(f.state,ship)
	check(advance(f,1.)=="travel" and p.passage.phase=="rescue" and p.location.c==4,"Shipwreck starts where the ship sank")
	f.state=JSON.parse_string(JSON.stringify(f.state))
	p=f.state.playerHero
	advance(f,7.)
	check(p.location.c==3 and p.passage.phase=="rescue","Saved lifeboat progresses one tile")
	check(advance(f,8.)=="failed" and p.location.c==2 and p.gold==20 and not p.has("passage"),"Survivor ashore, purse intact")
	f=sailing()
	f.state.ships.clear()
	advance(f,.1)
	check(f.state.playerHero.passage.phase=="rescue","A missing vessel also leaves a survivor")
	f=F.make()
	check(start(f),"Boarding can be interrupted")
	f.state.cities[0].economy.buildings.clear()
	check(advance(f,50.)=="failed" and f.state.playerHero.gold==20,"Destroyed departure dock never boards")

func overland()->void:
	var f:=F.make()
	var p:Dictionary=f.state.playerHero
	var road:=func(to:Dictionary)->Dictionary:return Passage.overland(f.state,p,to,0,f.grid,f.pathfinder)
	check(road.call(f.goal).is_empty(),"No walking across the sea")
	var q:Dictionary=road.call(F.point(1,4))
	check(q.fare==0 and q.kind=="foot" and Passage.book(f.state,p,q),"A free overland route")
	advance(f,44.)
	check(p.location==F.point(1,3) and Passage.cancel(f.state,p) and p.gold==20,"Cancel at the last actual walking step")
	f.state.cities[0].team=1
	check(road.call(F.point(2)).is_empty(),"Access applies on land")
	f.state.relations={"0:1":{"status":"war"}}
	f.state.checkpoints={"1:2":1}
	q=road.call(F.point(1,1))
	check(q.walk.size()>2 and not q.walk.has(F.point(1)),"Detour around an enemy checkpoint")
	check(Passage.book(f.state,p,q),"Confirm the detour")
	var next:Dictionary=q.walk[0]
	var cell:Dictionary=f.grid[next.r*Grid.COLS+next.c]
	cell.river=true
	cell.ford=true
	cell.floodedFord=true
	check(advance(f,60.)=="failed" and p.location==F.point(1,3),"A ford that floods en route stops the traveller")
	cell.bridge=true
	check(not road.call(next).is_empty(),"Bridge allows crossing during flood")

func army_case()->Dictionary:
	var f:=F.make()
	var state:Dictionary=f.state
	state.armies[0].id=3
	state.armies[0].c=2
	state.units[0].armyId=3
	state.roamingHeroesV1={"heroes":[{"id":17,"party":3,"c":2,"r":2,"rpg":{"gold":20}}]}
	return f

func party_transport()->void:
	var f:=army_case()
	var s:Dictionary=f.state
	var ship:Dictionary=s.ships[0]
	var h:Dictionary=s.roamingHeroesV1.heroes[0]
	for i in 5:s.units.append(s.units[0].duplicate())
	check(not Fleet.embark_army(s,ship,3,f.grid).is_empty() and ship.cargo==null,"Six companies leave no room for a companion")
	s.units.pop_back()
	check(Fleet.embark_army(s,ship,3,f.grid).is_empty() and h.c==ship.c and h.party==3,"Five companies plus one hero fit")
	check(Party.follow(s,h) and not Party.release(s,h),"Keep the hero attached while sailing")
	ship.path=[F.point(4),F.point(5),F.point(6)]
	advance(f,3.)
	check(h.c==4 and h.c==s.armies[0].c and h.c==ship.c,"Companion moves with the army on the actual ship")
	f.state=JSON.parse_string(JSON.stringify(s))
	s=f.state
	h=s.roamingHeroesV1.heroes[0]
	ship=s.ships[0]
	advance(f,6.)
	check(Fleet.disembark_army(s,ship,F.point(7),f.grid,func(_team,_tile):return true).is_empty(),"Land the army after loading the campaign")
	check(h.c==7 and h.party==3 and Party.follow(s,h) and Party.release(s,h),"Companion lands and can be released on shore")
	f=army_case()
	s=f.state
	h=s.roamingHeroesV1.heroes[0]
	ship=s.ships[0]
	check(Fleet.embark_army(s,ship,3,f.grid).is_empty(),"Second military embarkation")
	Fleet.sink(s,ship)
	check(not h.has("party") and h.passage.phase=="rescue" and h.c==3,"Companion survives a military shipwreck")
	check(Passage.tick(s,h,f.grid,f.distances,8.)=="failed" and h.c==2 and h.rpg.gold==20,"Rescue party member without loss or a duplicate")

	f=army_case()
	s=f.state
	h=s.roamingHeroesV1.heroes[0]
	ship=s.ships[0]
	check(Fleet.embark_army(s,ship,3,f.grid).is_empty(),"Board before a realm loses its entire fleet")
	s.ships.clear()
	s.armies[0].embarked=null
	check(Party.follow(s,h) and h.passage.phase=="rescue" and not h.has("party"),"Bypassing ship combat still leaves a survivor")
	check(Passage.tick(s,h,f.grid,f.distances,8.)=="failed" and h.c==2,"A missing fleet cannot strand its companion")
	f=army_case()
	s=f.state
	h=s.roamingHeroesV1.heroes[0]
	s.armies[0].team=1
	s.units[0].team=1
	s.ships[0].team=1
	check(Fleet.embark_army(s,s.ships[0],3,f.grid).is_empty() and h.c==2 and not h.has("aboardShip"),"The same army ID in another realm does not carry this hero")

func _init()->void:
	var old:=Vector2i(Grid.COLS,Grid.ROWS)
	crossing()
	waiting()
	restrictions()
	berths()
	narrow_strait()
	interruptions()
	overland()
	party_transport()
	Grid.set_size(old)
	print("Hero passage · %d checks · %d failed"%[checks,errors])
	quit(1 if errors>0 else 0)
