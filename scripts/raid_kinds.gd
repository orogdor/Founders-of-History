extends RefCounted
## Bandits do not always come for the same thing. A band may drive off cattle, strike in
## the dark, demand silver for leaving, or plunder. What they carry away goes to their
## camp, and an army that takes the camp brings it back.
const Aside=preload("res://scripts/aside.gd")
const Shifts=preload("res://scripts/resident_shifts.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
const KINDS:={
	"plunder":{"name":"Bandits","force":1.,"pace":1.},
	"cattle":{"name":"Cattle thieves","force":.6,"pace":.75},
	"night":{"name":"Night raiders","force":.75,"pace":1.},
	"ransom":{"name":"Extortionists","force":1.2,"pace":1.6}}
const HERD:=8
const CAMP_PEACE:=2700.
const BOLD_MOST:=4
const PLAIN:=2

static func kind(raid:Dictionary)->String:
	return str(raid.get("kind","plunder"))

static func at_night(moment:float)->bool:
	return fposmod(moment,Shifts.DAY)>=Shifts.CLOSE-Shifts.MORNING

static func pasture(town:Dictionary)->Dictionary:
	for ctx:Dictionary in preload("res://scripts/district_context.gd").contexts(town):
		for b:Dictionary in ctx.economy.buildings:
			if b.type=="pasture" and b.get("ready",false) and not b.get("virtual",false) and float(b.get("hp",0))>0. and int(b.get("mythicHerd",HERD))>0:return b
	return {}

## Which kind of band sets out. The same kind never comes to a town twice in a row.
static func choose(state:Dictionary,camp:Dictionary,town:Dictionary,eta:float)->String:
	Aside.breathe()
	# The first bands are plain robbers: a young town learns the ordinary danger first.
	if int(town.get("raidsSeen",0))<PLAIN:return "plunder"
	var age:=int(state.ages[int(town.team)])
	var options:=["plunder"]
	if at_night(float(state.time)+eta):options.append_array(["night","night"])
	if not pasture(town).is_empty():options.append("cattle")
	if int(town.team)==0 and age>=1 and float(town.economy.realms[0].resources.get("gold",0))>=60.:options.append("ransom")
	var fresh:=options.filter(func(k):return k!=str(town.get("lastRaidKind","")))
	if fresh.is_empty():fresh=options
	var draw:=Discoveries.text_hash("%s:%d:kind"%[str(camp.id),floori(float(state.time)/60.)])
	return fresh[mini(fresh.size()-1,floori(draw*fresh.size()))]

## Turns the ordinary band into one of its kind.
static func shape(state:Dictionary,raid:Dictionary,camp:Dictionary,town:Dictionary,chosen:String)->void:
	raid.kind=chosen
	town.lastRaidKind=chosen
	town.raidsSeen=int(town.get("raidsSeen",0))+1
	var facts:Dictionary=KINDS[chosen]
	var bold:=1.+.12*int(camp.get("boldness",0))
	raid.pressure=maxi(3,roundi(float(raid.pressure)*float(facts.force)*bold))
	raid.men=raid.pressure
	raid.eta=roundi(float(raid.eta)*float(facts.pace))
	if chosen=="ransom":
		var gold:=float(town.economy.realms[int(town.team)].resources.get("gold",0))
		raid.ransom=roundi(clampf(maxf(float(raid.pressure)*4.,gold*.15),20.,maxf(20.,minf(gold*.35,900.))))

static func alert(raid:Dictionary,label:String,men:int)->String:
	match kind(raid):
		"cattle":return TranslationServer.translate("%d cattle thieves are heading for the herds of %s. Arriving in ~%d s. A manned tower or soldiers will turn them back.")%[men,label,int(raid.eta)]
		"night":return TranslationServer.translate("%d raiders will strike %s in the dark. Arriving in ~%d s. The town watch is only half as strong at night.")%[men,label,int(raid.eta)]
		"ransom":return TranslationServer.translate("%d bandits demand %d gold from %s. Pay, or fight them in ~%d s.")%[men,int(raid.ransom),label,int(raid.eta)]
	return TranslationServer.translate("%d bandits approaching: %s. Arriving in ~%d s.")%[men,label,int(raid.eta)]

static func find(state:Dictionary,id:String)->Dictionary:
	for raid:Dictionary in state.get("raidsV276",[]):
		if str(raid.id)==id:return raid
	return {}

static func camp_of(state:Dictionary,raid:Dictionary)->Dictionary:
	for site:Dictionary in state.get("landmarks",[]):
		if str(site.id)==str(raid.get("from","")):return site
	return {}

## A paid band goes home, but it learns that asking works.
static func pay(state:Dictionary,id:String)->Dictionary:
	var raid:=find(state,id)
	if raid.is_empty() or not raid.has("ransom"):return {"error":TranslationServer.translate("The bandits are no longer waiting for an answer.")}
	for town:Dictionary in state.cities:
		if int(town.id)!=int(raid.to):continue
		var stock:Dictionary=town.economy.realms[int(town.team)].resources
		if float(stock.get("gold",0))<float(raid.ransom):return {"error":TranslationServer.translate("The town needs %d gold.")%int(raid.ransom)}
		stock.gold=float(stock.gold)-float(raid.ransom)
		state.raidsV276.erase(raid)
		town.raidRecoveryUntil=float(state.time)+900.
		var camp:=camp_of(state,raid)
		if not camp.is_empty():
			store(camp,{"gold":float(raid.ransom)})
			camp.boldness=mini(BOLD_MOST,int(camp.get("boldness",0))+1)
			camp.raidClockV276=-600.
		return {"paid":int(raid.ransom)}
	return {"error":TranslationServer.translate("The bandits are no longer waiting for an answer.")}

static func store(camp:Dictionary,goods:Dictionary)->void:
	if camp.is_empty():return
	if not camp.has("booty"):camp.booty={}
	for key:String in goods:camp.booty[key]=float(camp.booty.get(key,0))+float(goods[key])

## Drives off up to three animals and the meat of the day. Returns the words for the notice.
static func drive_off(town:Dictionary,camp:Dictionary,share:float)->PackedStringArray:
	var words:=PackedStringArray()
	var yard:=pasture(town)
	if not yard.is_empty():
		var herd:=int(yard.get("mythicHerd",HERD))
		var lost:=mini(herd,maxi(1,roundi(12.*share)))
		yard.mythicHerd=herd-lost
		words.append(TranslationServer.translate("%d animals")%lost)
	var stock:Dictionary=town.economy.realms[int(town.team)].resources
	var taken:={}
	for key:String in ["meat","cheese","raw_hide"]:
		var amount:=floori(float(stock.get(key,0))*share*1.5)
		if amount<=0:continue
		stock[key]=float(stock[key])-amount;taken[key]=amount
		words.append("%d %s"%[amount,TranslationServer.translate(str(Economy.DATA.data.resource_names.get(key,key)))])
	store(camp,taken)
	return words

# ------------------------------------------------------------------ the camp
static func garrison(state:Dictionary,camp:Dictionary)->int:
	var age:=0
	var near:=1<<30
	for town:Dictionary in state.cities:
		var d:=absi(int(town.c)-int(camp.c))+absi(int(town.r)-int(camp.r))
		if town.get("districtOf")==null and d<near:near=d;age=int(state.ages[int(town.team)])
	var hours:=clampf(float(state.time)/3600.,0.,3.)
	return 3+age*2+roundi(hours*2.)+int(camp.get("boldness",0))

static func alive(site:Dictionary)->bool:
	return Discoveries.village_type(site)=="raiders" and not site.get("destroyedV276",false) and site.get("raiderV280",true)!=false

## A player's army standing in a camp, ready to attack it.
static func attackers(state:Dictionary)->Dictionary:
	Aside.breathe()
	for site:Dictionary in state.get("landmarks",[]):
		if not alive(site) or float(site.get("campRestUntil",0))>float(state.time):continue
		for army:Dictionary in state.get("armies",[]):
			if int(army.team)!=0 or int(army.c)!=int(site.c) or int(army.r)!=int(site.r) or not army.get("path",[]).is_empty() or army.get("embarked")!=null:continue
			if state.units.any(func(u):return int(u.team)==0 and float(u.get("hp",0))>0. and u.kind not in ["scout","transport","warship"] and u.get("garrison")==null and int(u.get("armyId",-1))==int(army.get("id",0))):
				return {"camp":site,"army":army}
	return {}

static func settle_camp(state:Dictionary,camp:Dictionary,won:bool)->Array:
	Aside.breathe()
	var home:Dictionary={};var near:=1<<30
	for town:Dictionary in state.cities:
		if int(town.team)!=0 or town.get("districtOf")!=null:continue
		var d:=absi(int(town.c)-int(camp.c))+absi(int(town.r)-int(camp.r))
		if d<near:near=d;home=town
	if home.is_empty():return []
	var notice:={"city":int(home.id),"notice_id":"camp:%s:%d"%[str(camp.id),floori(float(state.time))],"notice_kind":"raid_result","c":int(camp.c),"r":int(camp.r)}
	if not won:
		# The army falls back and the camp gets time to lick its wounds.
		camp.campRestUntil=float(state.time)+300.
		notice.text=TranslationServer.translate("The attack on the bandit camp failed.")
		notice.warn=true
		return [notice]
	camp.destroyedV276=true
	camp.campReturnsAt=float(state.time)+CAMP_PEACE
	camp.boldness=0
	for raid:Dictionary in state.get("raidsV276",[]).duplicate():
		if str(raid.from)==str(camp.id):state.raidsV276.erase(raid)
	var goods:Dictionary=camp.get("booty",{})
	goods.gold=float(goods.get("gold",0))+20.+15.*int(state.ages[0])
	camp.erase("booty")
	var stock:Dictionary=home.economy.realms[0].resources
	var words:=PackedStringArray()
	for key:String in goods:
		var amount:=float(goods[key])
		if key!="gold":amount=minf(amount,maxf(0.,Economy.storage_limit(home.economy.buildings,key)-float(stock.get(key,0))))
		if amount<1.:continue
		stock[key]=float(stock.get(key,0))+floorf(amount)
		words.append("%d %s"%[floori(amount),TranslationServer.translate(str(Economy.DATA.data.resource_names.get(key,key)))])
	notice.text=TranslationServer.translate("The bandit camp is burned down. Its raids stop for %d minutes. Brought back to %s: %s.")%[int(CAMP_PEACE/60.),str(home.name),", ".join(words)]
	return [notice]

## Outlaws gather in the old place again after a while.
static func return_camps(state:Dictionary)->Array:
	var news:=[]
	for site:Dictionary in state.get("landmarks",[]):
		if not site.has("campReturnsAt") or float(site.campReturnsAt)>float(state.time):continue
		site.erase("campReturnsAt")
		site.destroyedV276=false
		site.raidClockV276=0.
		var home:Dictionary={}
		for town:Dictionary in state.cities:
			if int(town.team)==0 and town.get("districtOf")==null and absi(int(town.c)-int(site.c))+absi(int(town.r)-int(site.r))<=40:home=town;break
		if not home.is_empty():news.append({"warn":true,"text":TranslationServer.translate("Bandits have gathered in their old camp again."),"city":int(home.id),"notice_id":"camp-back:%s:%d"%[str(site.id),floori(float(state.time))],"notice_kind":"raid","c":int(site.c),"r":int(site.r)})
	return news
