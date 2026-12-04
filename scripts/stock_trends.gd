extends RefCounted
## Linnade varude muutus minutis. Kogub mängu ajas väikseid hetktõmmiseid
## ja arvutab muutuse viimase minuti jooksul (ülariba, varud, linna ülevaade).

const Needs=preload("res://scripts/city_needs.gd")
const WINDOW:=60.0
const STEP:=3.0

static var samples: Dictionary={}
static var game_stamp: String=""

static func record(game: Dictionary) -> void:
	if game.is_empty():return
	var stamp:=str(game.get("seed",0))+":"+str(game.get("cities",[]).size()>0)
	var now:=float(game.get("time",0))
	if stamp!=game_stamp:game_stamp=stamp;samples.clear()
	for city: Dictionary in game.get("cities",[]):
		var id:=int(city.get("id",-1))
		var list: Array=samples.get(id,[])
		if not list.is_empty():
			var last: float=list.back()[0]
			if now<last:list.clear()
			elif now-last<STEP:continue
		var stock: Dictionary=city.economy.realms[int(city.team)].resources
		var snapshot:={}
		for key in stock:snapshot[key]=float(stock[key])
		snapshot["food"]=Needs.food_total(stock)
		list.append([now,snapshot])
		while list.size()>2 and now-float(list[1][0])>=WINDOW:list.pop_front()
		samples[id]=list

## Muutus minutis või null, kui andmeid on veel liiga vähe.
static func per_minute(city_id: int, key: String) -> Variant:
	var list: Array=samples.get(city_id,[])
	if list.size()<2:return null
	var first: Array=list[0];var last: Array=list.back()
	var span:=float(last[0])-float(first[0])
	if span<10.0:return null
	return (float(last[1].get(key,0))-float(first[1].get(key,0)))/span*60.0

static func label(rate: Variant) -> String:
	if rate==null:return "—"
	if absf(float(rate))<0.05:return "±0/min"
	return "%+.1f/min" % float(rate)

## Mitu minutit varu jätkub (INF kui ei vähene).
static func minutes_left(amount: float, rate: Variant) -> float:
	if rate==null or float(rate)>=-0.05:return INF
	return amount/-float(rate)
