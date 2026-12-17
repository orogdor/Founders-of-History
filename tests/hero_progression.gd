extends SceneTree
## godot --headless -s tests/hero_progression.gd
## Pure progression plus the actual one-person battle dispatch and simulation.
const RPG=preload("res://scripts/hero_progression.gd")
const Wardrobe=preload("res://scripts/hero_wardrobe.gd")
const Campaign=preload("res://scripts/hero_campaign.gd")
const State=preload("res://scripts/battle_state.gd")
const Tactics=preload("res://scripts/battle_tactics.gd")
const Sim=preload("res://scripts/battle_simulation.gd")
const Raids=preload("res://scripts/world_raids.gd")
const Economy=preload("res://data/economy.json")
var checks:=0
var failures:=0

func _initialize() -> void:run.call_deferred()

func check(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(reason)

func actor(age:=1,style:="sun") -> Dictionary:
	var outfit:=Wardrobe.look(age,0,style)
	return {"id":0,"home":1,"name":"Ash","classV1":"spear","phase":"roam","path":[{"c":5,"r":2}],
		"loyalty":{"1":{"rank":1}},"kind":outfit.kind,"kitPattern":outfit.kit}

func curve() -> void:
	var hero:=actor()
	var before:=hero.duplicate(true)
	var initial:=RPG.stats(hero)
	check(initial.xp==0 and initial.level==1 and initial.nextXp==100,"fresh profile")
	check(hero==before,"preview did not write campaign state")
	RPG.prepare(hero)
	for key: String in before:check(before[key]==hero[key],"migration preserves "+key)
	check(RPG.stats(hero)==initial,"old save stays level one")
	var normalized:=hero.duplicate(true)
	RPG.prepare(hero)
	check(hero==normalized,"migration is idempotent")
	for rank: int in range(1,11):
		var threshold:=RPG.xp_for_level(rank)
		check(RPG.level_for_xp(threshold)==rank,"level boundary "+str(rank))
		if rank>1:check(RPG.level_for_xp(threshold-1)==rank-1,"one XP before "+str(rank))
		var p:=RPG.stats({"xp":threshold,"level":99})
		check(p.level==rank and p.levelXp==threshold and p.remaining==p.nextXp-p.xp,"progress bar "+str(rank))
		check(p.atCap==(rank==10),"cap flag "+str(rank))
	check(RPG.level_for_xp(-10)==1 and RPG.level_for_xp(999999)==10,"clamped level boundaries")
	var first:=RPG.reward(hero,"battle:1")
	check(first.earned==50 and first.upgraded=="weapon" and first.grade==2 and hero.level==1,"first victory improves equipped weapon")
	check(RPG.stats(hero).attack>initial.attack and RPG.stats(hero).defense==initial.defense,"independent equipment gain")
	var saved: Dictionary=JSON.parse_string(JSON.stringify(hero))
	# Godot decodes nested integers in paths and kit definitions as floats.
	# Preserve that exact loaded state and test the normalized RPG fields.
	var original_load:=saved.duplicate(true)
	RPG.prepare(saved)
	check(RPG.stats(saved)==RPG.stats(hero) and saved.xpEvents==hero.xpEvents and saved.gear==hero.gear,"JSON progression round trip")
	for key: String in ["loyalty","path","kitPattern"]:check(original_load[key]==saved[key],"unrelated saved fields remain unchanged: "+key)
	var loaded:=saved.duplicate(true)
	for event: String in ["battle:1","  battle:1 ",""," ","#".repeat(161)]:
		for cause: String in ["win","quest"]:
			check(RPG.reward(saved,event,cause,7).earned==0 and saved==loaded,"stale or invalid event rejected")
	for cause: String in ["preview","offer","approve","loss","retreat","death","cancel",""]:
		check(RPG.reward(saved,"unique",cause).earned==0 and saved==loaded,"no reward for "+cause)
	check(RPG.reward(saved,"empty","win",0).earned==0 and saved==loaded,"no XP for non-encounter")
	var gain:=RPG.reward(saved,"battle:2")
	check(gain.levelUp and gain.oldLevel==1 and gain.level==2 and gain.xp==100,"level at two normal wins")
	check(RPG.stats(saved).maxHp>initial.maxHp and saved.wins==2,"hero health and wins")
	check(RPG.reward(saved,"raid:first","quest",4).earned==45 and saved.quests==1,"resolved expedition")
	for type: String in ["win","quest"]:
		for n: int in range(1,8):
			var band:=0 if n<=3 else (1 if n<=5 else 2)
			var award:=RPG.reward(actor(),"difficulty",type,n)
			var expected: int=[50,65,80][band] if type=="win" else [35,45,55][band]
			check(award.earned==expected,"difficulty "+type+" "+str(n))

func lifetime() -> void:
	for type: String in ["quest","win"]:
		var hero:=actor()
		var earned:=0
		var gear_steps:=0
		var last:=RPG.stats(hero)
		for index: int in range(1,100):
			var result:=RPG.reward(hero,type+":"+str(index),type,1 if type=="quest" else 7)
			earned+=int(result.earned)
			if not result.upgraded.is_empty():gear_steps+=1
			var profile:=RPG.stats(hero)
			check(profile.xp==earned and profile.xp<=2700 and profile.level<=10,"capped total")
			check(profile.power>=last.power and profile.gearPower>=last.gearPower,"monotonic profile")
			check(profile.attackMultiplier<=2.4 and profile.maxHp<=47,"bounded individual strength")
			check(RPG.cover_power(hero,true)<=6,"bounded help")
			if index==42:
				hero=JSON.parse_string(JSON.stringify(hero))
				RPG.prepare(hero)
				check(RPG.reward(hero,type+":1",type).earned==0,"oldest paid entry survives save")
			last=profile
		check(gear_steps==12 and earned==2700,"all grade changes and exact final XP")
		check(last.gear=={"head":4,"body":4,"weapon":4,"shield":4},"four grades, no overflow")
		check(last.atCap and last.remaining==0 and last.nextUpgrade=="" and last.upgradeXp==0,"completed progression")
		check(hero.xpEvents.size()<=78,"bounded receipt ledger")
		var stable:=hero.duplicate(true)
		check(RPG.reward(hero,"late-win","win").earned==0 and stable==hero,"no farming after cap")

func gear() -> void:
	for age: int in 7:
		var hero:=actor(age)
		var base:=RPG.stats(hero)
		for style: String in Wardrobe.options(age):
			var styled:=actor(age,style)
			var dressed:=RPG.stats(styled)
			check(dressed==base,"cosmetic presets do not boost stats, age "+str(age)+" "+style)
			styled.kitPattern.erase("armour_forge")
			styled.kitPattern.erase("forge_helmet")
			styled.kitPattern.shield_mark="sun"
			styled.kitPattern.edging="indigo"
			check(RPG.stats(styled)==dressed,"unchanged by removing all forged detail")
		for field: String in ["head","body"]:
			var available: Array=RPG.Issue.CAPS[age] if field=="head" else RPG.Issue.ARMOUR[age]
			for item: String in available:
				var altered:=hero.duplicate(true)
				altered.kitPattern[field]=item
				var preview:=RPG.stats(altered)
				check(preview.headDefense>0 and preview.bodyDefense>0 and preview.maxHp<=47,"legal base rating "+item)
	var bronze:=actor()
	var normal:=RPG.stats(bronze)
	bronze.kitPattern.body="mil_leather_cuirass"
	var light:=RPG.stats(bronze)
	check(normal.defense==light.defense+1 and light.attack==normal.attack+1 and light.power==normal.power,"light and heavy trade-off")
	bronze.kitPattern={"body":"mil_plate_cuirass","head":"mil_great_helm"}
	check(RPG.stats(bronze)==normal,"future cut rejected for Bronze Age")
	for slot: String in RPG.SLOTS:
		var fitted:=actor()
		fitted.gear={slot:4}
		var upgraded:=RPG.stats(fitted)
		check(upgraded.gearPower>normal.gearPower,"active slot contributes "+slot)
		check((upgraded.attack>normal.attack)==(slot=="weapon"),"offensive slot isolated")
		check((upgraded.maxHp>normal.maxHp)==(slot!="weapon"),"defence slots contribute HP")
	var corrupt:=actor()
	corrupt.merge({"xp":NAN,"level":100,"gear":{"weapon":INF,"body":-50,"head":"4","shield":1e9,"wings":44},
		"xpEvents":false,"wins":-1,"quests":"9"},true)
	RPG.prepare(corrupt)
	check(corrupt.level==1 and corrupt.xp==0 and corrupt.gear=={"weapon":1,"body":1,"head":1,"shield":4},"malformed save bounded")
	check(corrupt.wins==0 and corrupt.quests==0 and corrupt.xpEvents.is_empty(),"malformed record recovered")

func expedition() -> void:
	var hero:=actor()
	RPG.prepare(hero)
	var city:={"id":1,"name":"Taaramäe","team":0,"c":5,"r":7,
		"economy":{"buildings":[],"realms":[{"resources":{"bread":100.},"pop":8}]}}
	var raid:={"id":"west@80","age":1,"to":1,"from":"west","fc":2,"fr":7,"start":80.,
		"eta":30.,"pressure":4,"heroCoverV1":{"id":hero.id,"name":hero.name,"power":RPG.cover_power(hero,true)}}
	var state:={"cities":[city],"time":100.,"ages":[1],"landmarks":[],"raidsV276":[raid],
		"roamingHeroesV1":{"heroes":[hero]}}
	check(RPG.cover_power(hero)==3 and RPG.cover_power(hero,true)==4,"initial cover and aid")
	Raids.tick(state,1.,false)
	check(hero.xp==0 and state.raidsV276.size()==1,"no XP simply for accepting or arriving")
	state.time=111.
	Raids.tick(state,1.,false)
	check(hero.xp==45 and hero.quests==1 and state.raidsV276.is_empty(),"actual non-capital raid result pays once")
	state.raidsV276.append(raid.duplicate(true))
	Raids.tick(state,1.,false)
	check(hero.xp==45 and hero.quests==1,"replayed raid blocked")
	var strong:=raid.duplicate(true)
	strong.pressure=6
	strong.id="east@81"
	state.raidsV276.append(strong)
	Raids.tick(state,1.,false)
	check(hero.xp==45 and city.economy.realms[0].resources.bread<100.,"failed expedition does not award XP")
	for i: int in 15:RPG.reward(hero,"path:"+str(i),"win",4)
	check(RPG.cover_power(hero)>3,"progress helps world encounters")
	strong.heroCoverV1.power=RPG.cover_power(hero,true)
	strong.capital_assault=true
	check(not Raids.defence(state,city,1,strong).full,"hero never replaces capital protection")

func refit() -> void:
	var hero:=actor()
	hero.c=5;hero.r=7;hero.age=1
	var stock:={"iron":3.}
	var city:={"id":1,"name":"Taaramäe","team":0,"c":5,"r":7,
		"economy":{"buildings":[],"realms":[{"resources":stock}]}}
	var state:={"cities":[city],"time":100.,"ages":[2],"landmarks":[],"roamingHeroesV1":{"heroes":[hero]}}
	Campaign.ensure(state,hero)
	check(not Campaign.refit_for_age(state,hero,city) and hero.age==1 and stock.iron==3.,"refit needs level two")
	RPG.reward(hero,"battle:1")
	RPG.reward(hero,"battle:2")
	var old:=RPG.stats(hero)
	var old_kit: Dictionary=hero.kitPattern.duplicate(true)
	var old_unit:=RPG.battle_unit(hero,0,hero.kind)
	stock.iron=2.
	check(not Campaign.refit_for_age(state,hero,city) and stock.iron==2. and hero.kitPattern==old_kit,"refit needs actual materials")
	stock.iron=3.
	check(Campaign.refit_for_age(state,hero,city) and hero.age==2 and hero.kind=="infantry" and stock.iron==0.,"refit at home consumes stock exactly once")
	var refreshed:=RPG.stats(hero)
	check(old.xp==refreshed.xp and old.gear==refreshed.gear,"personal grades survive refit")
	check(not Campaign.refit_for_age(state,hero,city) and stock.iron==0. and RPG.reward(hero,"battle:1").earned==0,"no item or XP duplication")
	var new_unit:=RPG.battle_unit(hero,0,hero.kind)
	var old_value:=float(Tactics.tactical_stats(Economy.data.troops[old_unit.kind],old_unit).dmg)
	var new_value:=float(Tactics.tactical_stats(Economy.data.troops[new_unit.kind],new_unit).dmg)
	check(new_value>old_value and is_equal_approx(new_unit.heroAttackMultiplier,old_unit.heroAttackMultiplier),"later era carrier upgrades only its native damage, not the hero multiplier")
	check(refreshed.defense==old.defense+1 and refreshed.maxHp==old.maxHp+1 and refreshed.attack==old.attack,"iron refit shows one defense and HP step")
	print("HERO_REFIT old=",old_unit.kind," refreshed=",new_unit.kind," xp=",refreshed.xp," tier=",refreshed.gear.weapon)

func combat() -> void:
	var hero:=actor()
	var kind: String=hero.kind
	var def: Dictionary=Economy.data.troops[kind]
	var count:=State.soldier_count({"kind":kind})
	var ordinary:={"kind":kind,"team":1,"armyId":0,"grade":"standard","menCount":1,
		"hp":float(def.hp)/count,"maxHp":float(def.hp)/count}
	var before:=ordinary.duplicate(true)
	RPG.prepare(ordinary)
	check(RPG.reward(ordinary,"battle:1").earned==0 and ordinary==before,"ordinary unit entirely untouched")
	var base:=Tactics.tactical_stats(def,ordinary)
	check(is_same(RPG.battle_stats(base,ordinary),base) and base.dmg==def.dmg,"ordinary attack unchanged")
	var unit:=RPG.battle_unit(hero,0,kind)
	var initial:=RPG.stats(hero)
	check(unit.menCount==1 and unit.maxHp==initial.maxHp and unit.heroId==0,"hero is just one person")
	check(is_equal_approx(Tactics.tactical_stats(def,unit).dmg/def.dmg,initial.attackMultiplier),"hero rating reaches actual game statistics")
	check(State.soldier_count(unit)==count,"damage divisor remains normal formation count")
	var active:=RPG.battle_unit(hero,0,kind)
	var battle:=State.create({"c":3,"r":6},[active,ordinary])
	var squad: Dictionary=battle.squads[0]
	check(squad.heroId==0 and squad.heroLevel==1 and squad.menCount==1,"identity survives squad construction")
	var simulation:=Sim.new()
	for i: int in 3500:
		simulation.step(battle,.1)
		if battle.get("result")!=null:break
	check(squad.men.size()==1 and battle.squads[1].men.size()==1,"one person per side")
	check(battle.get("winnerTeam")==0 and float(squad.damageDealt)>0. and float(squad.hp)>0.,"real encounter resolved by simulation")
	var state:={"roamingHeroesV1":{"heroes":[hero]},"time":180.}
	Campaign.identify_battle(state,battle)
	var changes:=Campaign.settle_battle(state,battle)
	check(changes.size()==1 and changes[0].earned==50 and hero.wins==1,"campaign settles one actual win")
	var copy: Dictionary=JSON.parse_string(JSON.stringify(battle))
	copy.erase("heroRewardsAppliedV1")
	check(Campaign.settle_battle(state,copy).is_empty() and hero.xp==50,"reloaded encounter cannot be harvested twice")
	var fitted:=RPG.battle_unit(hero,0,kind)
	check(Tactics.tactical_stats(def,fitted).dmg>Tactics.tactical_stats(def,active).dmg,"upgraded weapon changes next battle")
	check(ordinary==before,"enemy unit source unaffected by progression")
	print("HERO_DUEL time=",battle.elapsed," hp=",squad.hp," dealt=",squad.damageDealt," xp=",hero.xp," grade=",hero.gear.weapon)

func run() -> void:
	curve()
	lifetime()
	gear()
	expedition()
	refit()
	combat()
	print("HERO_PROGRESSION checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
