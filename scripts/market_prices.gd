extends RefCounted
const UNIT_VALUE:={"grapes":1.1,"wine":3.5,"mead":3.,"pepper":4.,"ginger":3.5,"cloves":4.,"cinnamon":4.,"olive_oil":2.5,"cotton_cloth":2.5,"sugar":2.5,"tea":3.,"cacao_drink":4.,"plank":1.5,"flour":1.25,"bread":1.5,"pottery":2.,"cutstone":2.,"cloth":2.,"cheese":2.,"raw_hide":1.5,"tanned_hide":2.,"wool_cloth":2.5,"copper":2.,"tin":2.,"iron":2.5,"bronze":3.,"steel":3.,"weapons":4.,"carts":4.,"spices":3.,"silk":3.,"silkcloth":4.,"gems":5.,"jewelry":6.,"perfume":5.,"machines":5.,"vehicles":8.,"electronics":6.,"fine_weapon":12.,"fine_armour":16.,"travel_cloak":6.,"painted_pottery":5.,"fine_garments":6.,"spiced_wine":9.,"paper":1.8,"saltpeter":1.8,"gunpowder":3.5,"coffee":2.5,"cocoa":2.,"chocolate":4.,"cane":1.1,"dyes":1.6,"rubber":2.2,"oil":1.6,"fuel":2.4}

# Price information only. No goods or cash change hands when the town
# reviews its market. Pressure is refreshed with the next dispatch cycle.
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const PROVISIONS:=["bread","grain","flour","fish","water","wood","plank","stone","cutstone"]
const ARMAMENTS:=["weapons","fine_weapon","fine_armour","iron","bronze","steel","gunpowder","carts","fuel"]

static func review(state:Dictionary)->void:
	var conflict:Dictionary={}
	if not Diplomacy.peace(state):
		for pair:String in state.get("relations",{}):
			if state.relations[pair].get("status")!="war":continue
			for participant:String in pair.split(":"):conflict[int(participant)]=true
	var exposed:Dictionary={}
	for raid:Dictionary in state.get("raidsV276",[]):
		exposed[raid.to]=true
	for city:Dictionary in state.cities:
		var under_attack:bool=city.get("besieged",false) or exposed.has(city.id)
		var repairing:bool=int(city.get("raidLossesInRow",0))>0 and float(city.get("raidRecoveryUntil",0))>float(state.time)
		var shortage:=preload("res://scripts/mythic_frontier.gd").disrupted(city,int(city.team),float(state.get("time",0.)))
		if under_attack or repairing or shortage or conflict.has(city.team):
			city.marketPressure={"defence":conflict.has(city.team),"disruption":.20 if under_attack else .10 if shortage else .08 if repairing else 0.}
		else:city.erase("marketPressure")

# A city under attack needs provisions and repair materials immediately.
# Wartime equipment demand is regional. Neither premium applies to gluts.
static func premium(city:Dictionary,key:String)->float:
	if not city.has("marketPressure"):return 0.
	var pressure:Dictionary=city.marketPressure
	var disruption:=float(pressure.disruption)
	if key in ARMAMENTS:return minf(.30,disruption+(.16 if pressure.defence else 0.))
	if key in PROVISIONS:return disruption+(.04 if pressure.defence else 0.)
	return 0.

# A single bad harvest changes the spot price. Several consecutive
# market minutes below half a reserve or above two reserves also shift
# the bargaining price. Relief or a sale ends the streak immediately.
static func streak(previous:int,held:float,target:float)->int:
	if target>=4. and held<target*.5:return mini(4,maxi(0,previous)+1)
	if held>=2.*maxf(4.,target):return maxi(-4,mini(0,previous)-1)
	return 0

static func trend(city:Dictionary,key:String)->float:
	if not city.has("marketStreak"):return 0.
	var count:=int(city.marketStreak.get(key,0))
	return signi(count)*maxi(0,absi(count)-1)*.03

# Local producers compete for export orders when their own stocks are
# high. Working processors bid for missing ingredients. The same small,
# capped allowances feed town, merchant and household quotations.
static func regional(city:Dictionary,key:String,fullness:float)->float:
	if fullness>1. and city.get("marketSpecialties",{}).has(key):
		return -.055*minf(1.,fullness-1.)
	if fullness<1. and float(city.get("marketInputs",{}).get(key,0))>0.:
		return .075*(1.-fullness)
	return 0.

static func quote(key:String,held:float,target:float,city:Dictionary={})->float:
	var fullness:=held/maxf(4.,target)
	var index:=clampf(1.6-.58*fullness,.55,1.6)+regional(city,key,fullness)
	if fullness<1.:index+=(premium(city,key)+maxf(0.,trend(city,key)))*(1.-fullness)
	elif fullness>1.:index+=minf(0.,trend(city,key))*minf(1.,fullness-1.)
	return snappedf(float(UNIT_VALUE.get(key,1.))*index,.01)
