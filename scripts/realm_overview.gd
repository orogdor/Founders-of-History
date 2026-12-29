extends RefCounted
## A read-only view over the same city realms used by the economy. Districts
## share their parent's stock, so never add them as independent settlements.
const Research=preload("res://scripts/research_rules.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Access=preload("res://scripts/market_access.gd")
const Trends=preload("res://scripts/stock_trends.gd")
const NAMES:={"food":"Food","materials":"Building materials","luxury":"Luxuries","science":"Learning"}
const MATERIALS:=["wood","stone","plank","clay","cutstone","ore","copper","tin","bronze","iron","steel"]
const EXTRA_LUXURIES:=["jewelry","gems","amber","spices","silk","silkcloth","perfume","pottery","painted_pottery","fine_garments","spiced_wine"]

static func goods(category:String)->Array:
	match category:
		"food":return Needs.ECONOMY.data.food_nutrition.keys()
		"materials":return MATERIALS
		"luxury":return Access.DATA.data.luxuries+EXTRA_LUXURIES
	return []

# Most stocked foods first, with catalogue order breaking ties. Zero stock
# remains available in the full breakdown without filling the header.
static func header_goods(category:String,stock:Dictionary)->Array:
	if category=="materials":return ["wood","stone"]
	var foods:=goods("food")
	var ranked:=foods.filter(func(good):return float(stock.get(good,0.))>=.01)
	ranked.sort_custom(func(a,b):
		var first:=float(stock.get(a,0.));var second:=float(stock.get(b,0.))
		return foods.find(a)<foods.find(b) if first==second else first>second)
	return ["bread"] if ranked.is_empty() else ranked

static func scope(game:Dictionary,local_id:int,cargo:Dictionary={})->Dictionary:
	var summary:={"cities":[],"stock":{},"local":false,"settler":false,"population":0.,"pantry":0.,"family_meals":0.,"food_minutes":INF,"access":0,"target":0,"totals":{"food":0.,"materials":0.,"luxury":0.,"science":0.}}
	var age:=int(game.ages[0])
	var known:Array=game.research[0].known
	var groups:={"materials":MATERIALS,"luxury":goods("luxury")}
	for city:Dictionary in game.cities:
		if int(city.team)!=0 or city.get("districtOf")!=null:continue
		if local_id>=0 and int(city.id)!=local_id:continue
		summary.local=local_id>=0
		var realm:Dictionary=city.economy.realms[0]
		var science:=Research.city_science(city,known)
		var household:Dictionary=city.get("wellbeingHouseholds",{})
		if household.is_empty():household=Needs.household_snapshot(city)
		summary.pantry+=float(household.get("food",0.))
		summary.family_meals+=Needs.family_meals(city)
		if summary.local:
			if not household.has("foodDemand"):household=Needs.household_snapshot(city)
			summary.food_minutes=Needs.minutes_to_shortage(Needs.food_total(realm.resources),household)
		summary.population+=science.population
		summary.access+=Access.available(realm,"luxury",age).size()
		summary.target+=int(Access.DATA.data.needs[age].luxury)
		summary.cities.append({"id":city.id,"name":city.name,"science":science,"stock":realm.resources})
	if summary.cities.is_empty():
		summary.settler=true
		summary.cities.append({"id":-1,"name":"","stock":cargo,"science":{"total":0.}})
	for row:Dictionary in summary.cities:
		for key:String in row.stock:
			summary.stock[key]=float(summary.stock.get(key,0.))+maxf(0.,float(row.stock[key]))
		row.totals={"food":Needs.food_total(row.stock),"science":row.science.total}
		for group:String in groups:
			var amount:=0.
			for key:String in groups[group]:amount+=maxf(0.,float(row.stock.get(key,0.)))
			row.totals[group]=amount
		for group:String in row.totals:summary.totals[group]+=row.totals[group]
	return summary

static func trend(summary:Dictionary,key:String)->Variant:
	var rate:=0.
	for row:Dictionary in summary.cities:
		var change:Variant=Trends.per_minute(int(row.id),key)
		if change==null:return null
		rate+=float(change)
	return rate

# The header stays compact. Keep fractional stock visible in the breakdown
# so adding two city rows gives the reported total to the shown precision.
static func amount(value:float)->String:
	return String.num(value,2).trim_suffix(".0")

static func number(value:float,decimal:=false)->String:
	# Round off sub-hundredth simulation residue before compacting stock.
	value=roundf(value*100.)/100.
	if value>=1000000:return "%.1fM"%(value/1000000.)
	if value>=10000:return "%.1fk"%(value/1000.)
	if decimal or (value>0. and value<1.):return "%.1f"%value
	return str(floori(value))
