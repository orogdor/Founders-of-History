extends RefCounted
## Paid day labourers on one building site. They do not carry materials; once these are
## on the spot the work goes three times as fast.
const Economy=preload("res://scripts/economy_rules.gd")
const SPEED:=3.

static func work_left(state:Dictionary,b:Dictionary)->float:
	var definition:Dictionary=Economy.DATA.data.buildings.get(b.get("type",""),{})
	return maxf(0.,float(b.get("buildTimeV1757",definition.get("time",0)))*Economy.tempo_factor(state)-float(b.get("progress",0)))

static func price(state:Dictionary,team:int,b:Dictionary)->int:
	return ceili(10.+work_left(state,b)*.7*(1.+.35*int(state.ages[team])))

static func reason(state:Dictionary,b:Dictionary)->String:
	if b.get("ready",false) or b.get("virtual",false):return TranslationServer.translate("This building is already finished.")
	if b.get("extraHands",false):return TranslationServer.translate("Extra hands are already at work here.")
	return ""

static func hire(state:Dictionary,city:Dictionary,b:Dictionary)->Dictionary:
	var why:=reason(state,b)
	if not why.is_empty():return {"error":why}
	var team:=int(city.team)
	var cost:=price(state,team,b)
	var stock:Dictionary=city.economy.realms[team].resources
	if float(stock.get("gold",0))<cost:return {"error":TranslationServer.translate("The town needs %d gold.")%cost}
	stock.gold=float(stock.gold)-cost
	b.extraHands=true
	return {"paid":cost}

static func speed(b:Dictionary)->float:
	return SPEED if b.get("extraHands",false) else 1.

## A rival with a full chest spends some of it on the site that has waited longest.
static func rival(state:Dictionary,city:Dictionary,buildings:Array)->bool:
	var team:=int(city.team)
	if team<=0:return false
	var gold:=float(city.economy.realms[team].resources.get("gold",0))
	if gold<220.:return false
	for b:Dictionary in buildings:
		if not reason(state,b).is_empty() or float(b.get("materialsRemaining",0))>0. or float(b.get("hp",0))<=0.:continue
		if price(state,team,b)<=gold*(.25 if gold<600. else .45):return not hire(state,city,b).has("error")
	return false
