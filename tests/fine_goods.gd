extends SceneTree
## Fine goods: era recipes, reserves and caps, paused lines, heroes buying
## master-made gear with their own gold and what the gear does for them.
const Fine=preload("res://scripts/fine_goods.gd")
const Access=preload("res://scripts/market_access.gd")
const Life=preload("res://scripts/hero_life.gd")
const Progression=preload("res://scripts/hero_progression.gd")
const Campaign=preload("res://scripts/hero_campaign.gd")
const Merchants=preload("res://scripts/world_merchants.gd")
const Goods=preload("res://scripts/market_art.gd")

var failures:=0
var checks:=0

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func _initialize() -> void:
	var economy: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/economy.json"))
	var needs: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/city_needs.json"))
	for product: String in Fine.RECIPES:
		check(economy.resource_names.has(product) and product in economy.material_keys,"%s has a name and a store"%product)
		check(needs.goods.has(product),"%s is a known good"%product)
		check(float(Merchants.UNIT_VALUE.get(product,0.0))>=5.0,"%s is worth more than ordinary goods"%product)
		check(Goods.texture(product)!=null,"%s has an icon"%product)
		for variant: Dictionary in Fine.RECIPES[product]:
			for site: String in variant.works:check(economy.buildings.has(site),"%s workshop %s exists"%[product,site])
			for good: String in variant.inputs:check(economy.resource_names.has(good),"%s input %s exists"%[product,good])
	for item: String in Fine.LUXURIES:check(item in Access.EXTRAS,"%s is sold at market"%item)
	# Era recipes: bronze in the Bronze Age, finished weapons in the Iron Age, none in the Stone Age.
	check(Fine.recipe("fine_weapon",0).is_empty(),"no master weapons in the Stone Age")
	check(Fine.recipe("fine_weapon",1).inputs.has("bronze"),"Bronze Age master weapons are bronze")
	check(Fine.recipe("fine_weapon",2).inputs.has("weapons"),"Iron Age master weapons start from weapons")
	check(Fine.recipe("spiced_wine",2).is_empty() and not Fine.recipe("spiced_wine",3).is_empty(),"spiced wine waits for spices")
	# Production keeps a reserve, stops at the cap and needs the workshop.
	var city:={"pausedLines":{}}
	var stock:={"weapons":10.0,"iron":20.0,"tanned_hide":2.0,"wool_cloth":3.0,"pottery":100.0}
	Fine.produce(city,2,10,{"smith":1,"tailor":1},stock)
	check(float(stock.get("fine_weapon",0.0))==3.0 and float(stock.weapons)==4.0,"weapons: cap 3 and a reserve kept (%s)"%str(stock))
	check(float(stock.get("fine_armour",0.0))==0.0,"armour waits for spare hide")
	check(float(stock.get("travel_cloak",0.0))==0.0 and float(stock.wool_cloth)==3.0,"cloth below the reserve stays for families")
	check(float(stock.get("painted_pottery",0.0))==0.0,"no kiln, no painted pottery")
	Fine.produce(city,2,1,{"pottery_kiln":2},stock)
	check(float(stock.painted_pottery)==2.0 and float(stock.pottery)==96.0,"two kilns paint two pots a minute")
	city.pausedLines.painted_pottery=true
	Fine.produce(city,2,5,{"pottery_kiln":2},stock)
	check(float(stock.painted_pottery)==2.0,"a paused line makes nothing")
	# A town's whole minute step runs the fine lines too.
	var town:={"id":1,"name":"Town","team":0,"c":10,"r":10,"economy":{"realms":[{"resources":{"weapons":8.0,"iron":2.0,"plank":0.0,"gold":0.0}}]},"familyAccounts":{}}
	Access.produce(town,2,60.0,[{"type":"smith","ready":true,"hp":100,"assigned":2}],999.0,"temperate")
	check(float(town.economy.realms[0].resources.get("fine_weapon",0.0))>=1.0,"the market step makes master weapons (%s)"%str(town.economy.realms[0].resources))
	# A hero with a full purse buys what the town has and pays the town.
	var state:={"time":0.0,"ages":[2],"cities":[town],"heroQuestsV1":{"stories":[]},"roamingHeroesV1":{"heroes":[],"origins":["1"]},"mythicWorld":{"sites":[],"raids":[]},"shipments":[]}
	var hero:={"id":0,"name":"Reed","age":2,"c":10,"r":10,"home":1,"phase":"roam","path":[],"progress":0.0,"ready":0.0,"loyalty":{},"scout":0,"foodV1":5.0}
	Campaign.ensure(state,hero)
	var Arms=preload("res://scripts/hero_arms.gd")
	var before:=Progression.stats(hero)
	Life.Pack.pay(hero,40)
	check(not Life.wants_gear(state,hero),"a level 1 hero cannot step up a tier")
	hero.xp=Progression.xp_for_level(3)
	var store: Dictionary=town.economy.realms[0].resources
	var gold_before:=float(store.gold)
	var made:=float(store.fine_weapon)
	check(Life.wants_gear(state,hero) and Life.needs_town(state,hero),"a level 3 hero with gold heads for a better weapon")
	var lines:=Life.visit(state,hero,2.0)
	var paid:=Arms.price("weapon",2)
	check(Arms.tier(hero,"weapon")==2 and int(hero.questGold)==40-paid,"the hero pays for tier 2 (%s)"%str(lines))
	check(float(store.gold)-gold_before==float(paid) and float(store.fine_weapon)==made-1.0,"the town gets the gold and loses one master weapon")
	check(not town.get("talesV1",[]).is_empty(),"the purchase becomes a tavern tale")
	hero.xp=Progression.xp_for_level(3);hero.level=3
	check(int(Progression.stats(hero).attack)>int(before.attack),"a better weapon adds attack")
	Life.visit(state,hero,3.0)
	check(Arms.tier(hero,"weapon")<=3,"one tier per visit, never above the level")
	# A cloak lengthens the road and shortens rest.
	var road:=Life.route_limit(hero,12)
	hero.fineGearV1={"travel_cloak":true}
	check(Life.route_limit(hero,12)==road+2,"a cloak lets a hero travel 2 tiles further")
	state.time=100.0
	Life.wound(state,hero)
	check(is_equal_approx(float(hero.recoverUntil),100.0+Life.WOUND_SECONDS*.75),"a cloak shortens rest after a wound")
	# The figure shows what was bought.
	var dressed:=Campaign.look(state,hero)
	check(dressed.kit.get("cloak",false),"the cloak changes the look (%s)"%str(dressed.kit))
	var body: Node3D=preload("res://scripts/human_factory.gd").create("man",2,"",1,0,str(dressed.kind),"standard",str(dressed.grade),dressed.kit)
	root.add_child(body)
	check(preload("res://scripts/world_marker_models.gd").hold_weapon(body,str(dressed.weapon),int(dressed.weaponTier),dressed.kit) and body.find_child("MasterWeapon",true,false)!=null,"the map figure holds the weapon")
	body.free()
	print("FINE_GOODS checks=%d failures=%d"%[checks,failures])
	quit(1 if failures>0 else 0)
