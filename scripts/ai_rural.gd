extends RefCounted
const Era=preload("res://scripts/era_economy.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Rules=preload("res://scripts/city_build_rules.gd")
const District=preload("res://scripts/district_context.gd")
const Minerals=preload("res://scripts/mineral_sites.gd")
const Growth=preload("res://scripts/ai_growth_policy.gd")
const SITES={"claypit":"clay","coppermine":"copper","tinmine":"tin","lumber":"wood","quarry":"stone","hunter":"game","fisher":"coast","well":"water","farm":"grain","mine":"ore","oilwell":"oil"}
const CHAINS={"wood":["lumber"],"stone":["quarry"],"bread":["hunter","fisher","farm","mill","bakery"],"water":["well"],"grain":["farm"],"plank":["lumber","saw"],"ore":["mine"],"coal":["coal"],"iron":["mine","coal","smelter"],"weapons":["smith"],"paper":["printer"],"saltpeter":["nitrate"],"gunpowder":["nitrate","coal","powdermill"],"steel":["mine","coal","smelter","steelworks"],"machines":["steelworks","engineworks"],"oil":["oilwell"],"fuel":["oilwell","refinery"],"clay":["claypit"],"pottery":["claypit","pottery_kiln"],"cutstone":["quarry","mason"],"copper":["coppermine"],"tin":["tinmine"],"bronze":["coppermine","tinmine","bronze_foundry"],"carts":["cartwright"]}
static func useful(state: Dictionary,city: Dictionary) -> Dictionary:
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
 if age>=6 and float(stock.get("oil",0))<20:needed.oilwell=true
 if "shipbuilding" in research.known:needed.harbor=true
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
  if not Growth.can_develop(type,planning):needed.erase(type)
 return needed
static func exhausted(parent: Dictionary,building: Dictionary) -> bool:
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
 return not building.get("virtual",false) and building.get("ready",false) and not building.get("disabled",false) and float(building.get("hp",0))>0. and (kind in SITES or kind in Rules.DATA.data.good_buildings or kind in ["mill","pasture","forester","trading_post","warehouse","market","saw"])

# Form a cluster around a workplace and then extend its residential street.
# Keep the cached urban survey in its original order for other planners.
static func village_frontages(titles:Array,ctx:Dictionary)->Array:
 var focus:Dictionary={}
 for b:Dictionary in ctx.economy.buildings:
  if b.type=="house" and b.get("ready",false) and float(b.get("hp",0))>0.:
   focus=b
   break
  if focus.is_empty() and workplace(b):focus=b
 if focus.is_empty():return []
 var origin:=Vector2(focus.x,focus.z)
 var ordered:=[]
 for lot:Dictionary in titles:
  var distance:=origin.distance_squared_to(Vector2(lot.x,lot.z))
  if distance>70.*70.:continue
  ordered.append({"lot":lot,"distance":distance})
 ordered.sort_custom(func(a,b):return a.distance<b.distance)
 return ordered.map(func(row):return row.lot)

static func settlement_sites(parent:Dictionary,territory:Dictionary)->Array:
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
   elif workplace(b):
    jobs+=1
  if is_same(parent,ctx):
   core=homes
   continue
  outside+=homes
  if founding and distance<=1:continue
  if distance>1:rural+=homes
  else:urban+=homes
  if jobs==0 or distance>6:continue
  if territory.get(District.key(Vector2i(ctx.c,ctx.r)),{}).get("id")!=parent.id:continue
  if ctx.get("landOffers",[]).any(func(lot):return lot.type=="house"):continue
  if homes>=(mini(4,1+jobs) if distance>1 else 6):continue
  # Favour a small group of homes on one street over many isolated houses.
  sites.append({"ctx":ctx,"rural":distance>1,"score":distance*4-jobs*2-homes*10})
 if core<3:return []
 if founding:
  if pending>=4 or rural>=maxi(2,2+floori(pop/15)*2):return []
 elif outside>=maxi(2 if pop<15 else 4,floori(core*.36)):return []
 var prefer_rural:=rural<4 if founding else (rural<urban or (rural==1 and urban>0))
 for site:Dictionary in sites:
  if site.rural!=prefer_rural:site.score+=100
 sites.sort_custom(func(a,b):return a.score<b.score)
 return sites

# Classify existing buildings so save/load, damage and rebuilding never
# leave a second population record or a stale village on the map.
static func village_kind(parent:Dictionary,ctx:Dictionary)->String:
 if maxi(absi(int(ctx.c-parent.c)),absi(int(ctx.r-parent.r)))<2:return ""
 var homes:=0
 var kind:=""
 for b:Dictionary in ctx.economy.buildings:
  if b.get("virtual",false) or not b.get("ready",false) or float(b.get("hp",0))<=0.:continue
  if b.type=="house":homes+=1
  elif kind.is_empty() and workplace(b):
   match b.type:
    "fisher","harbor":kind="Fishing village"
    "quarry","mine","coppermine","tinmine","claypit","gem_mine":kind="Mining village"
    "forester","lumber","saw":kind="Woodland village"
    "farm","pasture","orchard","vegetable_garden","mill":kind="Farming village"
    _:kind="Village"
 return kind if homes>=2 else ""
