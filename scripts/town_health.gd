extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Economy=preload("res://scripts/economy_rules.gd")
const Supply=preload("res://scripts/campaign_supply.gd")
const DURATION:=300.
const CONTAGIOUS:=5.

static func active(town:Dictionary,now:float)->bool:
	return float(town.get("cleanWaterUntil",0.))>now

static func cost(town:Dictionary)->Dictionary:
	var population:=maxf(1.,float(town.economy.realms[town.team].pop))
	return {"wood":maxi(1,ceili(population/12.)),"water":maxi(2,ceili(population/4.))}

static func fund(town:Dictionary,now:float)->bool:
	if active(town,now):return false
	var stock:Dictionary=town.economy.realms[town.team].resources
	var bill:=cost(town)
	if not Economy.can_afford(stock,bill):return false
	Economy.spend_resources(stock,bill)
	town.cleanWaterUntil=now+DURATION
	Supply.record(town,now,TranslationServer.translate("Households are boiling water for the next five minutes."))
	return true

static func respond(town:Dictionary,now:float)->void:
	if int(town.team)<=0 or active(town,now):return
	if not town.get("exposure",false) and float(town.get("illness",0))<3. and not town.get("besieged",false):return
	var realm:Dictionary=town.economy.realms[town.team]
	var bill:=cost(town)
	if float(realm.resources.get("wood",0))-bill.wood<10.:return
	if float(realm.resources.get("water",0))-bill.water<float(realm.pop)*float(realm.get("waterPerPerson",.45))*2.:return
	fund(town,now)

# Remember exposure when the caravan leaves. Recovery at the source
# during a long journey must not change the health of people on the road.
# A return journey may have a different origin and a different risk.
static func depart(state:Dictionary,cart:Dictionary)->void:
	Aside.breathe()
	var origin:=int(cart.get("from",-1))
	var destination:=int(cart.get("to",-1))
	if origin<0 or destination<0 or origin==destination:return
	var leg:="%d/%d/%d"%[origin,destination,int(cart.get("returning",false))]
	if cart.get("healthTrip")==leg:return
	var legacy_checked:bool=not cart.has("healthTrip") and cart.has("healthChecked")
	cart.healthTrip=leg
	cart.healthChecked=legacy_checked
	cart.contagious=false
	for town:Dictionary in state.cities:
		if int(town.id)!=origin:continue
		cart.contagious=float(town.get("illness",0))>=CONTAGIOUS and not active(town,state.time)
		break

static func arrive(state:Dictionary,cart:Dictionary,town:Dictionary)->void:
	Aside.breathe()
	if town.get("villageStop",false):return
	depart(state,cart)
	if cart.get("healthChecked",false):return
	cart.healthChecked=true
	if not cart.get("contagious",false):return
	if active(town,state.time):
		town.preventedExposures=int(town.get("preventedExposures",0))+1
		return
	town.exposure=true
	town.exposedBy=cart.get("from",-1)
