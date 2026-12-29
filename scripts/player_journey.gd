extends RefCounted
## The player's own adventurer. This record never joins roamingHeroes, a city's
## households or an army. All distances in this file are detail-map coordinates.
const Kit=preload("res://scripts/player_kit.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Nav=preload("res://scripts/local_navigation.gd")

const CALLINGS:=["warden","ranger","traveller"]
const Merchants=preload("res://scripts/hero_outfitters.gd")
const FACILITIES:={
	"hall":"Town hall","market":"Market","trading_post":"Trading post","merchant_house":"Merchant house",
	"tavern":"Tavern","inn":"Inn","smith":"Smithy","workshop":"Workshop","barracks":"Barracks",
	"guildhall":"Guildhall","dock":"Dock","hunter":"Hunter's lodge","lumber":"Timber camp","farm":"Farm",
	"quarry":"Quarry","fisher":"Fishing hut","school":"School","temple":"Temple","well":"Well"}
const HARVEST:={"tree":"wood","berry":"herb","stone":"flint"}
const SERVICE_RADIUS:=6.0
const STOPS:=["oath","training","provisions","expedition","report","road","vow","watch"]
const CARDS:=["First light","The straw guard","A choice of trails","Outside the gates","A promise kept","The long road","Homecoming","Warden of the roads"]
const JOURNAL_LIMIT:=20

static func t(s:String)->String:
	return TranslationServer.translate(s,"player_hero")

static func capital(state:Dictionary)->Dictionary:
	return Diplomacy.capital(state,0)

static func tile_of(entry:Dictionary)->Vector2i:
	return Vector2i(int(entry.get("c",-1)),int(entry.get("r",-1)))

static func at_tile(state:Dictionary,tile:Vector2i)->Dictionary:
	for city:Dictionary in state.get("cities",[]):
		if tile_of(city)==tile:return city
		var district:Variant=city.get("districts",{}).get("%d:%d"%[tile.x,tile.y])
		if district is Dictionary:return district
	return {}

static func world_at(state:Dictionary,tile:Vector2i)->Dictionary:
	var context:=at_tile(state,tile)
	return context.get("world",{}) if not context.is_empty() else state.get("tileWorlds",{}).get("%d:%d"%[tile.x,tile.y],{})

static func enter(state:Dictionary)->Dictionary:
	var p:Dictionary=state.playerHero if state.get("playerHero") is Dictionary else {}
	var age:=clampi(Period.campaign_age(state,0),0,6)
	Kit.ensure(p,age)
	p.age=age
	if not p.get("calling","") in CALLINGS:p.calling=""
	p.name=clean_name(str(p.get("name","")))
	if not p.get("chapter","") in STOPS:p.chapter="oath"
	for key in ["fame","picked","quest","binds","tallies","seen","delivery","stash"]:
		if not p.get(key) is Dictionary:p[key]={}
	if not p.get("log") is Array:p.log=[]
	if not p.get("location") is Dictionary:p.location={}
	if not p.has("tracking"):p.tracking="story"
	for key in ["deaths","herbs","hunts","raids","assists","practices","tradeCount","craftCount"]:
		p[key]=maxi(0,int(p.get(key,0)))
	state.playerHero=p
	return p

static func clean_name(s:String)->String:
	var result:=""
	for letter in s.strip_edges():
		if letter.unicode_at(0)>=32 and letter not in ["[","]","{","}"]:result+=letter
		if result.length()>=20:break
	return result.strip_edges()

static func note(p:Dictionary,now:float,message:String)->String:
	if message.is_empty():return message
	p.log.push_front({"when":now,"text":message})
	if p.log.size()>JOURNAL_LIMIT:p.log.resize(JOURNAL_LIMIT)
	return message

static func calling_name(key:String)->String:
	match key:
		"warden":return t("Warden")
		"ranger":return t("Ranger")
		"traveller":return t("Wayfarer")
	return t("New adventurer")

static func calling_description(key:String)->String:
	match key:
		"warden":return t("Hold the line at close range. Start with Might and Guard.")
		"ranger":return t("Hunt from a distance. Start with Marksman and Agility.")
	return t("Travel light and live off the land. Start with Survival and Vigor.")

static func swear(p:Dictionary,title:String,calling:String,now:float)->String:
	if not p.calling.is_empty() or calling not in CALLINGS:return ""
	p.calling=calling
	p.name=clean_name(title)
	if p.name.is_empty():p.name=calling_name(calling)
	var perks:Dictionary={"warden":["might","guard"],"ranger":["marksman","agility"],"traveller":["survival","vigor"]}
	for key:String in perks[calling]:
		p.points+=1
		Kit.spend(p,key)
	var stats:=Kit.stats(p)
	p.hp=stats.hp
	p.stamina=stats.stamina
	p.chapter="training"
	p.tracking="story"
	return note(p,now,t("%s set out as a %s.")%[p.name,calling_name(calling)])

static func destination(state:Dictionary,p:Dictionary)->Vector2i:
	var home:=tile_of(capital(state))
	if float(p.get("hp",0.))<=0:return home
	var loc:Dictionary=p.get("location",{})
	var at:=tile_of(loc)
	if at.x<0 or at.y<0 or at.x>=Grid.COLS or at.y>=Grid.ROWS:return home
	var known:Array=state.get("explored",[])
	if known.is_empty() or not known[0].has("%d:%d"%[at.x,at.y]):return home
	return at

static func save_place(p:Dictionary,tile:Vector2i,foot:Vector3,yaw:float,pitch:float)->void:
	if not foot.is_finite() or not is_finite(yaw) or not is_finite(pitch):return
	p.location={"c":tile.x,"r":tile.y,"x":foot.x,"y":foot.y,"z":foot.z,"yaw":yaw,"pitch":pitch}

static func wanted_position(p:Dictionary,tile:Vector2i)->Variant:
	var loc:Dictionary=p.get("location",{})
	if tile_of(loc)!=tile or not loc.has("x") or not loc.has("z"):return null
	var foot:=Vector3(float(loc.x),float(loc.get("y",0.)),float(loc.z))
	if not foot.is_finite() or absf(foot.x)>119. or absf(foot.z)>104.:return null
	return foot

static func hall_of(town:Dictionary)->Dictionary:
	for b:Dictionary in town.get("economy",{}).get("buildings",[]):
		if b.get("type","")=="hall" and not b.get("virtual",false) and float(b.get("hp",0.))>0.:return b
	return {}

static func door(building:Dictionary)->Vector2:
	if building.is_empty():return Vector2.ZERO
	var entry:=Nav.door(building)
	return Vector2(entry.x,entry.z)

static func foot_of(obj:Dictionary)->Vector2:
	return Vector2(float(obj.get("x",0)),float(obj.get("z",0)))

static func credit(p:Dictionary,town:Dictionary,points:int)->void:
	var key:=str(int(town.id))
	p.fame[key]=mini(100,int(p.fame.get(key,0))+points)

static func standing(p:Dictionary,town:Dictionary)->int:
	return int(p.fame.get(str(int(town.get("id",-1))),0))

static func has_site(site:Dictionary)->bool:
	return site.get("ready",false) and float(site.get("hp",0))>0 and not site.get("disabled",false) and not site.get("virtual",false) and not site.get("shopClosed",false)

static func facility(kind:String)->String:
	return str(Merchants.VENDORS.get(kind,FACILITIES.get(kind,"")))

## Find accessible services on foot. Only the public entrance is a counter.
## This scan is run at walking pace and checked again at the time of purchase.
static func counter(town:Dictionary,foot:Vector2,reachable:=Callable(),state:Dictionary={})->Dictionary:
	var team:=int(town.get("team",-1))
	if team<0:return {}
	if team!=0:
		var city:=town
		if town.has("districtOf"):
			city={}
			for parent:Dictionary in state.get("cities",[]):
				if parent.id==town.districtOf and int(parent.team)==team:city=parent;break
		if city.is_empty() or state.is_empty() or city.get("besieged",false) or not Diplomacy.merchant_access(state,0,city):return {}
	var best:Dictionary={}
	var distance:=SERVICE_RADIUS
	for b:Dictionary in town.get("economy",{}).get("buildings",[]):
		var kind:String=b.get("type","")
		if facility(kind).is_empty() or not has_site(b):continue
		var vendor:=Merchants.open(b,team)
		if team!=0 and (not vendor or kind=="hall"):continue
		if Merchants.VENDORS.has(kind) and not vendor:continue
		if foot.distance_squared_to(foot_of(b))>2500.:continue
		var point:=door(b)
		var d:=foot.distance_to(point)
		if d>distance or (reachable.is_valid() and not reachable.call(point)):continue
		best={"site":kind,"name":t(facility(kind)),"at":point,"distance":d,
			"shop":vendor,
			"forge":vendor and Merchants.can_repair_at(kind),
			"beds":team==0 and kind in ["hall","tavern","inn","temple"]}
		distance=d
	return best

## Ground finds are fallen twigs, loose flakes and leaves next to real resources.
## They have their own bounded, saved cooldown. They are never a second claim on
## a workman's cargo, a leased mine or the city's stockpile.
static func find_source(state:Dictionary,p:Dictionary,tile:Vector2i,foot:Vector2,limit:float,item_id:="",unseen_only:=false,view:Node=null)->Dictionary:
	var world:=world_at(state,tile)
	# A settlement or landmark may render a cleared copy of the ground.
	# Consider only the plants and loose stone left in that copy.
	if is_instance_valid(view) and "world_data" in view and view.world_data.has("resources"):
		world=view.world_data
	var best:Dictionary={}
	var nearest:=limit*limit
	var now:=float(state.time)
	for obj:Dictionary in world.get("resources",[]):
		var resource:String=obj.get("kind","")
		if not HARVEST.has(resource) or obj.get("cleared",false) or obj.get("removed",false) or float(obj.get("amount",0))<=0.:continue
		var id:String=HARVEST[resource]
		if not item_id.is_empty() and id!=item_id:continue
		var point:=foot_of(obj)
		var dist:=foot.distance_squared_to(point)
		if dist>nearest:continue
		var key:="%d,%d/%s/%d"%[tile.x,tile.y,resource,int(obj.get("id",-1))]
		if float(p.picked.get(key,0.))>now:continue
		if unseen_only and p.quest.get("sources",{}).has(key):continue
		if is_instance_valid(view) and view.has_method("nature_hidden") and view.nature_hidden(obj):continue
		best={"id":id,"at":point,"key":key}
		nearest=dist
	return best

static func gather(state:Dictionary,p:Dictionary,tile:Vector2i,foot:Vector2,view:Node=null)->String:
	var source:=find_source(state,p,tile,foot,3.8,"",false,view)
	if source.is_empty():return t("Move closer to a tree, berry bush or stone outcrop.")
	if float(p.stamina)<4.:return t("Catch your breath first.")
	var count:=2 if int(p.skills.get("survival",0))>=2 else 1
	if not Kit.add(p,source.id,count):return t("Make room in your pack.")
	p.stamina-=4.
	var now:=float(state.time)
	for key:String in p.picked.keys():
		if float(p.picked[key])<=now:p.picked.erase(key)
	p.picked[source.key]=now+360.
	p.tallies[source.id]=int(p.tallies.get(source.id,0))+count
	if source.id=="herb":p.herbs+=count
	var reward:=Kit.reward(p,2,0)
	var message:=t("Gathered %d × %s.")%[count,Kit.title(source.id)]
	if p.chapter=="expedition" and p.quest.get("path")=="trail":
		if not p.quest.get("sources") is Dictionary:p.quest.sources={}
		if not p.quest.sources.has(source.key):
			p.quest.sources[source.key]=true
			p.quest.found=int(p.quest.get("found",0))+1
		if int(p.quest.found)>=3:
			p.chapter="report"
			message+=" "+t("Return to the hall.")
	return (message+" "+reward).strip_edges()

static func did_kill(p:Dictionary,kind:String,now:float)->String:
	var previous:String=p.chapter
	match kind:
		"practice":
			p.practices+=1
			if p.chapter=="training":
				p.chapter="provisions"
				Kit.add(p,"bronze_mark")
		"hunt":
			p.hunts+=1
			if p.chapter=="expedition" and p.quest.get("path")=="hunt":p.chapter="report"
		"raider","monster":
			p.raids+=1
			if p.chapter=="expedition" and p.quest.get("path")=="hunt":p.chapter="report"
	if p.chapter!=previous:return note(p,now,t("Objective complete. Return to the hall."))
	return ""

static func story_name(p:Dictionary)->String:
	return t(CARDS[maxi(0,STOPS.find(str(p.chapter)))])

static func story_goal(p:Dictionary)->String:
	match p.chapter:
		"oath":return t("Choose a calling for your hero.")
		"training":return t("Strike the straw guard until it falls, or ask at the hall for field work.")
		"provisions":return t("Speak to the quartermaster at a town hall and choose a trail.")
		"expedition":
			if p.quest.get("path")=="hunt":return t("Hunt one wild animal, or defeat an attacker. Return to a hall to change paths.")
			return t("Gather at three different sources. Search near trees, berry bushes or stone.  %d / 3")%int(p.quest.get("found",0))
		"report":return t("Report to a town hall to receive the Oak pin.")
		"road":return t("Visit a neighbouring tile on foot or meet workers at two different types of buildings.  %d / 2")%p.seen.size()
		"vow":return t("Bring your road report to the hall for a Waystone.")
	return t("Find work at the hall and defend the roads. Your reputation belongs to each town.")

static func observe(p:Dictionary,tile:Vector2i,site:String,now:float)->String:
	if p.chapter!="road":return ""
	if site not in ["hall",""] and not facility(site).is_empty():p.seen[site]=true
	if p.seen.size()>=2 or (p.quest.has("c") and tile_of(p.quest)!=tile):
		p.chapter="vow"
		return note(p,now,t("Road survey complete. Return to the hall."))
	return ""

static func dialogue(p:Dictionary,town:Dictionary)->String:
	var name:String=town.get("name","")
	match p.chapter:
		"training":return t("The yard is yours, %s. Try a bow or close with the straw guard. We also need hands in the field.")%p.name
		"provisions":return t("The gatherers need a path through the woods. Will you mark the useful plants or bring down game?")
		"expedition":return t("Footprints change in the rain. You can try the other trail if the first is too quiet.")
		"report":return t("Your work is already helping the families. Wear this oak pin and carry word beyond the hall.")
		"road":return t("Listen at two different places of work or travel to the next stretch of land. Come back with news.")
		"vow":return t("You have earned this stone. Carry it on the road and remember where your journey began.")
	return t("People in %s remember your deeds. There is always work for a steady hand.")%name

static func responses(p:Dictionary)->Dictionary:
	match p.chapter:
		"training","provisions":return {"trail":t("Scout three sources"),"hunt":t("Track wild game")}
		"expedition":return {"trail":t("Switch to scouting")} if p.quest.get("path")=="hunt" else {"hunt":t("Switch to hunting")}
		"report":return {"oak":t("Accept the Oak pin")}
		"vow":return {"stone":t("Accept the Waystone")}
	return {}

static func reply(p:Dictionary,town:Dictionary,key:String,now:float)->String:
	if town.is_empty() or int(town.get("team",-1))!=0 or not responses(p).has(key):return ""
	var text:=""
	match key:
		"trail","hunt":
			p.chapter="expedition"
			p.quest.path=key
		"oak":
			if not Kit.add(p,"oak_pin"):return t("Make room in your pack.")
			credit(p,town,8)
			text=t("Received the Oak pin.")+" "+Kit.reward(p,55,12)
			p.chapter="road"
			p.seen={}
			p.quest={"c":town.c,"r":town.r}
		"stone":
			if not Kit.add(p,"waystone"):return t("Make room in your pack.")
			credit(p,town,12)
			text=t("Received the Waystone.")+" "+Kit.reward(p,90,25)
			p.chapter="watch"
	p.tracking="story"
	return note(p,now,(text+" "+story_goal(p)).strip_edges())

## Repeatable, local contracts from an outfitter. Only one live order, a fixed
## issuer, and explicit hand-in. Promises and abandoning jobs confer no standing.
const ORDERS:={
	"medicine":["A healer's satchel","bandage",2,13,28],
	"meal":["Food for the watch","ration",2,11,26],
	"watch":["Clear the road","",1,22,44],
	"bundle":["Materials for the yard","wood",3,7,18]}

static func order_name(key:String)->String:
	return t(ORDERS[key][0]) if ORDERS.has(key) else t("No active contract")

static func issuer(state:Dictionary,p:Dictionary)->Dictionary:
	if p.delivery.is_empty():return {}
	for city:Dictionary in state.cities:
		if int(city.id)==int(p.delivery.town) and int(city.team)==0:return city
	return {}

static func delivery_ready(p:Dictionary)->bool:
	var job:Dictionary=p.delivery
	var id:String=job.get("order","")
	if not ORDERS.has(id):return false
	if id=="watch":return p.raids>int(job.get("raids",p.raids))
	return Kit.count(p,ORDERS[id][1])>=int(ORDERS[id][2])

static func order_text(p:Dictionary,id:String)->String:
	if not ORDERS.has(id):return t("Ask the quartermaster for local work.")
	var o:Array=ORDERS[id]
	var goal:=t("Defeat a hostile raider after accepting.") if id=="watch" else t("Hand over %d × %s  (%d carried)")%[int(o[2]),Kit.title(o[1]),Kit.count(p,o[1])]
	return goal+"   ·   "+t("%d gold   +%d XP")%[int(o[3]),int(o[4])]

static func treasury(town:Dictionary)->Dictionary:
	var team:=int(town.get("team",-1))
	var realms:Array=town.get("economy",{}).get("realms",[])
	return realms[team].get("resources",{}) if team>=0 and team<realms.size() else {}

static func contract(p:Dictionary,town:Dictionary,key:String,now:float)->String:
	if key=="abandon":
		if p.delivery.is_empty():return ""
		p.delivery={}
		p.tracking="story"
		return note(p,now,t("You gave up the contract."))
	if not town.has("id") or int(town.get("team",-1))!=0:return ""
	if key=="turn_in":
		var job:Dictionary=p.delivery
		if job.is_empty() or int(job.town)!=int(town.id):return t("Go back to the town that offered the work.")
		if not delivery_ready(p):return t("Finish the contract before collecting payment.")
		var o:Array=ORDERS[job.order]
		var wallet:=treasury(town)
		if float(wallet.get("gold",0.))<int(o[3]):return t("The town cannot pay yet. Keep the order and return later.")
		if int(p.gold)>Kit.MAX_GOLD-int(o[3]):return t("Purse full.")
		if o[1]!="" and not Kit.remove(p,o[1],int(o[2])):return t("The supplies are missing.")
		wallet.gold=float(wallet.gold)-int(o[3])
		p.delivery={}
		p.tracking="story"
		p.nextOrder=now+120.
		credit(p,town,4)
		p.assists+=1
		return note(p,now,t("Contract fulfilled.  +4 local standing.  ")+Kit.reward(p,int(o[4]),int(o[3])))
	if not p.delivery.is_empty() or not ORDERS.has(key):return ""
	if now<float(p.get("nextOrder",0.)):return t("More work in %d s.")%ceili(p.nextOrder-now)
	p.tracking="work"
	p.delivery={"order":key,"town":int(town.id),"name":town.name,"raids":int(p.raids),"c":town.c,"r":town.r}
	return note(p,now,t("Accepted %s in %s.")%[order_name(key),town.name])

static func rest_price(p:Dictionary,town:Dictionary)->int:
	return 0 if p.gold+Kit.chest_gold(p)<3 or standing(p,town)>=12 else 3

static func rest(p:Dictionary,town:Dictionary,now:float)->String:
	var stats:=Kit.stats(p)
	if p.hp>=stats.hp and p.stamina>=stats.stamina:return t("You are already rested.")
	if now<float(p.get("restAt",0.)):return t("Rest again in %d s.")%ceili(p.restAt-now)
	var fee:=rest_price(p,town)
	if p.gold<fee:return t("You need 3 gold in your pack. Check your chest at the capital.")
	if fee>0:
		var wallet:=treasury(town)
		if wallet.is_empty():return t("Ask for shelter at a hall or inn.")
		wallet.gold=float(wallet.get("gold",0.))+fee
		p.gold-=fee
	p.hp=stats.hp
	p.stamina=stats.stamina
	p.restAt=now+90.
	return note(p,now,t("Rested and recovered.  −%d gold")%fee if fee>0 else t("The household gave you shelter."))

## A defeat cannot erase a campaign. Recovery at the capital defers until the
## player chooses to get up, even if they save at the defeat screen.
static func revive(p:Dictionary,now:float)->String:
	if p.hp>0:return ""
	var paid:=mini(int(p.gold),ceili(p.gold*.10))
	p.gold-=paid
	p.deaths+=1
	var stats:=Kit.stats(p)
	p.hp=ceilf(float(stats.hp)*.6)
	p.stamina=stats.stamina
	p.location={}
	p.combat={"safeUntil":now+5.}
	return note(p,now,t("Carried home. Lost %d gold, kept all equipment.")%paid)

static func auto_bind(p:Dictionary)->void:
	for slot in range(1,5):
		if p.binds.has(str(slot)):continue
		for st:Dictionary in p.bag:
			var id:String=st.id
			var item:=Kit.item(id)
			if slot in [1,2]:
				if item.get("slot","")!="weapon":continue
				if (item.get("style","") in ["bow","crossbow","gun"])!=(slot==2):continue
			elif id!=("bandage" if slot==3 else "ration"):continue
			p.binds[str(slot)]={"uid":int(st.uid),"id":id}
			break

static func shortcut(p:Dictionary,slot:int)->Dictionary:
	var bound:Dictionary=p.binds.get(str(slot),{})
	if bound.is_empty():return {}
	var stack:=Kit.stack(p,int(bound.uid))
	if not stack.is_empty() and stack.id==bound.id:return stack
	# Consumable stacks may have been used up, split or sold and restocked.
	for st:Dictionary in p.bag:
		if st.id==bound.id:return st
	return {}

static func bind(p:Dictionary,uid:int,slot:int)->String:
	if slot<1 or slot>4:return ""
	var st:=Kit.stack(p,uid)
	if st.is_empty():return ""
	var def:=Kit.item(st.id)
	if def.get("kind") not in ["supply","weapon","armor","charm"]:return t("Only gear and consumables go on the belt.")
	p.binds[str(slot)]={"uid":uid,"id":st.id}
	return t("%s assigned to key %d.")%[Kit.title(st.id),slot]

static func technique(p:Dictionary)->String:
	match p.calling:
		"warden":return t("Hold fast")
		"ranger":return t("Eagle eye")
	return t("Second wind")

static func technique_text(p:Dictionary)->String:
	match p.calling:
		"warden":return t("+6 armour and +4 melee damage for 10 seconds.")
		"ranger":return t("+8 ranged damage and 25% extra reach for 10 seconds.")
	return t("Recover 25 health and run 25% faster for 10 seconds.")

static func invoke(p:Dictionary,now:float)->String:
	if p.calling.is_empty() or p.hp<=0:return ""
	if now<float(p.get("powerReady",0.)):return t("Recovering for %d s.")%ceili(p.powerReady-now)
	p.powerUntil=now+10.
	p.powerReady=now+55.
	if p.calling=="traveller":p.hp=minf(Kit.stats(p).hp,p.hp+25.)
	return technique(p)+"   ·   "+technique_text(p)

static func effective(p:Dictionary,now:float)->Dictionary:
	var stats:=Kit.stats(p)
	if now<float(p.get("powerUntil",0.)):
		match p.calling:
			"warden":
				stats.armor+=6
				if not stats.ranged:stats.damage+=4
			"ranger":
				if stats.ranged:
					stats.range*=1.25
					stats.damage+=8
			"traveller":stats.speed*=1.25
	return stats

## The compass can point only to sites that have already appeared on the
## player's map. Unseen landmarks must not leak via bearings or distances.
static func nearest_ruins(state:Dictionary,tile:Vector2i)->Dictionary:
	var explored:Array=state.get("explored",[])
	if explored.is_empty():return {}
	var closest:Dictionary={}
	var distance:=INF
	for site:Dictionary in state.get("landmarks",[]):
		if site.get("kind")!="ruins" or site.get("claimedBy")!=null:continue
		if not explored[0].has("%d:%d"%[int(site.c),int(site.r)]):continue
		var candidate:=(Vector2(tile_of(site)-tile)*Vector2(225.,195.)).length_squared()
		if candidate<distance:
			distance=candidate
			closest=site
	return closest

## The campaign owns stages, clues, research and public cargo. A personal
## discovery is awarded only for the final, irreversible choice, once per site.
static func report_survey(p:Dictionary,site:Dictionary,result:Dictionary,now:float)->String:
	if result.has("error") or result.is_empty():return ""
	var text:=str(result.get("text",""))
	var key:="ruin/"+str(site.id)
	if site.get("claimedBy")==0 and not p.tallies.has(key):
		p.tallies[key]=site.get("ruinResolution","")
		text+="  "+Kit.reward(p,35,0)
		if p.tracking=="ruins":p.tracking="story"
	return note(p,now,text)

## Evaluate a prospective purchase or swap with the real combat formula. Do
## not simulate Kit.use on the live equipment, even for one redraw.
static func compare(p:Dictionary,st:Dictionary,now:float)->Dictionary:
	var id:=str(st.get("id",""))
	var slot:=str(Kit.item(id).get("slot",""))
	if slot=="" or int(st.get("wear",100))<=0:return {}
	var trial:=p.duplicate()
	trial.gear=p.gear.duplicate()
	var uid:=int(st.get("uid",0))
	if Kit.stack(p,uid).is_empty():
		# Merchants and the chest display gear the player is not carrying.
		# One reserved ID beyond the saveable range avoids aliasing a stack.
		uid=Kit.MAX_UID+1
		trial.bag=p.bag.duplicate()
		trial.bag.append({"id":id,"count":1,"wear":100,"uid":uid})
	if int(p.gear[slot])==uid:return {}
	trial.gear[slot]=uid
	return effective(trial,now)
