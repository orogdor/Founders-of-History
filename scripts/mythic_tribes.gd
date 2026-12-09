extends RefCounted

const District=preload("res://scripts/district_context.gd")
const NATURE_SAMPLE:=30.0
const NATURE_RADIUS:=3.5
const ALERT_RADIUS:=2.5
const CRAFT_NAMES:={"carpentry":"Puusepatöö","metalwork":"Metallitöö","orc_tools":"Orkide tööriistad"}

static func nature_limit(site: Dictionary) -> float:
	return [8.0,12.0,16.0][posmod(int(site.id),3)]

static func nature_level(site: Dictionary,team: int) -> float:
	return float(site.get("naturePressure",{}).get(str(team),0.))

static func range_for(site: Dictionary,team: int,radius: float) -> float:
	if site.kind=="orc" and nature_level(site,team)>=nature_limit(site):return maxf(radius,ALERT_RADIUS)
	return radius

# Inspect actual depletion, not the mere existence of a hunting or logging hut.
# Snapshot only nearby materialised tiles, and don't charge for cuts predating the first sample.
static func sample_nature(state: Dictionary,site: Dictionary,now: float) -> Array:
	if now<float(site.get("natureSampleAt",0)):return []
	site.natureSampleAt=now+NATURE_SAMPLE
	var old: Dictionary=site.get("natureSnapshot",{})
	var pressure: Dictionary=site.get("naturePressure",{})
	var current:={}
	var damage:={}
	for city: Dictionary in state.get("cities",[]):
		var team:=str(int(city.team))
		for area: Dictionary in District.contexts(city):
			if Vector2(float(area.c)-float(site.c),float(area.r)-float(site.r)).length()>NATURE_RADIUS:continue
			var resources: Array=area.get("world",{}).get("resources",[])
			if resources.is_empty():continue
			var crews:={}
			for building: Dictionary in area.get("economy",{}).get("buildings",[]):
				if not building.get("ready",false) or float(building.get("hp",0))<=0. or building.get("disabled",false) or building.get("virtual",false) or float(building.get("assigned",0))<=0.:continue
				if building.type=="lumber":crews.tree=true
				if building.type=="hunter":crews.game=true
			var amounts:={"tree":0.,"game":0.}
			for resource: Dictionary in resources:
				var kind:=str(resource.get("kind",""))
				if amounts.has(kind) and not resource.get("removed",false):amounts[kind]+=maxf(0.,float(resource.get("amount",0)))
			for kind: String in amounts:
				var key:="%s:%d:%d:%s"%[team,int(area.c),int(area.r),kind]
				var amount:float=amounts[kind]
				var working:bool=crews.has(kind)
				var previous: Dictionary=old.get(key,{})
				if not previous.is_empty() and (working or previous.get("working",false)):
					var loss:=maxf(0.,float(previous.amount)-amount)
					damage[team]=float(damage.get(team,0))+loss*(1. if kind=="game" else .5)
				current[key]={"amount":amount,"working":working}
	var alerted:=[]
	for team: String in damage:
		if damage[team]<=0.:continue
		var level:=float(pressure.get(team,0))
		pressure[team]=minf(nature_limit(site)*2.,level+float(damage[team]))
		if level<nature_limit(site) and float(pressure[team])>=nature_limit(site):alerted.append(int(team))
	for team: String in pressure.keys():
		if float(damage.get(team,0))>0.:continue
		var next:=maxf(0.,float(pressure[team])-1.)
		if next==0.:pressure.erase(team)
		else:pressure[team]=next
	site.natureSnapshot=current;site.naturePressure=pressure
	return alerted

static func craft_status(site: Dictionary) -> String:
	var titles:=PackedStringArray()
	for key: String in site.get("crafts",[]):
		if CRAFT_NAMES.has(key):titles.append(CRAFT_NAMES[key])
	return ", ".join(titles)

static func craft_for_storage(context:Dictionary,cargo:Dictionary,site:Dictionary)->String:
	var known: Array=site.get("crafts",[])
	for b:Dictionary in context.get("economy",{}).get("buildings",[]):
		if not b.get("ready",false) or float(b.get("hp",0))<=0 or b.get("disabled",false) or b.get("virtual",false):continue
		if b.type in ["smith","smelter","bronze_foundry"] and (float(cargo.get("iron",0))>0. or float(cargo.get("bronze",0))>0.) and not "metalwork" in known:return "metalwork"
		if b.type in ["saw","cartwright"] and float(cargo.get("wood",0))>0. and not "carpentry" in known:return "carpentry"
	return ""

# Adapt only after a living thief actually comes home. These are bounded perks,
# not kingdom-wide technology or resources created at the moment of theft.
static func adapt(site:Dictionary,key:String)->bool:
	if not CRAFT_NAMES.has(key):return false
	var known:Array=site.get("crafts",[])
	if key in known:return false
	known.append(key);site.crafts=known
	if key=="metalwork":
		for member:Dictionary in site.members:
			member.maxHp=float(member.maxHp)+10.
			if float(member.hp)>0.:member.hp=float(member.hp)+10.
	elif key=="orc_tools":
		for member:Dictionary in site.members:member.damage=float(member.damage)+1.
	return true

# Both settled camps and nomads gather off-camera. Reserves and exchanges are
# local to the camp and stay in the same save as its injuries and patrols.
static func sustain_orcs(site: Dictionary,forest: bool,now: float,watered:=true) -> void:
	var stores: Dictionary=site.get("campStores",{"food":4.,"wood":4.})
	var strain:=0.
	for value: Variant in site.get("naturePressure",{}).values():strain=maxf(strain,float(value))
	var gathered:=1. if not watered or strain>=nature_limit(site) else 3. if forest else 2.
	stores.food=clampf(float(stores.food)+gathered-1.,0.,24.)
	stores.wood=minf(24.,float(stores.wood)+(3. if forest else 1.))
	if watered and float(site.get("combatUntil",0))<=now and float(stores.food)>=2.:
		for member: Dictionary in site.members:
			if float(member.hp)<=0. or float(member.hp)>=float(member.maxHp):continue
			member.hp=minf(float(member.maxHp),float(member.hp)+8.)
			stores.food-=2.
			break
	site.campStores=stores

static func barter_orcs(a:Dictionary,b:Dictionary,now:float)->bool:
	if now<float(a.get("barterUntil",0)) or now<float(b.get("barterUntil",0)):return false
	var left:Dictionary=a.get("campStores",{})
	var right:Dictionary=b.get("campStores",{})
	if left.is_empty() or right.is_empty():return false
	for food_supplier: Dictionary in [left,right]:
		var wood_supplier:=right if is_same(food_supplier,left) else left
		if float(food_supplier.food)-float(wood_supplier.food)<6. or float(wood_supplier.wood)-float(food_supplier.wood)<6.:continue
		food_supplier.food-=3.;wood_supplier.food+=3.
		wood_supplier.wood-=3.;food_supplier.wood+=3.
		a.barterUntil=now+120.;b.barterUntil=now+120.
		a.lastBarterClan=b.id;b.lastBarterClan=a.id
		return true
	return false
