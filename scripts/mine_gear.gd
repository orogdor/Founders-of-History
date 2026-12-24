extends RefCounted
## Equipment a town can add to a mine, a quarry or a clay pit. Each part quickens the
## work and stands visibly at the foot of the hill (mine_works.gd). Numbers are provisional.
const Aside=preload("res://scripts/aside.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const TYPES:=["quarry","mine","coppermine","tinmine","claypit","gem_mine"]
const PARTS:={
	"props":{"age":1,"bonus":.12,"cost":{"wood":26.,"plank":6.}},
	"hoist":{"age":1,"bonus":.15,"cost":{"wood":22.,"plank":10.,"stone":6.}},
	"track":{"age":2,"bonus":.15,"cost":{"wood":28.,"plank":18.}},
	"drain":{"age":2,"tech":"drainage_adits","bonus":.12,"cost":{"plank":20.,"stone":24.}}}
const NAMES:={
	"props":["Pit timbering","Scaffolding","Pit walls"],
	"hoist":["Shaft and windlass","Quarry crane","Clay hoist"],
	"track":["Cart track","Stone wagons","Barrow way"],
	"drain":["Drainage","Drainage ditch","Water channel"]}

static func title(type:String,part:String)->String:
	return NAMES[part][1 if type=="quarry" else 2 if type=="claypit" else 0]

static func bonus(b:Dictionary)->float:
	var sum:=1.
	for part:String in b.get("mineGear",{}):
		if PARTS.has(part):sum+=float(PARTS[part].bonus)
	return sum

static func working(b:Dictionary)->bool:
	return b.get("ready",false) and float(b.get("hp",0))>0. and not b.get("virtual",false) and not b.get("disabled",false)

## The age and the knowledge for a part are there and the mine does not have it yet.
static func open(b:Dictionary,part:String,age:int,known:Array)->bool:
	if not PARTS.has(part) or b.get("type","") not in TYPES or b.get("mineGear",{}).has(part):return false
	return age>=int(PARTS[part].age) and (not PARTS[part].has("tech") or PARTS[part].tech in known)

static func can_fit(city:Dictionary,b:Dictionary,part:String,age:int,known:Array)->bool:
	if not open(b,part,age,known) or not working(b):return false
	return Economy.can_afford(city.economy.realms[city.team].resources,PARTS[part].cost)

static func fit(city:Dictionary,b:Dictionary,part:String,age:int,known:Array)->bool:
	Aside.breathe()
	if not can_fit(city,b,part,age,known):return false
	Economy.spend_resources(city.economy.realms[city.team].resources,PARTS[part].cost)
	if not b.has("mineGear"):b.mineGear={}
	b.mineGear[part]=true
	return true

## Other towns equip their mines from what they can spare, one part at a time.
static func consider(state:Dictionary,city:Dictionary,contexts:Array)->bool:
	Aside.breathe()
	var now:=float(state.time)
	if int(city.team)==0 or now<float(city.get("mineGearAfter",0.)):return false
	city.mineGearAfter=now+150.
	var stock:Dictionary=city.economy.realms[city.team].resources
	if city.economy.realms[city.team].get("foodShortage",false):return false
	var age:=int(state.ages[city.team]);var known:Array=state.research[city.team].known
	for ctx:Dictionary in contexts:
		for b:Dictionary in ctx.economy.buildings:
			if b.get("type","") not in TYPES or not working(b) or float(b.get("assigned",0))<=0.:continue
			for part:String in PARTS:
				if not open(b,part,age,known):continue
				var spare:=true
				for good:String in PARTS[part].cost:
					if float(stock.get(good,0))<float(PARTS[part].cost[good])*2.5+20.:spare=false
				if spare:return fit(city,b,part,age,known)
	return false
