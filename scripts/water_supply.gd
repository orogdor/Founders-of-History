extends RefCounted
## How many people the wells of a town can serve, and what happens when they are
## too few for long. A family always finds a bucket somewhere, but fetching it takes
## hours of the day: first a warning, then discontent, slower growth and departures.
const Aside=preload("res://scripts/aside.gd")
const Shifts=preload("res://scripts/resident_shifts.gd")
const WELL:=30.
const FOUNTAIN:=70.
const SHORE:=30.
const SPRING:=22.
# Minutes of short supply at which each stage begins.
const STAGES:=[4.,9.,16.,26.]
const MOST:=34.
const DISCONTENT:=[0.,0.,12.,18.,26.]
const GROWTH:=[1.,1.,1.,.45,.2]
const LEAVE_EVERY:=5

static func serving(b:Dictionary)->bool:
	return b.get("ready",false) and not b.get("disabled",false) and not b.get("virtual",false) and float(b.get("hp",0))>0.

static func served(buildings:Array,near_water:bool)->float:
	var people:=SHORE if near_water else SPRING
	for b:Dictionary in buildings:
		if not serving(b):continue
		if b.type=="well":people+=WELL
		elif b.type=="great_fountain":people+=FOUNTAIN
	return people

## Called once a minute after the households have eaten and drunk. A quiet night neither
## worsens nor cures anything.
static func review(city:Dictionary,realm:Dictionary,buildings:Array,near_water:bool,now:float)->void:
	Aside.breathe()
	var people:=served(buildings,near_water)
	city.waterServed=people
	if now>=0. and fposmod(now,Shifts.DAY)>=Shifts.CLOSE-Shifts.MORNING:return
	var strain:=float(city.get("waterStrain",0.))
	var pop:=float(realm.get("pop",0))
	if realm.get("waterShortage",false):strain+=2.
	elif city.get("waterFetchV267",false) and pop>people:strain+=2. if pop>people*1.6 else 1.
	else:strain-=2.
	city.waterStrain=clampf(strain,0.,MOST)

static func stage(city:Dictionary)->int:
	var strain:=float(city.get("waterStrain",0.))
	var level:=0
	for limit:float in STAGES:
		if strain>=limit:level+=1
	return level

static func discontent(city:Dictionary)->float:
	return DISCONTENT[stage(city)]

static func growth(city:Dictionary)->float:
	return GROWTH[stage(city)]

## True when somebody packs up this minute because water has been short for too long.
static func leaves(city:Dictionary)->bool:
	if stage(city)<4:
		city.erase("waterLeaving")
		return false
	city.waterLeaving=int(city.get("waterLeaving",0))+1
	if int(city.waterLeaving)<LEAVE_EVERY:return false
	city.waterLeaving=0
	return true

static func wells_wanted(city:Dictionary)->int:
	var pop:=float(city.economy.realms[int(city.team)].get("pop",0))
	return maxi(1,ceili((pop-float(city.get("waterServed",0)))/WELL))

static func message(city:Dictionary)->String:
	var level:=stage(city)
	if level<=0:return ""
	var facts:=TranslationServer.translate("Wells serve %d of %d residents.")%[mini(int(city.get("waterServed",0)),int(city.economy.realms[int(city.team)].pop)),int(city.economy.realms[int(city.team)].pop)]
	var effect:String=[
		TranslationServer.translate("Families spend hours fetching water."),
		TranslationServer.translate("People are tired of queueing for water and happiness is falling."),
		TranslationServer.translate("Newcomers stay away because of the water shortage."),
		TranslationServer.translate("Families are leaving because of the water shortage.")][level-1]
	return facts+" "+effect+" "+TranslationServer.translate("Wells needed: %d.")%wells_wanted(city)
