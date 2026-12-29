extends RefCounted
## Personal progression for named wanderers only. Never change troop definitions,
## army XP, prices, loyalty, cut eligibility or the simulation's random stream.
## The autonomous campaign settles outcomes; a preview/read never earns anything.
const Issue = preload("res://scripts/wardrobe_issue.gd")
const Army = preload("res://scripts/army_experience.gd")
const Arms = preload("res://scripts/hero_arms.gd")
const Pack = preload("res://scripts/hero_loadout.gd")

const MAX_LEVEL := 10
const MAX_XP := 2700
const MAX_GRADE := 4
const MAX_RATIO := 3.6
const LEVEL_XP := [0,100,250,450,700,1000,1350,1750,2200,2700]
const SLOTS := ["weapon","body","shield","head"]
# A personal equipment grade follows its slot through a refit. Each milestone
# is crossed only once, and their spacing exceeds a single maximum award.
const UPGRADES := [50,180,320,500,700,930,1190,1450,1720,2010,2320,2640]
const REWARDS := {"win":[50,65,80],"quest":[35,45,55]}
# Even the smallest result earns 35 XP, so a lifetime cannot fill 80 keys.
# Do not evict paid outcomes: replaying a very old notification must be safe.
const RECEIPT_LIMIT := 80
const DEFAULT_KIND := "bronze_axeman"
# Hero game ratings, not troop modifiers. Lighter coats trade protection
# for one attack. Only actual, era-approved base patterns have a rating. Dyes,
# engravings, forged shapes, badges and mythic flourishes never enter here.
const BODY := {
	"mil_hide_armor":2, "mil_gambeson":2, "mil_leather_cuirass":2,
	"mil_bronze_cuirass":3, "mil_mail_shirt":4, "mil_mail_hauberk":4,
	"mil_plate_cuirass":4, "mil_team_coat":2, "mil_plate_carrier":3,
}
const HEAD := {
	"stone_fur_hood":1, "bronze_felt_cap":1, "iron_wool_cap":1, "mil_felt_hat":1,
	"mil_kepi":1, "mil_shako":1, "mod_cap":1,
	"mil_bronze_helmet":2, "mil_negau_bronze":2, "mil_iron_riveted_helm":2,
	"mil_mail_coif":2, "mil_spangenhelm":2, "mil_kettle_hat":2, "mil_great_helm":2,
	"mil_morion":2, "mil_combat_helmet":2,
}

static func _integer(value: Variant, low: int, high: int, fallback: int) -> int:
	if not (value is int or value is float) or not is_finite(float(value)):return fallback
	return floori(clampf(float(value),float(low),float(high)))

static func _map(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _person(hero: Dictionary) -> bool:
	if hero.has("armyId") or hero.has("menCount") or hero.has("soldiers") or hero.has("hp"):return false
	var id: Variant=hero.get("id")
	return (id is int or id is float) and is_finite(float(id)) and float(id)>=0. and float(id)==floorf(float(id))

static func xp_for_level(rank: int) -> int:
	return LEVEL_XP[clampi(rank,1,MAX_LEVEL)-1]

static func level_for_xp(xp: int) -> int:
	var rank:=1
	while rank<MAX_LEVEL and xp>=LEVEL_XP[rank]:rank+=1
	return rank

static func _grades(hero: Dictionary) -> Dictionary:
	var raw:=_map(hero.get("gear"))
	var gear:={}
	for slot: String in SLOTS:
		gear[slot]=_integer(raw.get(slot),1,MAX_GRADE,1)
	return gear

## Old saves did not carry XP. Everything here is JSON-native and local to
## the named hero. Neither paths nor loyalty records are recreated.
static func prepare(hero: Dictionary) -> void:
	if not _person(hero):return
	hero.xp=_integer(hero.get("xp"),0,MAX_XP,0)
	hero.level=level_for_xp(hero.xp)
	hero.gear=_grades(hero)
	hero.wins=_integer(hero.get("wins"),0,RECEIPT_LIMIT,0)
	hero.quests=_integer(hero.get("quests"),0,RECEIPT_LIMIT,0)
	var ledger:=_map(hero.get("xpEvents"))
	var paid:={}
	for key: Variant in ledger:
		if paid.size()>=RECEIPT_LIMIT:break
		if key is String and not key.strip_edges().is_empty() and key.length()<=160:
			paid[key.strip_edges()]=true
	hero.xpEvents=paid

static func stats(hero: Dictionary) -> Dictionary:
	var xp:=_integer(hero.get("xp"),0,MAX_XP,0)
	var rank:=level_for_xp(xp)
	var gear:=_grades(hero)
	var kind:=str(hero.get("kind",DEFAULT_KIND))
	var kit:=_map(hero.get("kitPattern"))
	var body:=Issue.body_pattern(kind,kit)
	var head:=Issue.helmet_pattern(kind,kit)
	var coat:=int(BODY.get(body,0))
	var cap:=int(HEAD.get(head,0))
	var attack_gear:=2*int(gear.weapon)+(1 if coat<=2 else 0)
	if hero.has("patternBlade"):attack_gear+=1
	var head_def:=cap+int(gear.head)-1 if cap>0 else 0
	var body_def:=coat+int(gear.body)-1 if coat>0 else 0
	if hero.get("carapaceArmourV1",{}) is Dictionary and int(hero.get("carapaceArmourV1",{}).get("shells",0))==10 and bool(hero.carapaceArmourV1.get("equipped",true)):
		body_def+=1
	var shield_def:=int(gear.shield) if kind in Issue.SHIELD_UNITS else 0
	# Individual equipment and skills matter in the campaign's smaller
	# one-person scale. Never add a second full soldier's attack or HP.
	var field_def:=0
	if Pack.initialized(hero):
		var live:=Pack.Kit.stats(hero.rpg)
		if live.head=="":head_def=0
		if live.body=="":body_def=0
		if not live.shield:shield_def=0
		if live.weapon=="" or (live.ranged and Pack.Kit.ammo(hero.rpg)==0):attack_gear=-3
		else:attack_gear+=clampi(floori((float(live.damage)-18.)/16.),-1,3)
		field_def=int(live.feet!="")+floori(float(live.armor)/16.)
		if float(hero.get("foodV1",1.))<=0.:attack_gear-=1
	var defense_gear:=head_def+body_def+shield_def+field_def
	# Class lean plus the bought weapon and armour tiers (1..10).
	var arms:=Arms.bonus(hero)
	attack_gear+=int(arms.attack)
	defense_gear+=int(arms.defense)
	var attack:=10+(rank-1)+attack_gear
	var defense:=4+(rank-1)+defense_gear
	# HP is for one individual, not a copy of the complete squad's HP pool.
	var health:=18+defense
	var prior:=xp_for_level(rank)
	var next:=xp_for_level(rank+1)
	var next_upgrade:=""
	var upgrade_xp:=0
	for i: int in UPGRADES.size():
		if xp<UPGRADES[i]:
			next_upgrade=SLOTS[i%SLOTS.size()]
			upgrade_xp=UPGRADES[i]
			break
	return {
		"level":rank,"xp":xp,"levelXp":prior,"nextXp":next,"cap":MAX_LEVEL,
		"atCap":rank==MAX_LEVEL,"remaining":next-xp,"gear":gear,
		"wins":_integer(hero.get("wins"),0,RECEIPT_LIMIT,0),
		"quests":_integer(hero.get("quests"),0,RECEIPT_LIMIT,0),
		"gearAttack":attack_gear,"gearDefense":defense_gear,"gearPower":attack_gear+defense_gear,
		"headDefense":head_def,"bodyDefense":body_def,"shieldDefense":shield_def,
		"attack":attack,"defense":defense,"power":attack+defense,"maxHp":health,
		"attackMultiplier":1.+.05*attack,"hpMultiplier":float(health)/18.,
		"nextUpgrade":next_upgrade,"upgradeXp":upgrade_xp,
		"heroClass":Arms.class_of(hero),"weaponTier":Arms.tier(hero,"weapon"),"armourTier":Arms.tier(hero,"armour"),
	}

## Call only after a completed battle win or successful expedition. Pass a
## stable campaign outcome ID (e.g. "battle:14" or "raid:camp-1@350").
## The key is shared by win and quest paths; the same outcome never pays twice.
static func reward(hero: Dictionary,event_id: String,reason: String="win",difficulty: int=1) -> Dictionary:
	var xp:=_integer(hero.get("xp"),0,MAX_XP,0)
	var prior:=level_for_xp(xp)
	var result:={"earned":0,"levelUp":false,"oldLevel":prior,"level":prior,"xp":xp,"upgraded":"","grade":0}
	var key:=event_id.strip_edges()
	if not _person(hero) or xp>=MAX_XP or key.is_empty() or key.length()>160 or not REWARDS.has(reason) or difficulty<1:return result
	var ledger:=_map(hero.get("xpEvents"))
	if ledger.has(key) or ledger.size()>=RECEIPT_LIMIT:return result
	prepare(hero)
	if hero.xpEvents.has(key):return result
	var band:=2 if difficulty>=6 else (1 if difficulty>=4 else 0)
	var earned:=mini(MAX_XP-xp,int(REWARDS[reason][band]))
	hero.xpEvents[key]=true
	hero.xp=xp+earned
	hero.level=level_for_xp(hero.xp)
	if reason=="win":hero.wins=mini(RECEIPT_LIMIT,hero.wins+1)
	else:hero.quests=mini(RECEIPT_LIMIT,hero.quests+1)
	for i: int in UPGRADES.size():
		if xp<UPGRADES[i] and hero.xp>=UPGRADES[i]:
			var slot: String=SLOTS[i%SLOTS.size()]
			if int(hero.gear[slot])<MAX_GRADE:
				hero.gear[slot]+=1
				result.upgraded=slot
				result.grade=hero.gear[slot]
			break
	result.earned=earned
	Pack.earned(hero,earned)
	if key.begins_with("raid:") or key.begins_with("frontier:"):Pack.strike(hero,difficulty)
	result.level=hero.level
	result.levelUp=hero.level>prior
	result.xp=hero.xp
	return result

## Remain a helper, never an answer to a capital assault. The raid system
## still decides whether the hero arrived, and excludes organized attacks.
static func cover_power(hero: Dictionary,aided: bool=false) -> int:
	var power:=int(stats(hero).power)
	return 3+int(aided)+int(power>=29)+int(power>=40)

## Temporary one-person payload only; no allocation in an army or campaign.
static func battle_unit(hero: Dictionary,team: int,kind: String,kit: Dictionary={}) -> Dictionary:
	if not _person(hero) or not Issue.UNITS.data.units.has(kind) or not Army.ECON.data.troops.has(kind):return {}
	var person:=hero.duplicate()
	person.kind=kind
	person.kitPattern=Issue.clean(kind,kit if not kit.is_empty() else _map(hero.get("kitPattern")))
	var profile:=stats(person)
	var current:=float(profile.maxHp)
	if Pack.initialized(hero):
		var maximum:=float(Pack.Kit.stats(hero.rpg).hp)
		current=clampf(float(hero.rpg.hp)/maximum*current,1.,current)
	return {
		"heroId":int(hero.get("id",0)),"heroName":str(hero.get("name","")),"heroLevel":profile.level,
		"heroAttackMultiplier":profile.attackMultiplier,"heroDefense":profile.defense,
		"kind":kind,"team":team,"armyId":-1,"grade":"standard","menCount":1,
		"experienceMultiplier":1.,"hp":current,"maxHp":profile.maxHp,"morale":100.,
		"kitPattern":person.kitPattern,"combatMode":"auto",
	}

## BattleTactics supplies the already-resolved formation stats. Adjust only
## the hero's own output; an escort never multiplies their allies' ratings.
static func battle_stats(base: Dictionary,squad: Dictionary) -> Dictionary:
	if not squad.has("heroId") or not squad.has("heroAttackMultiplier") or int(squad.get("menCount",1))!=1:return base
	var ratio: Variant=squad.heroAttackMultiplier
	if not (ratio is int or ratio is float) or not is_finite(float(ratio)) or float(ratio)<1.:return base
	var result:=base.duplicate()
	var grade:=float(Army.GRADES.get(squad.get("grade","standard"),1.))
	var army_factor:=float(squad.get("experienceMultiplier",1.))
	if not is_finite(army_factor) or army_factor<=0.:army_factor=1.
	# The personal ceiling is 2.4; bought weapon tiers may lift it up to 3.6.
	result.dmg=float(base.get("dmg",0.))*clampf(float(ratio),1.,MAX_RATIO)/(grade*army_factor)
	return result
