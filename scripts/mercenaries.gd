extends RefCounted
## Companies for hire. They cost gold instead of residents, stand ready at once and
## want higher pay than the town's own soldiers.
const Aside=preload("res://scripts/aside.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Pay=preload("res://scripts/army_pay.gd")
const VISIT:=600.
const UNITS:=3
const COMPANIES:=[[],["bronze_axeman","bronze_archer","bronze_spearman"],["infantry","iron_archer","javelinman"],["man_at_arms","crossbowman","halberdier"],["pikeman","arquebusier","musketeer"],["line_infantry","rifleman"],["modern_infantry"]]
const PRICE:=[0.,150.,240.,350.,480.,640.,850.]

static func reason(state:Dictionary,city:Dictionary)->String:
	if int(state.ages[int(city.team)])<1:return TranslationServer.translate("Companies for hire appear in the Bronze Age.")
	if not city.economy.buildings.any(func(b):return b.type in ["market","trading_post"] and b.get("ready",false) and not b.get("disabled",false) and float(b.get("hp",0))>0.):
		return TranslationServer.translate("Companies look for work at a market or trading post.")
	if int(city.get("mercenaryVisit",-1))==visit(state):return TranslationServer.translate("The company in town is already hired. The next one arrives in %d min.")%ceili((VISIT-fposmod(float(state.time),VISIT))/60.)
	return ""

static func visit(state:Dictionary)->int:
	return floori(float(state.time)/VISIT)

## The company now in town. It depends only on the town and the time, so asking again
## never changes the offer.
static func offer(state:Dictionary,city:Dictionary)->Dictionary:
	var age:=clampi(int(state.ages[int(city.team)]),0,COMPANIES.size()-1)
	var kinds:Array=COMPANIES[age]
	if kinds.is_empty():return {}
	var kind:String=kinds[posmod(visit(state)*7+int(city.id)*3+int(state.get("seed",0)),kinds.size())]
	var unit:={"kind":kind,"grade":"standard","hp":1.,"mercenary":true}
	return {"kind":kind,"units":UNITS,"price":float(PRICE[age]),"pay":Pay.wage(unit)*UNITS}

static func hire(state:Dictionary,city:Dictionary)->Dictionary:
	Aside.breathe()
	var why:=reason(state,city)
	if not why.is_empty():return {"error":why}
	var deal:=offer(state,city)
	var stock:Dictionary=city.economy.realms[int(city.team)].resources
	if float(stock.get("gold",0))<float(deal.price):return {"error":TranslationServer.translate("The town needs %d gold.")%int(deal.price)}
	stock.gold=float(stock.gold)-float(deal.price)
	city.mercenaryVisit=visit(state)
	if not state.has("nextArmyId"):
		var next:=1
		for army:Dictionary in state.armies:next=maxi(next,int(army.get("id",0))+1)
		state.nextArmyId=next
	var company:={"id":state.nextArmyId,"team":int(city.team),"c":int(city.c),"r":int(city.r),"path":[],"stance":"defend"}
	state.nextArmyId+=1
	state.armies.append(company)
	var hall:={"x":0.,"z":0.}
	for b:Dictionary in city.economy.buildings:
		if b.type=="hall":hall=b;break
	var full:=float(Economy.DATA.data.troops[deal.kind].hp)
	for i in int(deal.units):
		state.units.append({"kind":deal.kind,"team":int(city.team),"armyId":int(company.id),"cityId":city.id,"x":hall.x,"z":float(hall.z)+6.+i*2.,"grade":"standard","hp":full,"morale":100,"mercenary":true})
	preload("res://scripts/army_experience.gd").sync_army_stats(state,company)
	return {"army":company,"deal":deal}
