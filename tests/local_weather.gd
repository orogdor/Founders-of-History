extends SceneTree
## godot --headless -s tests/local_weather.gd
const Weather=preload("res://scripts/local_weather.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Badge=preload("res://scripts/weather_badge.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const Production=preload("res://scripts/lumber_production.gd")
const Navigation=preload("res://scripts/local_navigation.gd")
const AT:=Vector2i(12,5)
var checks:=0
var failures:=0

func _initialize():run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func annual(biome:String,heat:float,moisture:float)->float:
	var amount:=0.
	var growth:=0.
	var samples:=0
	var summer_rain:=0.
	var winter_snow:=0.
	var winter_rain:=0.
	for seed_value in [7,901,5627]:
		for t in range(0,17280,60):
			var w:=Weather.sample(seed_value,AT,t,biome,heat,moisture)
			samples+=1
			amount+=w.amount
			growth+=w.harvest
			check(w.season==floori(t/4320.) and w.harvest>=.92 and w.harvest<=1.08 and w.water>.429 and w.water<.471,"invalid seasonal rates")
			check(w.amount>=0. and w.amount<=1. and w.cover>=0. and w.cover<=1.,"invalid precipitation")
			if biome in ["jungle","mesa","desert","sea"]:check(w.snow==0. and w.cover==0.,"snow in "+biome)
			if w.season==1:summer_rain+=w.amount*(1.-w.snow)
			if w.season==3:
				winter_snow+=w.amount*w.snow
				winter_rain+=w.amount*(1.-w.snow)
	check(absf(growth/samples-1.)<.02,"annual bias in "+biome)
	if biome=="taiga":check(winter_snow>2. and summer_rain>2.,"taiga needs both rain and snow")
	if biome=="jungle":check(summer_rain>winter_rain*1.5,"monsoon wet season")
	print(biome," mean precipitation ",snappedf(amount/samples,.001)," growth ",snappedf(growth/samples,.001))
	return amount/samples

func town()->Dictionary:
	var economy:=Econ.initial_state(4,"continents",1)
	economy.realms[0].pop=4.
	economy.buildings=[{"type":"hall","x":0.,"z":0.,"team":0,"ready":true,"hp":1200.}]
	for key in economy.realms[0].resources:economy.realms[0].resources[key]=0.
	economy.realms[0].resources.bread=10.
	economy.realms[0].resources.water=10.
	return {"id":0,"team":0,"c":0,"r":0,"economy":economy,"world":{"resources":[]}}

func orchard(rate:float)->float:
	var city:=town()
	var site:={"type":"orchard","team":0,"x":10.,"z":0.,"ready":true,"assigned":1.,"efficiency":1.,"hp":220.}
	city.economy.buildings.append(site)
	var door:=Navigation.door(site)
	city.world.workers={"job:1":{"x":door.x,"z":door.z,"team":0,"kind":"orchard"}}
	var nav:=Navigation.new(-30,-30,61,61,func(_x,_z):return true)
	var production:=Production.new()
	production.tick({"ages":[2],"research":[{"known":[]}],"time":0.,"seed":4},city,nav,2.,[],-1.,rate)
	return site.get("timer",0.)

func run()->void:
	var cold:=Weather.sample(1,AT,15120.,"taiga",.24,.66)
	var warm:=Weather.sample(1,AT,6480.,"taiga",.24,.66)
	check(cold.temperature<warm.temperature and cold.cover>0. and warm.cover==0.,"thaw")
	check(Tailor.climate_for("taiga",.24,.66,15120.,cold)=="cold" and Tailor.climate_for("taiga",.24,.66,6480.,warm)!="cold","seasonal outfits")
	var old:=Weather.sample(1,AT,12500.5,"forest",.48,.65)
	var far:=Weather.sample(1,Vector2i(84,23),12500.5,"forest",.48,.65)
	check(old.cloud!=far.cloud,"local fronts")
	check(old==Weather.sample(1,AT,12500.5,"forest",.48,.65),"save or reopen")
	for biome in ["desert","mesa","sea"]:check(annual(biome,.84,.12)==0.,"dry "+biome)
	for biome in ["jungle","taiga","snow_mountain"]:annual(biome,.81 if biome=="jungle" else .23,.84)
	check(annual("forest",.51,.85)>annual("steppe",.51,.3),"wet vs dry region")
	var city:=town()
	var realm:Dictionary=city.economy.realms[0]
	city.economy.buildings[0].waterHeld=.5
	Econ.demographics_turn(city,city.economy,city.economy.buildings,true,0,1.,.47)
	check(is_equal_approx(realm.waterNeed,1.88) and is_equal_approx(realm.resources.water,8.62),"draw held water first")
	realm.resources.water=0.
	Econ.demographics_turn(city,city.economy,city.economy.buildings,true,0,1.,.44)
	check(city.waterFetchV267 and not realm.waterShortage and realm.resources.water<.00001,"draw exact water when dry")
	var base:=orchard(1.)
	check(base>0. and is_equal_approx(orchard(1.08),base*1.08) and is_equal_approx(orchard(.92),base*.92),"orchard work follows local growth")
	TranslationServer.set_locale("et")
	var badge:=Badge.new()
	badge.refresh(cold,10.)
	check(badge.tooltip_text.begins_with("Talv") and "Vett" in badge.tooltip_text,"translated badge")
	badge.free()
	print("LOCAL_WEATHER ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
