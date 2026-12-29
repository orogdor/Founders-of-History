extends SceneTree
# Predictions use actual meal reservations and are checked against the real ration step.
const Needs=preload("res://scripts/city_needs.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Overview=preload("res://scripts/realm_overview.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	if not ok:
		push_error(message)
		failures+=1

func town()->Dictionary:
	var economy:=Economy.initial_state(4,"continents",1)
	economy.realms[0].pop=12
	economy.realms[0].resources={"bread":6.,"water":200.}
	economy.buildings=[
		{"type":"hall","ready":true,"hp":100},
		{"type":"house","ready":true,"hp":100,"ownerFamily":"a"},
		{"type":"house","ready":true,"hp":100,"ownerFamily":"b"}]
	return {"id":1,"name":"Town","team":0,"economy":economy,"familyAccounts":{
		"a":{"goods":{"bread":25.}},"b":{"goods":{}},"other":{"goods":{"bread":500.}}}}

func verify(city:Dictionary,expected:float,label:String)->void:
	var before:=city.duplicate(true)
	var minutes:float=Needs.calculate(city,1).food_minutes
	check(is_equal_approx(minutes,expected),label+" forecast "+str(minutes))
	check(city==before,label+" forecast modified the city")
	var copy:=city.duplicate(true)
	var realm:Dictionary=copy.economy.realms[0]
	var buildings:Array=copy.economy.buildings
	for minute in range(1,floori(expected)+2):
		Economy.consume_households(copy,realm,buildings,false)
		check(realm.foodShortage==(minute>expected),label+" actual shortage at minute "+str(minute))
		if minute<=expected:
			check(is_equal_approx(Needs.calculate(copy,1).food_minutes,expected-minute),label+" counted a previous meal twice")

func _initialize()->void:
	var city:=town()
	verify(city,2.5,"Owner feeds one occupied house")
	city.familyAccounts.a.goods={}
	verify(city,6./3.6,"Unrelated family cannot feed the whole town")
	city.economy.buildings[1].foodHeld=25.
	verify(city,2.5,"Unequal deliveries")
	city.economy.buildings[1].foodHeld=0.
	city.familyAccounts.a.goods.bread=3.
	city.economy.buildings[2].ownerFamily="a"
	verify(city,2.5,"Same pantry shared by two homes")
	city.economy.buildings[2].ownerFamily="b"
	city.economy.buildings[2].foodHeld=1.5
	city.economy.realms[0].resources.bread=12.
	verify(city,16.5/3.6,"Owner and deliveries run out before town stores")
	city.wellbeingHouseholds={"food":1.5}
	verify(city,16.5/3.6,"Legacy household snapshot")
	city.wellbeingHouseholds=Needs.household_snapshot(city)
	verify(city,16.5/3.6,"Cached household snapshot")
	var game:={"cities":[city],"ages":[1],"research":[{"known":[]}]}
	var summary:=Overview.scope(game,1)
	check(summary.totals.food==12. and summary.pantry==1.5 and summary.family_meals==503.,"Stock categories must stay separate")
	check(is_equal_approx(summary.food_minutes,16.5/3.6),"HUD and shortage alert disagree")
	print("Food forecast failures: ",failures)
	quit(1 if failures>0 else 0)
