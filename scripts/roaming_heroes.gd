extends RefCounted

const Quests=preload("res://scripts/hero_quests.gd")
const HeroCampaign = preload("res://scripts/hero_campaign.gd")
const RPG = preload("res://scripts/hero_progression.gd")
const Notices = preload("res://scripts/town_notice_board.gd")
const Movement = preload("res://scripts/world_movement.gd")
const CartThefts = preload("res://scripts/cart_thefts.gd")
const HeroLife = preload("res://scripts/hero_life.gd")
const Pack=preload("res://scripts/hero_loadout.gd")
const Stores=preload("res://scripts/hero_stores.gd")
const Itinerary=preload("res://scripts/hero_itinerary.gd")
const FOOD := 4
const SPEED := 4.5
const MAX_RANGE := 8
# Geography, not the length of the name list, determines who can take work.
const MAX_REGIONS_PER_REALM := 3
const REGIONAL_INTERVAL := 480.

static func heroes(state: Dictionary) -> Array:
	return state.get("roamingHeroesV1", {}).get("heroes", [])

static func town(state: Dictionary, id: int) -> Dictionary:
	for item: Dictionary in state.get("cities", []):
		if int(item.id) == id:
			return item
	return {}

static func raid_for(state: Dictionary, id: String) -> Dictionary:
	for item: Dictionary in state.get("raidsV276", []):
		if str(item.id) == id:
			return item
	return {}

static func record_for(hero: Dictionary, city_id: int) -> Dictionary:
	return hero.get("loyalty", {}).get(str(city_id), {})

static func fee(hero: Dictionary, city_id: int) -> int:
	return [20, 15, 10][clampi(int(record_for(hero, city_id).get("rank", 0)), 0, 2)]

static func distance(a: Dictionary, b: Dictionary) -> int:
	return absi(int(a.c)-int(b.c))+absi(int(a.r)-int(b.r))

static func segment_seconds(a: Dictionary, b: Dictionary) -> float:
	return Movement.duration(Vector2i(int(a.c),int(a.r)), Vector2i(int(b.c),int(b.r)), SPEED)

static func travel_seconds(origin: Dictionary, path: Array) -> float:
	var seconds := 0.0
	for step: Dictionary in path:
		seconds += segment_seconds(origin, step)
		origin = step
	return seconds

static func set_route(hero: Dictionary, path: Array) -> void:
	hero.path = path
	hero.progress = 0.0

static func advance(hero: Dictionary, delta: float, valid_step: Callable) -> bool:
	hero.progress = float(hero.progress)+delta
	while not hero.path.is_empty():
		var step: Dictionary = hero.path[0]
		if not valid_step.call(step):
			set_route(hero, [])
			return false
		var duration := segment_seconds(hero, step)
		if float(hero.progress) < duration:
			return true
		hero.progress = float(hero.progress)-duration
		hero.c = step.c
		hero.r = step.r
		hero.path.pop_front()
	hero.progress = 0.0
	return true

static func request_for(state: Dictionary, hero_id: int, raid_id: String) -> Dictionary:
	for hero: Dictionary in heroes(state):
		if int(hero.id) == hero_id and str(hero.get("raid", "")) == raid_id:
			return hero
	return {}

static func resources(city: Dictionary) -> Dictionary:
	return city.economy.realms[int(city.team)].resources

static func respond(state: Dictionary, hero_id: int, city_id: int, raid_id: String, answer: String) -> String:
	var hero := request_for(state, hero_id, raid_id)
	var city := town(state, city_id)
	if hero.is_empty() or city.is_empty() or int(city.team) != 0 or int(hero.get("city", -1)) != city_id or hero.get("phase") != "ask" or str(hero.get("answer","")) != "" or raid_for(state, raid_id).is_empty() or float(state.time) >= float(hero.deadline):
		return TranslationServer.translate("This request is no longer open.")
	match answer:
		"supplies", "contract":
			var good := "bread" if answer == "supplies" else "gold"
			var cost := FOOD if answer == "supplies" else int(hero.quote)
			if float(resources(city).get(good, 0)) < cost:
				return TranslationServer.translate("The city does not have enough supplies or gold.")
			hero.answer = answer
			return TranslationServer.translate("Agreed. Payment or supplies will be handed over when the hero reaches the city.")
		"declined":
			hero.answer = answer
			return TranslationServer.translate("The hero will look for another opportunity.")
	return TranslationServer.translate("This request is no longer open.")

static func notify(state: Dictionary, hero: Dictionary, city: Dictionary, suffix: String, kind: String, message: String) -> void:
	Notices.post(state, "hero:%s:%s:%s" % [hero.id, hero.raid, suffix],kind,city,message, {"hero_id":int(hero.id),"hero_raid":str(hero.raid)})

static func disengage(hero: Dictionary, now: float) -> void:
	hero.phase = "roam"
	hero.answer = ""
	hero.raid = ""
	hero.ready = now+25.
	set_route(hero, [])

static func spawn(state: Dictionary, sys: Dictionary) -> void:
	var now:=float(state.get("time",0.))
	var ages:Array=state.get("ages",[])
	if not sys.has("origins"):sys.origins=[]
	if not sys.has("regionReady"):sys.regionReady={}
	var homes:={}
	var taken:={}
	var next_id:=int(sys.get("nextIdV1",0))
	for hero:Dictionary in sys.heroes:
		taken[str(hero.name)]=true
		next_id=maxi(next_id,int(hero.id)+1)
		var home:=town(state,int(hero.get("home",-1)))
		if home.is_empty():continue
		var owner:=int(home.team)
		if not homes.has(owner):homes[owner]=[]
		homes[owner].append(home)
	for old:Dictionary in sys.get("retiredV1",[]):
		taken[str(old.name)]=true
		next_id=maxi(next_id,int(old.id)+1)
	for city:Dictionary in state.get("cities",[]):
		var team:=int(city.team)
		if team<0 or team>=ages.size() or int(ages[team])<1 or city.get("districtOf")!=null:continue
		if str(int(city.id)) in sys.origins:continue
		var region:Array=homes.get(team,[])
		if region.size()>=MAX_REGIONS_PER_REALM or now<float(sys.regionReady.get(str(team),0.)):continue
		if region.any(func(other):return distance(city,other)<=Quests.SITE_RADIUS):continue
		var hero_name:="%s %d"%[HeroLife.NAME_POOL[next_id%HeroLife.NAME_POOL.size()],next_id+1]
		for candidate:String in HeroLife.NAME_POOL:
			if not taken.has(candidate):
				hero_name=candidate
				break
		taken[hero_name]=true
		sys.origins.append(str(int(city.id)))
		sys.regionReady[str(team)]=now+REGIONAL_INTERVAL
		var hero:Dictionary={"id":next_id,"name":hero_name,"age":int(ages[team]),"c":int(city.c),"r":int(city.r),"home":int(city.id),"phase":"roam","path":[],"progress":0.0,"ready":now,"loyalty":{},"scout":0,"careerStartV1":now}
		HeroCampaign.ensure(state,hero)
		sys.heroes.append(hero)
		next_id+=1
		sys.nextIdV1=next_id

static func take_job(state: Dictionary, hero: Dictionary, pathfinder: Callable, peace: bool) -> bool:
	if peace:
		return false
	var choice: Dictionary = {}
	var score := INF
	var now := float(state.time)
	for raid: Dictionary in state.get("raidsV276", []):
		var id := str(raid.id)
		var pressure := int(raid.get("pressure", 0))
		if raid.get("capital_assault", false) or pressure < 1 or pressure > 7 or raid.has("heroCoverV1") or raid.get("heroClaimedV1",false) or id == str(hero.get("last_raid", "")):
			continue
		if heroes(state).any(func(other):return str(other.get("raid","")) == id):
			continue
		var city := town(state, int(raid.to))
		if city.is_empty():continue
		var reach:=MAX_RANGE+2 if city.get("localDeeds",{}).has("trail_signs") else MAX_RANGE
		if distance(hero,city) > reach:
			continue
		var site := {"c":int(raid.get("target_c",city.c)),"r":int(raid.get("target_r",city.r))}
		var path: Variant = pathfinder.call(hero,city,int(city.team))
		var onward: Variant = pathfinder.call(city,site,int(city.team))
		if not path is Array or not onward is Array or path.size()+onward.size() > reach:
			continue
		var travel := travel_seconds(hero,path)
		var last_arrival := float(raid.start)+float(raid.eta)-travel_seconds(city,onward)-2.
		if now+maxf(travel,0.)+2. > last_arrival:
			continue
		var rank := int(record_for(hero,int(city.id)).get("rank",0))
		var asks := pressure > (4 if rank >= 2 else 3)
		if asks and last_arrival-now < 20.:
			continue
		var priority := travel-12.*rank
		if priority < score:
			score = priority
			choice = {"raid":raid,"path":path,"onward":onward,"city":city,"deadline":last_arrival,"asks":asks}
	if choice.is_empty():
		return false
	var city: Dictionary = choice.city
	choice.raid.heroClaimedV1 = true
	hero.raid = str(choice.raid.id)
	hero.last_raid = hero.raid
	hero.city = int(city.id)
	hero.team = int(city.team)
	hero.deadline = choice.deadline
	hero.onward = choice.onward
	hero.phase = "ask" if choice.asks else "approach"
	hero.answer = "" if choice.asks else "volunteer"
	hero.quote = fee(hero,int(city.id))
	set_route(hero, choice.path)
	if choice.asks:
		var profile := record_for(hero,int(city.id))
		var reason := TranslationServer.translate(str(profile.get("reason", "")))
		if reason.is_empty():
			reason = TranslationServer.translate("This city has not aided the hero before.")
		var message := TranslationServer.translate("%s tracked a band of thieves. Provide %d bread or commission protection for %d gold. %s") % [hero.name,FOOD,hero.quote,reason]
		notify(state,hero,city,"request","hero_request",message)
	return true

static func scout(hero: Dictionary, state: Dictionary, pathfinder: Callable) -> void:
	var anchor := town(state,int(hero.get("waystation",hero.home)))
	if anchor.is_empty():anchor=town(state,int(hero.home))
	if anchor.is_empty():
		return
	var offsets := [Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1),Vector2i.ZERO]
	for trial in offsets.size():
		var index := (int(hero.scout)+trial)%offsets.size()
		var p: Vector2i = offsets[index]
		var point := {"c":int(anchor.c)+p.x,"r":int(anchor.r)+p.y}
		var path: Variant = pathfinder.call(hero,point,int(anchor.team))
		if path is Array and not path.is_empty() and path.size() <= 4:
			hero.scout = index+1
			set_route(hero,path)
			return

# An available local hero can join the defence of an actual store or
# pasture. A route is only a reservation. The impact checks arrival again.
static func answer_frontier(state:Dictionary,hero:Dictionary,pathfinder:Callable,now:float)->bool:
	for raid:Dictionary in state.get("mythicWorld",{}).get("raids",[]):
		if raid.get("kind") not in ["goblin","wolf","griffin"] or raid.get("phase")!="outbound":continue
		if raid.has("cartTarget") or raid.has("tribeTarget") or raid.has("frontierGuard") or not raid.has("targetC"):continue
		if raid.kind=="griffin" and hero.get("classV1")!="bow":continue
		var city:=town(state,int(raid.get("target",-1)))
		var origin:=town(state,int(hero.get("home",-1)))
		if city.is_empty() or origin.is_empty() or int(city.team)!=int(raid.team):continue
		if int(origin.team)!=int(city.team) and not HeroLife.friend(hero,city):continue
		var goal:={"c":int(raid.targetC),"r":int(raid.targetR)}
		if distance(hero,goal)>4:continue
		var left:float=float(raid.get("stepTime",14.))*raid.get("path",[]).size()-float(raid.get("travel",0.))+8.
		var path:Variant=Quests.route(hero,goal,int(city.team),pathfinder)
		if not path is Array or travel_seconds(hero,path)>maxf(float(raid.get("strikeNotBefore",0.))-now,left):continue
		hero.frontierRaid=str(raid.id)
		hero.phase="frontier"
		raid.frontierGuard=int(hero.id)
		set_route(hero,path)
		return true
	return false

static func run_frontier(state:Dictionary,hero:Dictionary,delta:float,valid_step:Callable,now:float)->void:
	for raid:Dictionary in state.get("mythicWorld",{}).get("raids",[]):
		if str(raid.get("id",""))!=str(hero.frontierRaid) or int(raid.get("frontierGuard",-1))!=int(hero.id):continue
		var city:=town(state,int(raid.target))
		if raid.phase in ["outbound","strike"] and not city.is_empty() and int(city.team)==int(raid.team) and advance(hero,delta,valid_step):return
		raid.erase("frontierGuard")
		break
	hero.erase("frontierRaid")
	hero.phase="roam"
	hero.ready=now+12.
	set_route(hero,[])

static func run_commission(state: Dictionary,hero: Dictionary,delta: float,pathfinder: Callable,valid_step: Callable,now: float,grid:Array=[],depths:=PackedInt32Array())->void:
	var q:=Quests.quest(state,int(hero.get("questId",-1)))
	if q.is_empty():
		Quests.release(hero,now);return
	var city:=Quests.town(state,int(q.city))
	if city.is_empty() or int(city.team)!=int(q.team):
		Quests.fail(q,hero,now,"The ordering town is no longer reachable.");return
	if now>=float(q.expires):
		Quests.fail(q,hero,now,"The task ran out of time.");return
	if q.status=="work":
		Quests.work(state,q,hero,city,now);return
	if q.status not in ["track","return"]:
		Quests.release(hero,now);return
	var goal:=Quests.target_for(q,city)
	if goal.is_empty():
		Quests.fail(q,hero,now,"The destination was not found.");return
	if hero.path.is_empty() and not Quests.at(hero,goal):
		var path: Variant=Quests.route(hero,goal,int(city.team),pathfinder)
		if not path is Array:
			if Itinerary.book(state,hero,goal,pathfinder,grid,depths,float(q.expires)):
				q.erase("blockedAt")
				return
			if not q.has("blockedAt"):q.blockedAt=now
			if now-float(q.blockedAt)>80.0:Quests.fail(q,hero,now,"The road became impassable.")
			return
		q.erase("blockedAt")
		set_route(hero,path)
	if not advance(hero,delta,valid_step):return
	preload("res://scripts/hero_quest_incident.gd").follow_carrier(q,hero)
	if hero.path.is_empty() and Quests.at(hero,goal):
		Quests.arrive(state,q,hero,city,now)

## A hero answering a merchant's private call after a goblin stole from a cart.
static func run_recovery(state: Dictionary,hero: Dictionary,delta: float,pathfinder: Callable,valid_step: Callable,now: float,grid:Array=[],depths:=PackedInt32Array()) -> void:
	var item:=CartThefts.incident(state,int(hero.get("recoverId",-1)))
	if item.is_empty() or item.status in ["lost","returned"] or int(item.hero)!=int(hero.id):
		finish_recovery(hero,now);return
	if now>=float(item.get("searchUntil",INF)) and item.status!="carried":
		CartThefts.remember(state,item,CartThefts.give_up(state,item,hero,"the trail went cold."),now)
		finish_recovery(hero,now);return
	var goal:=CartThefts.target(state,item)
	if goal.is_empty():
		CartThefts.remember(state,item,CartThefts.give_up(state,item,hero,"the trail was lost."),now)
		finish_recovery(hero,now);return
	if CartThefts.tile(hero)==CartThefts.tile(goal):
		set_route(hero,[])
		var story:=CartThefts.hand_over(state,item,hero) if item.status=="carried" else CartThefts.act(state,item,hero,now)
		if HeroLife.wounded(state,hero):
			HeroLife.tale(state,int(item.owner.get("city",-1)),story,now)
			finish_recovery(hero,now);hero.ready=float(hero.recoverUntil);return
		CartThefts.remember(state,item,story,now)
		if story.is_empty() and item.status=="hidden":
			var help:=CartThefts.call_partner(state,item,hero,now,pathfinder)
			if not help.is_empty():set_route(help.hero,help.path)
		if item.status in ["lost","returned"]:
			if item.status=="returned":RPG.reward(hero,"cart_theft:"+str(int(item.id)),"quest",1)
			finish_recovery(hero,now)
		return
	# The thief and the cart keep moving; follow their current tile.
	var last: Dictionary=hero.path[-1] if not hero.path.is_empty() else {}
	if hero.path.is_empty() or CartThefts.tile(last)!=CartThefts.tile(goal):
		var path: Variant=pathfinder.call(hero,goal,int(item.owner.get("team",0)))
		if not path is Array or path.is_empty():
			var deadline:=INF if item.status=="carried" else float(item.get("searchUntil",INF))
			if Itinerary.book(state,hero,goal,pathfinder,grid,depths,deadline):
				item.erase("blockedAt")
				return
			if not item.has("blockedAt"):item.blockedAt=now
			if now-float(item.blockedAt)>80.0:
				CartThefts.remember(state,item,CartThefts.give_up(state,item,hero,"the road became impassable."),now)
				finish_recovery(hero,now)
			return
		item.erase("blockedAt")
		var progress:=float(hero.progress)
		set_route(hero,path.duplicate(true))
		hero.progress=progress
	advance(hero,delta,valid_step)

## A hero who came to help another slip into a goblin hideout.
static func run_assist(state: Dictionary,hero: Dictionary,delta: float,valid_step: Callable,now: float) -> void:
	var item:=CartThefts.incident(state,int(hero.get("assistIdV1",-1)))
	if item.is_empty() or item.status!="hidden" or int(item.hero)<0:
		hero.erase("assistIdV1");hero.phase="roam";set_route(hero,[]);hero.ready=now+12.;return
	if not hero.path.is_empty():advance(hero,delta,valid_step)

static func finish_recovery(hero: Dictionary,now: float) -> void:
	hero.erase("recoverId");hero.phase="roam";set_route(hero,[]);hero.ready=now+12.

static func tick(state: Dictionary, delta: float, peace: bool, pathfinder: Callable, valid_step: Callable, grid: Array=[], width: int=0,distances:=PackedInt32Array()) -> void:
	if not state.has("roamingHeroesV1"):
		state.roamingHeroesV1 = {"heroes":[],"origins":[]}
	var sys: Dictionary = state.roamingHeroesV1
	var now := float(state.time)
	var scan := now >= float(sys.get("next_scan", 0))
	if scan:
		sys.next_scan = now+3.
		spawn(state,sys)
	if not grid.is_empty() and width>0:
		Quests.observe(state,grid,width,pathfinder,valid_step)
	if scan:
		Quests.craft(state,sys.heroes)
		CartThefts.expire(state,now)
	if scan:
		for i in sys.heroes.size():
			var successor:=HeroLife.retire_if_due(state,sys,sys.heroes[i],now)
			if successor.is_empty():continue
			HeroCampaign.ensure(state,successor)
			sys.heroes[i]=successor
	for hero: Dictionary in sys.heroes:
		# Normalise once after loading JSON, not once per simulation frame.
		if not Pack.initialized(hero) or not hero.rpg.get("kitVersion") is int:
			HeroCampaign.ensure(state,hero)
		HeroLife.eat(hero,delta,now)
		if hero.has("passage"):
			Itinerary.travel(state,hero,grid,distances,delta)
			continue
		var stop:=HeroLife.town_at(state,hero) if scan else {}
		if scan and int(hero.get("party",-1))<0 and Stores.can_visit(state,hero,stop):
			var visit:=HeroLife.visit(state,hero,now)
			if not visit.is_empty():hero.lastVisitV1=visit
			hero.waystation=int(stop.id)
		if HeroCampaign.recover(state,hero) or HeroCampaign.follow(state,hero):continue
		if scan and hero.phase=="roam":
			# Update the travelling kit only on a real visit, never mid-fight.
			if not stop.is_empty() and Quests.town_age(state,stop)>int(hero.get("age",0)):
				var origin:=town(state,int(hero.home))
				if not origin.is_empty() and int(origin.team)==int(stop.team):
					hero.age=Quests.town_age(state,stop)
					HeroCampaign.ensure(state,hero)
		if scan:Stores.stop(state,hero,stop,now)
		if hero.phase=="frontier":
			run_frontier(state,hero,delta,valid_step,now)
			continue
		if hero.phase=="commission":
			run_commission(state,hero,delta,pathfinder,valid_step,now,grid,distances)
			continue
		if hero.phase=="recover":
			run_recovery(state,hero,delta,pathfinder,valid_step,now,grid,distances)
			continue
		if hero.phase=="assist":
			run_assist(state,hero,delta,valid_step,now)
			continue
		if hero.phase == "roam":
			if scan and now >= float(hero.ready) and (hero.path.is_empty() or float(hero.progress) <= 0.1):
				# Hungry or worn heroes see to themselves before taking work.
				if hero.path.is_empty() and HeroLife.needs_town(state,hero):
					var shop:=HeroLife.nearest_town(state,hero)
					if not shop.is_empty() and HeroLife.town_at(state,hero).is_empty() and hero.path.is_empty():
						var to_town: Variant=pathfinder.call(hero,shop,int(shop.team))
						if to_town is Array and not to_town.is_empty():set_route(hero,to_town.duplicate(true))
					if not hero.path.is_empty():
						advance(hero,delta,valid_step)
						continue
				var greedy:=HeroLife.temper(hero)=="greedy"
				var work:=Quests.offer(state,hero,pathfinder) if greedy else {}
				var call:={"taken":true} if take_job(state,hero,pathfinder,peace) else ({} if not work.is_empty() else CartThefts.offer(state,hero,pathfinder))
				if not call.is_empty() and not call.has("taken"):
					CartThefts.start(hero,call.incident,now)
					set_route(hero,call.path)
					run_recovery(state,hero,delta,pathfinder,valid_step,now,grid,distances)
					continue
				if call.is_empty():
					if not peace and work.is_empty() and answer_frontier(state,hero,pathfinder,now):
						run_frontier(state,hero,delta,valid_step,now)
						continue
					if work.is_empty():work=Quests.offer(state,hero,pathfinder)
					if not work.is_empty():
						Quests.start(hero,work.q,now)
						set_route(hero,work.path)
						run_commission(state,hero,delta,pathfinder,valid_step,now,grid,distances)
						continue
					if hero.path.is_empty():
						if Itinerary.distant_job(state,hero,pathfinder,grid,distances):continue
						if not hero.has("patrol") and Itinerary.visit(state,hero,pathfinder,grid,distances):continue
						if preload("res://scripts/road_patrols.gd").watch(state,hero):continue
						var patrol:Array=[] if peace else preload("res://scripts/road_patrols.gd").route(state,hero,pathfinder)
						if not patrol.is_empty():set_route(hero,patrol)
						elif not hero.has("patrol"):scout(hero,state,pathfinder)
			advance(hero,delta,valid_step)
			continue
		var raid := raid_for(state,str(hero.raid))
		var city := town(state,int(hero.city))
		if peace or raid.is_empty() or city.is_empty() or int(city.team) != int(hero.team):
			disengage(hero,now)
			continue
		if hero.phase == "guard":
			continue
		if hero.phase == "ask" and (hero.answer == "declined" or now >= float(hero.deadline)):
			disengage(hero,now)
			continue
		if not advance(hero,delta,valid_step):
			disengage(hero,now)
			continue
		if not hero.path.is_empty():
			continue
		if hero.phase == "approach" or hero.phase == "ask":
			if hero.answer == "" and int(city.team) != 0:
				if float(resources(city).get("bread",0)) >= FOOD:
					hero.answer = "supplies"
			if hero.answer == "":
				continue
			if now >= float(hero.deadline):
				disengage(hero,now)
				continue
			if hero.answer in ["supplies","contract"]:
				var stock := resources(city)
				var good := "bread" if hero.answer == "supplies" else "gold"
				var cost := FOOD if hero.answer == "supplies" else int(hero.quote)
				if float(stock.get(good,0)) < cost:
					hero.answer = ""
					continue
				stock[good] = float(stock[good])-cost
				if hero.answer == "supplies":
					hero.foodV1=float(hero.get("foodV1",HeroLife.START_FOOD))+cost
					var rank := mini(2,int(record_for(hero,int(city.id)).get("rank",0))+1)
					hero.loyalty[str(int(city.id))] = {"rank":rank,"reason":"This city supplied the hero on a previous expedition."}
					notify(state,hero,city,"supplied","hero_result",TranslationServer.translate("%s received the provisions. The next contract here will cost %d gold.") % [hero.name,fee(hero,int(city.id))])
				else:
					Pack.pay(hero,cost)
					notify(state,hero,city,"hired","hero_result",TranslationServer.translate("%s received the agreed payment and set off.") % hero.name)
			hero.phase = "intercept"
			set_route(hero,hero.onward)
		if hero.phase == "intercept" and hero.path.is_empty() and now < float(raid.start)+float(raid.eta):
			var aided: bool=hero.answer in ["supplies","contract"] or int(record_for(hero,int(city.id)).get("rank",0)) >= 2
			raid.heroCoverV1 = {"power":RPG.cover_power(hero,aided),"name":str(hero.name),"id":int(hero.id)}
			hero.phase = "guard"
