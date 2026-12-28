extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const Era=preload("res://scripts/era_economy.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Rules=preload("res://scripts/city_build_rules.gd")
const District=preload("res://scripts/district_context.gd")
const Minerals=preload("res://scripts/mineral_sites.gd")
const Growth=preload("res://scripts/ai_growth_policy.gd")
const SITES={"claypit":"clay","coppermine":"copper","tinmine":"tin","lumber":"wood","quarry":"stone","hunter":"game","fisher":"coast","well":"water","farm":"grain","mine":"ore","oilwell":"oil"}
const CHAINS={"wood":["lumber"],"stone":["quarry"],"bread":["hunter","fisher","farm","mill","bakery"],"water":["well"],"grain":["farm"],"plank":["lumber","saw"],"ore":["mine"],"coal":["coal"],"iron":["mine","coal","smelter"],"weapons":["smith"],"paper":["printer"],"saltpeter":["nitrate"],"gunpowder":["nitrate","coal","powdermill"],"steel":["mine","coal","smelter","steelworks"],"machines":["steelworks","engineworks"],"oil":["oilwell"],"fuel":["oilwell","refinery"],"clay":["claypit"],"pottery":["claypit","pottery_kiln"],"cutstone":["quarry","mason"],"copper":["coppermine"],"tin":["tinmine"],"bronze":["coppermine","tinmine","bronze_foundry"],"carts":["cartwright"]}
# The works that make soldiers' metal, in the order they are needed. One of each
# serves a whole realm, because its carts carry the ore to the foundry.
const METAL:=[["coppermine","tinmine"],["mine"]]
static func missing_metal(state:Dictionary,city:Dictionary)->Array:
 Aside.breathe()
 var team:=int(city.team);var age:=int(state.ages[team])
 if team<=0 or age<1 or float(city.economy.realms[team].pop)<14.:return []
 var present:=realm_works(state,team)
 var result:=[]
 for era in range(mini(age,METAL.size())-1,-1,-1):
  for type:String in METAL[era]:
   if not present.has(type):result.append(type)
 return result

static func realm_works(state:Dictionary,team:int)->Dictionary:
 var present:={}
 for town:Dictionary in state.get("cities",[]):
  if int(town.team)!=team or town.get("districtOf")!=null:continue
  for b:Dictionary in District.all_buildings(town):
   if b.type in ["coppermine","tinmine","mine","bronze_foundry","smelter"] and float(b.get("hp",0))>0. and not b.get("disabled",false) and not exhausted(town,b):present[b.type]=true
 return present

# A shortage normally defers staffed buildings. An unstaffed timber
# landing can still receive supplies from another town in the same realm.
static func supply_landing(state:Dictionary,city:Dictionary)->bool:
 Aside.breathe()
 var team:=int(city.team)
 if team<=0:return false
 var realm:Dictionary=city.economy.realms[team]
 if not realm.get("foodShortage",false) or realm.get("waterShortage",false):return false
 if float(realm.pop)<Growth.minimum_population("dock") or float(realm.resources.get("wood",0))<50.+float(preload("res://data/economy.json").data.buildings.dock.cost.wood):return false
 for other:Dictionary in state.get("cities",[]):
  if int(other.team)!=team or other.id==city.id:continue
  if other.economy.realms[team].get("foodShortage",false):continue
  for site:Dictionary in District.all_buildings(other):
   if site.type=="dock" and site.get("ready",false) and not site.get("disabled",false) and float(site.get("hp",0))>0:return true
 return false

static func useful(state: Dictionary,city: Dictionary) -> Dictionary:
 Aside.breathe()
 var team:=int(city.team);var age:=int(state.ages[team]);var research:Dictionary=state.research[team];var realm:Dictionary=city.economy.realms[team];var stock:Dictionary=realm.resources;var pop:=float(realm.pop);var needed:Dictionary={}
 var wait:Variant=research.get("ageWait")
 if wait is Dictionary:
  for resource in Era.age_deficit(state,team,str(wait.get("id",""))):
   for type in CHAINS.get(resource,[]):
    if SITES.has(type):needed[type]=true
 if float(stock.get("wood",0))<40:needed.lumber=true
 if float(stock.get("stone",0))<28:needed.quarry=true
 if Era.edible_supply(stock)<pop*3:needed.hunter=true;needed.fisher=true;needed.farm=true
 if float(stock.get("water",0))<pop*2:needed.well=true
 if age==2 and Growth.needs_housing(District.all_buildings(city),pop) and float(stock.get("clay",0))<10:needed.claypit=true
 var fisher:=false
 for b in District.all_buildings(city):
  if b.type=="fisher" and float(b.get("hp",0))>0 and not b.get("disabled",false):fisher=true;break
 if pop>=5 and float(stock.get("wood",0))>=35 and not fisher:needed.fisher=true
 if age>=1 and float(stock.get("bronze",0))<16:
  if float(stock.get("copper",0))<20:needed.coppermine=true
  if float(stock.get("tin",0))<16:needed.tinmine=true
 if age>=2 and float(stock.get("ore",0))<15:needed.mine=true
 if age>=5 and "oil_drilling" in research.known and float(stock.get("oil",0))<20:needed.oilwell=true
 if "shipbuilding" in research.known:needed.harbor=true;needed.dock=true
 elif "fishing" in research.known and age>=1:needed.dock=true
 var happiness:=Needs.calculate(city,age)
 if pop>=10 and int(happiness.missing)>0 and Era.edible_supply(stock)>=pop*2.:
  for type in Rules.DATA.data.good_buildings:
   var d:Dictionary=Rules.DATA.data.good_buildings[type]
   if d.get("deposit")!=null and int(d.age)<=age and float(stock.get(d.out,0))<float(happiness.threshold)*3.:needed[type]=true
 if pop>=6. and Era.edible_supply(stock)>=pop*2. and float(stock.get("water",0))>=pop:
  var resources:Dictionary=city.get("countyResources",{})
  for type:String in SITES:
   var key:String=SITES[type]
   if int(resources.get("fish" if key=="coast" else key,0))>0:needed[type]=true
  for type in Rules.DATA.data.good_buildings:
   var recipe:Dictionary=Rules.DATA.data.good_buildings[type]
   if recipe.get("deposit")!=null and resources.has(str(recipe.deposit)) and int(recipe.age)<=age:needed[type]=true
 var planning:=city.duplicate();planning.economy=city.economy.duplicate();planning.economy.buildings=District.all_buildings(city)
 for type in needed.keys():
  if type=="dock" and fisher and supply_landing(state,city):continue
  if not Growth.can_develop(type,planning,[],210. if type in ["dock","harbor"] else 0.):needed.erase(type)
 return needed
static func exhausted(parent: Dictionary,building: Dictionary) -> bool:
 Aside.breathe()
 if not building.get("ready",false):return false
 if building.type=="lumber" and building.get("timberExhausted",false):return true
 var kind:String=Minerals.TYPES.get(building.type,"")
 if not kind.is_empty():
  for ctx in District.contexts(parent):
   if building not in ctx.economy.buildings:continue
   for resource in ctx.world.get("resources",[]):
    if resource.kind==kind and (building.get("depositId")==null or resource.get("id")==building.depositId):return resource.get("removed",false) or float(resource.get("amount",0))<=0
   return true
 var status:=str(building.get("status",""))
 return "accessible raw materials" in status or "Waiting for a separate field" in status or "deposit is exhausted" in status

# Only grow around a working, supplied site. A surveying placeholder or a
# tower in the countryside is not employment. Keep the centre dominant.
static func workplace(building:Dictionary)->bool:
 var kind:String=building.type
 if kind=="dock" and not building.get("harborOffice",false):return false
 if kind in ["well","warehouse"] or building.get("shopClosed",false) or building.get("timberExhausted",false):return false
 var status:=str(building.get("status",""))
 if "accessible raw materials" in status or "deposit is exhausted" in status:return false
 return not building.get("virtual",false) and building.get("ready",false) and not building.get("disabled",false) and float(building.get("hp",0))>0. and (kind in SITES or kind in Rules.DATA.data.good_buildings or kind in ["mill","pasture","forester","trading_post","market","saw","dock","harbor"])

# A farmstead requires a separate field on its own tile. Off-duty workers
# still have a workplace, but an empty farm cannot support a village.
static func active_site(ctx:Dictionary,b:Dictionary)->bool:
 if not workplace(b):return false
 return b.type!="farm" or ctx.economy.buildings.any(func(field):return field.type=="field" and field.get("ready",false) and not field.get("disabled",false) and float(field.get("hp",0))>0.)

# The AI may survey a pair of houses alongside a paid, accessible
# founding project. This never changes the map or population count:
# village_kind requires the workplace and both homes to be finished.
static func committed_site(ctx:Dictionary,b:Dictionary)->bool:
 if not ctx.get("villageWork",false) or b.type not in SITES or b.type=="well":return false
 if b.get("virtual",false) or b.get("disabled",false) or float(b.get("hp",0))<=0.:return false
 if b.type=="farm":
  return b.get("ready",false) and ctx.economy.buildings.any(func(field):return field.type=="field" and paid_site(field))
 return paid_site(b)

static func paid_site(b:Dictionary)->bool:
 return not b.get("virtual",false) and not b.get("ready",false) and not b.get("disabled",false) and not b.has("deliveryRetryAfter") and float(b.get("hp",0))>0. and float(b.get("materialsTotal",0))>0.

# An empty farm cannot attract its own first tenant. The AI pays for
# the first field here even when a different district owns a field.
static func public_field(ctx:Dictionary,fields:int)->bool:
 return int(ctx.get("team",0))>0 and ctx.get("villageWork",false) and fields==0

static func county_capacity(ctx:Dictionary)->int:
 var used:=0
 for b:Dictionary in ctx.economy.buildings:
  if b.get("virtual",false) or float(b.get("hp",0))<=0. or b.type=="house" or b.type in preload("res://scripts/fortification_profile.gd").TYPES:continue
  used+=1
 return maxi(0,(5 if market_town(ctx) else 3)-used)

# Preserve the household supply and the local building team. A supported
# hamlet can renew its timber, provide water, or maintain a trade road.
static func service_choices(ctx:Dictionary,stock:Dictionary,pop:float,age:int,now:float=0.)->Array:
 Aside.breathe()
 var present:={}
 for b:Dictionary in ctx.economy.buildings:
  if b.get("virtual",false) or float(b.get("hp",0))<=0:continue
  if not b.get("ready",false):return []
  present[b.type]=true
 var options:=[]
 var threatened:=preload("res://scripts/mythic_frontier.gd").disrupted(ctx,int(ctx.get("team",-1)),now)
 if age>=1 and (threatened or market_town(ctx)) and not present.has("watchtower") and not present.has("stonetower"):options.append("watchtower")
 if county_capacity(ctx)<=0:return options
 if age>=1 and pop>=25. and present.has("house") and not present.has("trading_post"):options.append("trading_post")
 if not present.has("well") and float(stock.get("water",0))<pop*2.:options.append("well")
 if market_town(ctx):
  if not present.has("warehouse"):options.append("warehouse")
  if age==2 and not present.has("taberna"):options.append("taberna")
  if age>=3 and not present.has("inn"):options.append("inn")
 if present.has("lumber") and not present.has("forester"):options.append("forester")
 if age>=1 and not present.has("road_depot"):options.append("road_depot")
 return options

static func defer_distant(city:Dictionary,site:Dictionary,kind:String,era:int)->bool:
 if era>0 or int(city.team)<=0 or kind not in SITES or kind=="well":return false
 var realm:Dictionary=city.economy.realms[city.team]
 if realm.get("foodShortage",false) and kind in ["farm","fisher","hunter"]:return false
 var walk:=absi(int(city.c-site.c))+absi(int(city.r-site.r))
 return walk>(2 if kind=="fisher" else 3) and (float(realm.pop)<9. or city.get("villagePlan",false))

# Form a cluster around a workplace and then extend its residential street.
# Keep the cached urban survey in its original order for other planners.
static func village_frontages(titles:Array,ctx:Dictionary)->Array:
 Aside.breathe()
 var focus:Dictionary={}
 for b:Dictionary in ctx.economy.buildings:
  if b.type=="house" and b.get("ready",false) and float(b.get("hp",0))>0.:
   focus=b
   break
  if focus.is_empty() and (active_site(ctx,b) or committed_site(ctx,b)):focus=b
 if focus.is_empty():return []
 var origin:=Vector2(focus.x,focus.z)
 var ordered:=[]
 for lot:Dictionary in titles:
  var distance:=origin.distance_squared_to(Vector2(lot.x,lot.z))
  if distance>70.*70.:continue
  ordered.append({"lot":lot,"distance":distance})
 ordered.sort_custom(func(a,b):return a.distance<b.distance)
 return ordered.map(func(row):return row.lot)

# Per-town budget. A new town earns its own hinterland without competing
# with the capital for a single national slot.
static func village_goal(pop:float,age:int)->int:
 if pop<9.:return 0
 return mini(10,mini(5+age*2,2+floori((pop-9.)/7.)))

static func rural_tile(parent:Dictionary,ctx:Dictionary)->bool:
 return maxi(absi(int(ctx.c-parent.c)),absi(int(ctx.r-parent.r)))>=2

# An exhausted quarry or empty hunting ground leaves real homes behind.
# Give their street a different trade before surveying more land.
static func recoverable(ctx:Dictionary)->bool:
 if county_capacity(ctx)<=0:return false
 var homes:=false
 for b:Dictionary in ctx.economy.buildings:
  if b.get("virtual",false) or float(b.get("hp",0))<=0.:continue
  if b.type=="house":homes=true
  elif not b.get("ready",false) or active_site(ctx,b):return false
 return homes

static func has_post(ctx:Dictionary)->bool:
 return ctx.economy.buildings.any(func(b):return b.type=="trading_post" and active_site(ctx,b))

# A market town remains part of its county. No duplicate citizens, free
# town hall, border change or reset of household titles.
static func market_town(ctx:Dictionary)->bool:
 var homes:=0
 var post:=false
 var industry:=false
 for b:Dictionary in ctx.economy.buildings:
  if b.get("virtual",false) or not b.get("ready",false) or float(b.get("hp",0))<=0.:continue
  if b.type=="house":homes+=1
  elif active_site(ctx,b):
   if b.type=="trading_post":post=true
   else:industry=true
 return homes>=3 and post and industry

static func village_home_error(parent:Dictionary,ctx:Dictionary)->String:
 if not rural_tile(parent,ctx):return TranslationServer.translate("Choose a county tile at least two tiles from town.")
 var jobs:=0
 var homes:=0
 for b:Dictionary in ctx.economy.buildings:
  if b.type=="house" and not b.get("virtual",false) and float(b.get("hp",0))>0.:homes+=1
  elif active_site(ctx,b):jobs+=1
 if jobs==0:return TranslationServer.translate("Build a working rural business first. A farm also needs a field.")
 if homes>=mini(4,1+jobs):return TranslationServer.translate("Add another rural workplace before building more homes. A village can have up to four homes.")
 return ""

static func settlement_sites(parent:Dictionary,territory:Dictionary)->Array:
 Aside.breathe()
 var team:=int(parent.team)
 if team<=0:return []
 var pop:=float(parent.economy.realms[team].pop)
 if pop<9:return []
 var founding:bool=parent.get("villagePlan",false)
 var pending:=0
 var core:=0
 var outside:=0
 var urban:=0
 var rural:=0
 var complete:=0
 var sites:=[]
 for ctx:Dictionary in District.contexts(parent):
  var distance:=maxi(absi(int(ctx.c-parent.c)),absi(int(ctx.r-parent.r)))
  var jobs:=0
  var homes:=0
  for b:Dictionary in ctx.economy.buildings:
   if b.get("virtual",false) or float(b.get("hp",0))<=0:continue
   if b.type=="house":
    homes+=1
    if not is_same(parent,ctx) and not b.get("ready",false):
     if not founding:return []
     if distance>1:pending+=1
   elif active_site(ctx,b) or (founding and committed_site(ctx,b)):
    jobs+=1
  if is_same(parent,ctx):
   core=homes
   continue
  outside+=homes
  if founding and distance<=1 and pop<24:continue
  if distance>1:
   rural+=homes
   if jobs>0 and homes>=2:complete+=1
  else:urban+=homes
  if jobs==0 or distance>6 or (founding and homes>=2 and not (homes==2 and has_post(ctx))):continue
  if territory.get(District.key(Vector2i(ctx.c,ctx.r)),{}).get("id")!=parent.id:continue
  if ctx.get("landOffers",[]).any(func(lot):return lot.type=="house"):continue
  if homes>=(mini(4,1+jobs) if distance>1 else 6):continue
  # Favour a small group of homes on one street over many isolated houses.
  sites.append({"ctx":ctx,"rural":distance>1,"score":distance*4-jobs*2-homes*30})
 if core<3:return []
 var market_sites:=sites.filter(func(row):return row.rural and has_post(row.ctx))
 if not market_sites.is_empty() and pending<2:return market_sites
 if founding:
  if pending>=4:return []
  if complete>=int(parent.get("villageGoal",village_goal(pop,0))):sites=sites.filter(func(row):return not row.rural)
 elif outside>=maxi(2 if pop<15 else 4,floori(core*.36)):
  if pop<24. or urban>=mini(8,floori(pop/10.)):return []
  sites=sites.filter(func(row):return not row.rural)
 var prefer_rural:=rural<4 if founding else (rural<urban or (rural==1 and urban>0))
 for site:Dictionary in sites:
  if site.rural!=prefer_rural:site.score+=100
 sites.sort_custom(func(a,b):return a.score<b.score)
 return sites

# Classify existing buildings so save/load, damage and rebuilding never
# leave a second population record or a stale village on the map.
# Keep a founded hamlet on the map across seasonal or exhausted jobs.
# Recovery planning still needs to see a genuinely idle workplace.
static func village_kind(parent:Dictionary,ctx:Dictionary)->String:
 var kind:=active_village(parent,ctx)
 if not kind.is_empty() or not ctx.has("village") or not rural_tile(parent,ctx):return kind
 var homes:=0
 for b:Dictionary in ctx.economy.buildings:
  if b.type=="house" and not b.get("virtual",false) and b.get("ready",false) and float(b.get("hp",0))>0.:homes+=1
  if homes>=2:return "Village"
 return ""

static func active_village(parent:Dictionary,ctx:Dictionary)->String:
 Aside.breathe()
 if maxi(absi(int(ctx.c-parent.c)),absi(int(ctx.r-parent.r)))<2:return ""
 var homes:=0
 var kind:=""
 for b:Dictionary in ctx.economy.buildings:
  if b.get("virtual",false) or not b.get("ready",false) or float(b.get("hp",0))<=0.:continue
  if b.type=="house":homes+=1
  elif b.type in ["dock","harbor"] and active_site(ctx,b):kind=TranslationServer.translate("Port village")
  elif kind.is_empty() and active_site(ctx,b):
   match b.type:
    "fisher":kind="Fishing village"
    "quarry","mine","coppermine","tinmine","claypit","gem_mine":kind="Mining village"
    "forester","lumber","saw":kind="Woodland village"
    "farm","pasture","orchard","vegetable_garden","mill":kind="Farming village"
    "hunter":kind="Hunting village"
    _:kind="Village"
 if homes>=3 and market_town(ctx):return "Market town"
 return kind if homes>=2 else ""
