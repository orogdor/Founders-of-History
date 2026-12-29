extends RefCounted
## Personal kit for autonomous travellers. The campaign owns the purse and
## goods on hero.rpg. questGold is the legacy ledger view of that purse.
## A roster entry never gets the playable character's starting gift bundle.
const Kit=preload("res://scripts/player_kit.gd")
const Items=preload("res://scripts/player_items.gd")
const Arms=preload("res://scripts/hero_arms.gd")
const Priorities:={
	"warden":["might","guard","survival","might","vigor","might","survival","agility"],
	"ranger":["marksman","agility","survival","marksman","might","survival","vigor","guard"],
	"traveller":["survival","might","guard","might","survival","agility","vigor","marksman"],
}

static func issued_weapon(hero:Dictionary,age:int)->String:
	var style:=Arms.class_of(hero)
	if style=="bow" or age>=5:return Items.RANGED[age]
	var id:=Arms.weapon_id(style,age,Arms.tier(hero,"weapon"))
	if not Kit.item(id).is_empty():return id
	if style=="axe":return "axe_bearded" if age>=2 else "axe_bronze" if age==1 else "axe_stone"
	if style=="spear":return "spear_iron" if age>=2 else "spear_bronze" if age==1 else "spear_flint"
	if style=="mace":return "warhammer" if age>=3 else "mace_bronze" if age>=1 else "club_wood"
	return Items.MELEE[age]

static func issue(hero:Dictionary,age:int)->Array:
	var worn:=[issued_weapon(hero,age),Items.HEAD[age],Items.BODY[age]]
	if age<Items.SHIELD.size() and Kit.item(worn[0]).ammo=="":worn.append(Items.SHIELD[age])
	return worn

static func initialized(hero:Dictionary)->bool:
	return hero.get("rpg") is Dictionary and hero.rpg.get("kitVersion")==Kit.KIT_VERSION and hero.rpg.get("bag") is Array and hero.rpg.get("gear") is Dictionary and hero.rpg.get("skills") is Dictionary

static func ensure(hero:Dictionary)->void:
	var fresh:=not hero.has("rpg")
	var age:=clampi(int(hero.get("age",1)),0,6)
	var p:Dictionary=hero.rpg if hero.get("rpg") is Dictionary else {}
	if fresh:
		p.gold=int(hero.get("questGold",0))
		p.xp=int(hero.get("xp",0))
	# Even an exhausted/empty save is never reissued a bag.
	if not p.get("bag") is Array:p.bag=[]
	if p.get("calling","") not in Kit.CALLINGS:
		var style:=Arms.class_of(hero)
		p.calling="ranger" if style=="bow" or age>=5 else "traveller" if style in ["axe","spear"] else "warden"
	p.age=age
	Kit.ensure(p,age)
	hero.rpg=p
	if fresh:
		# Convert existing class issue once. No starter gold, spare armour,
		# medicines or raw materials. Bread already lives in foodV1.
		for id:String in issue(hero,age):
			if Kit.add(p,id):p.gear[Kit.item(id).slot]=p.bag.back().uid
		var ammo:=str(Kit.equipped(p,"weapon").get("ammo",""))
		if ammo!="":Kit.add(p,ammo,8)
		if int(hero.get("wearV1",0))>=3:
			var blade:=Kit.stack(p,int(p.gear.weapon))
			if not blade.is_empty():blade.wear=45
	spend(p)
	hero.questGold=int(p.gold)
	refresh(p)

static func spend(p:Dictionary)->void:
	var choices:Array=Priorities[p.calling]
	while int(p.points)>0:
		var spent:=int(p.level)+1-int(p.points)
		var before:=int(p.points)
		for i:int in choices.size():
			var skill:String=choices[(spent+i)%choices.size()]
			if int(p.skills[skill])>=Kit.MAX_SKILL:continue
			Kit.spend(p,skill)
			break
		if before==int(p.points):break

static func pay(hero:Dictionary,coins:int)->void:
	if coins<=0:return
	if initialized(hero):
		Kit.reward(hero.rpg,0,coins)
		hero.questGold=int(hero.rpg.gold)
	else:hero.questGold=int(hero.get("questGold",0))+coins

static func earned(hero:Dictionary,xp:int)->void:
	if not initialized(hero):return
	Kit.reward(hero.rpg,xp,0)
	spend(hero.rpg)

## The refit order replaces existing worn pieces in place, preserving condition.
## Neither an age change nor simply walking into town restocks a quiver.
static func refit(hero:Dictionary,age:int)->void:
	var p:Dictionary=hero.rpg
	p.age=age
	for id:String in issue(hero,age):
		var s:=Kit.stack(p,int(p.gear[Kit.item(id).slot]))
		if s.is_empty() or Kit.item(s.id).age>=Kit.item(id).age:continue
		if Kit.weight(p)-float(Kit.item(s.id).weight)+float(Kit.item(id).weight)<=float(Kit.stats(p).capacity):
			s.id=id
	refresh(p)

static func refresh(p:Dictionary)->void:
	var stats:=Kit.stats(p)
	p.look=str([stats.weapon,stats.body,stats.head,stats.shieldId,stats.feet])
	p.needsRepair=p.bag.any(func(s):return int(s.wear)<=69)

static func good_weapon(p:Dictionary,s:Dictionary)->bool:
	if s.is_empty() or s.wear<=0:return false
	var d:=Kit.item(s.id)
	if d.slot!="weapon" or d.age>int(p.age):return false
	return d.ammo=="" or Kit.count(p,d.ammo)>0

static func value(p:Dictionary,d:Dictionary)->float:
	if d.slot=="weapon":
		var preferred:bool=d.ammo!="" and (p.calling=="ranger" or int(p.age)>=5)
		return float(d.damage)+(12. if preferred else 0.)+minf(4.,float(d.range)*.08)
	return float(d.get("armor",0))+float(d.get("speed",0))*5.+float(d.get("melee",0))

## Choose from real surviving stacks. A bow with no ammunition is never
## treated as an unlimited weapon. Stowing it also restores the shield.
static func choose(p:Dictionary)->void:
	var best:={}
	var scores:={}
	for s:Dictionary in p.bag:
		var d:=Kit.item(s.id)
		if d.slot=="" or d.age>int(p.age) or int(s.wear)<=0:continue
		if d.slot=="weapon" and not good_weapon(p,s):continue
		var score:=value(p,d)-(.8 if int(s.wear)<15 else 0.)
		if float(scores.get(d.slot,-INF))>=score:continue
		scores[d.slot]=score
		best[d.slot]=int(s.uid)
	for slot:String in Kit.SLOTS:
		var uid:=int(best.get(slot,0))
		if uid==int(p.gear[slot]):continue
		if uid==0:p.gear[slot]=0
		else:Kit.use(p,uid)
	refresh(p)

static func use_supply(p:Dictionary,id:String)->bool:
	for s:Dictionary in p.bag:
		if s.id!=id:continue
		var before:=Kit.count(p,id)
		Kit.use(p,int(s.uid))
		return Kit.count(p,id)<before
	return false

static func mend_wounds(p:Dictionary)->void:
	if p.hp<=0:return
	var missing:=float(Kit.stats(p).hp)-float(p.hp)
	if missing>=50. and use_supply(p,"salve"):return
	if missing>=24.:use_supply(p,"bandage")

## One resolved encounter spends one shot/strike, with extra wear in
## protracted fighting. Called on actual strikes or settled outcomes only.
static func strike(hero:Dictionary,power:int=1)->int:
	if not initialized(hero):return 0
	var p:Dictionary=hero.rpg
	if not good_weapon(p,Kit.stack(p,int(p.gear.weapon))):choose(p)
	var stats:=Kit.stats(p)
	if stats.ranged and not Kit.fire(p):return 0
	var wear:=clampi(power,1,6)
	for i in wear:
		Kit.wear(p,"weapon")
		if i%2==0:Kit.wear(p,"body")
		if stats.shield:Kit.wear(p,"shield")
	Kit.wear(p,"head")
	p.stamina=maxf(0.,float(p.stamina)-int(stats.cost))
	if int(p.gear.weapon)==0 or (stats.ranged and Kit.ammo(p)==0):choose(p)
	else:refresh(p)
	return int(stats.damage)

static func injured(hero:Dictionary)->void:
	if not initialized(hero):return
	var p:Dictionary=hero.rpg
	p.hp=maxf(1.,float(p.hp)*.4)
	mend_wounds(p)

static func battle_result(hero:Dictionary,squad:Dictionary)->void:
	if not initialized(hero):return
	var p:Dictionary=hero.rpg
	if float(squad.get("hp",0.))<=0.:
		injured(hero)
	else:
		var ratio:=clampf(float(squad.hp)/maxf(1.,float(squad.get("maxHp",squad.hp))),0.,1.)
		p.hp=maxf(1.,minf(float(p.hp),float(Kit.stats(p).hp)*ratio))
		mend_wounds(p)
	strike(hero,4)
