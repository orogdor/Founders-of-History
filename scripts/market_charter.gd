extends RefCounted

const Rural=preload("res://scripts/ai_rural.gd")
const District=preload("res://scripts/district_context.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Settlement=preload("res://scripts/settlement_rules.gd")
const Commutes=preload("res://scripts/resident_commutes.gd")
const Residents=preload("res://scripts/settlement_residents.gd")
const COST={"wood":45.,"stone":20.,"bread":15.,"water":20.,"gold":20.}
const CAPITAL={"wood":20.,"stone":15.,"water":20.,"gold":10.}

static func families(parent:Dictionary,ctx:Dictionary)->Dictionary:
 var groups:={}
 var offset:=Vector2i(ctx.c-parent.c,ctx.r-parent.r)
 for person:Dictionary in parent.get("residentLife",{}).get("people",[]):
  var at:Array=person.get("home",[])
  if at.size()==2 and Commutes.tile(Vector2(at[0],at[1]))==offset:groups[str(int(person.get("familyId",person.id)))]=true
 return groups

static func reason(state:Dictionary,parent:Dictionary,ctx:Dictionary)->String:
 var team:=int(parent.team)
 if not is_same(parent.get("districts",{}).get(District.key(Vector2i(ctx.c,ctx.r))),ctx) or not Rural.market_town(ctx):return "Select a market town."
 if int(state.ages[team])<2:return "Requires the Iron Age."
 if parent.get("besieged",false) or ctx.has("outpost"):return "Lift the siege first."
 if ctx.get("landOffers",[]).size()>0 or ctx.economy.buildings.any(func(b):return float(b.hp)>0. and not b.get("ready",false)):return "Complete local construction and close open plots first."
 var census:Dictionary=ctx.get("village",{})
 var mature:bool=int(census.get("population",0))>=6 and census.get("guarded",false) and int(parent.get("villageTrips",0))>=3
 for city:Dictionary in state.cities:
  var spacing:=3 if int(city.team)==team else Settlement.MIN_CITY_DISTANCE
  if mature and is_same(city,parent):spacing=2
  if maxi(absi(int(city.c-ctx.c)),absi(int(city.r-ctx.r)))<spacing:return "A charter needs three tiles from friendly towns and nine from rivals. At two tiles from its parent it needs six residents, a tower and three completed county deliveries."
 var groups:=families(parent,ctx)
 var count:=0
 for p in parent.get("residentLife",{}).get("people",[]):
  if groups.has(str(int(p.get("familyId",p.id)))):count+=1
 var realm:Dictionary=parent.economy.realms[team]
 if count<2 or float(realm.pop)-count<6.:return "Two residents must settle here and six must remain in the parent town."
 for area:Dictionary in District.contexts(parent):
  for b:Dictionary in area.economy.buildings:
   var owner:=str(b.get("ownerFamily",""))
   # Rented shops have an operator ID, not a title. Only private
   # titles must remain with the family that owns the property.
   if b.get("tenure","")=="private" and not owner.is_empty() and float(b.hp)>0 and groups.has(owner)!=is_same(area,ctx):return "A family holds property across the proposed boundary."
 for family in groups:
  if parent.get("familyAccounts",{}).get(family,{}).get("materialInTransit",false):return "Wait for the household delivery before granting a charter."
 if not Economy.can_afford(realm.resources,COST):return "Requires 45 wood, 20 stone, 15 food, 20 water and 20 gold."
 return ""

static func grant(state:Dictionary,parent:Dictionary,ctx:Dictionary,spot:Vector2)->Dictionary:
 var error:=reason(state,parent,ctx)
 if not error.is_empty() or not spot.is_finite():return {"error":error if not error.is_empty() else "No clear hall site."}
 var groups:=families(parent,ctx)
 var life:Dictionary=parent.residentLife
 var residents:=[]
 var accounts:={}
 var team:=int(parent.team)
 for p:Dictionary in life.people.duplicate():
  var family:=str(int(p.get("familyId",p.id)))
  if not groups.has(family):continue
  if parent.get("familyAccounts",{}).has(family):
   accounts[family]=parent.familyAccounts[family]
   parent.familyAccounts.erase(family)
  life.people.erase(p)
  for key in ["route","job","workerKey","workTile","home","publicIndex"]:p.erase(key)
  p.x=spot.x
  p.z=spot.y
  p.at=state.time
  residents.append(p)
 # The next ordinary property review assigns local operators. A former
 # tenant must never remain the beneficiary of another town's production.
 for area:Dictionary in District.contexts(parent):
  for b:Dictionary in area.economy.buildings:
   var owner:=str(b.get("ownerFamily",""))
   if b.get("tenure","")!="private" and not owner.is_empty() and groups.has(owner)!=is_same(area,ctx):
    for key in ["ownerFamily","ownerName","ownerPerson"]:b.erase(key)
 var realm:Dictionary=parent.economy.realms[team]
 var initial:Dictionary=realm.resources.duplicate()
 Economy.spend_resources(realm.resources,COST)
 realm.pop-=residents.size()
 life.layoutAt=-1.
 var stock:Dictionary=realm.resources.duplicate()
 for key in stock:stock[key]=0.
 stock.merge(CAPITAL,true)
 for food in Economy.DATA.data.food_keys:stock[food]=maxf(0.,float(initial.get(food,0.))-float(realm.resources.get(food,0.)))
 for key in ctx.get("villageStore",{}):stock[key]=float(stock.get(key,0.))+ctx.villageStore[key]
 var band:={"c":ctx.c,"r":ctx.r,"x":spot.x,"z":spot.y,"team":team,"cargo":stock,"population":residents.size()}
 state.settlers.append(band)
 var town:Dictionary=Settlement.found_city(state,band,ctx.world).city
 var id:=District.key(Vector2i(ctx.c,ctx.r))
 parent.districts.erase(id)
 parent.lastCharter=state.time
 var hall:Dictionary=town.economy.buildings[0]
 ctx.economy.buildings[0]=hall
 for b in ctx.economy.buildings:b.erase("hamletKey")
 town.economy.buildings=ctx.economy.buildings
 town.economy.cargo=ctx.economy.cargo
 town.economy.time=state.time
 town.charterOrigin=parent.id
 town.familyAccounts=accounts
 town.residentLife={"people":residents,"nextId":life.nextId,"layoutAt":-1.,"encounters":0}
 Residents.prepare(town,state.time,int(state.ages[team]))
 preload("res://scripts/world_annals.gd").record(state,{"kind":"Charter","name":parent.name+" → "+town.name,"teams":[team]})
 return {"city":town}
