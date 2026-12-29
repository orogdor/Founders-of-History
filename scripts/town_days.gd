extends RefCounted
## One town clock for the ledger, local activities, sound and the atlas. Only
## tick and choose write to the campaign. No camera or scene references in saves.
const Board=preload("res://scripts/town_notice_board.gd")
const PERIOD:=360.
const POLL:=15.
const KIND:={
	"fisher":"fish","dock":"fish","shipyard":"fish","quay":"fish",
	"mine":"ore","quarry":"ore","coppermine":"ore","tinmine":"ore","gem_mine":"ore","coal":"ore","bronze_foundry":"ore","smith":"ore","oilwell":"ore",
	"market":"trade","trading_post":"trade","merchant_house":"trade","inn":"trade","tavern":"trade",
	"barracks":"arms","civic_watch_house":"arms","watchtower":"arms","keep":"arms","archery":"arms","stable":"arms",
	"farm":"farm","pasture":"farm","orchard":"farm","mill":"farm","vegetable_garden":"farm","windmill":"farm",
	"theater":"arts","temple":"arts","shrine":"arts","guildhall":"arts","standing_stones":"arts","monument":"arts",
	"scriptorium":"study","academy":"study","study":"study","school":"study","library":"study","university":"study","laboratory":"study"}
const TITLES:={"hearth":"Frontier settlement","fish":"Fishing port","ore":"Mining town","trade":"Trading town","arms":"Garrison town","farm":"Farming town","arts":"Cultural centre","study":"Centre of learning"}
const ERA:=[
	["Hearth gathering","Flint knappers","Stone tools and hides"],
	["Bronze founders","Coastal barter","Copper and tin"],
	["Ironworkers","Muster on the green","Iron tools and grain"],
	["Guild meeting","Minstrels at the inn","Cloth and worked leather"],
	["Printers and navigators","Broadsheets","Spices and charts"],
	["Shift change","Railway parcels","Coal and machine parts"],
	["Street market","Flight schedules","Electric goods"]]

static func tr_text(value:String)->String:
	return TranslationServer.translate(value)

static func realm(city:Dictionary)->Dictionary:
	var list:Variant=city.get("economy",{}).get("realms",[])
	var team:=int(city.get("team",0))
	if list is Array and team>=0 and team<list.size():return list[team]
	if list is Dictionary:return list.get(str(team),list.get(team,{}))
	return {}

static func usable(b:Dictionary)->bool:
	return b.get("ready",false) and float(b.get("hp",0))>0 and not b.get("virtual",false) and not b.get("disabled",false) and not b.get("shopClosed",false)

static func traffic(city:Dictionary)->float:
	var sum:=0.
	for key:String in city.get("tradeIncome",{}):
		if key!="household":sum+=float(city.tradeIncome[key])
	return sum

static func profile(city:Dictionary,age:int,now:float)->Dictionary:
	var r:=realm(city)
	var pop:=maxi(1,int(r.get("pop",1)))
	var stocks:Dictionary=r.get("resources",{})
	var income:=traffic(city)
	var duty:=float(city.get("townDays",{}).get("lastDuty",income))
	var calls:=float(city.get("townDays",{}).get("calls",0.))
	if income>duty:calls=minf(5.,calls+1.)
	else:calls=maxf(0.,calls-.025)
	var counts:={}
	var weights:={}
	var shore:=-1.
	var sites:Array=[city]
	sites.append_array(city.get("districts",{}).values())
	for site:Dictionary in sites:
		for b:Dictionary in site.get("economy",{}).get("buildings",[]):
			if not usable(b):continue
			var key:=str(b.type)
			counts[key]=int(counts.get(key,0))+1
			if key=="dock":shore=maxf(shore,float(b.get("lastLandedAt",-1.)))
			if not KIND.has(key):continue
			var kind:String=KIND[key]
			var hands:=minf(3.,float(b.get("assigned",0)))
			weights[kind]=float(weights.get(kind,0.))+(1.+hands)* (1. if is_same(site,city) else .55)
	if weights.has("trade"):
		weights.trade=float(weights.trade)+minf(5.,calls+float(city.get("villageTrips",0))*.15)
		if income<=0. and int(city.get("villageTrips",0))<2:weights.erase("trade")
	if shore>=0. and now>=shore and now-shore<PERIOD:weights.fish=float(weights.get("fish",0))+2.
	var lead:="hearth"
	var best:=.5
	for kind:String in weights:
		if float(weights[kind])>best:
			lead=kind
			best=weights[kind]
	var alarm:=city.has("brushFire") or bool(city.get("besieged",false)) or int(city.get("sickWorkers",0))>0
	var hungry:=bool(r.get("foodShortage",false)) or bool(r.get("waterShortage",false))
	var wealth:=0 if hungry or alarm else 2 if float(stocks.get("gold",0))>=pop*3. and float(city.get("wellbeing",{}).get("happiness",50))>=65. else 1
	return {"kind":lead,"wealth":wealth,"alarm":alarm,"short":hungry,"calls":calls,"lastDuty":income,"port":shore,
		"pop":pop,"age":clampi(age,0,6),"counts":counts,"trips":int(city.get("villageTrips",0))}

# Identity is earned. A decision changes opportunities, never sets the town type.
const PROJECTS:={
	"commons":["Neighbours offer to prepare the first gathering place. Who should use it first?","supper","craft"],
	"trail":["Hunters have found footprints along the trail. The families want a scouting party or a watch.","scout","watch"],
	"caravan":["Carriers ask for a stopping place. A busy fair needs buyers and a clear road.","fair","watch"],
	"crossroads":["Wayfarers need directions to the next settlement. Will the watch patrol the road or teach families to read the trail?","scout","watch"],
	"outpost":["The outer farms need a reliable connection. How will you support the next delivery?","fair","shelter"],
	"muster":["The families are debating the cost of a permanent watch.","watch","supper"],
	"legacy":["An elder wants to pass on the skills of the founding generation.","craft","festival"],
	"fever":["Fever is keeping workers home. How will you care for the sick?","clinic","shelter"],
	"smoke":["Smoke rises over the woodland. The town can send a water crew or move families to shelter.","bucket","shelter"],
	"hunger":["Food has run short. A communal oven can turn grain into bread, or the council can attract supplies.","oven","fair"],
	"ambush":["A wagon was robbed on the way here. Carriers ask for a safer road.","watch","fair"],
	"flight":["A displaced household is on the road to this town. Beds and provisions are needed.","shelter","supper"],
	"harbour":["The new cargo has reached the quay. Porters ask for a public sale or an evening meal.","fair","supper"],
	"vein":["Miners have brought ore samples to the hall. They want to teach apprentices or display their work.","craft","fair"],
	"petition":["The poorest families are asking the council for support.","shelter","supper"],
	"hero":["A traveller returned from a local commission. How will the town remember the deed?","festival","scout"],
	"fairday":["The market wants to hold a fair. It needs real deliveries to thrive.","fair","festival"],
	"harvest":["Farmers are offering to demonstrate their skills at the end of the harvest.","oven","festival"],
	"returning":["Carriers returned after the successful fair. Should they teach apprentices or support the watch?","craft","watch"],
	"recovery":["Residents who helped during the fever want to share what they learned.","craft","supper"],
	"road_news":["Scouts have explored new ground. Families debate whether to open the route to traders or send a patrol.","fair","watch"],
	"second_chance":["The last public project fell short. Families ask to meet over a meal or offer help to their neighbours.","supper","shelter"],
	"council":["Households have gathered to discuss the next season.","craft","supper"]}
# Label, stock cost, quantity, live effect, success criterion shown before payment.
const CHOICES:={
	"bucket":["Water crew","water",6,"Extinguish the fire immediately. Keep the woodland safe."],
	"supper":["Shared meal","bread",4,"+5 happiness for six minutes. Keep everyone fed."],
	"craft":["Apprentices","wood",6,"+10% local learning for six minutes. Keep a workplace open."],
	"watch":["Extra watch","gold",6,"+3 to staffed local patrols for six minutes. Maintain a guard post."],
	"fair":["Open fair","gold",5,"Merchants favour profitable visits for six minutes. Receive a delivery or duty."],
	"clinic":["Tend the sick","wood",4,"Reduce fever by four now. Help the sick return to work."],
	"oven":["Bake together","grain",6,"Bake five bread immediately. End the shortage."],
	"festival":["Public feast","bread",5,"+5 happiness for six minutes. Reach 60 happiness."],
	"shelter":["Household aid","gold",5,"Attract families for six minutes. Keep beds available."],
	"scout":["Share trail lore","wood",3,"+10% local learning for six minutes. Explore new ground."]}
const CHAPTERS:=[[240,"commons"],[510,"trail"],[720,"caravan"],[1020,"crossroads"],[1260,"outpost"],[1750,"muster"],[2340,"legacy"]]

static func objective(city:Dictionary,now:float)->String:
	var at:=now-float(city.get("foundedAt",0))
	if at<0 or at>2700.:return ""
	if at<300.:return tr_text("Find food and a safe water source.")
	if at<600.:return tr_text("Read the hunters’ report and scout the trail.")
	if at<900.:return tr_text("Make room for traders and meet a neighbour.")
	if at<1200.:return tr_text("Find a landmark or protect the local road.")
	if at<1800.:return tr_text("Set up a village and receive its first cart.")
	if at<2400.:return tr_text("Prepare a watch and protect the approaches.")
	return tr_text("Pass on skills and finish the Stone Age discoveries.")

static func milestone(state:Dictionary,city:Dictionary,profile_now:Dictionary)->String:
	var now:=float(state.time)
	var seen:Dictionary=city.get("councilSeen",{})
	var clock:=now-float(city.get("foundedAt",0.))
	if clock<180.:return ""
	var pressure:=[]
	if city.has("brushFire"):pressure.append("smoke")
	if int(city.get("sickWorkers",0))>0:pressure.append("fever")
	if realm(city).get("foodShortage",false):pressure.append("hunger")
	if city.get("besieged",false):pressure.append("muster")
	elif now-float(city.get("lastAmbush",{}).get("time",-10000))<300.:pressure.append("ambush")
	for t:Dictionary in state.get("migrants",[]):
		if t.get("refugee",false) and int(t.to)==int(city.id):pressure.append("flight");break
	if preload("res://scripts/town_society.gd").stage(city)>0 or float(city.get("unfundedWages",0))>0.:pressure.append("petition")
	if now>=float(profile_now.port) and float(profile_now.port)>=0. and now-float(profile_now.port)<300.:pressure.append("harbour")
	if int(city.get("heroTalesCount",0))>int(city.get("honouredTales",0)):pressure.append("hero")
	for key:String in pressure:
		if now>=float(seen.get(key,-2000))+1200.:return key
	if profile_now.alarm or profile_now.short:return ""
	var follow:Dictionary=city.get("councilFollow",{})
	if now<float(follow.get("until",0)) and int(follow.team)==int(city.team) and not seen.has(follow.key):
		if follow.key!="returning" or traffic(city)>float(follow.income) or int(profile_now.trips)>int(follow.trips):return follow.key
	if clock<=2700.:
		var chapter:=""
		for row:Array in CHAPTERS:
			if clock>=float(row[0]):chapter=row[1]
		if seen.has(chapter):return ""
		if chapter=="caravan" and not profile_now.counts.has("market") and not profile_now.counts.has("trading_post") and profile_now.trips==0: return "trail" if not seen.has("trail") else ""
		if chapter=="outpost" and city.get("districts",{}).is_empty():return ""
		return chapter
	var candidate:String={"ore":"vein","trade":"fairday","farm":"harvest","arms":"muster","arts":"legacy","study":"legacy"}.get(profile_now.kind,"council")
	return candidate if now-float(seen.get(candidate,-2400.))>=1800. else ""

static func offer(state:Dictionary,city:Dictionary,key:String)->void:
	var now:=float(state.time)
	var id:="%d-%d"%[int(city.id),floori(now)]
	if not city.has("councilSeen"):city.councilSeen={}
	city.councilSeen[key]=now
	if key=="hero":city.honouredTales=int(city.get("heroTalesCount",0))
	city.councilRequest={"key":key,"team":int(city.team),"id":id,"until":now+300.}
	if int(city.team)!=0:return
	Board.post(state,"council/"+id,"council",city,tr_text(PROJECTS[key][0]))
	var entry:Dictionary=Board.items(state)[0]
	entry.request=id
	entry.until=now+300.
	entry.topic=key

static func active(city:Dictionary,notice:Dictionary,now:float)->bool:
	var request:Dictionary=city.get("councilRequest",{})
	return not request.is_empty() and int(request.team)==int(city.team) and str(request.id)==str(notice.get("request","")) and now<float(request.until)

static func choose(state:Dictionary,city:Dictionary,notice:Dictionary,choice:String)->bool:
	var now:=float(state.time)
	if city.is_empty() or not active(city,notice,now):return false
	var key:String=city.councilRequest.key
	if choice!="pass":
		if choice not in PROJECTS[key].slice(1):return false
		var option:Array=CHOICES[choice]
		if choice=="bucket" and not city.has("brushFire"):return false
		var stock:Dictionary=realm(city).resources
		if float(stock.get(option[1],0))<float(option[2]):return false
		stock[option[1]]=float(stock[option[1]])-float(option[2])
		if choice=="bucket":city.erase("brushFire")
		if choice=="oven":stock.bread=float(stock.get("bread",0))+5.
		if choice=="clinic":
			city.illness=maxf(0.,float(city.get("illness",0))-4.)
			city.sickWorkers=floori(float(realm(city).get("pop",0))*city.illness/65.)
		city.councilWork={"key":key,"action":choice,"until":now+PERIOD,"team":int(city.team),
			"income":traffic(city),"trips":int(city.get("villageTrips",0)),"port":float(city.get("townDays",{}).get("port",-1)),
			"explored":explored(state,int(city.team)),"missed":false,"id":str(city.councilRequest.id)}
		city.townPolicy=choice
		if city.has("townDays"):refresh_life(city,city.townDays)
	notice.decision=choice
	notice.read=true
	city.erase("councilRequest")
	city.councilNext=now+(90. if choice=="pass" else 360. if now<2700 else 540.)
	return true

static func explored(state:Dictionary,team:int)->int:
	var seen:Array=state.get("explored",[])
	return seen[team].size() if team>=0 and team<seen.size() else 0

static func successful(state:Dictionary,city:Dictionary,p:Dictionary,w:Dictionary)->bool:
	match w.action:
		"bucket":return not city.has("brushFire")
		"watch":return int(p.counts.get("barracks",0))+int(p.counts.get("watchtower",0))+int(p.counts.get("civic_watch_house",0))+int(p.counts.get("woodtower",0))+int(p.counts.get("gatehouse",0))>0
		"fair":return traffic(city)>float(w.income) or p.trips>int(w.trips) or float(p.port)>float(w.port)
		"craft":return p.kind!="hearth"
		"shelter":return float(realm(city).get("housingCapacity",0))>p.pop
		"festival":return float(city.get("wellbeing",{}).get("happiness",0))>=60.
		"clinic":return int(city.get("sickWorkers",0))==0
		"scout":return explored(state,int(city.team))>int(w.explored)
		"supper":return not w.missed
	return not p.short

static func conclude(state:Dictionary,city:Dictionary,p:Dictionary)->void:
	var w:Dictionary=city.councilWork
	city.erase("townPolicy")
	city.erase("councilWork")
	if int(w.team)!=int(city.team):return
	var won:=successful(state,city,p,w)
	var title:=tr_text(CHOICES[w.action][0])
	var text:=tr_text("%s succeeded. The town remembers the effort and gains one point of lasting happiness.")%title if won else tr_text("%s ended without reaching the local goal.")%title
	city.councilTrust=mini(4,int(city.get("councilTrust",0))+(1 if won else 0))
	if won and city.councilTrust==4:text=tr_text("%s succeeded. Public trust is at its maximum of four.")%title
	if not city.has("councilPast"):city.councilPast=[]
	city.councilPast.push_front({"time":state.time,"project":w.key,"action":w.action,"success":won})
	city.councilPast.resize(mini(8,city.councilPast.size()))
	city.erase("councilFollow")
	var continuation:String={"fair":"returning","clinic":"recovery","scout":"road_news"}.get(w.action,"") if won else "second_chance"
	if continuation!="":
		city.councilFollow={"key":continuation,"team":int(city.team),"until":state.time+1200.,"income":traffic(city),"trips":p.trips}
	Board.post(state,"outcome/"+str(w.id),"council_result",city,text)

# Fire risk is sampled from the same world weather as the town economy.
# It affects morale, never destroys construction or consumes stock automatically.
static func brush_weather(state:Dictionary,city:Dictionary,world:Node)->void:
	var now:=float(state.time)
	var cell:=Vector2i(city.c,city.r)
	if city.has("brushFire"):
		if now>=float(city.brushFire.until) or (world!=null and float(world.weather_at(cell).amount)>.26):
			city.erase("brushFire")
			var pending:Dictionary=city.get("councilRequest",{})
			if pending.get("key","")=="smoke":pending.until=now
		return
	if world==null or now<maxf(float(city.get("nextDryCheck",0.)),float(city.get("foundedAt",0))+1200.):return
	city.nextDryCheck=now+180.
	var index:=cell.y*preload("res://scripts/campaign_grid.gd").COLS+cell.x
	if index<0 or index>=world.grid.size() or not world.is_forest_core(index):return
	var weather:Dictionary=world.weather_at(cell)
	if float(weather.temperature)<.72 or float(weather.amount)>.03 or float(weather.cover)>.05:return
	if posmod(hash(Vector3i(int(state.get("seed",0)),int(city.id),floori(now/180.))),12)!=0:return
	city.brushFire={"c":cell.x,"r":cell.y,"team":int(city.team),"until":now+330.}
	city.nextDryCheck=now+3600.

static func tick(state:Dictionary,world:Node=null)->void:
	var now:=float(state.time)
	if now<float(state.get("townReviewAt",0)):return
	# Stagger towns over the 15-second interval after the initial census.
	# Stable IDs survive capture, removals and JSON reloads. A fast-forward
	# evaluates each due town once rather than replaying obsolete choices.
	state.townReviewAt=now+POLL
	for city:Dictionary in state.get("cities",[]):
		var review:=float(city.get("reviewLocalAt",0.))
		if review>now:
			state.townReviewAt=minf(state.townReviewAt,review)
			continue
		var delay:=POLL if review>0. else 1.+float(posmod(int(city.id)*7,15))
		city.reviewLocalAt=now+delay
		state.townReviewAt=minf(state.townReviewAt,float(city.reviewLocalAt))
		var team:=int(city.team)
		if team<0 or team>=state.ages.size() or realm(city).is_empty():continue
		brush_weather(state,city,world)
		var p:=profile(city,int(state.ages[team]),now)
		city.townDays=p
		refresh_life(city,p)
		for district:Dictionary in city.get("districts",{}).values():
			refresh_life(district,p)
		if city.has("councilWork"):
			if p.short:city.councilWork.missed=true
			if now>=float(city.councilWork.until) or team!=int(city.councilWork.team):
				conclude(state,city,p)
				refresh_life(city,p)
			continue
		if city.has("councilRequest"):
			if now>=float(city.councilRequest.until) or team!=int(city.councilRequest.team) or (city.councilRequest.key=="smoke" and not city.has("brushFire")):
				for item:Dictionary in Board.items(state):
					if str(item.get("request",""))==city.councilRequest.id:item.read=true
				city.erase("councilRequest")
				city.councilNext=now+60.
			continue
		if now<float(city.get("councilNext",0)) or (team==0 and now<float(state.get("councilPause",0))):continue
		var key:=milestone(state,city,p)
		if key.is_empty():continue
		offer(state,city,key)
		if team==0:
			state.councilPause=now+180.
		else:
			var own:={"request":city.councilRequest.id}
			var picked:=false
			for action:String in PROJECTS[key].slice(1):
				var fee:Array=CHOICES[action]
				if float(realm(city).resources.get(fee[1],0))<float(fee[2])*3.:continue
				if action=="fair" and not p.counts.has("market") and not p.counts.has("trading_post"):continue
				if action=="watch" and not successful(state,city,p,{"action":"watch"}):continue
				if action=="shelter" and not successful(state,city,p,{"action":"shelter"}):continue
				if action in ["supper","festival"] and p.short:continue
				picked=choose(state,city,own,action)
				if picked:break
			if not picked:choose(state,city,own,"pass")


static func refresh_life(site:Dictionary,p:Dictionary)->void:
	var life:Dictionary=site.get("residentLife",{})
	if life.is_empty():return
	# Keep only scalar hints on satellite tiles. Never duplicate a city graph.
	life.localDay={"alarm":p.alarm,"wealth":p.wealth,"port":p.port,"short":p.short,"kind":p.kind,
		"policy":site.get("townPolicy",""),"until":site.get("councilWork",{}).get("until",0.)}
