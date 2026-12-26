extends SceneTree
## A crew that is let go far from home still unloads at its site, a hopeless
## order is dropped, and every world with several rivals has a conqueror.
const District=preload("res://scripts/district_builders.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Commutes=preload("res://scripts/resident_commutes.gd")

func _initialize()->void:
	var hall:={"type":"hall","x":0.,"z":0.,"hp":200.,"ready":true}
	var mine:={"type":"mine","x":0.,"z":0.,"hp":100.,"ready":false,"materialsRemaining":60.,"progress":0.}
	var home_job:={"type":"house","x":-14.,"z":-14.,"hp":100.,"ready":false,"materialsRemaining":6.,"progress":0.}
	var agent:=func(c:int,key:String,job:Variant,load_size:float):return {"team":1,"kind":"builder","workerKey":key,"x":20.,"z":10.,"c":c,"r":1,"job":job,"materialJob":job,"materialLoad":load_size,"carried":load_size,"visible":true}
	var idle:Dictionary=agent.call(1,"a",null,0.)
	var hauler:Dictionary=agent.call(3,"b","3:1:0",36.)
	var spare:Dictionary=agent.call(3,"c","3:1:0",24.)
	var far:={"id":1,"c":3,"r":1,"team":1,"districtOf":1,"world":{"resources":[],"revision":0,"workers":{}},"economy":{"time":0.,"buildings":[mine]}}
	var town:={"id":1,"c":1,"r":1,"team":1,"districts":{"3:1":far},"buildersAssigned":1.,"builderAgents":[idle,hauler,spare],"world":{"resources":[],"revision":0,"workers":{}},"economy":{"time":0.,"buildings":[hall,home_job],"realms":[{"resources":{},"log":[]},{"resources":{},"log":[]}]}}
	var state:={"time":60.,"ages":[0,0],"research":[{"known":[]},{"known":[]}],"cities":[town]}
	var near_nav:=Nav.new(-30,-30,61,61,func(_x,_z):return true);near_nav.rebuild([hall],[])
	var far_nav:=Nav.new(-30,-30,61,61,func(_x,_z):return true);far_nav.rebuild([mine],[])
	var at:=func(tile:Vector2i):return far if tile.x==3 else town
	# One place in the gang: it goes to a crew that already carries a load far out,
	# and the other loaded crew delivers as well instead of turning back.
	for i in 400:
		state.time+=.5
		District.tick(state,town,.5,at,func(ctx,_w):return far_nav if int(ctx.c)==3 else near_nav,func(_a,b,_team):return [b])
		if float(mine.materialsRemaining)<=0.:break
	assert(mine.materialsRemaining==0.,"Both carts unload at the distant site")
	# A river splits the far tile. No cart gets there, so no order may be placed.
	var split:=Nav.new(-30,-30,61,61,func(_x,z):return absi(z)>2);split.rebuild([],[])
	var middle:={"c":2,"r":1,"economy":{"buildings":[]}}
	town.districts["2:1"]=middle
	var open_nav:=Nav.new(-30,-30,61,61,func(_x,_z):return true);open_nav.rebuild([],[])
	var cut:=Nav.new(-30,-30,61,61,func(x,_z):return absi(x)>2);cut.rebuild([],[])
	var navs:={1:near_nav,2:cut,3:far_nav}
	var runtime:=func(ctx):return {"nav":navs[int(ctx.c)]}
	var route:=func(_a,_b,_team):return [{"c":2,"r":1},{"c":3,"r":1}]
	assert(not District.can_supply_site(town,far,far_nav,{"x":10,"z":10},runtime,route),"A river across the way blocks the order")
	navs[2]=open_nav
	assert(District.can_supply_site(town,far,far_nav,{"x":10,"z":10},runtime,route),"An open way allows it")
	far.noDeliveryUntil=100.
	assert(not District.can_supply_site(town,far,far_nav,{"x":10,"z":10},runtime,route),"A dropped site is not ordered again at once")
	mine.materialsRemaining=60.
	assert(District.hopeless_site(town).is_empty())
	mine.deliveryFailures=3
	assert(is_same(District.hopeless_site(town).building,mine))
	town.team=0
	assert(District.hopeless_site(town).is_empty(),"A player's order is never dropped")
	# A site with all its materials on the spot still gets a crew.
	var here:={"id":2,"c":1,"r":1,"team":1}
	var away:={"c":3,"r":1}
	var open_jobs:=[{"ctx":here,"index":1,"building":{"type":"house","materialsRemaining":6.}},{"ctx":away,"index":0,"building":{"type":"tinmine","materialsRemaining":0.}}]
	var gang:=[{"job":"1:1:1","c":1,"r":1},{"job":"1:1:1","c":1,"r":1}]
	var picks:=[0,0]
	District.route_spare_crews(here,open_jobs,gang,picks,{"1:1:1":0.,"3:1:0":0.})
	assert(1 in picks,"The mine waits for hands")
	for world in 60:
		for rivals in [2,3,4,5]:
			var rulers:=[]
			for team in range(1,rivals+1):rulers.append(Diplomacy.temperament(world,team,rivals))
			assert("Conqueror" in rulers,"World %d with %d rivals has no conqueror"%[world,rivals])
	print("DISTANT_DELIVERY_OK")
	quit()
