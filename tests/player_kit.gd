extends SceneTree
## godot --headless -s res://tests/player_kit.gd
const Kit = preload("res://scripts/player_kit.gd")
const Items = preload("res://scripts/player_items.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	round_trips()
	equipment()
	consumables()
	progress()
	materials()
	commerce()
	loot_and_era()
	damaged_save()
	illustrations()
	exceptional_loadouts()
	no_repair_arbitrage()
	private_chest()
	print("PLAYER_KIT checks=%d failures=%d" % [checks,failures])
	quit(1 if failures>0 else 0)

func check(ok:bool, reason:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(reason)

func hero(age:int=0) -> Dictionary:
	var p := {"name":"Mara","combat":{"windup":1.5},"quests":{"home":"accepted"}}
	Kit.ensure(p,age)
	return p

func first(p:Dictionary, id:String) -> Dictionary:
	for s:Dictionary in p.bag:
		if s.id==id: return s
	return {}

func round_trips() -> void:
	for age:int in 7:
		var p := hero(age)
		var ready := Kit.stats(p)
		check(ready.hp==100 and ready.stamina==100 and ready.weapon!="","fresh combatant")
		check(p.level==1 and p.points==0 and p.xp==0,"fresh progression")
		check((age>=5)==bool(ready.ranged),"era appropriate initial weapon")
		check(ready.weight<ready.capacity and ready.speed>=1.,"starter is mobile")
		check(Kit.count(p,Kit.item(Items.RANGED[age]).ammo)==20,"starting ammunition")
		check(p.name=="Mara" and p.combat.windup==1.5 and p.quests.home=="accepted","foreign state preserved")
		var before := p.duplicate(true)
		Kit.ensure(p,age)
		Kit.ensure(p,6)
		check(p==before,"no refills, free upgrades or changed identity")
		var loaded:Dictionary = JSON.parse_string(JSON.stringify(p))
		Kit.ensure(loaded,age)
		check(p==loaded and Kit.stats(loaded)==ready,"JSON campaign round trip")
		for s:Dictionary in p.bag:
			check(s.uid is int and s.count is int and s.wear is int,"integer item state")
			check(Kit.item(s.id).age<=age and s.uid<p.nextItem,"legal era and unique lifetime identity")
			check(not Kit.describe(p,s.uid).is_empty() and not Kit.action(p,s.uid).is_empty(),"item details")
		var empty := {"bag":[],"gold":0,"hp":0.,"stamina":0.}
		Kit.ensure(empty,age)
		check(empty.bag.is_empty() and empty.gold==0 and empty.hp==0 and empty.stamina==0,"defeat does not restock or restore")
		check(Kit.stats(empty).style=="fist","can still fight unarmed")

func equipment() -> void:
	for age:int in 7:
		var p := hero(age)
		var melee := first(p,Items.MELEE[age])
		var bow := first(p,Items.RANGED[age])
		if not Kit.is_equipped(p,melee.uid): Kit.use(p,melee.uid)
		var near := Kit.stats(p)
		check(not near.ranged and near.range<4.,"melee reach")
		var before := p.duplicate(true)
		check(Kit.fire(p) and p==before,"melee uses no ammunition")
		Kit.use(p,bow.uid)
		var far := Kit.stats(p)
		check(far.ranged and far.weapon==bow.id and far.range>20 and far.shieldId=="" and not far.shield,"ranged stows shield")
		check(far.block==0. and near.block>0.,"aiming replaces guard for every ranged loadout")
		check(p.gear.shield==before.gear.shield,"can quickly bring back shield")
		check(Kit.ammo(p)==20 and Kit.fire(p) and Kit.ammo(p)==19,"one shot, one round")
		Kit.wear(p,"shield")
		check(p.bag[0]==before.bag[0] and p.gear.shield==before.gear.shield,"stowed shield does not wear")
		if int(p.gear.shield)>0: check(Kit.stack(p,p.gear.shield).wear==100,"stowed shield intact")
		check(Kit.remove(p,far.ammoId,19) and not Kit.fire(p) and Kit.ammo(p)==0,"dry fire")
		Kit.use(p,melee.uid)
		check(Kit.stats(p).shield==near.shield and Kit.stats(p).armor==near.armor,"shield and armour restored")
		var protected := p.duplicate(true)
		Kit.sell(p,melee.uid)
		Kit.drop(p,melee.uid)
		check(not Kit.remove(p,melee.id) and p==protected,"equipped stack protected")
		Kit.use(p,melee.uid)
		check(Kit.stats(p).style=="fist" and Kit.count(p,melee.id)==1,"unequipping keeps weapon")
		Kit.use(p,melee.uid)
		for _swing:int in 100: Kit.wear(p,"weapon")
		check(melee.wear==0 and Kit.stats(p).style=="fist","broken weapons inactive")
		Kit.use(p,melee.uid)
		check(p.gear.weapon==0 and Kit.repair_price(p,melee.uid)>0,"broken item cannot equip")
		p.gold = 0
		Kit.repair(p,melee.uid)
		check(melee.wear==0 and p.gold==0,"cannot repair on credit")
		p.gold = Kit.repair_price(p,melee.uid)
		Kit.repair(p,melee.uid)
		Kit.repair(p,melee.uid)
		check(melee.wear==100 and p.gold==0,"repair debited exactly once")
		Kit.use(p,melee.uid)
		check(Kit.stats(p).weapon==melee.id,"repaired item can be equipped")

func consumables() -> void:
	var p := hero()
	var salve := first(p,"bandage")
	var food := first(p,"ration")
	var before := p.duplicate(true)
	Kit.use(p,salve.uid)
	Kit.use(p,food.uid)
	check(p==before,"no waste when healthy")
	p.hp=0.
	Kit.use(p,salve.uid)
	check(p.hp==0. and salve.count==2,"no revival exploit")
	p.hp=20.
	p.stamina=90.
	Kit.use(p,salve.uid)
	Kit.use(p,food.uid)
	check(p.hp==60. and p.stamina==100. and salve.count==1 and food.count==1,"consumables honour caps")
	check(Kit.describe(p,food.uid).contains("+8") and Kit.describe(p,food.uid).contains("+42"),"show both effects")
	Kit.use(p,food.uid)
	check(p.hp==68. and p.stamina==100. and Kit.count(p,"ration")==0,"meal helps wounds even when rested")
	check(Kit.add(p,"oak_pin") and Kit.add(p,"waystone"),"awarded unique charms")
	var pin := first(p,"oak_pin")
	var stone := first(p,"waystone")
	Kit.use(p,pin.uid)
	check(Kit.stats(p).hp==112 and p.hp==68.,"equipping does not heal")
	p.hp=112.
	Kit.use(p,stone.uid)
	check(p.hp==100. and Kit.stats(p).stamina==108 and Kit.stats(p).speed>1.,"swapping clamps to new maximum")
	Kit.use(p,pin.uid)
	check(p.hp==100 and not Kit.add(p,"oak_pin"),"no healing or duplicate quest rewards")
	Kit.use(p,salve.uid)
	check(Kit.stack(p,salve.uid).is_empty() and p.hp==112.,"exhausted stack removed")
	Kit.use(p,salve.uid)
	check(Kit.count(p,"bandage")==0,"stale button consumes nothing")
	p.stamina=10.
	Kit.add(p,"ration")
	Kit.use(p,first(p,"ration").uid)
	check(p.hp==112. and p.stamina==52. and Kit.count(p,"ration")==0,"meal helps fatigue at full health")

func progress() -> void:
	var paths := {"warden":["might","guard"],"ranger":["marksman","agility"],"traveller":["survival","vigor"]}
	for calling:String in paths:
		var p := hero()
		p.calling=calling
		for id:String in paths[calling]:
			p.points+=1
			Kit.spend(p,id)
		var restored:Dictionary = JSON.parse_string(JSON.stringify(p))
		Kit.ensure(restored,0)
		check(restored==p and restored.points==0,"two sworn skill ranks retained after loading "+calling)
		for rank:int in range(2,Kit.MAX_LEVEL+1):
			var xp := Kit.next_xp(p)
			Kit.reward(p,xp-int(p.xp)-1,0)
			check(p.level==rank-1,"no early rank")
			Kit.reward(p,1,1)
			check(p.level==rank and p.points==rank-1 and p.xp==xp,"level boundary")
		var before := p.duplicate(true)
		Kit.reward(p,99999,-20)
		check(before==p and p.xp==Kit.MAX_XP and Kit.next_xp(p)==p.xp,"caps and negative rewards")
		Kit.spend(p,"unknown")
		check(before==p,"invalid skill not charged")
		for j:int in 7: Kit.spend(p,"might")
		check(p.skills.might==Kit.MAX_SKILL and p.points==19-5+int(before.skills.might),"skill cap")
		restored=JSON.parse_string(JSON.stringify(p))
		Kit.ensure(restored,0)
		check(restored==p,"spent and unspent points round trip")
	var p := hero()
	Kit.reward(p,Kit.xp_for_level(7),10)
	var baseline := Kit.stats(p)
	for id:String in Kit.SKILLS:
		Kit.spend(p,id)
		check(Kit.skill_title(id)!="" and Kit.skill_desc(id)!="","skill help "+id)
	var trained := Kit.stats(p)
	check(trained.hp==baseline.hp+10 and trained.stamina==baseline.stamina+5,"vigor")
	check(trained.damage==baseline.damage+2 and trained.capacity==baseline.capacity+3,"might")
	check(trained.armor==baseline.armor+1 and trained.block>baseline.block,"guard")
	check(trained.speed>baseline.speed and trained.cost==baseline.cost-1,"agility")
	var bow := first(p,"bow_self")
	Kit.use(p,bow.uid)
	check(Kit.stats(p).damage==Kit.item(bow.id).damage+3+3 and Kit.stats(p).delay<Kit.item(bow.id).delay,"marksmanship")
	check(Kit.stats(p).block==0.,"guard ranks cannot block while aiming")
	Kit.use(p,first(p,Items.MELEE[0]).uid)
	check(Kit.stats(p).block==trained.block,"melee restores trained block")
	p.hp=1.
	Kit.use(p,first(p,"bandage").uid)
	check(p.hp==39.,"survival recovery")
	p.stamina=1.
	Kit.use(p,first(p,"ration").uid)
	check(p.hp==49. and p.stamina==51.,"survival improves both meal effects")
	check(p.points==0 and p.level==7,"one cost per valid skill")

func materials() -> void:
	var p := hero()
	var arrows := first(p,"arrow")
	Kit.split(p,arrows.uid)
	check(arrows.count==10 and Kit.count(p,"arrow")==20,"split retains contents")
	var uid:int = p.gear.weapon
	Kit.sort_bag(p)
	check(Kit.stack(p,uid).id=="axe_stone" and Kit.count(p,"arrow")==20,"sort preserves binding")
	check(Kit.remove(p,"arrow",18) and Kit.count(p,"arrow")==2,"multi-stack removal")
	check(Kit.add(p,"arrow",108) and Kit.count(p,"arrow")==110,"multi-stack addition")
	for s:Dictionary in p.bag: check(s.count<=Kit.item(s.id).stack,"per-stack limit")
	var before := p.duplicate(true)
	check(not Kit.add(p,"wood",100) and p==before,"overload rejected atomically")
	check(not Kit.remove(p,"arrow",111) and p==before,"shortage rejected atomically")
	check(not Kit.add(p,"gold",1) and not Kit.remove(p,"wood",-1) and p==before,"no invalid grants")
	check(Kit.can_craft(p,"arrow",0) and p==before,"read-only craft preview")
	Kit.craft(p,"arrow",0)
	check(Kit.count(p,"arrow")==114 and Kit.count(p,"wood")==1 and Kit.count(p,"flint")==1,"recipe paid once")
	before=p.duplicate(true)
	Kit.craft(p,"shot",0)
	Kit.craft(p,"unknown",0)
	Kit.craft(p,"axe_stone",0)
	check(p==before,"failed craft changes nothing")
	for id:String in Items.RECIPES:
		var q := hero(6)
		for raw:String in Items.RECIPES[id]:
			check(Kit.add(q,raw,Items.RECIPES[id][raw]),"recipe ingredient "+raw)
		var old := Kit.count(q,id)
		var age:int = Kit.item(id).age
		var rule:=Kit.requirement(id)
		if not rule.is_empty():
			Kit.reward(q,Kit.xp_for_level(1+int(rule.rank)),0)
			for rank in int(rule.rank):
				var untrained:=q.duplicate(true)
				check(not Kit.skill_ready(q,id) and not Kit.can_craft(q,id,age),"training gate "+id)
				Kit.craft(q,id,age)
				check(q==untrained,"insufficient training spends nothing "+id)
				Kit.spend(q,rule.skill)
		check(Kit.skill_ready(q,id),"required skill learned "+id)
		check(not Kit.can_craft(q,id,age-1),"no craft before era")
		q.age=age-1
		check(not Kit.can_craft(q,id,6),"town cannot unlock a later recipe for this hero")
		q.age=age
		check(Kit.can_craft(q,id,age) and not Kit.recipe_text(q,id).is_empty(),"recipe available at era")
		Kit.craft(q,id,age)
		check(Kit.count(q,id)==old+int(Items.BATCH.get(id,1)),"correct batch "+id)
	var full := hero()
	check(Kit.add(full,"knife_flint",Kit.MAX_STACKS-full.bag.size()),"fill every ordinary slot")
	before=full.duplicate(true)
	Kit.split(full,first(full,"ration").uid)
	Kit.craft(full,"knife_flint",0)
	check(not Kit.add(full,"hide") and full==before,"no partial loss on slot shortage")
	check(Kit.add(full,"oak_pin") and Kit.add(full,"waystone") and Kit.add(full,"bronze_mark",2),"quest rewards still fit")
	before=full.duplicate(true)
	for id:String in Items.KEEPSAKES:
		var key := first(full,id)
		Kit.drop(full,key.uid)
		Kit.split(full,key.uid)
		Kit.sell(full,key.uid)
	check(full==before,"keepsakes protected")
	var restored:Dictionary = JSON.parse_string(JSON.stringify(full))
	Kit.ensure(restored,0)
	check(restored==full,"full pack including keepsakes saved")
	Kit.drop(full,first(full,"knife_flint").uid)
	check(Kit.add(full,"hide"),"inventory frees a slot")

func commerce() -> void:
	for age:int in 7:
		var p := hero(age)
		var before := p.duplicate(true)
		Kit.buy(p,"oak_pin",age)
		Kit.buy(p,"missing",age)
		if age<6: Kit.buy(p,"carbine",age)
		check(p==before,"unauthorised purchase rejected")
		var stock := Kit.shop(age)
		if age>0:
			for earlier:String in Kit.shop(age-1):
				check(stock.has(earlier),"earlier gear remains available")
		for id:String in stock:
			var d := Kit.item(id)
			check(not d.keepsake and d.age<=age and d.price>0,"merchant era and personal goods")
			var q:Dictionary = {"bag":[],"gold":d.price-1}
			Kit.ensure(q,age)
			Kit.buy(q,id,age)
			check(q.bag.is_empty() and q.gold==d.price-1,"no purchase on credit")
			q.gold+=1
			Kit.buy(q,id,age)
			check(Kit.count(q,id)==1 and q.gold==0,"merchant paid exactly")
			var uid:int = first(q,id).uid
			var sale := Kit.sell_price(q,uid)
			Kit.sell(q,uid)
			Kit.sell(q,uid)
			check(Kit.count(q,id)==0 and q.gold==sale and q.gold<d.price,"single sale, no resale exploit")
	# No buy-ingredients / sell-output money pump.
	for id:String in Items.RECIPES:
		var cost := 0
		var q := hero(6)
		for raw:String in Items.RECIPES[id]:
			cost+=int(Kit.item(raw).price)*int(Items.RECIPES[id][raw])
		check(Kit.add(q,id),"room for sale test")
		var proceeds := Kit.sell_price(q,first(q,id).uid)*int(Items.BATCH.get(id,1))
		check(proceeds<cost,"no free gold crafting "+id)

func loot_and_era() -> void:
	for age:int in 7:
		for kind:String in ["hunt","beast","raider","monster","cache"]:
			for key:int in 20:
				var p := hero(age)
				var q := hero(age)
				var before := Kit.weight(p)
				var result := Kit.loot(p,kind,age,key)
				check(result==Kit.loot(q,kind,age,key) and p==q,"deterministic personal loot")
				check(Kit.weight(p)>before and p.gold==18,"found item, no automatic gold")
				for s:Dictionary in p.bag:
					if Kit.item(s.id).age>age: check(false,"future loot")
	var empty := hero()
	var before := empty.duplicate(true)
	check(Kit.loot(empty,"citizen",0,42)=="" and before==empty,"unknown targets pay nothing")

func damaged_save() -> void:
	var p := {
		"hp":-3,"stamina":INF,"xp":-100,"gold":-1,"points":500,
		"skills":{"agility":18},"gear":{"weapon":2,"head":1,"body":3},
		"bag":[null,1,{"id":"invalid","uid":1},{"id":"bow_self","uid":2,"wear":-1},
			{"id":"mil_hide_armor","uid":3},{"id":"arrow","uid":3},
			{"id":"arrow","uid":4,"count":999},{"id":"arrow","uid":5,"count":-88}],
	}
	Kit.ensure(p,0)
	check(p.bag.size()==3 and Kit.count(p,"arrow")==50,"invalid rows and malformed counts")
	check(p.hp==0 and p.stamina==100 and p.points==0 and p.skills.agility==0,"clamped resources")
	check(p.gear.weapon==0 and p.gear.body==3 and p.gear.head==0,"gear references validated")
	var before := p.duplicate(true)
	Kit.ensure(p,0)
	check(p==before,"repair idempotent")

func illustrations() -> void:
	var all := Items.catalog.keys()+["fist","gold"]+Kit.SKILLS
	for id:String in all:
		var texture := Kit.icon(id)
		check(texture!=null and Kit.icon(id)==texture,"cached artwork for "+id)
		if texture==null: continue
		var art := texture.get_image()
		var rect := art.get_used_rect()
		check(art.has_mipmaps() and art.get_size()==Vector2i(128,128),"small and large art for "+id)
		check(rect.size.x>=64 and rect.size.y>=64 and Rect2i(2,2,124,124).encloses(rect),"visible unclipped silhouette for "+id)
	check(Kit.icon("invalid")==null,"unknown artwork ignored")

func exceptional_loadouts() -> void:
	# Several operations can compete for the last ordinary slot.
	var p := hero()
	check(Kit.add(p,"knife_flint",Kit.MAX_STACKS-p.bag.size()),"heavy pack")
	check(Kit.remove(p,"wood") and Kit.remove(p,"flint"),"last wood and stone reserved")
	var blades := Kit.count(p,"knife_flint")
	Kit.craft(p,"knife_flint",0)
	check(Kit.count(p,"knife_flint")==blades+1 and p.bag.size()==Kit.MAX_STACKS-1,"ingredients free room for the blade")
	# Exact same materials in opposite orders must each release the small
	# wood stack to fit a blade, without moving or combining the other stacks.
	for reverse:bool in [false,true]:
		var packed := {"bag":[]}
		Kit.ensure(packed,0)
		Kit.add(packed,"wood",3)
		var wood_uid:=int(first(packed,"wood").uid)
		Kit.split(packed,wood_uid)
		if reverse: packed.bag.reverse()
		Kit.add(packed,"flint",2)
		Kit.add(packed,"knife_flint",Kit.MAX_STACKS-3)
		var original:=packed.duplicate(true)
		check(packed.bag.size()==Kit.MAX_STACKS and Kit.can_craft(packed,"knife_flint",0) and packed==original,"split ingredient frees a slot in either order")
		Kit.craft(packed,"knife_flint",0)
		check(Kit.count(packed,"knife_flint")==Kit.MAX_STACKS-2 and packed.bag.size()==Kit.MAX_STACKS,"blade replaces one ingredient stack")
		check(Kit.stack(packed,wood_uid).get("count",0)==2 and Kit.count(packed,"flint")==1,"recipe preserves the larger wood stack")
	var q := {"bag":[]}
	Kit.ensure(q,0)
	check(Kit.add(q,"wood",64) and is_equal_approx(Kit.weight(q),Kit.CAPACITY),"maximum carry weight")
	check(Kit.stats(q).speed<1. and not Kit.add(q,"herb"),"full pack slows movement")
	Kit.drop(q,first(q,"wood").uid,20)
	check(is_equal_approx(Kit.stats(q).speed,1.),"recovered movement")
	q.nextItem=2000000000
	check(Kit.add(q,"bandage",101),"stack split on ID rollover")
	var ids := {}
	for row:Dictionary in q.bag:
		check(not ids.has(row.uid),"distinct stack identities after rollover")
		ids[row.uid]=true
	var old_gear:Dictionary = q.gear.duplicate(true)
	var restored:Dictionary = JSON.parse_string(JSON.stringify(q))
	Kit.ensure(restored,0)
	check(restored.gear==old_gear and restored.bag==q.bag,"rollover preserved after load")

func no_repair_arbitrage() -> void:
	for id:String in Items.catalog:
		if Kit.item(id).kind not in ["armor","weapon"]: continue
		var p := {"bag":[]}
		Kit.ensure(p,6)
		Kit.add(p,id)
		var s:Dictionary = p.bag[0]
		var new_price := Kit.sell_price(p,s.uid)
		var max_profit := -100
		for condition:int in 100:
			s.wear=condition
			var net := new_price-Kit.sell_price(p,s.uid)-Kit.repair_price(p,s.uid)
			max_profit=maxi(max_profit,net)
		check(max_profit<=0,"outfitter cannot fund profitable repair loop "+id)

func private_chest() -> void:
	var p := hero()
	check(Kit.chest(p).is_empty() and Kit.chest_gold(p)==0,"old campaigns begin with an empty private chest")
	var uid:int = p.gear.weapon
	Kit.wear(p,"weapon")
	var near := p.duplicate(true)
	Kit.store(p,uid)
	Kit.store(p,-1)
	check(near==p,"cannot store equipped gear or stale IDs")
	Kit.use(p,uid)
	var loose := Kit.stack(p,uid).duplicate(true)
	Kit.store(p,uid)
	check(Kit.stack(p,uid).is_empty() and Kit.chest_stack(p,uid)==loose,"store preserves condition and stack identity")
	check(not Kit.describe(p,uid).is_empty(),"chest detail panel")
	var safe := p.duplicate(true)
	Kit.store(p,uid)
	Kit.use(p,uid)
	Kit.drop(p,uid)
	Kit.sell(p,uid)
	Kit.repair(p,uid)
	Kit.merge(p,uid,p.gear.body)
	Kit.merge(p,p.gear.body,uid)
	check(p==safe,"no remote sale, repair, use, discard or transfer by dragging")
	Kit.withdraw(p,uid)
	Kit.withdraw(p,uid)
	check(Kit.chest(p).is_empty() and Kit.stack(p,uid)==loose and Kit.count(p,loose.id)==1,"withdraw exactly once")
	Kit.add(p,"oak_pin")
	Kit.store(p,first(p,"oak_pin").uid)
	check(Kit.chest(p).is_empty(),"quest memento stays with its owner")
	var coins:int = p.gold
	Kit.deposit_gold(p,coins)
	Kit.deposit_gold(p,-1)
	Kit.deposit_gold(p,1)
	Kit.withdraw_gold(p,-1)
	Kit.withdraw_gold(p,coins+1)
	check(Kit.chest_gold(p)==coins and p.gold==0,"negative amounts, overspending and overdrafts rejected")
	Kit.withdraw_gold(p,coins-1)
	check(Kit.chest_gold(p)==1 and p.gold==coins-1,"purse and chest balance")
	p.gold=Kit.MAX_GOLD
	Kit.withdraw_gold(p,1)
	Kit.deposit_gold(p,Kit.MAX_GOLD)
	check(Kit.chest_gold(p)==1 and p.gold==Kit.MAX_GOLD,"overflow rejected on either endpoint")
	var ammo_id:int = first(p,"arrow").uid
	Kit.split(p,ammo_id)
	var half:int = p.bag.back().uid
	Kit.store(p,half)
	Kit.store(p,ammo_id)
	var ranged := first(p,"bow_self")
	Kit.use(p,ranged.uid)
	check(not Kit.fire(p) and Kit.ammo(p)==0,"stored ammunition cannot be fired")
	Kit.merge(p,half,ammo_id)
	check(Kit.chest(p).size()==1 and Kit.chest_stack(p,ammo_id).count==20,"combine stored ammunition")
	var before := p.duplicate(true)
	Kit.merge(p,half,ammo_id)
	Kit.merge(p,ammo_id,ammo_id)
	check(p==before,"no stale UID exploit or self merge")
	var restored:Dictionary = JSON.parse_string(JSON.stringify(p))
	Kit.ensure(restored,0)
	check(restored==p,"chest, purse and equipment JSON round trip")
	Kit.withdraw(restored,ammo_id)
	check(Kit.fire(restored) and Kit.ammo(restored)==19,"withdrawn ammunition works after load")
	# Crafted materials must be carried at the time of use.
	Kit.store(p,first(p,"wood").uid)
	before=p.duplicate(true)
	Kit.craft(p,"arrow",0)
	check(p==before,"craft cannot draw from remote chest")
	Kit.merge(p,p.gear.weapon,p.gear.body)
	check(Kit.stats(p).weapon==ranged.id and Kit.stats(p).body=="mil_hide_armor","reorder does not reassign gear")
	var q := {"bag":[]}
	Kit.ensure(q,0)
	Kit.add(q,"arrow",75)
	var a:int = q.bag[0].uid
	var b:int = q.bag[1].uid
	Kit.merge(q,a,b)
	check(Kit.stack(q,a).count==25 and Kit.stack(q,b).count==50,"partial stack merge respects cap")
	Kit.merge(q,a,b)
	Kit.merge(q,a,a)
	check(Kit.count(q,"arrow")==75 and q.bag.size()==2,"full and self stack merge conserve contents")
	Kit.store(q,a)
	Kit.add(q,"wood",60)
	before=q.duplicate(true)
	Kit.withdraw(q,a)
	check(q==before,"withdrawal never exceeds carrying capacity")
	# Heavy goods merged at the chest can be collected over multiple trips.
	var metal:={"bag":[]}
	Kit.ensure(metal,1)
	for _i in 2:
		check(Kit.add(metal,"bronze",25),"25 bars fit")
		Kit.store(metal,metal.bag[0].uid)
	var bars:int=Kit.chest(metal)[0].uid
	Kit.merge(metal,Kit.chest(metal)[1].uid,bars)
	var loadable:=Kit.load_size(metal,bars)
	check(loadable>0 and loadable<50 and Kit.chest_stack(metal,bars).count==50,"preview partial delivery")
	Kit.withdraw(metal,bars,true)
	check(Kit.count(metal,"bronze")==loadable and Kit.chest_stack(metal,bars).count==50-loadable,"no overweight or duplicated bars")
	check(metal.bag.front().uid!=bars and Kit.load_size(metal,bars)==0,"distinct stack ids after partial withdrawal")
	Kit.store(metal,metal.bag.front().uid)
	Kit.withdraw(metal,bars,true)
	check(Kit.count(metal,"bronze")==50-loadable and Kit.chest(metal).front().count==loadable,"second trip works")
	# Simultaneously fill the pack and a complete 48-slot vault.
	var full := {"bag":[]}
	Kit.ensure(full,0)
	for _i:int in Kit.MAX_CHEST:
		Kit.add(full,"knife_flint")
		Kit.store(full,full.bag.back().uid)
	Kit.add(full,"knife_flint",Kit.MAX_STACKS)
	before=full.duplicate(true)
	Kit.store(full,full.bag[0].uid)
	Kit.withdraw(full,Kit.chest(full)[0].uid)
	check(full==before and Kit.chest(full).size()==Kit.MAX_CHEST,"capacity refusal conserves both inventories")
	restored=JSON.parse_string(JSON.stringify(full))
	Kit.ensure(restored,0)
	check(restored==full,"a complete pack and chest load without losing stacks")
	restored.stash.bag.append(restored.bag[0].duplicate(true))
	restored.stash.bag.pop_front()
	Kit.ensure(restored,0)
	check(Kit.chest(restored).size()==Kit.MAX_CHEST-1,"one inventory owns each UID")
