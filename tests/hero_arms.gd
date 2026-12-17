extends SceneTree
## Hero classes, ten weapon and ten armour tiers: era-legal weapons, plain
## issue at tier 1, rising stats and grander looks, prices and old saves.
const Arms=preload("res://scripts/hero_arms.gd")
const Arsenal=preload("res://scripts/weapon_arsenal.gd")
const Progression=preload("res://scripts/hero_progression.gd")
const Rules=preload("res://scripts/wardrobe_issue.gd")

var failures:=0
var checks:=0

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func _initialize() -> void:
	var economy: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/economy.json"))
	for hero_class: String in Arms.CLASSES:
		for era in 7:
			var kind:=Arms.kind_for(hero_class,era)
			check(Rules.UNITS.data.units.has(kind) and economy.troops.has(kind),"%s era %d soldier %s exists"%[hero_class,era,kind])
			check(int(economy.troops[kind].get("age",0))<=era,"%s era %d soldier is of the era"%[hero_class,era])
			var ids:=Arms.allowed(hero_class,era)
			for t in range(1,Arms.MAX_TIER+1):
				var id:=Arms.weapon_id(hero_class,era,t)
				if ids.is_empty():continue
				check(Arsenal.WEAPONS.has(id) and int(Arsenal.WEAPONS[id].era)<=era,"%s era %d tier %d weapon %s is of the era"%[hero_class,era,t,id])
				check(str(Arsenal.WEAPONS[id].family) in Arms.FAMILIES[hero_class] or (era>=5 and id==Arms.LATE_WEAPON.get(hero_class,"")),"%s carries its own kind of weapon (%s)"%[hero_class,id])
			if era<=4 and not ids.is_empty():
				var loadout: Dictionary=Arsenal.LOADOUTS.get(kind,{})
				var standard:=Arms.weapon_id(hero_class,era,1)
				var issued: Array=loadout.get("melee",[])+[str(loadout.get("ranged",""))]
				var newest:=int(Arsenal.WEAPONS[ids.back()].era)
				if issued.any(func(id):return Arsenal.WEAPONS.has(id) and int(Arsenal.WEAPONS[id].era)==newest and id in ids):
					check(standard in issued,"%s era %d tier 1 is the soldier's own weapon (%s)"%[hero_class,era,standard])
	check(not Arms.allowed("blade",2).has("arming_sword") and Arms.allowed("blade",3).has("arming_sword"),"no later-era weapons")
	check(Arms.weapon_id("blade",2,1)=="gladius" and Arms.weapon_id("blade",2,5)!="gladius","the finest silhouette from tier 5")
	check(Arms.kind_for("bow",2)=="iron_archer" and Arms.kind_for("spear",3)=="halberdier","the class decides the soldier")
	# Class from the name is stable and saved once chosen.
	var hero:={"id":3,"name":"Reed","age":2}
	check(Arms.class_of(hero)==Arms.class_of(hero.duplicate()),"class is stable")
	var seen:={}
	for i in 40:seen[Arms.class_of({"id":i,"name":"Hero%d"%i})]=true
	check(seen.size()==Arms.CLASSES.size(),"every class turns up")
	hero.classV1="axe"
	check(Arms.class_of(hero)=="axe","a saved class is kept")
	# Tiers: 1 by default, old master-made flags count as tier 2, capped at 10.
	check(Arms.tier(hero,"weapon")==1 and Arms.tier(hero,"armour")==1,"tier 1 by default")
	hero.fineGearV1={"fine_weapon":true}
	check(Arms.tier(hero,"weapon")==2 and Arms.tier(hero,"armour")==1,"an old master weapon counts as tier 2")
	Arms.set_tier(hero,"armour",14)
	check(Arms.tier(hero,"armour")==10,"tier is capped at 10")
	# Prices climb; stats climb with every tier for every class.
	for t in range(2,Arms.MAX_TIER+1):
		check(Arms.price("weapon",t)>Arms.price("weapon",t-1) and Arms.price("armour",t)>Arms.price("weapon",t),"tier %d costs more"%t)
	for hero_class: String in Arms.CLASSES:
		for weight: String in Arms.WEIGHTS:
			var h:={"id":1,"name":"X","classV1":hero_class,"armourWeightV1":weight,"age":2,"kind":Arms.kind_for(hero_class,2)}
			var last_attack:=-99
			var last_defense:=-99
			for t in range(1,Arms.MAX_TIER+1):
				Arms.set_tier(h,"weapon",t);Arms.set_tier(h,"armour",t)
				var b:=Arms.bonus(h)
				check(int(b.attack)+int(b.defense)>last_attack+last_defense and int(b.attack)>=last_attack and int(b.defense)>=last_defense,"%s %s tier %d is stronger"%[hero_class,weight,t])
				last_attack=int(b.attack);last_defense=int(b.defense)
		var h:={"id":1,"name":"X","classV1":hero_class,"age":2,"kind":Arms.kind_for(hero_class,2),"armsV1":{"weapon":10,"armour":10}}
		var top:=Progression.stats(h)
		check(int(top.weaponTier)==10 and str(top.heroClass)==hero_class,"stats report class and tiers")
	var axe:={"id":1,"name":"X","classV1":"axe","armsV1":{"weapon":10,"armour":10}};var spear:={"id":1,"name":"X","classV1":"spear","armsV1":{"weapon":10,"armour":10}}
	check(Arms.bonus({"id":1,"name":"X","classV1":"axe"})=={"attack":0,"defense":0},"tier 1 keeps the earlier balance")
	check(int(Arms.bonus(axe).attack)>int(Arms.bonus(spear).attack) and int(Arms.bonus(spear).defense)>int(Arms.bonus(axe).defense),"axe hits harder, spear guards better")
	# Light against heavy: light strikes harder and travels further, heavy guards more.
	var light:={"id":1,"name":"X","classV1":"blade","armourWeightV1":"light","armsV1":{"armour":10}}
	var heavy:={"id":1,"name":"X","classV1":"blade","armourWeightV1":"heavy","armsV1":{"armour":10}}
	check(int(Arms.bonus(light).attack)>int(Arms.bonus(heavy).attack) and int(Arms.bonus(heavy).defense)>int(Arms.bonus(light).defense),"light hits, heavy guards")
	check(Arms.road(light)>Arms.road(heavy),"light armour travels further")
	check(Arms.weight_of({"id":1,"name":"X","classV1":"bow"})=="light" and Arms.weight_of({"id":1,"name":"X","classV1":"mace"})=="heavy","default weight follows the class")
	# Every era has a light and a heavy figure that the wardrobe accepts, and tiers grow grander.
	for era in 7:
		for weight: String in Arms.WEIGHTS:
			var first:=Arms.outfit(era,{"id":2,"name":"Saar","classV1":"blade","style":"sun","armourWeightV1":weight})
			for field: String in Arms.PIECES[era][weight]:
				check(first.kit.get(field,"")==Arms.PIECES[era][weight][field],"era %d %s %s is worn (%s)"%[era,weight,field,str(first.kit)])
			var seen_looks:={}
			for t in range(1,Arms.MAX_TIER+1):
				var o:=Arms.outfit(era,{"id":2,"name":"Saar","classV1":"blade","style":"sun","armourWeightV1":weight,"armsV1":{"armour":t}})
				seen_looks[str(o.kit)+str(o.grade)+str(o.issue)]=true
			check(seen_looks.size()>=6,"era %d %s armour tiers look different (%d)"%[era,weight,seen_looks.size()])
		var l:=Arms.outfit(era,{"id":2,"name":"Saar","classV1":"blade","armourWeightV1":"light"})
		var hv:=Arms.outfit(era,{"id":2,"name":"Saar","classV1":"blade","armourWeightV1":"heavy"})
		check(str(l.kit)!=str(hv.kit),"era %d light and heavy differ"%era)
	# Looks: tier 1 is plain issue; higher tiers add marks, polish and finish.
	var plain:=Arms.outfit(2,{"id":2,"name":"Saar","classV1":"blade","style":"sun","armourWeightV1":"heavy"})
	check(not plain.kit.has("armour_mark") and not plain.kit.has("armour_forge") and str(plain.grade)=="standard","tier 1 wears the era soldier's plain kit (%s)"%str(plain.kit))
	var looks: Array=[]
	for t in range(1,Arms.MAX_TIER+1):
		var h:={"id":2,"name":"Saar","classV1":"blade","style":"sun","armourWeightV1":"heavy","armsV1":{"armour":t,"weapon":t}}
		var o:=Arms.outfit(2,h)
		looks.append(str(o.kit)+str(o.grade))
		if t>=6:check(o.kit.get("surface","")=="burnished","tier %d is burnished"%t)
		if t>=7:check(str(o.grade)=="elite","tier %d is champion grade"%t)
		check(int(o.weaponTier)==t,"tier %d weapon carried"%t)
	var distinct:={}
	for l in looks:distinct[l]=true
	check(distinct.size()>=8,"armour tiers look different (%d)"%distinct.size())
	print("HERO_ARMS checks=%d failures=%d"%[checks,failures])
	quit(1 if failures>0 else 0)
