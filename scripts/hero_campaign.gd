extends RefCounted
## A named person is not a permanent world army unit. Only the already
## authorized accompanying hero gets a temporary one-person battle squad.
const RPG=preload("res://scripts/hero_progression.gd")
const HeroLife=preload("res://scripts/hero_life.gd")
const Wardrobe=preload("res://scripts/hero_wardrobe.gd")
const Issue=preload("res://scripts/wardrobe_issue.gd")
const Arms=preload("res://scripts/hero_arms.gd")
const Pack=preload("res://scripts/hero_loadout.gd")
const ArmyExperience=preload("res://scripts/army_experience.gd")

static func roster(state: Dictionary) -> Array:
	return state.get("roamingHeroesV1",{}).get("heroes",[])

static func hero_for(state: Dictionary,id: int) -> Dictionary:
	for h: Dictionary in roster(state):
		if int(h.get("id",-1))==id:return h
	return {}

static func town_for(state: Dictionary,id: int) -> Dictionary:
	for city: Dictionary in state.get("cities",[]):
		if int(city.get("id",-1))==id:return city
	return {}

static func army_for(state: Dictionary,id: int) -> Dictionary:
	for army: Dictionary in state.get("armies",[]):
		if int(army.get("id",-1))==id and int(army.get("team",-1))==0:return army
	return {}

static func army_ready(state: Dictionary,army: Dictionary) -> bool:
	if int(army.get("id",-1))<0 or army.get("embarked")!=null:return false
	for u: Dictionary in state.get("units",[]):
		if int(u.get("team",-1))==0 and int(u.get("armyId",-2))==int(army.id) and float(u.get("hp",0.))>0. and not ArmyExperience.is_garrisoned(u):return true
	return false

static func available(state: Dictionary,hero: Dictionary,town: Dictionary) -> bool:
	if town.is_empty() or int(town.get("team",-1))!=0:return false
	if int(hero.get("home",-1))==int(town.id):return true
	return int(hero.get("loyalty",{}).get(str(town.id),{}).get("rank",0))>0

static func age_for(state: Dictionary,hero: Dictionary) -> int:
	if hero.has("age"):return clampi(int(hero.age),0,6)
	var town:=town_for(state,int(hero.get("home",-1)))
	var team:=int(town.get("team",0))
	var ages: Array=state.get("ages",[])
	return clampi(int(ages[team]),0,6) if team>=0 and team<ages.size() else 0

static func look(state: Dictionary,hero: Dictionary) -> Dictionary:
	var age:=age_for(state,hero)
	# Class soldier of the era, dressed by armour tier (tier 1 = plain issue).
	var outfit:=Arms.outfit(age,hero)
	if Pack.initialized(hero):
		var active:=Pack.Kit.stats(hero.rpg)
		outfit.weapon=active.weapon
		if not active.ranged and Arms.class_of(hero)=="bow":
			outfit.kind=Arms.kind_for("blade",age)
		# Preserve commissioned cuts, shell plates and personal decoration.
		# Ordinary replacement clothing uses the actual acquired pieces.
		if not hero.has("authoredKit") and not hero.has("armourWeightV1"):
			var carried:Dictionary=outfit.kit.duplicate(true)
			for slot:String in ["body","head"]:
				if active[slot]!="":carried[slot]=active[slot]
				else:carried.erase(slot)
			outfit.kit=Issue.clean(str(outfit.kind),carried)
	if int(hero.get("carapaceArmourV1",{}).get("shells",0))==10 and bool(hero.carapaceArmourV1.get("equipped",true)) and age in [1,2]:
		var kit: Dictionary=outfit.kit.duplicate(true)
		# Use an age-legal form with overlapping shell-coloured plates.
		if age==1:
			kit.body="mil_bronze_cuirass"
			kit.armour_forge={"chest_style":"banded","edge":"ochre","shoulder_l":"round","shoulder_r":"round"}
		else:
			kit.body="mil_mail_shirt"
			kit.armour_forge={"chest_style":"lamellar","edge":"ochre","shoulder_l":"round","shoulder_r":"round"}
		kit.color="ochre"
		outfit.kit=Issue.clean(str(outfit.kind),kit)
	return outfit

static func ensure(state: Dictionary,hero: Dictionary) -> Dictionary:
	hero.age=age_for(state,hero)
	hero.classV1=Arms.class_of(hero)
	RPG.prepare(hero)
	Pack.ensure(hero)
	var outfit:=look(state,hero)
	hero.kind=outfit.kind
	hero.kitPattern=outfit.kit
	return outfit

static func recover(state: Dictionary,hero: Dictionary) -> bool:
	if float(hero.get("recoverUntil",0.))>float(state.get("time",0.)):
		return true
	if hero.has("recoverUntil") and Pack.initialized(hero):
		hero.rpg.hp=Pack.Kit.stats(hero.rpg).hp
	hero.erase("recoverUntil")
	return false

static func in_battle(state: Dictionary,hero: Dictionary) -> bool:
	var fighting: Variant=state.get("battle")
	return fighting is Dictionary and not fighting.get("applied",false) and fighting.get("squads",[]).any(func(s):return int(s.get("heroId",-1))==int(hero.id))

static func allowed_to_attach(state: Dictionary,hero: Dictionary,army: Dictionary) -> bool:
	if hero.is_empty() or hero.has("passage") or not army_ready(state,army) or state.get("battle")!=null:return false
	if hero.get("phase","roam")!="roam" or int(hero.get("party",-1))>=0:return false
	if float(hero.get("recoverUntil",0.))>float(state.get("time",0.)):return false
	if int(hero.c)!=int(army.c) or int(hero.r)!=int(army.r):return false
	for town: Dictionary in state.get("cities",[]):
		if available(state,hero,town):return true
	return false

static func attach(state: Dictionary,hero: Dictionary,army_id: int) -> bool:
	var army:=army_for(state,army_id)
	if not allowed_to_attach(state,hero,army):return false
	hero.party=army_id
	hero.path=[]
	hero.progress=0.
	ensure(state,hero)
	return true

static func release(state: Dictionary,hero: Dictionary) -> bool:
	if hero.is_empty() or int(hero.get("party",-1))<0 or in_battle(state,hero):return false
	# Disbanding on deck would strand the hero on a sea tile.
	if hero.has("aboardShip") or army_for(state,int(hero.party)).get("embarked")!=null:return false
	hero.erase("party")
	hero.ready=float(state.get("time",0.))+4.
	hero.path=[]
	hero.progress=0.
	return true

static func follow(state: Dictionary,hero: Dictionary) -> bool:
	if int(hero.get("party",-1))<0:return false
	var army:=army_for(state,int(hero.party))
	if army.get("embarked")!=null or hero.has("aboardShip"):
		# A missing fleet becomes a rescue. Either way skip land jobs this tick.
		preload("res://scripts/naval_rules.gd").validate_passenger(state,army,hero)
		return true
	if army.is_empty() or (not army_ready(state,army) and not in_battle(state,hero)):
		release(state,hero)
		return false
	hero.c=int(army.c)
	hero.r=int(army.r)
	hero.path=[]
	hero.progress=0.
	return true

static func expedition_unit(state: Dictionary,hero: Dictionary,army: Dictionary) -> Dictionary:
	if Pack.initialized(hero):Pack.choose(hero.rpg)
	var outfit:=ensure(state,hero)
	var u:=RPG.battle_unit(hero,int(army.team),outfit.kind,outfit.kit)
	if u.is_empty():return {}
	u.armyId=int(army.id)
	u.heroName=str(hero.get("name","Hero"))
	u.kitIssue=outfit.issue
	u.grade="standard"
	u.combatMode="auto"
	u.heroWeapon=str(outfit.get("weapon",""))
	u.heroWeaponTier=int(outfit.get("weaponTier",1))
	return u

static func add_squads(state: Dictionary,battle: Dictionary,present: Array,cell: Dictionary,squad_builder: Callable) -> bool:
	if roster(state).is_empty():return false
	var added:=false
	for h: Dictionary in roster(state):
		if float(h.get("recoverUntil",0.))>float(state.get("time",0.)) or int(h.get("party",-1))<0:continue
		for army: Dictionary in present:
			if army.get("embarked")!=null or int(army.team)!=0 or int(h.party)!=int(army.id):continue
			if int(army.c)!=int(cell.c) or int(army.r)!=int(cell.r):continue
			var u:=expedition_unit(state,h,army)
			if u.is_empty():continue
			u.source=-100-int(h.id)
			var squad: Dictionary=squad_builder.call(u,int(u.source))
			# One additional fighter, not a second copy of the army.
			battle.squads.append(squad)
			added=true
			break
	return added

static func identify_battle(state: Dictionary,battle: Dictionary) -> void:
	var seq:=int(state.get("heroBattleSerialV1",0))+1
	state.heroBattleSerialV1=seq
	battle.heroBattleSerialV1=seq

static func settle_battle(state: Dictionary,battle: Dictionary) -> Array:
	var changed: Array=[]
	if battle.get("result")==null or not battle.has("heroBattleSerialV1") or battle.get("heroRewardsAppliedV1",false):return changed
	battle.heroRewardsAppliedV1=true
	var serial:=int(battle.heroBattleSerialV1)
	for squad: Dictionary in battle.get("squads",[]):
		if not squad.has("heroId") or squad.get("reserve",false) or not squad.has("men"):continue
		var hero:=hero_for(state,int(squad.heroId))
		if hero.is_empty():continue
		Pack.battle_result(hero,squad)
		if float(squad.get("hp",0.))<=0.:
			hero.recoverUntil=float(state.get("time",0.))+180.
			hero.woundsV1=int(hero.get("woundsV1",0))+1
			hero.erase("party")
			hero.ready=float(hero.recoverUntil)
			changed.append({"name":squad.heroName,"injured":true})
			continue
		if battle.get("winnerTeam")!=squad.team or squad.get("retreated",false):continue
		var enrolled_enemy:=0
		for other: Dictionary in battle.squads:
			if other.team!=squad.team and not other.get("civilian",false) and not other.get("reserve",false):
				enrolled_enemy+=int(other.get("startMen",other.get("menCount",other.get("men",[]).size())))
		var grade:=2 if enrolled_enemy<14 else (4 if enrolled_enemy<55 else 7)
		var gain:=RPG.reward(hero,"battle:"+str(serial),"win",grade)
		if int(gain.get("earned",0))>0:
			HeroLife.deed(hero,2)
			gain.name=str(squad.heroName)
			changed.append(gain)
	return changed

static func can_refit(state: Dictionary,hero: Dictionary,city: Dictionary) -> bool:
	return not hero.has("passage") and not hero.has("aboardShip") and available(state,hero,city) and int(hero.c)==int(city.c) and int(hero.r)==int(city.r) and not in_battle(state,hero)

static func refit_offer(state: Dictionary,hero: Dictionary,town: Dictionary) -> Dictionary:
	if not can_refit(state,hero,town):return {}
	var ages: Array=state.get("ages",[])
	if ages.is_empty():return {}
	var latest:=clampi(int(ages[0]),0,6)
	if latest<=age_for(state,hero):return {}
	var names: Array[String]=["raw_hide","bronze","iron","steel","steel","iron","weapons"]
	var good: String=names[latest]
	var paid:=3.
	var stock: Dictionary=town.economy.realms[0].resources
	return {"age":latest,"material":good,"amount":paid,"ready":int(RPG.stats(hero).level)>=2 and float(stock.get(good,0.))>=paid}

static func refit_for_age(state: Dictionary,hero: Dictionary,town: Dictionary) -> bool:
	var offer:=refit_offer(state,hero,town)
	if not offer.get("ready",false):return false
	var stock: Dictionary=town.economy.realms[0].resources
	stock[offer.material]=float(stock.get(offer.material,0.))-float(offer.amount)
	var earlier: Dictionary=hero.get("oldHeroKits",{})
	if hero.has("authoredKit"):earlier[str(age_for(state,hero))]=hero.authoredKit
	hero.oldHeroKits=earlier
	hero.erase("authoredKit")
	if Pack.initialized(hero):Pack.refit(hero,int(offer.age))
	hero.age=int(offer.age)
	ensure(state,hero)
	return true

## A new personal style keeps the hero's armour tier; only added pieces are paid for.
static func restyle(state: Dictionary,hero: Dictionary,city: Dictionary,style: String) -> bool:
	return change_look(state,hero,city,"style",style)

## Light or heavy armour; the town supplies any heavier pieces.
static func reweigh(state: Dictionary,hero: Dictionary,city: Dictionary,weight: String) -> bool:
	return weight in Arms.WEIGHTS and change_look(state,hero,city,"armourWeightV1",weight)

static func change_look(state: Dictionary,hero: Dictionary,city: Dictionary,field: String,value: String) -> bool:
	if not can_refit(state,hero,city):return false
	var previous:=look(state,hero)
	var trial:=hero.duplicate(true)
	trial[field]=value
	trial.erase("authoredKit")
	var fresh:=look(state,trial)
	var raw_cost:=Issue.pattern_cost(fresh.kind,fresh.kit)
	var old_cost:=Issue.pattern_cost(previous.kind,previous.kit)
	var cost: Dictionary={}
	for key: String in raw_cost:
		var more:=maxf(0.,float(raw_cost[key])-float(old_cost.get(key,0.)))
		if more>0.:cost[key]=more
	var stock: Dictionary=city.economy.realms[0].resources
	for key: String in cost:
		if float(stock.get(key,0.))<float(cost[key]):return false
	for key: String in cost:stock[key]=float(stock[key])-float(cost[key])
	hero[field]=value
	hero.erase("authoredKit")
	ensure(state,hero)
	return true

static func fit(state: Dictionary,hero: Dictionary,city: Dictionary,kit: Dictionary) -> bool:
	if not can_refit(state,hero,city):return false
	var previous:=look(state,hero)
	var sane:=Issue.clean(previous.kind,kit)
	var raw_cost:=Issue.pattern_cost(previous.kind,sane)
	var cost: Dictionary={}
	var old_cost: Dictionary=Issue.pattern_cost(previous.kind,previous.kit)
	for key: String in raw_cost:
		var more:=maxf(0.,float(raw_cost[key])-float(old_cost.get(key,0.)))
		if more>0.:cost[key]=more
	var stock: Dictionary=city.economy.realms[0].resources
	for key: String in cost:
		if float(stock.get(key,0.))<float(cost[key]):return false
	for key: String in cost:stock[key]=float(stock[key])-float(cost[key])
	hero.authoredKit=sane
	ensure(state,hero)
	return true
