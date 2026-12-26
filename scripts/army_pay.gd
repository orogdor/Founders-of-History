extends RefCounted
## Soldiers are paid in gold from the Bronze Age on. An unpaid army first grumbles,
## then men go home one by one; hired companies wait for nobody.
const Aside=preload("res://scripts/aside.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const PAY:=[0.,.25,.4,.6,.8,1.1,1.5]
const GRADE:={"mobilized":.6,"standard":1.,"elite":1.6}
const MERCENARY:=2.5
const ARCH:=.8
const PATIENCE:=8.
const MERCENARY_PATIENCE:=2.
const EVERY:=60.
const FREE:=["scout","militia","stone_guard","transport","warship"]

static func wage(unit:Dictionary)->float:
	if float(unit.get("hp",0))<=0. or unit.kind in FREE:return 0.
	var age:=clampi(int(Economy.DATA.data.troops.get(unit.kind,{}).get("age",0)),0,PAY.size()-1)
	return float(PAY[age])*float(GRADE.get(unit.get("grade","standard"),1.))*(MERCENARY if unit.get("mercenary",false) else 1.)

static func towns(state:Dictionary,team:int)->Array:
	return state.get("cities",[]).filter(func(c):return int(c.team)==team and c.get("districtOf")==null)

static func honoured(own:Array)->bool:
	for town:Dictionary in own:
		for b:Dictionary in town.economy.buildings:
			if b.type=="triumphal_arch" and b.get("ready",false) and float(b.get("hp",0))>0.:return true
	return false

## Gold a realm owes its army each minute.
static func bill(state:Dictionary,team:int)->float:
	Aside.breathe()
	var sum:=0.
	for unit:Dictionary in state.get("units",[]):
		if int(unit.team)==team:sum+=wage(unit)
	if sum<=0.:return 0.
	return sum*(ARCH if honoured(towns(state,team)) else 1.)

static func record(state:Dictionary,team:int)->Dictionary:
	if not state.has("armyPayV1"):state.armyPayV1={}
	var key:=str(team)
	if not state.armyPayV1.has(key):state.armyPayV1[key]={"unpaid":0.,"due":0.,"paid":0.}
	return state.armyPayV1[key]

static func unpaid(state:Dictionary,team:int)->float:
	return float(state.get("armyPayV1",{}).get(str(team),{}).get("unpaid",0.))

## The richest towns pay first, so that one poor garrison town does not starve the army.
static func collect(own:Array,team:int,amount:float)->float:
	var left:=amount
	var rich:=own.duplicate()
	rich.sort_custom(func(a,b):return float(a.economy.realms[team].resources.get("gold",0))>float(b.economy.realms[team].resources.get("gold",0)))
	for town:Dictionary in rich:
		if left<=.00001:break
		var stock:Dictionary=town.economy.realms[team].resources
		var part:=minf(left,maxf(0.,float(stock.get("gold",0))))
		stock.gold=float(stock.get("gold",0))-part
		left-=part
	return amount-left

static func tick(state:Dictionary,dt:float)->Array:
	Aside.breathe()
	state.armyPayClock=float(state.get("armyPayClock",0))+dt
	if state.armyPayClock<EVERY or state.get("battle")!=null:return []
	state.armyPayClock=fmod(float(state.armyPayClock),EVERY)
	var news:=[]
	for team:int in state.get("ages",[]).size():
		var own:=towns(state,team)
		var due:=bill(state,team)
		if own.is_empty() or due<=0.:
			state.get("armyPayV1",{}).erase(str(team))
			continue
		var book:=record(state,team)
		book.due=due
		book.paid=collect(own,team,due)
		if float(book.paid)>=due*.999:
			book.unpaid=maxf(0.,float(book.unpaid)-2.)
			continue
		var before:=float(book.unpaid)
		book.unpaid=before+1.-float(book.paid)/due
		var capital:Dictionary=own[0]
		if team==0 and before<1. and float(book.unpaid)>=1.:
			news.append({"warn":true,"text":TranslationServer.translate("The army is short of pay: it costs %.1f gold a minute. Unpaid soldiers go home after %d minutes.")%[due,int(PATIENCE)],"city":int(capital.id),"notice_id":"pay:%d"%floori(float(state.time)/600.),"notice_kind":"army_pay"})
		var gone:=desert(state,team,float(book.unpaid),own)
		if gone.is_empty():continue
		if team==0:
			var text:String=TranslationServer.translate("A hired company left because it was not paid.") if gone.get("mercenary",false) else TranslationServer.translate("Unpaid soldiers went home: %s.")%TranslationServer.translate(str(Economy.DATA.data.troops[gone.kind].name))
			news.append({"warn":true,"text":text,"city":int(capital.id),"notice_id":"deserted:%d"%floori(float(state.time)),"notice_kind":"army_pay"})
	return news

static func desert(state:Dictionary,team:int,waited:float,own:Array)->Dictionary:
	var gone:={}
	for hired:bool in [true,false]:
		if waited<(MERCENARY_PATIENCE if hired else PATIENCE):continue
		# After the patience runs out one unit leaves every second minute.
		if not hired and int(floorf(waited))%2!=0:continue
		for unit:Dictionary in state.units:
			if int(unit.team)==team and wage(unit)>0. and bool(unit.get("mercenary",false))==hired and unit.get("garrison")==null:gone=unit
		if not gone.is_empty():break
	if gone.is_empty():return {}
	# Other records point at units by their place in the list, so the entry stays.
	gone.hp=0.;gone.deserted=true
	if not gone.get("mercenary",false):
		var home:Dictionary=own[0]
		for town:Dictionary in own:
			if int(town.id)==int(gone.get("cityId",-1)):home=town
		home.economy.realms[team].pop=float(home.economy.realms[team].pop)+1.
	for army:Dictionary in state.armies:
		if int(army.team)==team and int(army.get("id",0))==int(gone.get("armyId",-1)):
			preload("res://scripts/army_experience.gd").sync_army_stats(state,army)
	return gone
