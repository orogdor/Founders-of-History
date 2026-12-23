extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Only small, static indexes live here. Owners, buildings and progress always
## come from the same current team state, including after loading an old save.
const DATA:=preload("res://data/research.json")
static var construction:Dictionary={}
static var production:Dictionary={}
static var exchange:Dictionary={}
static var textile:Dictionary={}
static var venues:Dictionary={}

static func _static_init() -> void:
	Aside.breathe()
	for id:String in DATA.data.techs:
		var record:Dictionary=DATA.data.techs[id]
		if record.has("workBonus"):
			for kind:String in record.targets:
				if not production.has(kind):production[kind]={}
				production[kind][id]=record.workBonus
		for kind:String in record.get("buildTargets",[]):
			if not construction.has(kind):construction[kind]={}
			construction[kind][id]=record.buildBonus
		if record.has("exchangeSpace"):exchange[id]=record.exchangeSpace
		if record.has("venue"):venues[record.venue]=id
		if record.has("hideBonus"):
			for kind in ["tailor","tannery"]:textile[kind]={id:record.hideBonus}
		if "weaver" in record.get("targets",[]):
			if not textile.has("weaver"):textile.weaver={}
			textile.weaver[id]=record.workBonus

static func earned(known:Array,bonuses:Dictionary)->float:
	var amount:=0.
	for id:String in bonuses:
		if id in known:amount+=float(bonuses[id])
	return amount

static func building_rate(known:Array,job:Dictionary)->float:
	var kind:String=job.get("type","")
	var factor:=1.+earned(known,construction.get(kind,{}))
	if kind=="house" and "tenement_frames" in known and job.get("houseDesignV354",{}).get("upper") is Dictionary:
		factor+=float(DATA.data.techs.tenement_frames.upperBonus)
	return factor

static func textile_rate(known:Array,kind:String)->float:
	return 1.+earned(known,textile.get(kind,{}))

static func storage(known:Array)->float:
	return earned(known,exchange)
