extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const DAY:=1440.
const MORNING:=480.
const NOON:=720.
const AFTERNOON:=780.
const CLOSE:=1020.
# Convert the old 24-hour average recipe throughput to eight actual working
# hours. Walking, carrying and harvesting finite resources retain their limits.
const RECIPE_RATE:=DAY/(NOON-MORNING+CLOSE-AFTERNOON)

static func offset(kind:String,id:int)->float:
	match kind:
		"bakery","fisher":return -120.
		"inn":return 240.
		# Continuous plants and transport keep a second crew on duty
		# from 16 to 1. Both shifts still work eight hours per day.
		"steelworks","powerplant","refinery","railstation","airfield":return 480. if id%2==1 else 0.
		"watchtower","stonetower","gatehouse","keep":return 720. if id%2==0 else 0.
	return 0.

# Productive minutes since midnight, including previous whole days. Taking
# the difference integrates lunch, night and the midnight wrap for any tick.
static func cumulative(t:float)->float:
	var clock:=fposmod(t,DAY)
	return floor(t/DAY)*(NOON-MORNING+CLOSE-AFTERNOON)+clampf(clock-MORNING,0.,NOON-MORNING)+clampf(clock-AFTERNOON,0.,CLOSE-AFTERNOON)

static func available(roster:Dictionary,kind:String,now:float,dt:float)->float:
	Aside.breathe()
	if not roster.has("workPhases"):return dt
	var phases:Array=roster.workPhases.get(kind,[])
	if phases.is_empty():
		# Fractional assignments may be smaller than one visible job slot.
		var t:=now+MORNING-offset(kind,0)
		return clampf(cumulative(t)-cumulative(t-dt),0.,dt)
	var active:=0.
	for phase in phases:
		var t:=now+MORNING-float(phase)
		active+=cumulative(t)-cumulative(t-dt)
	return clampf(active/phases.size(),0.,dt)

static func construction_time(city:Dictionary,now:float,dt:float)->float:
	var seconds:=available(city.get("residentLife",{}),"builder",now,dt)
	for worker:Dictionary in city.get("builderAgents",[]):
		worker.offDuty=seconds<=0.
		if seconds<=0.:worker.moving=false;worker.working=false
	return seconds
