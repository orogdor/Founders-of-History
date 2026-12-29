extends SceneTree
## Deterministic stress test of both personal inventories and their save format.
## Run with --script res://tests/player_inventory_stress.gd -- [seed] [steps per age]
const Kit=preload("res://scripts/player_kit.gd")
const Items=preload("res://scripts/player_items.gd")
var bad:=0
var loaded:=0
var operations:=0
var rng:=RandomNumberGenerator.new()
func choose(a:Array):
	return a[rng.randi_range(0,a.size()-1)]
func verify(p:Dictionary,age:int)->bool:
	var s:=Kit.stats(p)
	if p.gold<0 or p.xp<0 or p.level<1 or p.level>Kit.MAX_LEVEL or p.hp<0 or p.hp>s.hp or p.stamina<0 or p.stamina>s.stamina: return false
	if s.weight>s.capacity+.0001:return false
	var seen:={}
	if Kit.chest(p).size()>Kit.MAX_CHEST or Kit.chest_gold(p)<0 or Kit.chest_gold(p)>Kit.MAX_GOLD:return false
	for row:Dictionary in p.bag+Kit.chest(p):
		if int(row.uid)<=0 or seen.has(row.uid):return false
		seen[row.uid]=row.id
		var d:=Kit.item(row.id)
		if d.age>age or row.wear<0 or row.wear>100 or row.count<1 or row.count>d.stack:return false
	for slot:String in p.gear:
		var uid:int=p.gear[slot]
		if uid>0 and (not seen.has(uid) or Kit.item(seen[uid]).slot!=slot or Kit.stack(p,uid).get("wear",0)<=0):return false
	var earned:=int(p.level)-1+(2 if p.get("calling","") in Kit.CALLINGS else 0)
	for id:String in p.skills:
		earned-=int(p.skills[id])
	if earned!=p.points:return false
	return true

func _initialize():
	var args:=OS.get_cmdline_user_args()
	rng.seed=int(args[0]) if not args.is_empty() else 2101212
	var steps:=clampi(int(args[1]),1,100000) if args.size()>1 else 20000
	for age:int in 7:
		var p := {"calling":choose(Kit.CALLINGS)}
		Kit.ensure(p,age)
		var shop:=Kit.shop(age)
		var recipes:=Kit.recipes(age)
		for index:int in steps:
			operations+=1
			var uid:int=choose(p.bag).uid if not p.bag.is_empty() else 0
			var chest_uid:int = choose(Kit.chest(p)).uid if not Kit.chest(p).is_empty() else 0
			match rng.randi_range(0,32):
				0:Kit.use(p,uid)
				1:Kit.drop(p,uid)
				2:Kit.split(p,uid)
				3:Kit.buy(p,choose(shop),age)
				4:Kit.sell(p,uid)
				5:Kit.repair(p,uid)
				6:Kit.craft(p,choose(recipes),age)
				7:Kit.sort_bag(p)
				8:Kit.add(p,choose(shop),rng.randi_range(1,20))
				9:Kit.remove(p,choose(shop),rng.randi_range(1,5))
				10:Kit.loot(p,choose(["beast","raider","cache","monster","hunt"]),age,index)
				11:Kit.reward(p,rng.randi_range(-1,15),rng.randi_range(-2,10))
				12:Kit.spend(p,choose(Kit.SKILLS))
				13:Kit.wear(p,choose(Kit.SLOTS))
				14:Kit.add(p,choose(Items.KEEPSAKES))
				15:Kit.fire(p)
				16:
					p.hp=maxf(1.,p.hp-rng.randf_range(1.,26.))
					p.stamina=maxf(0.,p.stamina-rng.randf_range(1.,13.))
				17:Kit.remove(p,choose(Items.KEEPSAKES))
				18:Kit.use(p,uid)
				19:Kit.sell(p,uid)
				20:Kit.drop(p,uid,rng.randi_range(-5,99))
				21,22:Kit.store(p,uid)
				23:Kit.withdraw(p,chest_uid)
				24:Kit.withdraw(p,chest_uid,true)
				25:Kit.deposit_gold(p,rng.randi_range(-1,20))
				26:Kit.withdraw_gold(p,rng.randi_range(-1,20))
				27:Kit.merge(p,uid,chest_uid)
				28:Kit.merge(p,chest_uid,uid)
				29:if uid>0:Kit.merge(p,uid,choose(p.bag).uid)
				30:if chest_uid>0:Kit.merge(p,chest_uid,choose(Kit.chest(p)).uid)
				31:Kit.loot(p,choose(["beast","raider","cache","monster","hunt"]),age,index)
				32:Kit.buy(p,choose(shop),age)
			if not verify(p,age):
				bad+=1
				print("Verify fail ",age," ",index," ",p)
				break
			if index%29==0:
				var previous:=p.duplicate(true)
				p=JSON.parse_string(JSON.stringify(p,"",true,true))
				Kit.ensure(p,age)
				loaded+=1
				if is_equal_approx(previous.hp,p.hp):previous.hp=p.hp
				if is_equal_approx(previous.stamina,p.stamina):previous.stamina=p.stamina
				if previous!=p:
					bad+=1
					print("Load mismatch ",age," ",index)
					for key:String in p:
						if p[key]!=previous[key]:
							print(key," ",previous[key]," -> ",p[key])
					break
	print("INVENTORY seed=",rng.seed," operations=",operations," loads=",loaded," failures=",bad)
	quit(1 if bad>0 else 0)
