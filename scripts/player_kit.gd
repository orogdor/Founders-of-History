extends RefCounted
## Personal RPG state. Inventory stacks own the items. Equipped slots refer
## to stable stack IDs, never array indices or a second copy of the object.
## Both a player character and an independent hero can carry this data.
const Items = preload("res://scripts/player_items.gd")
const SLOTS := ["weapon","shield","head","body","feet","charm"]
const CALLINGS := ["warden","ranger","traveller"]
const SKILLS := ["might","agility","vigor","guard","survival","marksman"]
const SLOT_NAMES := {"weapon":"Weapon", "shield":"Shield", "head":"Head", "body":"Body", "feet":"Feet", "charm":"Charm"}
const TALENTS := {
	"might":["Might","+2 melee damage · +3 kg capacity"],
	"agility":["Agility","+3% speed · −1 stamina per attack"],
	"vigor":["Vigor","+10 max health · +5 max stamina"],
	"guard":["Guard","+1 armour · +2% block"],
	"survival":["Survival","+20% healing and ration effect"],
	"marksman":["Marksmanship","+3 ranged damage · −4% shot delay"],
}
const MAX_LEVEL := 20
const MAX_XP := 5320
const MAX_SKILL := 5
const MAX_STACKS := 36
const MAX_CHEST := 48
const MAX_GOLD := 99_999_999
const MAX_UID := 2_000_000_000
const CAPACITY := 32.0
const KIT_VERSION := 1

static func _t(key:String) -> String:
	return TranslationServer.translate(key,"player_hero")

static func item(id:String) -> Dictionary:
	return Items.catalog.get(id,{})

static func title(id:String) -> String:
	return _t(item(id).get("name","Empty"))

static func slot_title(slot:String) -> String:
	return _t(SLOT_NAMES.get(slot,"Pack"))

static func skill_title(id:String) -> String:
	return _t(TALENTS[id][0]) if TALENTS.has(id) else ""

static func skill_desc(id:String) -> String:
	return _t(TALENTS[id][1]) if TALENTS.has(id) else ""

static func label(s:Dictionary) -> String:
	var name := title(s.get("id",""))
	return "%s ×%d" % [name,s.count] if int(s.get("count",0))>1 else name

static func _int_field(v:Variant, lo:int, hi:int, fallback:=0) -> int:
	if not (v is int or v is float) or not is_finite(float(v)):
		return fallback
	return floori(clampf(float(v),float(lo),float(hi)))

static func _vital(v:Variant, hi:float) -> float:
	if not (v is int or v is float) or not is_finite(float(v)):
		return hi
	return clampf(float(v),0.,hi)

static func xp_for_level(rank:int) -> int:
	var n := clampi(rank,1,MAX_LEVEL)-1
	return n*(90+10*n)

static func next_xp(p:Dictionary) -> int:
	return xp_for_level(int(p.level)+1)

static func _level(xp:int) -> int:
	var n := 1
	while n<MAX_LEVEL and xp>=xp_for_level(n+1):
		n+=1
	return n

static func ensure(p:Dictionary, age:int) -> void:
	var fresh := not p.has("kitVersion") and not p.has("bag")
	p.kitVersion = KIT_VERSION
	p.xp = _int_field(p.get("xp"),0,MAX_XP)
	p.level = _level(p.xp)
	p.gold = _int_field(p.get("gold"),0,MAX_GOLD,18 if fresh else 0)
	# A sworn calling grants two allocated ranks in addition to level-ups.
	p.points = int(p.level)-1+(2 if p.get("calling","") in CALLINGS else 0)
	var trained:Dictionary = p.skills if p.get("skills") is Dictionary else {}
	p.skills = {}
	for id:String in SKILLS:
		var gained := _int_field(trained.get(id),0,mini(MAX_SKILL,p.points))
		p.skills[id] = gained
		p.points -= gained
	var rows:Array = p.bag if p.get("bag") is Array else []
	var selected:Dictionary = p.gear if p.get("gear") is Dictionary else {}
	p.bag = []
	p.gear = {}
	for slot:String in SLOTS:
		p.gear[slot] = 0
	p.nextItem = _int_field(p.get("nextItem"),1,MAX_UID,1)
	var old_chest:Dictionary = p.stash if p.get("stash") is Dictionary else {}
	p.stash = {"gold":_int_field(old_chest.get("gold"),0,MAX_GOLD),"bag":[]}
	var used := {}
	_restore_rows(p,rows,selected,used,false)
	if old_chest.get("bag") is Array:
		_restore_rows(p,old_chest.bag,{},used,true)
	if fresh:
		_starting_gear(p,clampi(age,0,6))
	var current := stats(p)
	p.hp = _vital(p.get("hp"),current.hp)
	p.stamina = _vital(p.get("stamina"),current.stamina)

static func _restore_rows(p:Dictionary, rows:Array, selected:Dictionary, used:Dictionary, stored:bool) -> void:
	var dest:Array = chest(p) if stored else p.bag
	var limit := MAX_CHEST if stored else MAX_STACKS
	var keepsakes := {}
	var ordinary := 0
	for row:Variant in rows:
		if not row is Dictionary or not row.get("id") is String: continue
		var d := item(row.id)
		if d.is_empty(): continue
		var uid := _int_field(row.get("uid"),0,MAX_UID)
		var total := _int_field(row.get("count",1),0,d.stack)
		if uid<=0 or used.has(uid) or total<=0: continue
		if d.keepsake:
			if stored or keepsakes.has(d.id): continue
			keepsakes[d.id] = true
		elif ordinary>=limit:
			continue
		else:
			ordinary+=1
		var durability := _int_field(row.get("wear"),0,100,100) if _degrades(d) else 100
		used[uid] = true
		dest.append({"id":d.id,"uid":uid,"count":total,"wear":durability})
		p.nextItem = maxi(p.nextItem,uid+1)
		if d.slot!="" and durability>0 and _int_field(selected.get(d.slot),0,MAX_UID)==uid:
			p.gear[d.slot] = uid

static func _starting_gear(p:Dictionary, age:int) -> void:
	# A player joining an established world starts at the current era.
	# Advancing the era later unlocks stock without refilling the pack.
	var ranged:String = Items.RANGED[age]
	var worn := [Items.MELEE[age],Items.HEAD[age],Items.BODY[age]]
	if age<Items.SHIELD.size():
		worn.append(Items.SHIELD[age])
	for id:String in worn:
		_new_stack(p,id,1)
		p.gear[item(id).slot] = p.bag.back().uid
	_new_stack(p,ranged,1)
	if age>=5: p.gear.weapon = p.bag.back().uid
	_new_stack(p,item(ranged).ammo,20)
	for id:String in ["bandage","ration","herb","cloth","wood","flint"]:
		_new_stack(p,id,2)

static func _new_stack(p:Dictionary, id:String, amount:int) -> void:
	var uid:int = p.nextItem
	if uid>MAX_UID: uid=1
	while not stack(p,uid).is_empty() or not chest_stack(p,uid).is_empty():
		uid=1 if uid==MAX_UID else uid+1
	p.bag.append({"id":id,"count":amount,"wear":100,"uid":uid})
	p.nextItem = uid+1

static func stack(p:Dictionary, uid:int) -> Dictionary:
	return _lookup(p.bag,uid)

static func _lookup(rows:Array, uid:int) -> Dictionary:
	if uid>0:
		for s:Dictionary in rows:
			if int(s.uid)==uid:
				return s
	return {}

static func is_equipped(p:Dictionary, uid:int) -> bool:
	return uid>0 and p.gear.find_key(uid)!=null

static func _degrades(d:Dictionary) -> bool:
	return d.kind=="weapon" or d.kind=="armor"

static func _capacity(p:Dictionary) -> float:
	return CAPACITY+3.*int(p.skills.might)

static func weight(p:Dictionary) -> float:
	var carried := 0.
	for s:Dictionary in p.bag:
		carried+=float(item(s.id).weight)*int(s.count)
	return carried

static func equipped(p:Dictionary, slot:String) -> Dictionary:
	var s := stack(p,int(p.gear.get(slot,0)))
	return item(s.id) if not s.is_empty() and s.wear>0 else {}

static func stats(p:Dictionary) -> Dictionary:
	var weapon := equipped(p,"weapon")
	var style:String = weapon.get("style","fist")
	var ranged := Items.AMMO.has(style)
	# Two-handed weapons physically stow the shield, but the strap stays
	# selected so switching back to a melee weapon restores it.
	var shield:Dictionary = {} if ranged else equipped(p,"shield")
	var head := equipped(p,"head")
	var body := equipped(p,"body")
	var feet := equipped(p,"feet")
	var charm := equipped(p,"charm")
	var ranks := int(p.level)-1
	var skill:Dictionary = p.skills
	var attack := int(weapon.get("damage",7))+floori(ranks*.5)
	var delay := float(weapon.get("delay",.52))
	if ranged:
		attack += int(skill.marksman)*3
		delay *= 1.-.04*int(skill.marksman)
	else:
		attack += int(skill.might)*2+int(charm.get("melee",0))
	var armor := int(skill.guard)
	for piece:Dictionary in [head,body,feet,shield]:
		armor += int(piece.get("armor",0))
	var speed := 1.+.03*int(skill.agility)
	for piece:Dictionary in [body,feet,charm]:
		speed += float(piece.get("speed",0))
	var capacity := _capacity(p)
	var total := weight(p)
	# Only the final quarter of carrying capacity slows the champion.
	speed *= 1.-.18*clampf((total/capacity-.75)*4.,0.,1.)
	return {
		"hp":100+ranks*4+10*int(skill.vigor)+int(charm.get("hp",0)),
		"stamina":100+ranks+5*int(skill.vigor)+int(charm.get("stamina",0)),
		"damage":attack,"armor":armor,"range":float(weapon.get("range",1.48)),
		"cost":maxi(3,int(weapon.get("cost",8))-int(skill.agility)),
		"delay":delay,"style":style,"ranged":ranged,"weapon":weapon.get("id",""),
		"ammoId":weapon.get("ammo",""),"shield":not shield.is_empty(),"shieldId":shield.get("id",""),
		"head":head.get("id",""),"body":body.get("id",""),"feet":feet.get("id",""),
		# The secondary action aims instead of guarding with a ranged weapon.
		"block":0.0 if ranged else float(shield.get("block",.25))+.02*int(skill.guard),
		"speed":speed,"weight":total,"capacity":capacity,
	}

static func _increased_maxima(p:Dictionary, before:Dictionary) -> void:
	# Only earned levels and training can restore the gained maximum.
	# Changing charms must never generate health or revive the fallen.
	var after := stats(p)
	if p.hp>0:
		p.hp = minf(after.hp,float(p.hp)+float(after.hp)-float(before.hp))
		p.stamina = minf(after.stamina,float(p.stamina)+float(after.stamina)-float(before.stamina))

static func reward(p:Dictionary, xp:int, gold:int) -> String:
	# The encounter or quest that owns the outcome is responsible for
	# its one-time completion flag. Ignore losses and clamp at both caps.
	var gained := clampi(xp,0,MAX_XP-int(p.xp))
	var coins := clampi(gold,0,MAX_GOLD-int(p.gold))
	var rank := _level(int(p.xp)+gained)
	var levels := rank-int(p.level)
	p.xp += gained
	p.gold += coins
	var message := PackedStringArray()
	if gained>0: message.append(_t("+%d XP") % gained)
	if coins>0: message.append(_t("+%d gold") % coins)
	if levels>0:
		var before := stats(p)
		p.level = rank
		p.points += levels
		_increased_maxima(p,before)
	return " · ".join(message)

static func spend(p:Dictionary, id:String) -> String:
	if id not in SKILLS: return _t("Unknown skill.")
	if int(p.skills[id])>=MAX_SKILL: return _t("Skill mastered.")
	if int(p.points)<=0: return _t("Earn a skill point by levelling up.")
	var before := stats(p)
	p.points-=1
	p.skills[id]+=1
	_increased_maxima(p,before)
	return _t("%s advanced to rank %d.") % [skill_title(id),p.skills[id]]

# Stack accounting ----------------------------------------------------------

static func count(p:Dictionary, id:String) -> int:
	var total := 0
	for s:Dictionary in p.bag:
		if s.id==id:
			total+=int(s.count)
	return total

static func ammo(p:Dictionary) -> int:
	var id:String = equipped(p,"weapon").get("ammo","")
	return count(p,id) if id!="" else 0

static func _ordinary_stacks(p:Dictionary) -> int:
	var used := 0
	for s:Dictionary in p.bag:
		if not item(s.id).keepsake:
			used+=1
	return used

static func can_add(p:Dictionary, id:String, amount:int=1) -> bool:
	var d := item(id)
	if d.is_empty() or amount<=0 or amount>int(d.stack)*MAX_STACKS:
		return false
	# A unique quest token always fits, even when the ordinary pack is full.
	if d.keepsake:
		return count(p,d.id)+amount<=int(d.stack)
	if weight(p)+amount*float(d.weight)>_capacity(p)+.0001:
		return false
	var room := (MAX_STACKS-_ordinary_stacks(p))*int(d.stack)
	for s:Dictionary in p.bag:
		if s.id==d.id:
			room+=int(d.stack)-int(s.count)
	return room>=amount

static func add(p:Dictionary, id:String, amount:int=1) -> bool:
	if not can_add(p,id,amount): return false
	var d := item(id)
	var remaining := amount
	if d.stack>1:
		for s:Dictionary in p.bag:
			if s.id!=id: continue
			var moved := mini(remaining,int(d.stack)-int(s.count))
			s.count+=moved
			remaining-=moved
			if remaining==0: return true
	while remaining>0:
		var moved := mini(remaining,int(d.stack))
		_new_stack(p,id,moved)
		remaining-=moved
	return true

static func _take(p:Dictionary, s:Dictionary, amount:int=1) -> void:
	s.count-=amount
	if s.count==0:
		p.bag.erase(s)

static func remove(p:Dictionary, id:String, amount:int=1, smallest_first:=false) -> bool:
	if amount<=0 or item(id).is_empty() or item(id).keepsake: return false
	var available := 0
	var eligible:Array[Dictionary] = []
	for s:Dictionary in p.bag:
		if s.id==id and not is_equipped(p,s.uid):
			eligible.append(s)
			available+=int(s.count)
	if available<amount: return false
	# Consume backwards as usual. A packed crafting preview can free slots
	# by using the smallest stacks first, without reordering the player's bag.
	if smallest_first and eligible.size()>1:
		eligible.sort_custom(func(a:Dictionary,b:Dictionary)->bool: return int(a.count)>int(b.count))
	var remaining := amount
	for i:int in range(eligible.size()-1,-1,-1):
		var s:Dictionary = eligible[i]
		var moved := mini(int(s.count),remaining)
		_take(p,s,moved)
		remaining-=moved
		if remaining==0: return true
	return false

static func fire(p:Dictionary) -> bool:
	var id:String = equipped(p,"weapon").get("ammo","")
	return id=="" or remove(p,id)

static func wear(p:Dictionary, slot:String) -> void:
	var s := stack(p,int(p.gear.get(slot,0)))
	if s.is_empty() or not _degrades(item(s.id)): return
	if slot=="shield" and equipped(p,"weapon").get("ammo","")!="": return
	s.wear = maxi(0,int(s.wear)-1)
	if s.wear==0:
		p.gear[slot] = 0

static func split(p:Dictionary, uid:int) -> String:
	var s := stack(p,uid)
	if s.is_empty() or s.count<2 or item(s.id).keepsake:
		return _t("Cannot split this stack.")
	if _ordinary_stacks(p)>=MAX_STACKS:
		return _t("Pack full.")
	var moved := floori(int(s.count)*.5)
	s.count-=moved
	_new_stack(p,s.id,moved)
	return _t("Split %s into two stacks.") % title(s.id)

static func drop(p:Dictionary, uid:int, amount:int=1) -> String:
	var s := stack(p,uid)
	if s.is_empty() or amount<=0 or amount>int(s.count): return _t("Item unavailable.")
	if item(s.id).keepsake: return _t("Keep this memento.")
	if is_equipped(p,uid): return _t("Unequip it first.")
	_take(p,s,amount)
	return _t("Discarded %s ×%d.") % [title(s.id),amount]

static func sort_bag(p:Dictionary) -> String:
	# Leave deliberately split stacks and hotbar references intact.
	var order := ["weapon","armor","charm","supply","ammo","material","trophy"]
	p.bag.sort_custom(func(a:Dictionary,b:Dictionary) -> bool:
		var left := order.find(item(a.id).kind)
		var right := order.find(item(b.id).kind)
		if left!=right: return left<right
		if a.id!=b.id: return a.id<b.id
		return a.uid<b.uid)
	return _t("Pack sorted.")

# The private chest is campaign property. PlayerSession checks that the
# champion is at the current capital on every transfer, including drag actions.
# A move carries the original UID and condition and never fills half a stack.

static func chest(p:Dictionary) -> Array:
	return p.stash.bag

static func chest_stack(p:Dictionary, uid:int) -> Dictionary:
	return _lookup(chest(p),uid)

static func chest_gold(p:Dictionary) -> int:
	return int(p.stash.gold)

static func deposit_gold(p:Dictionary, amount:int) -> String:
	if amount<=0: return _t("Choose an amount.")
	if amount>int(p.gold): return _t("Not enough gold.")
	if amount>MAX_GOLD-chest_gold(p): return _t("The chest cannot hold that much gold.")
	p.gold-=amount
	p.stash.gold+=amount
	return _t("Stored %d gold.") % amount

static func withdraw_gold(p:Dictionary, amount:int) -> String:
	if amount<=0: return _t("Choose an amount.")
	if amount>chest_gold(p): return _t("Not enough gold in the chest.")
	if amount>MAX_GOLD-int(p.gold): return _t("Purse full.")
	p.stash.gold-=amount
	p.gold+=amount
	return _t("Withdrew %d gold.") % amount

static func store(p:Dictionary, uid:int) -> String:
	var s := stack(p,uid)
	if s.is_empty(): return _t("Item unavailable.")
	if is_equipped(p,uid): return _t("Unequip it first.")
	if item(s.id).keepsake: return _t("Keep this memento with you.")
	if chest(p).size()>=MAX_CHEST: return _t("Chest full. Merge or withdraw a stack first.")
	p.bag.erase(s)
	chest(p).append(s)
	return _t("Stored %s.") % label(s)

# Combining two stored stacks can create a load too heavy to lift in
# one trip. Determine a carryable portion without touching either bag.
static func load_size(p:Dictionary,uid:int)->int:
	var st:=chest_stack(p,uid)
	if st.is_empty():return 0
	var high:=int(st.count)
	if can_add(p,st.id,high):return high
	var low:=0
	while low<high:
		var mid:=ceili((low+high)*.5)
		if can_add(p,st.id,mid):low=mid
		else:high=mid-1
	return low

static func withdraw(p:Dictionary, uid:int,fit:=false) -> String:
	var s := chest_stack(p,uid)
	if s.is_empty(): return _t("Item unavailable.")
	if fit and int(item(s.id).stack)>1:
		var n:=load_size(p,uid)
		if n>0 and (n<int(s.count) or _ordinary_stacks(p)>=MAX_STACKS) and add(p,s.id,n):
			s.count-=n
			if s.count==0:chest(p).erase(s)
			return _t("Withdrew %s.") % ("%s ×%d"%[title(s.id),n])
	if _ordinary_stacks(p)>=MAX_STACKS: return _t("Pack full. Merge or store a stack first.")
	if weight(p)+float(item(s.id).weight)*int(s.count)>_capacity(p)+.0001:
		return _t("Too heavy for your pack.")
	chest(p).erase(s)
	p.bag.append(s)
	return _t("Withdrew %s.") % label(s)

static func merge(p:Dictionary, uid:int, onto:int) -> String:
	# A pack drag may only reorder the pack. Nothing can move between
	# inventories by relabelling or dragging a stale UID from a previous page.
	if uid==onto: return ""
	var rows:Array = p.bag
	var moving := _lookup(rows,uid)
	if moving.is_empty():
		rows=chest(p)
		moving=_lookup(rows,uid)
	var target := _lookup(rows,onto)
	if moving.is_empty() or target.is_empty():
		return _t("Choose two items in the same place.")
	var limit := int(item(moving.id).stack)
	if moving.id==target.id and limit>1:
		var moved := mini(int(moving.count),limit-int(target.count))
		if moved<=0: return _t("Stack full.")
		target.count+=moved
		moving.count-=moved
		if moving.count==0: rows.erase(moving)
		return _t("Moved %d × %s.") % [moved,title(target.id)]
	var a := rows.find(moving)
	var b := rows.find(target)
	rows[a]=target
	rows[b]=moving
	return _t("Swapped items.")

# Equipment and consumables -------------------------------------------------

static func _recovery(p:Dictionary, base:int) -> int:
	return roundi(base*(1.+.2*int(p.skills.survival)))

static func action(p:Dictionary, uid:int) -> String:
	var s := stack(p,uid)
	if s.is_empty(): return ""
	var d := item(s.id)
	if d.slot!="":
		return _t("Unequip") if is_equipped(p,uid) else _t("Equip")
	if d.kind=="supply":
		return _t("Eat") if d.energy>0 else _t("Apply")
	return _t("Inspect")

static func use(p:Dictionary, uid:int) -> String:
	var s := stack(p,uid)
	if s.is_empty(): return _t("Item unavailable.")
	var d := item(s.id)
	if p.hp<=0: return _t("Recover before using items.")
	if d.slot!="":
		if s.wear<=0: return _t("Repair this item first.")
		var take_off := is_equipped(p,uid)
		p.gear[d.slot] = 0 if take_off else uid
		var profile := stats(p)
		p.hp = minf(p.hp,profile.hp)
		p.stamina = minf(p.stamina,profile.stamina)
		if take_off: return _t("Unequipped %s.") % title(d.id)
		if profile.ranged and d.slot=="shield": return _t("Shield stowed until you switch to melee.")
		return _t("Equipped %s.") % title(d.id)
	if d.kind!="supply": return _t(d.desc)
	var limits := stats(p)
	var health := minf(limits.hp,float(p.hp)+_recovery(p,d.healing))
	var energy := minf(limits.stamina,float(p.stamina)+_recovery(p,d.energy))
	if health<=p.hp and energy<=p.stamina:
		if d.healing>0 and d.energy>0: return _t("Health and stamina are full.")
		return _t("Already at full health.") if d.healing>0 else _t("Already at full stamina.")
	p.hp = health
	p.stamina = energy
	_take(p,s)
	return _t("Used %s.") % title(d.id)

static func describe(p:Dictionary, uid:int) -> String:
	var s := stack(p,uid)
	if s.is_empty(): s=chest_stack(p,uid)
	if s.is_empty(): return ""
	var d := item(s.id)
	var detail := _t(d.desc)
	var ratings := PackedStringArray()
	if d.kind=="weapon":
		# The tooltip carries the flavour text. Leave room here for range,
		# ammunition and condition even on the shorter chest card.
		if d.ammo!="": detail=""
		ratings.append(_t("Base %d damage · %.1f m · %.2f s · %d stamina") % [d.damage,d.range,d.delay,d.cost])
		if d.ammo!="": ratings.append("%s ×%d" % [title(d.ammo),count(p,d.ammo)])
	elif d.kind=="armor":
		ratings.append(_t("+%d armour") % d.armor)
		if d.has("block"): ratings.append(_t("%d%% block") % roundi(d.block*100.))
		if d.has("speed"): ratings.append(_t("+%d%% speed") % roundi(d.speed*100.))
		if d.slot=="shield" and is_equipped(p,uid) and stats(p).ranged:
			detail = _t("Stowed while using a ranged weapon.")
	elif d.kind=="supply":
		if d.healing>0: ratings.append(_t("+%d health") % _recovery(p,d.healing))
		if d.energy>0: ratings.append(_t("+%d stamina") % _recovery(p,d.energy))
	if _degrades(d):
		if s.wear==0: detail = _t("Broken. Visit a craftsman who handles this gear.")
		else: ratings.append(_t("Condition %d%%") % s.wear)
	if d.weight>0: ratings.append(_t("%.2f kg") % (s.count*d.weight))
	return (detail+"\n"+" · ".join(ratings)).strip_edges()

# Outfitter and crafting ----------------------------------------------------

static func shop(age:int) -> Array[String]:
	var era := clampi(age,0,6)
	var ids:Array[String] = ["bandage","ration","salve","arrow"]
	var surplus:Array[String] = []
	if era>=3: ids.append("bolt")
	if era>=4: ids.append("shot")
	for id:String in Items.catalog:
		var d := item(id)
		if d.age>era or d.keepsake: continue
		if d.slot=="weapon" and (d.age==era or id==Items.MELEE[era]):
			ids.append(id)
		elif id==Items.HEAD[era] or id==Items.BODY[era] or id==Items.SHIELD[mini(era,3)]:
			ids.append(id)
		# Supplies commissioned at the hall require at least one field find.
		# Otherwise the same counter sells an entire cheaper set of inputs.
		elif d.slot=="feet" or (d.kind=="material" and id not in ["fang","herb"]):
			ids.append(id)
		elif d.kind in ["weapon","armor"]:
			surplus.append(id)
	# Current kit is easiest to find. Earlier, inexpensive equipment
	# remains available for a player who joins after advancing the era.
	ids.append_array(surplus)
	return ids

# Isolated purse operations for inventory simulations only. A campaign
# exchange must always use HeroOutfitters and a live, accessible counter.
static func buy(p:Dictionary, id:String, age:int) -> String:
	if id not in shop(age): return _t("Not stocked here.")
	var price:int = item(id).price
	if p.gold<price: return _t("Not enough gold.")
	if not add(p,id): return _t("Not enough pack space.")
	p.gold-=price
	return _t("Bought %s for %d gold.") % [title(id),price]

static func sell_price(p:Dictionary, uid:int) -> int:
	var s := stack(p,uid)
	if s.is_empty() or is_equipped(p,uid): return 0
	var d := item(s.id)
	if d.keepsake: return 0
	return maxi(1,floori(float(d.price)*.45*int(s.wear)/100.))

static func sell(p:Dictionary, uid:int) -> String:
	if is_equipped(p,uid): return _t("Unequip it first.")
	var price := sell_price(p,uid)
	if price<=0: return _t("Cannot sell this item.")
	if p.gold>MAX_GOLD-price: return _t("Purse full.")
	var s := stack(p,uid)
	_take(p,s)
	p.gold+=price
	return _t("Sold %s for %d gold.") % [title(s.id),price]

static func repair_price(p:Dictionary, uid:int) -> int:
	var s := stack(p,uid)
	if s.is_empty() or s.wear>=100: return 0
	var d := item(s.id)
	if not _degrades(d): return 0
	return ceili(float(d.price)*.5*(100-int(s.wear))/100.)

static func repair(p:Dictionary, uid:int) -> String:
	var price := repair_price(p,uid)
	if price<=0: return _t("No repairs needed.")
	if p.gold<price: return _t("Not enough gold.")
	var s := stack(p,uid)
	s.wear = 100
	p.gold-=price
	return _t("Repaired %s for %d gold.") % [title(s.id),price]

static func recipes(age:int) -> Array[String]:
	var ids:Array[String] = []
	for id:String in Items.RECIPES:
		if int(item(id).age)<=age:
			ids.append(id)
	return ids

static func requirement(id:String) -> Dictionary:
	return Items.TRAINING.get(id,{})

static func skill_ready(p:Dictionary, id:String) -> bool:
	if not Items.RECIPES.has(id): return false
	var rule := requirement(id)
	return rule.is_empty() or int(p.skills.get(rule.skill,0))>=int(rule.rank)

static func recipe_text(p:Dictionary, id:String) -> String:
	var lines := PackedStringArray()
	var rule := requirement(id)
	if not rule.is_empty():
		lines.append("%s %d/%d" % [skill_title(rule.skill),p.skills.get(rule.skill,0),rule.rank])
	var needed:Dictionary = Items.RECIPES.get(id,{})
	for material:String in needed:
		lines.append("%s %d/%d" % [title(material),count(p,material),needed[material]])
	var makes := int(Items.BATCH.get(id,1))
	if makes>1:
		lines.append(_t("Makes %d") % makes)
	return " · ".join(lines)

static func _craft_preview(p:Dictionary, id:String, age:int) -> Dictionary:
	if not skill_ready(p,id) or mini(age,int(p.get("age",age)))<int(item(id).age) or p.hp<=0: return {}
	# Reserve the complete output before spending anything. Ingredient stacks
	# consumed in full may free exactly the slot needed for the finished item.
	var plan := {"bag":p.bag.duplicate(true),"nextItem":p.nextItem,"gear":p.gear,"skills":p.skills,"stash":p.stash}
	var needed:Dictionary = Items.RECIPES[id]
	var packed := _ordinary_stacks(plan)>=MAX_STACKS
	for material:String in needed:
		if not remove(plan,material,needed[material],packed): return {}
	if not add(plan,id,int(Items.BATCH.get(id,1))): return {}
	return plan

static func can_craft(p:Dictionary, id:String, age:int) -> bool:
	return not _craft_preview(p,id,age).is_empty()

static func craft(p:Dictionary, id:String, age:int) -> String:
	var rule := requirement(id)
	if not rule.is_empty() and not skill_ready(p,id):
		return _t("Requires %s %d.") % [skill_title(rule.skill),rule.rank]
	var plan := _craft_preview(p,id,age)
	if plan.is_empty(): return _t("Check the materials, era and pack space.")
	p.bag = plan.bag
	p.nextItem = plan.nextItem
	return _t("Crafted %s ×%d.") % [title(id),int(Items.BATCH.get(id,1))]

static func loot(p:Dictionary, kind:String, age:int, seed_value:int, on_full:=Callable()) -> String:
	# Do not advance the global simulation's random stream or grant recovered
	# caravan stock. The caller owns the encounter's one-time payment flag.
	var era := clampi(age,0,6)
	var options:Array = []
	var ammunition:String = item(Items.RANGED[era]).ammo
	match kind:
		"hunt": options=["game","game","hide"]
		"beast": options=["fang","fang","hide","game"]
		"raider": options=["bandage","cloth","ration",ammunition,"hide",Items.MELEE[era]]
		"monster": options=["fang","salve","hide",Items.HEAD[era],Items.SHIELD[mini(era,3)]]
		"cache": options=["salve","bandage","ration",ammunition,Items.RANGED[era],Items.BODY[era]]
		_: return ""
	var index := posmod(hash([kind,era,seed_value]),options.size())
	var id:String = options[index]
	var amount := 5 if id==ammunition else 1
	if not add(p,id,amount):
		if on_full.is_valid() and on_full.call(id,amount):
			return _t("Pack full. %s is at your feet for 15 minutes.") % title(id)
		return _t("No space for %s.") % title(id)
	return _t("Found %s ×%d.") % [title(id),amount]

static func icon(id:String) -> Texture2D:
	return Items.icon(id)
