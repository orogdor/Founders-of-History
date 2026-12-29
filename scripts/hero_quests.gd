extends RefCounted
## Private resident commissions. Every record and every object is JSON-safe.
const HeroLife=preload("res://scripts/hero_life.gd")
const Pack=preload("res://scripts/hero_loadout.gd")
const Catalog=preload("res://scripts/hero_quest_catalog.gd")
const Incidents=preload("res://scripts/hero_quest_incident.gd")
const Notices=preload("res://scripts/town_notice_board.gd")
const XP=preload("res://scripts/hero_progression.gd")
const FLAGSHIP:=["family_heirloom","crab_shell","potter_cargo","wolf_herd","granary_rats"]
const CARGO:= {"potter_cargo":"pottery"}
const MAX_ACTIVE:=2
const WORLD_CAP:=10
const SITE_RADIUS:=7
const MAX_ROUTE:=16
const HELP_FOOD:=4

static func data(state: Dictionary) -> Dictionary:
	if not state.get("heroQuestsV1") is Dictionary:
		state.heroQuestsV1={"quests":[],"next":1,"nextScan":0.0,"used":{},"wallets":{},"stories":[],"crafts":[]}
	return state.heroQuestsV1

static func rows(state: Dictionary) -> Array:
	return state.get("heroQuestsV1",{}).get("quests",[])

static func quest(state: Dictionary,id: int) -> Dictionary:
	for q: Dictionary in rows(state):
		if int(q.id)==id:return q
	return {}

static func town(state: Dictionary,id: int) -> Dictionary:
	for c: Dictionary in state.get("cities",[]):
		if int(c.get("id",-1))==id:return c
	return {}

static func distance(a: Dictionary,b: Dictionary) -> int:
	return absi(int(a.c)-int(b.c))+absi(int(a.r)-int(b.r))

static func at(a: Dictionary,b: Dictionary) -> bool:
	return int(a.c)==int(b.c) and int(a.r)==int(b.r)

static func stock(city: Dictionary)->Dictionary:
	return realm(city).get("resources",{})

static func realm(city: Dictionary)->Dictionary:
	var list: Variant=city.get("economy",{}).get("realms",[])
	var team:=int(city.get("team",0))
	if list is Array and team>=0 and team<list.size() and list[team] is Dictionary:return list[team]
	if list is Dictionary:return list.get(team,list.get(str(team),{}))
	return {}

static func town_age(state: Dictionary,city: Dictionary)->int:
	var t:=int(city.get("team",-1));var ages: Array=state.get("ages",[])
	if t>=0 and t<ages.size():return int(ages[t])
	return 0

static func building(city: Dictionary,id: String) -> bool:
	for b: Dictionary in city.get("economy",{}).get("buildings",[]):
		if str(b.get("type",b.get("kind","")))!=id or b.get("virtual",false):continue
		if not b.get("ready",true) or float(b.get("hp",1.))<=0. or b.get("disabled",false) or b.get("shopClosed",false):continue
		if b.get("underConstruction",false) or b.get("under_construction",false) or b.get("planned",false):continue
		if b.has("progress") and float(b.progress)<1.0:continue
		return true
	return false

static func applicable(state: Dictionary,city: Dictionary,d: Dictionary)->bool:
	if town_age(state,city)<int(d.get("age",1)) or city.get("districtOf")!=null:return false
	if d.id=="held_riders" and float(state.get("time",0))-float(city.get("lastAmbush",{}).get("time",-4000.))>900.:return false
	if d.id=="lists" and city.get("townPolicy","") not in ["festival","fair"]:return false
	for need: String in d.get("needs",[]):
		if not building(city,need):return false
	var item: String=CARGO.get(str(d.id),"")
	return item.is_empty() or float(stock(city).get(item,0.0))>=int(d.count)

static func route(from: Dictionary,to: Dictionary,team: int,pathfinder: Callable)->Variant:
	if at(from,to):return []
	var path: Variant=pathfinder.call(from,to,team)
	if path is Array and not path.is_empty() and path.size()<=MAX_ROUTE and at(path[-1],to):return path.duplicate(true)
	return null

static func map_cell(grid: Array,width: int,c: int,r: int)->Dictionary:
	var i:=r*width+c
	if c<0 or c>=width or r<0 or i<0 or i>=grid.size():return {}
	return grid[i]

static func water_near(grid: Array,width: int,c:int,r:int)->bool:
	for o: Vector2i in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var tile:=map_cell(grid,width,c+o.x,r+o.y)
		if not tile.is_empty() and (tile.get("river",false) or tile.get("lake",false) or tile.get("freshwater",false)):
			return true
	return false

static func choose_sites(state: Dictionary,city: Dictionary,d: Dictionary,grid: Array,width: int,pathfinder: Callable,valid_step: Callable)->Array:
	var team:=int(city.team)
	var kind:=str(d.get("site","land"))
	if kind in ["ruins","cave"]:
		# Use the recorded landmark without taking a relic or awakening a dragon.
		var places:Array=state.get("landmarks",[]) if kind=="ruins" else state.get("mythicWorld",{}).get("sites",[])
		for site:Dictionary in places:
			if site.get("kind","")!=("ruins" if kind=="ruins" else "dragon") or site.get("cleared",false):continue
			if distance(city,site)>SITE_RADIUS or at(city,site):continue
			var target:={"c":int(site.c),"r":int(site.r),"count":int(d.count)}
			if valid_step.call(target) and route(city,target,team,pathfinder) is Array and route(target,city,team,pathfinder) is Array:return [target]
		return []
	if kind=="settlement" and d.get("mode") not in ["escort","negotiate"]:
		return [{"c":int(city.c),"r":int(city.r),"count":int(d.count)}]
	if kind=="settlement":
		var nearby: Array=state.get("cities",[]).filter(func(other):return int(other.id)!=int(city.id) and distance(city,other)<=SITE_RADIUS)
		nearby.sort_custom(func(a,b):return distance(city,a)<distance(city,b))
		for other: Dictionary in nearby:
			if route(city,other,team,pathfinder) is Array and route(other,city,team,pathfinder) is Array:return [{"c":int(other.c),"r":int(other.r),"count":int(d.count)}]
		return []
	var candidates: Array=[]
	for dz in range(-SITE_RADIUS,SITE_RADIUS+1):
		for dx in range(-SITE_RADIUS,SITE_RADIUS+1):
			var dist:=absi(dx)+absi(dz)
			if dist<1 or dist>SITE_RADIUS:continue
			var c:=int(city.c)+dx;var r:=int(city.r)+dz
			var tile:=map_cell(grid,width,c,r)
			if tile.is_empty() or not tile.get("land",false) or tile.get("mountain",false):continue
			var p:={"c":c,"r":r}
			if not valid_step.call(p):continue
			if kind=="water" and not water_near(grid,width,c,r):continue
			if kind=="forest" and not str(tile.get("visualBiome",tile.get("biome",""))).to_lower() in ["forest","woodland","taiga","jungle","lush_river"]:
				if not tile.get("forest",false):continue
			if state.get("cities",[]).any(func(other):return at(other,p)):continue
			p.score=dist*10+posmod(c*17+r*13+str(d.id).hash(),10)
			candidates.append(p)
	candidates.sort_custom(func(a,b):return int(a.score)<int(b.score))
	var result: Array=[]
	var wanted:=3 if d.id=="crab_shell" else 1
	for p: Dictionary in candidates.slice(0,32):
		if result.any(func(other):return distance(p,other)<2):continue
		var previous: Dictionary=city if result.is_empty() else result[-1]
		if not route(previous,p,team,pathfinder) is Array or not route(p,city,team,pathfinder) is Array:continue
		p.erase("score")
		p.count=[4,3,3][result.size()] if wanted==3 else int(d.count)
		result.append(p)
		if result.size()>=wanted:return result
	return []

static func spawn(state: Dictionary,city: Dictionary,d: Dictionary,sites: Array,now: float,pathfinder: Callable)->Dictionary:
	if sites.is_empty():return {}
	var sys:=data(state);var id:=int(sys.next);sys.next=id+1
	var q:={"id":id,"key":str(d.id),"name":str(d.name),"issuer":str(d.issuer),"summary":str(d.summary),"city":int(city.id),"cityName":str(city.get("name","")),"originC":int(city.c),"originR":int(city.r),"team":int(city.team),"c":int(sites[0].c),"r":int(sites[0].r),"sites":sites.duplicate(true),"siteIndex":0,"status":"posted","stageText":str(d.stages[0]),"progress":0,"count":int(d.count),"reward":int(d.reward),"xp":int(d.xp),"outcome":"","needsHelp":false,"visibleLocation":false,"age":int(d.age),"mode":str(d.mode),"due":now,"expires":now+7200.0,"aid":false}
	var wallet:=str(int(city.id))+":"+str(d.issuer)
	q.wallet=wallet
	# A private commission has its own ledger, independent of crown resources.
	if not sys.wallets.has(wallet):sys.wallets[wallet]=int(d.reward)*4
	if int(sys.wallets[wallet])<int(d.reward):sys.wallets[wallet]=int(d.reward) # later household earnings
	var item: String=CARGO.get(str(d.id),"")
	if not item.is_empty():
		var resources:=stock(city)
		if float(resources.get(item,0.))<int(d.count):return {}
		resources[item]=float(resources[item])-int(d.count)
		q.cargoGood=item
	if str(d.id)=="granary_rats":
		var resources:=stock(city)
		var loss:=minf(float(resources.get("grain",0.)),3.0)
		if loss>0.0:resources.grain=float(resources.grain)-loss
		q.spoiledGrain=loss
	Incidents.seed(q,d,now)
	if str(d.id) in ["family_heirloom","potter_cargo"]:
		var way: Variant=route(city,sites[0],int(city.team),pathfinder)
		if way is Array and not way.is_empty():
			q.status="incident"
			q.thief={"c":int(city.c),"r":int(city.r),"path":way,"due":now+4.0}
			for item_record: Dictionary in q.get("objects",[]):
				item_record.c=int(city.c);item_record.r=int(city.r)
	sys.quests.append(q);sys.used[str(int(city.id))+":"+str(d.id)]=true
	return q

static func observe(state: Dictionary,grid: Array,width: int,pathfinder: Callable,valid_step: Callable)->void:
	var sys:=data(state);var now:=float(state.get("time",0.0))
	for q: Dictionary in rows(state):
		if str(q.status)=="incident":
			var thief: Dictionary=q.thief
			if now<float(thief.due):continue
			if thief.path.is_empty():
				q.status="posted";q.erase("thief");continue
			var step: Dictionary=thief.path.pop_front()
			thief.c=int(step.c);thief.r=int(step.r);thief.due=now+4.0
			for item: Dictionary in q.get("objects",[]):
				item.c=thief.c;item.r=thief.r
		elif q.status=="posted" and now>=float(q.expires):
			q.status="failed";q.outcome="The commission was left unresolved."
	if now<float(sys.nextScan):return
	sys.nextScan=now+55.0
	if state.get("roamingHeroesV1",{}).get("heroes",[]).is_empty():return
	# A hard worldwide queue of ten was exhausted before late starters had
	# a chance. Reserve room for two local cases per wandering hero, rotate
	# the town scanned first and bound the number of path searches per scan.
	var active:=0
	var counts:={}
	for q:Dictionary in rows(state):
		if q.status in ["done","failed"]:continue
		active+=1
		var town_id:=int(q.city)
		counts[town_id]=int(counts.get(town_id,0))+1
	var capacity:=maxi(WORLD_CAP,2*state.roamingHeroesV1.heroes.size())
	if active>=capacity:return
	var definitions:=Catalog.all()
	definitions.sort_custom(func(a,b):
		var x: int=FLAGSHIP.find(a.id);var y: int=FLAGSHIP.find(b.id)
		return (x if x>=0 else 99)<(y if y>=0 else 99))
	var cities:Array=state.get("cities",[])
	var cursor:=int(sys.get("cursor",0))
	var examined:=0
	for offset in cities.size():
		var index:=(cursor+offset)%cities.size()
		var city:Dictionary=cities[index]
		sys.cursor=index+1
		if town_age(state,city)<1 or city.get("districtOf")!=null:continue
		if int(counts.get(int(city.id),0))>=MAX_ACTIVE:continue
		examined+=1
		# Give timely requests a chance before a festival ends. Keep the
		# original order for the remaining commissions and a unique ID per town.
		var pool:=definitions.duplicate()
		var wishes:Array=["held_riders","lists"]
		if city.get("townPolicy","")=="fair":wishes.append("road_escort")
		if city.get("townDays",{}).get("kind","")=="trade":wishes.append("lost_factor")
		if building(city,"inn"):wishes.append("false_scales")
		if building(city,"smith"):wishes.append("ruin_blade")
		for i in range(wishes.size()-1,-1,-1):
			for item:Dictionary in definitions:
				if item.id==wishes[i]:
					pool.erase(item)
					pool.push_front(item)
					break
		for d: Dictionary in pool:
			if sys.used.has(str(int(city.id))+":"+str(d.id)) or not applicable(state,city,d):continue
			var sites:=choose_sites(state,city,d,grid,width,pathfinder,valid_step)
			if not sites.is_empty() and not spawn(state,city,d,sites,now,pathfinder).is_empty():
				active+=1;break
		if active>=capacity or examined>=6:break

static func offer(state: Dictionary,hero: Dictionary,pathfinder: Callable)->Dictionary:
	var best: Dictionary={};var score:=INF
	for q: Dictionary in rows(state):
		if q.status!="posted":continue
		var city:=town(state,int(q.city))
		if city.is_empty() or int(city.team)!=int(q.team):continue
		var reach:=SITE_RADIUS+2 if city.get("localDeeds",{}).has("trail_signs") else SITE_RADIUS
		if hero.has("roadScout"):reach+=2
		if distance(hero,city)>reach:continue
		if int(hero.get("age",0))<int(q.age):continue
		var home:=town(state,int(hero.get("home",-1)))
		var rank:=int(hero.get("loyalty",{}).get(str(int(city.id)),{}).get("rank",0))
		if not home.is_empty() and int(home.team)!=int(city.team) and rank<1:continue
		var target: Dictionary=q.sites[0]
		var path: Variant=route(hero,target,int(city.team),pathfinder)
		if not path is Array:continue
		var next:=float(path.size())-float(rank)*1.75+float(int(q.id)%5)*.021
		if next<score:
			score=next;best={"q":q,"path":path}
	return best

static func start(hero: Dictionary,q: Dictionary,now: float)->void:
	hero.questId=int(q.id);hero.phase="commission"
	q.hero=int(hero.id);q.heroName=str(hero.name);q.status="track"
	q.stageText="Following the first clues."
	q.started=now;q.due=now

static func target_for(q: Dictionary,city: Dictionary)->Dictionary:
	if q.status=="return":return city
	var i:=int(q.get("siteIndex",0));var sites: Array=q.get("sites",[])
	if i<0 or i>=sites.size():return {}
	return sites[i]

static func arrive(state: Dictionary,q: Dictionary,hero: Dictionary,city: Dictionary,now: float)->void:
	q.c=int(hero.c);q.r=int(hero.r);q.visibleLocation=true
	if q.status=="return":
		finish(state,q,hero,city,now);return
	q.status="work"
	var explored: Array=state.get("explored",[])
	if int(city.team)==0 and not explored.is_empty() and explored[0] is Dictionary:
		explored[0]["%d:%d" % [int(q.c),int(q.r)]]=true
	q.stageText="Examining the place."
	q.due=now+2.5

static func ask_help(state: Dictionary,q: Dictionary,hero: Dictionary,city: Dictionary,now: float)->void:
	if q.get("asked",false):return
	q.asked=true;q.needsHelp=int(city.team)==0;q.helpUntil=now+32.
	if not q.needsHelp:return
	q.stageText="Asks for 4 bread for the journey. Without an answer, goes on alone."
	Notices.post(state,"commission_help:"+str(int(q.id)),"hero_quest_help",city,"%s asks for 4 bread: %s. Reply in the heroes' journal." % [hero.name,q.name])

static func help(state: Dictionary,id: int,city_id: int)->String:
	var q:=quest(state,id);var c:=town(state,city_id)
	if q.is_empty() or c.is_empty() or int(c.team)!=0 or int(q.city)!=city_id or not q.get("needsHelp",false) or float(state.time)>=float(q.get("helpUntil",0.)):return "The call for help is no longer open."
	var resources:=stock(c)
	if float(resources.get("bread",0.0))<HELP_FOOD:return "The town does not have four loaves of bread."
	# The commission runs at the site; aid is issued as a real allocation once.
	resources.bread=float(resources.bread)-HELP_FOOD
	q.aid=true;q.needsHelp=false;q.aidArrives=float(state.time)+6.0
	q.stageText="Supplies are moving to the scene."
	return "The supplies were sent on their way."

static func work(state: Dictionary,q: Dictionary,hero: Dictionary,city: Dictionary,now: float)->void:
	if q.get("needsHelp",false):
		if now<float(q.helpUntil):return
		q.needsHelp=false
	if q.get("aid",false) and now>=float(q.get("aidArrives",INF)) and not q.get("aidCredited",false):
		q.aidCredited=true
		hero.foodV1=float(hero.get("foodV1",HeroLife.START_FOOD))+HELP_FOOD
		var loyalty: Dictionary=hero.get("loyalty",{})
		var prior: Dictionary=loyalty.get(str(int(city.id)),{})
		loyalty[str(int(city.id))]={"rank":mini(2,int(prior.get("rank",0))+1),"reason":"The town sent supplies for the journey."}
		hero.loyalty=loyalty
	if q.get("aid",false) and not q.get("aidCredited",false):return
	if now<float(q.get("due",0.0)):return
	if q.key=="crab_shell" and int(q.siteIndex)==1 and not q.get("asked",false) and int(hero.get("level",1))<=2:
		ask_help(state,q,hero,city,now)
		if q.needsHelp:return
	var d:=Catalog.get_quest(str(q.key))
	if d.is_empty():fail(q,hero,now,"The task data is missing.");return
	# A live crayfish takes several hits. Its HP and the hero's work fatigue
	# survive saving just like the uncollected shell.
	if q.key=="crab_shell" and int(q.get("workSite",-1))==int(q.siteIndex) and int(q.get("workStage",0))>0:
		for crab: Dictionary in q.get("objects",[]):
			if crab.status!="alive" or int(crab.siteIndex)!=int(q.siteIndex):continue
			var before:=float(crab.get("hp",12.0+2.0*int(q.siteIndex)))
			var strength:=5.0+float(hero.get("level",1))*.75+float(hero.get("gear",{}).get("weapon",1))*.35
			if Pack.initialized(hero):
				strength+=clampf((float(Pack.strike(hero))-18.)*.09,-1.2,3.)
			crab.hp=maxf(0.0,before-strength)
			if float(crab.hp)>0.0:
				q.action="attack";q.actionAt=now;q.actionObject=crab.id
				q.actionHeading=TAU*float(posmod(int(crab.ordinal),8))/8.0
				q.stageText=["The crayfish lunges from the reeds with its claw.","The crayfish sidesteps on the stones.","The crayfish retreats into shallow water."][int(q.siteIndex)]
				q.due=now+1.55
				hero.questExertionV1=float(hero.get("questExertionV1",0.0))+.5
				return
			break
	var update: Dictionary=Incidents.work(q,hero,d,now)
	if q.get("action","")=="attack" and q.key!="crab_shell":Pack.strike(hero)
	q.stageText=str(update.get("detail",q.stageText))
	q.progress=clampi(int(q.get("delivered",0))+int(update.get("carry",q.progress)),0,int(q.count))
	q.due=now+(3.2 if q.key=="crab_shell" else 4.4 if hero.has("roadScout") else 5.2)
	q.actionAt=now
	if q.key not in FLAGSHIP and update.get("advanced",false):
		var prompts: Array=d.get("stages",[])
		var position:=clampi(int(q.get("workStage",1))-1,0,maxi(0,prompts.size()-1))
		if not prompts.is_empty():q.stageText=str(prompts[position])
	if not update.get("siteDone",false):return
	var next_index:=int(q.siteIndex)+1
	q.siteIndex=next_index
	q.status="return" if next_index>=q.sites.size() else "track"
	if q.status=="track":q.visibleLocation=false
	if q.status=="return":q.stageText="Returning to the person who asked.";q.c=int(city.c);q.r=int(city.r);q.visibleLocation=true
	else:q.stageText="Moving to the next place."
	q.action="walk"

static func release(hero: Dictionary,now: float)->void:
	hero.erase("questId");hero.phase="roam";hero.path=[];hero.progress=0.0;hero.ready=now+12.0
	if Pack.initialized(hero):hero.rpg.stopAt=0.

static func fail(q: Dictionary,hero: Dictionary,now: float,reason: String)->void:
	q.status="failed";q.needsHelp=false;q.outcome=reason;q.ended=now
	release(hero,now)

# Only an actual handover changes local conditions. Store the commission
# ID in the town so a later visit can use the outcome without scanning history.
const LEGACIES:={
	"wolf_herd":"Shepherds now recognise wolf tracks. Local pasture defence against wolves increases by 6.",
	"granary_rats":"Sealed stores give this town 3 extra defence against goblin theft.",
	"trail_signs":"Repaired waymarks carry requests for help two tiles farther.",
	"trapped_healer":"The rescued healer now treats visiting heroes without charge."
}

static func finish(state: Dictionary,q: Dictionary,hero: Dictionary,city: Dictionary,now: float)->void:
	if q.status!="return":return
	var d:=Catalog.get_quest(str(q.key));var sys:=data(state)
	var amount:=Incidents.deliver(q,now)
	q.delivered=int(q.get("delivered",0))+amount
	if (q.key=="crab_shell" and int(q.delivered)!=10) or (q.key=="family_heirloom" and int(q.delivered)!=1) or (q.key=="potter_cargo" and int(q.delivered)<1):
		fail(q,hero,now,"The ordered catch or item was not found.");return
	q.status="done";q.needsHelp=false;q.ended=now
	q.progress=int(q.delivered) if q.mode in ["recover","hunt"] and int(q.delivered)>0 else int(q.count)
	q.stageText="Commission completed.";q.outcome=str(d.get("outcome","Job done."))
	if q.get("aidCredited",false):city.heroTalesCount=int(city.get("heroTalesCount",0))+1
	if q.key=="lost_factor" and not hero.has("roadScout"):
		hero.roadScout={"town":int(city.id),"quest":int(q.id)}
	if q.key=="ruin_blade":
		hero.patternBlade={"town":int(city.id),"quest":int(q.id)}
	if q.key=="lists":hero.guildPennants=int(hero.get("guildPennants",0))+1
	if LEGACIES.has(q.key):
		if not city.has("localDeeds"):city.localDeeds={}
		city.localDeeds[q.key]=int(q.id)
		q.legacy=LEGACIES[q.key]
	if q.key=="potter_cargo":
		q.outcome="The potter got back %d of six clay pots." % int(q.delivered)
	if q.has("cargoGood") and amount>0:
		var s:=stock(city);var good:=str(q.cargoGood)
		s[good]=float(s.get(good,0.))+amount
	var payout:=mini(int(sys.wallets.get(str(q.wallet),0)),int(q.reward))
	if q.key=="potter_cargo":payout=floori(float(payout)*int(q.delivered)/6.0)
	sys.wallets[str(q.wallet)]=maxi(0,int(sys.wallets.get(str(q.wallet),0))-payout)
	Pack.pay(hero,payout)
	q.paid=payout
	var difficulty:=6 if int(q.xp)>=45 else 4 if int(q.xp)>=30 else 1
	var earned:=XP.reward(hero,"commission:"+str(int(q.id)),"quest",difficulty)
	q.earned=int(earned.earned)
	sys.stories.push_front({"key":q.key,"city":q.city,"text":q.outcome,"time":now})
	HeroLife.deed(hero)
	HeroLife.tale(state,int(q.city),TranslationServer.translate("%s: %s") % [str(hero.name),TranslationServer.translate(str(q.outcome))],now)
	if sys.stories.size()>48:sys.stories.pop_back()
	if q.key=="crab_shell":
		var craft:={"quest":int(q.id),"city":int(q.city),"hero":int(hero.id),"kind":"crab_carapace","shells":10,"readyAt":now+24.0,"done":false}
		sys.crafts.append(craft)
	release(hero,now)

static func craft(state:Dictionary,heroes:Array)->void:
	var now:=float(state.get("time",0.0))
	for job: Dictionary in state.get("heroQuestsV1",{}).get("crafts",[]):
		if job.get("done",false) or now<float(job.readyAt):continue
		var city:=town(state,int(job.city))
		# If the tailor was lost, the shells remain reserved for the job.
		if city.is_empty() or not building(city,"tailor"):continue
		for h: Dictionary in heroes:
			if int(h.id)!=int(job.hero):continue
			job.done=true
			h.carapaceArmourV1={"quest":int(job.quest),"city":int(job.city),"protection":1,"shells":10,"equipped":true}
			var q:=quest(state,int(job.quest))
			if not q.is_empty():q.outcome="The ten shells were made into giant crayfish shell armour. %s received it." % str(h.name)
			break

static func public_rows(state: Dictionary)->Array:
	var result: Array=[]
	for q: Dictionary in rows(state):
		var c:=town(state,int(q.city))
		if q.status=="incident" or c.is_empty() or int(c.team)!=0 or int(q.team)!=0:continue
		var row:=q.duplicate(false)
		row.erase("objects");row.erase("sites");row.erase("thief")
		if not row.visibleLocation:
			row.c=int(c.c);row.r=int(c.r)
		result.append(row)
	return result
