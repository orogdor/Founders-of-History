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

## An army that stands in a bandit camp fights its garrison on the same field rules.
static func assault(state:Dictionary,cells:Array,factory:Callable)->Variant:
	if state.get("battle")!=null or state.get("winner")!=null:return null
	var kinds:=preload("res://scripts/raid_kinds.gd")
	var found:Dictionary=kinds.attackers(state)
	if found.is_empty():return null
	var camp:Dictionary=found.camp
	var strength:int=kinds.garrison(state,camp)
	var age:=int(state.ages[0])
	return create(state,cells,factory,{"id":"camp","camp":camp.id,"age":age},{"id":-1,"team":0},{"c":camp.c,"r":camp.r},{"pressure":strength,"support":0,"full":false})

## In the atlas an explicit attack on an orc camp mobilises only its
## present defenders. Their map health represents a band, as for army units.
const FolkCombat=preload("res://scripts/folk_combat.gd")
static func orc_bands(state:Dictionary,site:Dictionary)->Array:
	var bands:Array=[]
	var away:={}
	for sortie:Dictionary in state.mythicWorld.raids:
		if int(sortie.site)==int(site.id):away[int(sortie.get("member",0))]=true
	for i in site.members.size():
		var member:Dictionary=site.members[i]
		if away.has(i) or float(member.hp)<=0.:continue
		var band:=FolkCombat.band("orc",int(site.age),TEAM,i,FolkCombat.Contact.band_size("orc"),member.role=="stone_thrower")
		band.hp=band.maxHp*clampf(float(member.hp)/maxf(1.,float(member.maxHp)),0.,1.)
		bands.append(band)
	return bands

static func settle_orcs(state:Dictionary,battle:Dictionary)->void:
	for site:Dictionary in state.mythicWorld.sites:
		if int(site.id)!=int(battle.raid.raid.orcSite):continue
		for squad:Dictionary in battle.squads:
			if squad.get("mythicKind")!="orc" or int(squad.team)!=TEAM or squad.get("reserve",false):continue
			var index:=int(squad.armyId)
			if index<0 or index>=site.members.size():continue
			var member:Dictionary=site.members[index]
			member.hp=minf(member.hp,float(member.maxHp)*float(squad.hp)/maxf(1.,float(squad.maxHp)))
		site.cleared=not site.members.any(func(m):return float(m.hp)>0.)
		site.phase="defeated" if site.cleared else "idle"
		site.cooldown=6.
		site.erase("warnedArmy")
		site.erase("warningUntil")
		return

static func create(state:Dictionary,cells:Array,factory:Callable,raid:Dictionary,town:Dictionary,site:Dictionary,guard:Dictionary)->Variant:
	if state.get("battle")!=null or state.get("winner")!=null:return null
	var present:Array=[]
	for army:Dictionary in state.armies:
		if int(army.team)!=int(town.team) or army.get("embarked")!=null:continue
		if raid.has("orcSite"):
			# Match the diagonal adjacency allowed by MythicRules.nearby_party.
			if army.get("hiddenInBandV274",false):continue
			if Vector2(site.c,site.r).distance_to(Vector2(army.c,army.r))>1.5:continue
		elif Raids.distance(site,army)>1:continue
		if Encounter.army_has_units(state,army):present.append(army)
	if present.is_empty():return null
	# Walls, towers and the watch hold off part of the band before the clash.
	var strength:=maxi(1,int(guard.pressure)-int(guard.get("support",0)))
	var band:=orc_bands(state,site) if raid.has("orcSite") else bandits(int(raid.get("age",0)),strength*Raids.MEN_PER_POINT)
	if band.is_empty():return null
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
	var raid:Dictionary=battle.get("raid",{}).get("raid",{})
	for squad:Dictionary in battle.squads:
		if Resolution.live(squad) and not squad.get("routing",false):standing[int(squad.team)]=true
	var winner:int=team
	if standing.has(TEAM):
		if not standing.has(team):winner=TEAM
		elif float(battle.get("elapsed",0))<LONGEST:return
		# A camp that still stands at the end has held.
		elif raid.has("camp") or raid.has("orcSite"):winner=TEAM
	battle.winnerTeam=winner
	battle.result="victory" if winner==0 else "defeat"

static func outcome(state:Dictionary,battle:Dictionary)->Array:
	if not battle.has("raid") or battle.raid.get("settled",false):return []
	battle.raid.settled=true
	if battle.raid.raid.has("orcSite"):
		settle_orcs(state,battle)
		return []
	if battle.raid.raid.has("camp"):
		var won:bool=battle.get("winnerTeam")!=null and int(battle.winnerTeam)==0
		for camp:Dictionary in state.get("landmarks",[]):
			if str(camp.id)==str(battle.raid.raid.camp):return preload("res://scripts/raid_kinds.gd").settle_camp(state,camp,won)
		return []
	for town:Dictionary in state.cities:
		if int(town.id)!=int(battle.raid.town):continue
		var guard:Dictionary=battle.raid.guard
		guard.full=battle.get("winnerTeam")!=null and int(battle.winnerTeam)==int(town.team)
		return Raids.settle(state,battle.raid.raid,town,Raids.raid_site(town,battle.raid.raid),guard)
	return []
