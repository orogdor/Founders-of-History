extends SceneTree
## Three separate purses, a single hull and a reload while two passengers
## still wait on the pier. Stale quotes never steal a reservation.
const Passage=preload("res://scripts/hero_passage.gd")
const Pack=preload("res://scripts/hero_loadout.gd")
const F=preload("res://tests/hero_passage_fixture.gd")

var checked:=0
var failed:=0

func check(ok:bool,reason:String)->void:
	checked+=1
	if ok:return
	failed+=1
	push_error(reason)

func _init()->void:
	var f:=F.make()
	var state:Dictionary=f.state
	state.playerHero.location=F.point(2)
	state.roamingHeroesV1={"origins":[1,2],"heroes":[]}
	for i in 2:
		var h:={"id":i+1,"home":1,"c":2,"r":2,"phase":"roam","path":[],"age":2,"questGold":20,"classV1":"axe" if i==0 else "bow"}
		Pack.ensure(h)
		state.roamingHeroesV1.heroes.append(h)
	var player:Dictionary=state.playerHero
	var heroes:Array=state.roamingHeroesV1.heroes
	var offer:=Passage.plan(state,player,f.goal,0,f.grid,f.distances,f.pathfinder)
	check(not offer.is_empty(),"connected coast")
	if offer.is_empty():
		quit(1)
		return
	check(Passage.book(state,player,offer),"player books hull")
	for h:Dictionary in heroes:
		check(not Passage.book(state,h,offer) and h.rpg.gold==20,"stale quote refused without payment")
		var wait:=Passage.plan(state,h,f.goal,0,f.grid,f.distances,f.pathfinder)
		check(wait.get("ship",7)==-1 and Passage.book(state,h,wait),"AI joins wait list")
	var carried:={}
	var restored:=false
	for second in 380:
		state.time+=1.
		F.Naval.tick_fleet(state,f.grid,f.distances,1.)
		var sailing:=0
		for h:Dictionary in [player,heroes[0],heroes[1]]:
			if not h.has("passage"):continue
			var result:=Passage.tick(state,h,f.grid,f.distances,1.)
			check(result!="failed","a waiting passenger lost the route")
			if h.get("passage",{}).get("phase")!="sail":continue
			sailing+=1
			# JSON decodes numbers as floats. Count by the integer ticket ID.
			carried[int(h.passage.id)]=true
			check(state.ships[0].cargo.id==h.passage.id,"reservation agrees with real cargo")
		check(sailing<=1,"exclusive passenger berth")
		if not restored and sailing==1:
			state=JSON.parse_string(JSON.stringify(state))
			player=state.playerHero
			heroes=state.roamingHeroesV1.heroes
			restored=true
		if not player.has("passage") and heroes.all(func(h):return not h.has("passage")):break
	check(restored and carried.size()==3,"all three crossed separately")
	for h:Dictionary in [player,heroes[0],heroes[1]]:
		check(int(h.get("location",h).c)==8,"continued inland")
		check(int(h.get("rpg",h).gold)==20-int(offer.fare),"each paid once")
	check(state.cities[0].economy.realms[0].resources.gold==20+3*offer.fare,"exact port receipts")
	check(state.ships[0].cargo==null and not state.ships[0].has("passageId"),"ship released")
	print("SHARED CROSSING journeys=",carried.size()," elapsed=",state.time," checks=",checked," failures=",failed)
	quit(1 if failed>0 else 0)
