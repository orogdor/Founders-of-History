class_name AIStrategy
extends RefCounted
## How a rival realm weighs strength, prepares a campaign, guards its towns and spends
## gold on its army. It pays and waits like the player and gets nothing for free.
const Aside=preload("res://scripts/aside.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const District=preload("res://scripts/district_context.gd")
const Armies=preload("res://scripts/army_management.gd")
const Recruitment=preload("res://scripts/military_recruitment.gd")
const Market=preload("res://scripts/land_market.gd")
const Mercenaries=preload("res://scripts/mercenaries.gd")
const Pay=preload("res://scripts/army_pay.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Watch=preload("res://scripts/civic_watch.gd")
const Move=preload("res://scripts/world_movement.gd")
const NO_FIGHT:=["scout","militia","stone_guard","transport","warship"]
const SPEARS:=["spearman","bronze_spearman","javelinman","halberdier","pikeman"]
## A march shorter than this needs no preparation.
const SHORT_MARCH:=25
const PREPARE_LIMIT:=1800.
const ALARM_RANGE:=14

# ---- Strength ----

## One Stone Age spearman counts as one. Health and damage weigh equally, so the sum
## over an army compares armies of different eras fairly.
static func worth(unit:Dictionary)->float:
	if float(unit.get("hp",0))<=0. or unit.kind in NO_FIGHT:return 0.
	var d:Dictionary=Economy.DATA.data.troops.get(unit.kind,{})
	if d.is_empty():return 0.
	var value:=sqrt(float(d.get("hp",250))*float(d.get("dmg",10)))/50.
	if float(d.get("range",3))>=9.:value*=1.2
	value*=float({"mobilized":.7,"elite":1.2}.get(unit.get("grade","standard"),1.))
	# Experience raises health, damage and the pace of blows alike.
	value*=pow(maxf(1.,float(unit.get("experienceMultiplier",1.))),1.5)
	value*=clampf(float(unit.hp)/maxf(1.,float(unit.get("maxHp",float(d.get("hp",250))*float(unit.get("experienceMultiplier",1.))))),.1,1.)
	return value*(1.-clampf(float(unit.get("supplyPenalty",0)),0.,36.)/90.)

static func army_worth(state:Dictionary,army:Dictionary)->float:
	var sum:=0.
	for unit:Dictionary in Armies.units(state,army):sum+=worth(unit)
	return sum

static func realm_worth(state:Dictionary,team:int)->float:
	Aside.breathe()
	var sum:=0.
	for unit:Dictionary in state.units:
		if int(unit.team)==team:sum+=worth(unit)
	return sum

static func distance(a:Dictionary,b:Dictionary)->int:
	return absi(int(a.c)-int(b.c))+absi(int(a.r)-int(b.r))

## Everything an attacker would meet at a town: soldiers in and near it, townsfolk
## under arms, towers, and the advantage of a closed wall.
static func town_worth(state:Dictionary,city:Dictionary)->float:
	Aside.breathe()
	var team:=int(city.team)
	var near:={}
	for army:Dictionary in state.armies:
		if int(army.team)==team and army.get("embarked")==null and distance(army,city)<=3:near[int(army.get("id",0))]=true
	var sum:=0.
	for unit:Dictionary in state.units:
		if int(unit.team)!=team:continue
		var post:Variant=unit.get("garrison")
		if post is Dictionary:
			if int(post.get("c",-1))==int(city.c) and int(post.get("r",-1))==int(city.r):sum+=worth(unit)
		elif near.has(int(unit.get("armyId",0))):sum+=worth(unit)
	sum+=minf(24.,floorf(float(city.economy.realms[team].pop)/2.))*.24
	var towers:=0
	for b:Dictionary in city.economy.buildings:
		if b.type in ["watchtower","stonetower","keep","gatehouse"] and b.get("ready",false) and not b.get("disabled",false) and float(b.get("hp",0))>0.:towers+=1
	sum+=mini(towers,4)*.8
	return sum*(1.2 if city.get("perimeterIntegrity",{}).get("closed",false) else 1.)

## How many of its own average squads a force needs to take a town.
static func squads_needed(state:Dictionary,team:int,city:Dictionary)->int:
	var count:=0
	var sum:=0.
	for unit:Dictionary in state.units:
		if int(unit.team)!=team:continue
		var value:=worth(unit)
		if value>0.:count+=1;sum+=value
	if count==0:return 6
	return clampi(ceili(town_worth(state,city)/maxf(.2,sum/count)*1.2)+1,6,26)

# ---- Food for the road ----

# Compare actual routes, including bridges and detours. Only the shortlist
# reaches this calculation. No hidden enemies or undiscovered resources are read.
static func route_minutes(state:Dictionary,start:Dictionary,route:Array)->float:
	var roads=preload("res://scripts/world_roads.gd")
	var total:=0.
	var at:=start
	for tile:Dictionary in route:
		var factor:=2.4 if tile.get("fantasyPassage",false) else roads.road_boost(state,at,tile,state.time)
		total+=Move.duration(Vector2i(at.c,at.r),Vector2i(tile.c,tile.r),3.,factor)
		at=tile
	return total/60.

# Count only formations close enough to muster in half an hour, and favour
# depots with enough excess food for an advance guard.
static func staging_penalty(state:Dictionary,team:int,home:Dictionary,route:Array,minutes:float)->float:
	var ready:=0
	var nearby:=0
	var packed_food:=0.
	for army:Dictionary in state.armies:
		if int(army.team)!=team or army.get("embarked")!=null or army.has("strike") or army.has("homeGuard") or army.get("hungry",0)>0:continue
		var d:=distance(army,home)
		if d>22:continue
		for unit:Dictionary in Armies.units(state,army):
			if unit.kind in NO_FIGHT:continue
			packed_food+=float(unit.get("rations",0))
			nearby+=1
			if d==0:ready+=1
	var meals:=preload("res://scripts/campaign_supply.gd").surplus(home,state.time)+packed_food
	var shortage:=clampf(1.-meals/maxf(1.,6.*rations_needed(route.size())),0.,1.)
	return 1.6*minutes+maxi(0,6-ready)*1.5+maxi(0,6-nearby)*4.+shortage*14.

static func march_minutes(steps:int)->float:
	return steps*Move.DETAIL_TILE_X/3./60.+4.

## Meals each soldier must carry: on the march the land gives the other half.
static func rations_needed(steps:int)->float:
	return march_minutes(steps)*Economy.MEAL*preload("res://scripts/campaign_supply.gd").FIELD_SHARE

## Share of the needed food the company already carries. Units that were never
## provisioned by the supply service are not held back.
static func packed(state:Dictionary,armies:Array,steps:int)->float:
	var held:=0.
	var men:=0
	for army:Dictionary in armies:
		for unit:Dictionary in Armies.units(state,army):
			if worth(unit)<=0. or not unit.has("rations"):continue
			men+=1;held+=float(unit.rations)
	return 1. if men==0 else held/men/maxf(.01,rations_needed(steps))

static func order_rations(armies:Array,steps:int)->void:
	for army:Dictionary in armies:army.marchMinutes=march_minutes(steps)

# ---- Danger at home ----

## Hostile armies the realm can see closing on one of its towns.
static func alarm(state:Dictionary,team:int)->Dictionary:
	Aside.breathe()
	var result:={}
	for army:Dictionary in state.armies:
		if army.get("embarked")!=null or not Diplomacy.at_war(state,team,int(army.team)):continue
		if not state.explored[team].has("%d:%d"%[int(army.c),int(army.r)]):continue
		var nearest:Dictionary={}
		for city:Dictionary in state.cities:
			if int(city.team)==team and distance(city,army)<=ALARM_RANGE and (nearest.is_empty() or distance(city,army)<distance(nearest,army)):nearest=city
		if nearest.is_empty():continue
		var value:=army_worth(state,army)
		if value<1.:continue
		if not result.has(nearest.id):result[nearest.id]={"city":nearest,"worth":0.}
		result[nearest.id].worth+=value
	return result

static func guard_town(army:Dictionary,city:Dictionary,route:Array)->void:
	army.homeGuard=city.id
	army.path=route
	army.travelClock=0.
	army.travelDuration=0.
	army.erase("strike")
	army.erase("marchMinutes")

## Calls the nearest armies to a threatened town and hires a company there. Returns
## the armies that are still free for other work.
static func defend(state:Dictionary,team:int,free:Array,find_path:Callable)->Array:
	Aside.breathe()
	var danger:=alarm(state,team)
	for army:Dictionary in state.armies:
		if int(army.team)==team and army.has("homeGuard") and not danger.has(army.homeGuard):army.erase("homeGuard")
	if danger.is_empty():return free
	var left:=free.duplicate()
	for entry:Dictionary in danger.values():
		var city:Dictionary=entry.city
		var have:=town_worth(state,city)
		for army:Dictionary in state.armies:
			if int(army.team)!=team or army.get("embarked")!=null:continue
			if int(army.get("homeGuard",-1))==int(city.id) and distance(army,city)>3:have+=army_worth(state,army)
			if distance(army,city)<=3 and int(army.get("homeGuard",city.id))==int(city.id) and float(army.get("retreatUntil",0))<=float(state.time):
				# A company passing through must relinquish its old orders, but do
				# not reset travel progress on an existing march to this town.
				var path:Array=army.get("path",[])
				if path.is_empty() or distance(path.back(),city)!=0:
					var route:Variant=[] if distance(army,city)==0 else find_path.call(army,city,team)
					if not route is Array or (route.is_empty() and distance(army,city)>0):continue
					guard_town(army,city,route)
				else:
					army.homeGuard=city.id
					army.erase("strike")
				left.erase(army)
		var wanted:=float(entry.worth)*1.25
		if have>=wanted:continue
		if hire(state,city,40.):have+=army_worth(state,state.armies.back())
		var helpers:Array=state.armies.filter(func(a):return int(a.team)==team and a.get("embarked")==null and not a.has("homeGuard") and float(a.get("retreatUntil",0))<=float(state.time) and int(a.get("hungry",0))==0 and distance(a,city)<=28 and army_worth(state,a)>0.)
		helpers.sort_custom(func(a,b):return distance(a,city)<distance(b,city))
		for army:Dictionary in helpers:
			if have>=wanted:break
			# A strike that is nearly at its goal does more good by going on.
			if army.has("strike") and army.get("path",[]).size()<distance(army,city):continue
			var route:Variant=find_path.call(army,city,team)
			if not route is Array or route.is_empty() or route.size()>40:continue
			guard_town(army,city,route)
			left.erase(army)
			have+=army_worth(state,army)
	return left

## Breaks off an attack that has become hopeless, instead of feeding men into it.
static func review_strikes(state:Dictionary,team:int,find_path:Callable)->void:
	for army:Dictionary in state.armies:
		if int(army.team)!=team or not army.has("strike") or army.get("path",[]).is_empty() or army.get("embarked")!=null:continue
		var target:Dictionary={}
		for city:Dictionary in state.cities:
			if city.id==army.strike:target=city
		var over:=target.is_empty() or not Diplomacy.at_war(state,team,int(target.team))
		# Even if no path home exists, never keep marching on a former enemy.
		if over:
			army.erase("strike")
			army.path=[]
			army.travelClock=0.
			army.travelDuration=0.
		if not over and distance(army,target)<=24:over=army_worth(state,army)<town_worth(state,target)*.8
		if not over:continue
		var homes:Array=state.cities.filter(func(c):return int(c.team)==team)
		homes.sort_custom(func(a,b):return distance(a,army)<distance(b,army))
		for home:Dictionary in homes.slice(0,2):
			var route:Variant=find_path.call(army,home,team)
			if not route is Array or route.is_empty():continue
			army.path=route
			army.erase("strike")
			if not target.is_empty():avoid(state,team,target)
			break

static func avoid(state:Dictionary,team:int,city:Dictionary)->void:
	if not state.has("aiAvoid"):state.aiAvoid={}
	state.aiAvoid["%d:%d"%[team,int(city.id)]]=float(state.time)+1800.

static func avoided(state:Dictionary,team:int,city:Dictionary)->bool:
	return float(state.get("aiAvoid",{}).get("%d:%d"%[team,int(city.id)],0))>float(state.time)

# ---- Gold for the army ----

## Hires the company in town when the realm can also pay it for a good while.
static func hire(state:Dictionary,city:Dictionary,keep:=120.)->bool:
	var team:=int(city.team)
	if team<=0 or not Mercenaries.reason(state,city).is_empty():return false
	var deal:=Mercenaries.offer(state,city)
	if deal.is_empty() or float(city.economy.realms[team].resources.get("gold",0))<float(deal.price)+keep:return false
	var chest:=0.
	for town:Dictionary in Pay.towns(state,team):chest+=float(town.economy.realms[team].resources.get("gold",0))
	if chest-float(deal.price)<(Pay.bill(state,team)+float(deal.pay))*20.:return false
	return not Mercenaries.hire(state,city).has("error")

static func obsolete(state:Dictionary,unit:Dictionary)->bool:
	return worth(unit)>0. and not unit.get("mercenary",false) and int(Economy.DATA.data.troops[unit.kind].get("age",0))<mini(2,int(state.ages[int(unit.team)]))

static func old_squads(state:Dictionary,team:int)->int:
	var n:=0
	for unit:Dictionary in state.units:
		if int(unit.team)==team and obsolete(state,unit):n+=1
	return n

## A rich realm without a source of metal lets hired men carry the modern arms.
static func hire_in_peace(state:Dictionary,city:Dictionary)->bool:
	var team:=int(city.team)
	if float(city.economy.realms[team].resources.get("gold",0))<600. or old_squads(state,team)<8:return false
	var metal:=0.
	for town:Dictionary in Pay.towns(state,team):metal+=float(town.economy.realms[team].resources.get("bronze",0))+float(town.economy.realms[team].resources.get("iron",0))
	if metal>=6. or state.units.filter(func(u):return int(u.team)==team and u.get("mercenary",false) and float(u.get("hp",0))>0.).size()>=6:return false
	return hire(state,city,300.)

static func open_shop(b:Dictionary)->bool:
	return b.get("ready",false) and not b.get("disabled",false) and not b.get("virtual",false) and float(b.get("hp",0))>0.

const SMITHIES:={"bronze_foundry":"bronze","smelter":"iron","smith":"weapons","powdermill":"gunpowder","steelworks":"steel","engineworks":"machines","autofactory":"vehicles","refinery":"fuel"}
## The town orders metal from its own craftsmen: it buys what they have made, and a
## shop that closed for want of custom gets an advance to open again.
static func order_arms(state:Dictionary,city:Dictionary)->void:
	Aside.breathe()
	var team:=int(city.team)
	var age:=int(state.ages[team])
	if age<1 or float(state.time)<float(city.get("armsReviewAt",0)):return
	city.armsReviewAt=float(state.time)+36.
	var old:=old_squads(state,team)
	var goal:=clampf(6.+old*3.,12.,45.)
	city.armsBronze=goal if age<=2 else 0.
	var targets:Dictionary={"bronze":goal} if age==1 else {"bronze":goal,"iron":goal,"weapons":12.}
	if age>=3:
		targets=preload("res://scripts/ai_growth_policy.gd").arms_metal(city,age)
		if targets.is_empty():return
	var stock:Dictionary=city.economy.realms[team].resources
	var sites:=District.all_buildings(city)
	if not sites.any(func(b):return open_shop(b) and (b.type in ["barracks","archery"] or SMITHIES.has(b.type))):return
	if city.economy.realms[team].get("foodShortage",false):return
	for shop:Dictionary in sites:
		if not SMITHIES.has(shop.type) or not open_shop(shop):continue
		var good:String=SMITHIES[shop.type]
		var target:=float(targets.get(good,0.))
		var missing:=target-float(stock.get(good,0))
		if missing<=0.:continue
		if shop.has("tenure") and float(stock.get("gold",0))>=60. and float(shop.get("arsenalOrderAt",-INF))+240.<=float(state.time):
			var wallet:Dictionary=city.get("familyAccounts",{}).get(str(shop.get("ownerFamily","")),{})
			if not wallet.is_empty() and (shop.get("shopClosed",false) or float(wallet.get("gold",0))<8.):
				var advance:=minf(30.,float(stock.gold)*.2)
				stock.gold=float(stock.gold)-advance
				wallet.gold=float(wallet.get("gold",0))+advance
				shop.shopClosed=false
				shop.lossReviews=0
				shop.arsenalOrderAt=state.time
	for good:String in targets:
		var missing:=float(targets[good])-float(stock.get(good,0))
		if missing>0.:Market.buy_for_planner(city,good,missing)

## Old squads in a garrison town are re-equipped as soon as the metal is there. This
## takes no residents, so it need not wait for the next levy.
static func modernize(state:Dictionary,city:Dictionary,choices:Array)->bool:
	Aside.breathe()
	var team:=int(city.team)
	if int(state.ages[team])<1 or city.get("training",[]).size()>=2 or float(state.time)<float(city.get("modernizeAt",0)):return false
	var realm:Dictionary=city.economy.realms[team]
	if realm.get("foodShortage",false) or realm.get("waterShortage",false) or Needs.food_total(realm.resources)<float(realm.pop):return false
	var here:={}
	for army:Dictionary in state.armies:
		if int(army.team)==team and int(army.c)==int(city.c) and int(army.r)==int(city.r) and army.get("embarked")==null and army.get("path",[]).is_empty():here[int(army.get("id",0))]=true
	if here.is_empty():return false
	for source:int in state.units.size():
		var unit:Dictionary=state.units[source]
		if int(unit.team)!=team or unit.get("garrison") is Dictionary or not here.has(int(unit.get("armyId",0))) or not obsolete(state,unit):continue
		var before:=int(Economy.DATA.data.troops[unit.kind].get("age",0))
		for kind:String in choices:
			var d:Dictionary=Economy.DATA.data.troops[kind]
			if int(d.get("age",0))<=before or not Economy.can_afford(realm.resources,Recruitment.troop_cost(d)):continue
			if Recruitment.queue_retraining(state,city,source,kind).has("unit"):
				city.modernizeAt=float(state.time)+30.
				return true
	return false

## In peace an old company walks to the town that has metal for new arms.
static func rotate(state:Dictionary,team:int,free:Array,find_path:Callable)->void:
	Aside.breathe()
	if not state.has("aiRotateAt"):state.aiRotateAt={}
	var key:=str(team)
	if float(state.aiRotateAt.get(key,0))>float(state.time):return
	state.aiRotateAt[key]=float(state.time)+180.
	var forges:Array=state.cities.filter(func(c):
		return int(c.team)==team and float(c.economy.realms[team].resources.get("bronze",0))+float(c.economy.realms[team].resources.get("iron",0))>=9. and District.all_buildings(c).any(func(b):return b.type in ["barracks","archery"] and open_shop(b)))
	if forges.is_empty():return
	for army:Dictionary in free:
		if not army.get("path",[]).is_empty() or forges.any(func(c):return distance(c,army)==0):continue
		if not Armies.units(state,army).any(func(u):return obsolete(state,u)):continue
		if state.cities.any(func(c):return int(c.team)==team and distance(c,army)<=1 and not Watch.nearby_route(state,c).is_empty()):continue
		forges.sort_custom(func(a,b):return distance(a,army)<distance(b,army))
		var route:Variant=find_path.call(army,forges[0],team)
		if route is Array and not route.is_empty() and route.size()<=40:
			army.path=route
			return

## What to train against the realm's present enemy.
static func counters(state:Dictionary,team:int)->Dictionary:
	Aside.breathe()
	var foes:={}
	for other:int in state.ages.size():
		if other!=team and Diplomacy.at_war(state,team,other):foes[other]=true
	var plan:Dictionary=state.get("aiCampaign",{}).get(str(team),{})
	var walls:=false
	for city:Dictionary in state.cities:
		if not plan.is_empty() and city.id==plan.target:foes[int(city.team)]=true
		if foes.has(int(city.team)) and city.get("perimeterIntegrity",{}).get("closed",false):walls=true
	if foes.is_empty():return {}
	var horse:=0;var missile:=0;var all:=0
	for unit:Dictionary in state.units:
		if not foes.has(int(unit.team)) or worth(unit)<=0.:continue
		all+=1
		var d:Dictionary=Economy.DATA.data.troops[unit.kind]
		if d.get("role","")=="cavalry" or unit.kind in ["cavalry","knight","heavy_cavalry"]:horse+=1
		elif float(d.get("range",3))>=9.:missile+=1
	var result:={}
	if all>0 and horse>=all*.2:result.spears=45.
	if all>0 and missile>=all*.4:result.cavalry=45.
	if walls:result.siege=45.
	return result
