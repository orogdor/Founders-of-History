extends RefCounted
## A raid on a player's town that meets soldiers is fought as a real battle.
## It runs beside ordinary town life; watching or commanding it is optional.
const State=preload("res://scripts/battle_state.gd")
const Encounter=preload("res://scripts/battle_encounter.gd")
const Resolution=preload("res://scripts/battle_resolution.gd")
const Raids=preload("res://scripts/world_raids.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Heroes=preload("res://scripts/hero_campaign.gd")
## Bandits have no realm, so their number lies beyond every player's.
const TEAM:=90
const SQUAD:=24
const LONGEST:=300.
# Robbers are worse fed and armoured than trained soldiers.
const HARDINESS:=.75
const BANDS:=[["axeman","slinger"],["axeman","slinger","spearman"],["spearman","axeman","javelinman"],["spearman","archer","axeman"]]

static func bandits(age:int,men:int)->Array:
	var kinds:Array=BANDS[clampi(age,0,BANDS.size()-1)]
	var units:Array=[]
	var left:=maxi(6,men)
	while left>0:
		var kind:String=kinds[units.size()%kinds.size()]
		var count:=mini(SQUAD,left)
		var hp:=float(Economy.DATA.data.troops[kind].hp)*HARDINESS
		units.append({"team":TEAM,"armyId":0,"kind":kind,"grade":"standard","hp":hp,"maxHp":hp,"menCount":count,"morale":85.})
		left-=count
	return units

static func create(state:Dictionary,cells:Array,factory:Callable,raid:Dictionary,town:Dictionary,site:Dictionary,guard:Dictionary)->Variant:
	if state.get("battle")!=null or state.get("winner")!=null:return null
	var present:Array=[]
	for army:Dictionary in state.armies:
		if int(army.team)==int(town.team) and army.get("embarked")==null and Raids.distance(site,army)<=1 and Encounter.army_has_units(state,army):present.append(army)
	if present.is_empty():return null
	# Walls, towers and the watch hold off part of the band before the clash.
	var strength:=maxi(1,int(guard.pressure)-int(guard.get("support",0)))
	var band:=bandits(int(raid.get("age",0)),strength*Raids.MEN_PER_POINT)
	var enemy:=0
	for unit:Dictionary in band:enemy+=int(unit.menCount)
	var cell:Dictionary=cells[int(site.r)*CampaignGrid.COLS+int(site.c)]
	var battle:=State.create(cell,state.units,state)
	# Only as many squads turn out as the band calls for. The rest of a large
	# army keeps its posts.
	var called:Array=[]
	var men:=0
	for squad:Dictionary in battle.squads:
		var unit:Dictionary=state.units[int(squad.source)]
		if int(unit.team)!=int(town.team) or unit.get("garrison")!=null or unit.kind in ["scout","transport","warship"]:continue
		if not present.any(func(army):return int(army.get("id",0))==int(unit.get("armyId",0))):continue
		if men>=enemy*1.5+SQUAD:break
		called.append(squad)
		men+=State.living(unit)
	if called.is_empty():return null
	battle.squads=called
	Heroes.add_squads(state,battle,present,battle.cell,func(u:Dictionary,source:int)->Dictionary:
		var hero_squad:Dictionary=State.create(battle.cell,[u]).squads[0]
		hero_squad.source=source
		return hero_squad)
	var raiders:Array=State.create(cell,band).squads
	for i in raiders.size():raiders[i].source=-1000-i
	battle.squads.append_array(raiders)
	Encounter.Tactics.deploy(battle)
	battle.attackerTeam=TEAM
	battle.raid={"raid":raid,"town":town.id,"guard":guard}
	return battle if Encounter.take_field(battle,factory) else null

# The raid is over as soon as one side runs, nobody waits for the last man
# to leave the field. A band that has not won by the end gives up.
static func expire(battle:Dictionary,team:int)->void:
	if battle.get("result")!=null:return
	var standing:={}
	for squad:Dictionary in battle.squads:
		if Resolution.live(squad) and not squad.get("routing",false):standing[int(squad.team)]=true
	var winner:int=team
	if standing.has(TEAM):
		if not standing.has(team):winner=TEAM
		elif float(battle.get("elapsed",0))<LONGEST:return
	battle.winnerTeam=winner
	battle.result="victory" if winner==0 else "defeat"

static func outcome(state:Dictionary,battle:Dictionary)->Array:
	if not battle.has("raid") or battle.raid.get("settled",false):return []
	battle.raid.settled=true
	for town:Dictionary in state.cities:
		if int(town.id)!=int(battle.raid.town):continue
		var guard:Dictionary=battle.raid.guard
		guard.full=battle.get("winnerTeam")!=null and int(battle.winnerTeam)==int(town.team)
		return Raids.settle(state,battle.raid.raid,town,Raids.raid_site(town,battle.raid.raid),guard)
	return []
