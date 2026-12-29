extends RefCounted
## Physical counters shared by the player and independent travellers.
## The visitor selects a reachable building. This module rechecks the town,
## shop, era, whole order, purse and capacity at the moment of exchange.
const Kit = preload("res://scripts/player_kit.gd")
const Economy = preload("res://data/economy.json")
const Buildings = preload("res://data/build_rules.json")
const VENDORS := {
	"hall":"Town hall", "market":"Market", "trading_post":"Trading post",
	"merchant_house":"Merchant house", "hunter":"Hunter's lodge", "fisher":"Fishing hut",
	"farm":"Farm", "bakery":"Bakery", "taberna":"Taberna", "inn":"Inn", "tavern":"Tavern",
	"lumber":"Timber camp", "quarry":"Quarry", "saw":"Carpenter", "tailor":"Tailor",
	"tannery":"Tannery", "weaver":"Weaving workshop", "bronze_foundry":"Bronze foundry",
	"smelter":"Smelter", "smith":"Smithy", "archery":"Archery range",
	"crossbow_range":"Crossbow range", "barracks":"Barracks", "powdermill":"Powder mill",
	"master_workshop":"Master workshop", "workshop":"Workshop", "armor_workshop":"Armour workshop",
	"guildhall":"Guildhall", "infirmary":"Infirmary",
}
const BRONZE := ["sword_leaf","mace_bronze","spear_bronze","axe_bronze","mil_bronze_helmet","mil_bronze_cuirass","round_shield"]
const FORGED := ["gladius","axe_bearded","spear_iron","warhammer","arming_sword","sabre","musket","rifle","carbine"]
const BOWS := ["bow_self","bow_composite","bow_long"]
const HIDES := ["stone_fur_hood","mil_hide_armor","hide_shield","hide_boots","march_boots","field_boots"]
const STONE := ["club_wood","axe_stone","knife_flint","spear_flint"]
const SUPPLIES := ["ration","bandage","salve"]

# Public stock per personal item. Only these unmodified materials can go
# straight back to the public store on sale. No reverse crafting on resale.
const MATERIALS := {
	"wood":{"wood":1.}, "flint":{"stone":.25}, "game":{"meat":1.},
	"hide":{"raw_hide":1.}, "cloth":{"cloth":.25}, "bronze":{"bronze":1.},
	"iron":{"iron":1.}, "powder":{"gunpowder":.25},
}
# One finished piece, or one round of ammunition. The smith can also issue
# an actual finished weapon from public stock instead of working fresh metal.
const INPUTS := {
	"ration":{"bread":1.}, "bandage":{"cloth":.25}, "salve":{"honey":.5,"cloth":.25},
	"club_wood":{"wood":1.}, "sword_leaf":{"bronze":2.,"wood":.5},
	"mace_bronze":{"bronze":2.,"wood":1.}, "bow_composite":{"wood":2.,"raw_hide":2.},
	"gladius":{"iron":2.,"wood":.5}, "bow_long":{"wood":3.,"raw_hide":1.},
	"arming_sword":{"iron":2.,"wood":.5}, "crossbow":{"iron":1.,"plank":1.,"raw_hide":1.},
	"sabre":{"iron":2.,"wood":.5}, "musket":{"iron":2.,"plank":1.},
	"rifle":{"steel":2.,"plank":1.}, "carbine":{"steel":2.,"machines":1.},
	"stone_fur_hood":{"raw_hide":1.}, "mil_hide_armor":{"raw_hide":3.},
	"mil_bronze_helmet":{"bronze":1.}, "mil_bronze_cuirass":{"bronze":3.,"raw_hide":1.},
	"mil_iron_riveted_helm":{"iron":1.}, "mil_mail_shirt":{"iron":3.,"cloth":.5},
	"mil_kettle_hat":{"iron":1.}, "mil_mail_hauberk":{"iron":4.,"cloth":1.},
	"mil_morion":{"iron":2.}, "mil_plate_cuirass":{"iron":4.,"tanned_hide":1.},
	"mil_shako":{"wool_cloth":.5,"tanned_hide":.25}, "mil_team_coat":{"cloth":2.},
	"mil_combat_helmet":{"steel":1.,"cloth":.5}, "mil_plate_carrier":{"cloth":2.,"steel":2.},
	"round_shield":{"wood":2.,"raw_hide":1.}, "boss_shield":{"iron":1.,"wood":2.},
	"heater_shield":{"iron":1.,"plank":2.}, "march_boots":{"tanned_hide":1.},
	"field_boots":{"tanned_hide":1.,"cloth":.5},
}

static func _t(key:String)->String:
	return TranslationServer.translate(key,"player_hero")

static func open(b:Dictionary,team:int)->bool:
	var site:String=b.get("type","")
	if not VENDORS.has(site) or int(b.get("team",team))!=team or team<0:return false
	if not b.get("ready",false) or float(b.get("hp",0))<=0. or b.get("virtual",false):return false
	if b.get("shopClosed",false) or b.get("disabled",false):return false
	# Some older saves have not run their first assignment review yet.
	var workers:int=Economy.data.buildings.get(site,{}).get("workers",0)
	return workers==0 or float(b.get("assigned",workers))>=.25

static func sites(town:Dictionary)->Array[String]:
	var result:Array[String]=[]
	for b:Dictionary in town.get("economy",{}).get("buildings",[]):
		var site:String=b.get("type","")
		if not result.has(site) and open(b,int(town.get("team",-1))):result.append(site)
	return result

static func can_craft_at(id:String,site:String)->bool:
	if not Kit.Items.RECIPES.has(id):return false
	if site in ["workshop","master_workshop","smith"]:return true
	match id:
		"spear_bronze","axe_bronze":return site=="bronze_foundry"
		"axe_bearded","spear_iron","warhammer":return false
		"bolt":return site in ["archery","crossbow_range"]
		"shot":return site=="powdermill"
	return true

static func can_repair_at(site:String)->bool:
	return site in ["hall","hunter","saw","tailor","tannery","bronze_foundry","smith",
		"archery","crossbow_range","barracks","master_workshop","workshop","armor_workshop","guildhall"]

static func _offers(site:String,id:String)->bool:
	var d:=Kit.item(id)
	if d.is_empty() or d.keepsake:return false
	match site:
		"hall":return id in ["ration","arrow","club_wood","knife_flint"]
		"market","trading_post","merchant_house":return id in SUPPLIES or MATERIALS.has(id) or d.kind=="ammo"
		"hunter":return id in BOWS or id in STONE or id in HIDES or id in ["arrow","hide","game","ration","salve"]
		"farm","fisher","bakery","inn","tavern","taberna":return id=="ration"
		"lumber":return id=="wood"
		"quarry":return id=="flint"
		"saw":return id in BOWS or id in ["wood","arrow","club_wood","round_shield"]
		"tailor":return id in ["cloth","bandage","hide"] or (d.kind=="armor" and d.slot!="shield")
		"tannery":return id in HIDES or id=="hide"
		"weaver":return id in ["cloth","bandage"]
		"bronze_foundry":return id in BRONZE or id=="bronze"
		"smelter":return id=="iron"
		"smith":return id in BRONZE or id in FORGED or id in ["crossbow","iron","bronze","bolt","shot","boss_shield","heater_shield"]
		"archery","crossbow_range":return id in BOWS or id in ["crossbow","arrow","bolt"]
		"barracks":return d.slot=="shield" or d.kind=="ammo"
		"powdermill":return id in ["powder","shot"]
		"master_workshop","workshop":return d.kind in ["armor","weapon","ammo"]
		"armor_workshop":return d.kind=="armor"
		"guildhall":return id in FORGED or id in BOWS or d.kind=="armor"
		"infirmary":return id in ["bandage","salve"]
	return false

# Districts share the same public store and quote sheet as the parent city.
# The vendor must nevertheless stand on the tile where the traveller stops.
static func _counter(state:Dictionary,town:Dictionary,p:Dictionary,site:String)->Dictionary:
	if not VENDORS.has(site) or float(p.get("hp",0))<=0.:return {}
	var team:=int(town.get("team",-1))
	var economy:Dictionary=town.get("economy",{})
	var realms:Array=economy.get("realms",[])
	if team<0 or team>=realms.size() or not realms[team].get("resources") is Dictionary:return {}
	var owner:=town
	if town.has("districtOf"):
		owner={}
		for city:Dictionary in state.get("cities",[]):
			if city.get("id")!=town.districtOf or int(city.team)!=team:continue
			var key:="%d:%d"%[town.c,town.r]
			if is_same(city.get("districts",{}).get(key),town):owner=city
			break
		var parent_realms:Array=owner.get("economy",{}).get("realms",[])
		if team>=parent_realms.size() or not is_same(parent_realms[team],realms[team]):return {}
	var ages:Array=state.get("ages",[])
	var era:=int(ages[team]) if team<ages.size() else 0
	if era<int(Buildings.data.age.get(site,0)):return {}
	var age:=mini(era,int(p.get("age",era)))
	if age<0:return {}
	for b:Dictionary in economy.get("buildings",[]):
		if b.get("type")==site and open(b,team):
			return {"age":age,"owner":owner,"realm":realms[team],"wallet":realms[team].resources}
	return {}

# Only a live town may exchange property. A quote copied when the menu
# opened must not turn a stale town snapshot into a second warehouse.
static func _live(state:Dictionary,shop:Dictionary)->bool:
	if shop.is_empty():return false
	if not state.has("cities"):return true
	for city:Dictionary in state.cities:
		if is_same(city,shop.owner):return true
	return false

static func stock(state:Dictionary,town:Dictionary,p:Dictionary,site:String)->Array[String]:
	var result:Array[String]=[]
	var shop:=_counter(state,town,p,site)
	if not shop.is_empty():
		for id:String in Kit.shop(shop.age):
			if _offers(site,id):result.append(id)
	return result

static func _inputs(id:String,site:String)->Dictionary:
	if id=="ration":
		match site:
			"hunter":return {"meat":1.}
			"farm":return {"grain":1.5}
			"fisher":return {"fish":1.}
	if MATERIALS.has(id):return MATERIALS[id]
	if INPUTS.has(id):return INPUTS[id]
	# Standard personal recipes and batch sizes also govern workshop inputs.
	var cost:Dictionary={}
	for material:String in Kit.Items.RECIPES[id]:
		var lot:Dictionary=MATERIALS[material]
		var key:String=lot.keys()[0]
		cost[key]=float(lot[key])*int(Kit.Items.RECIPES[id][material])/int(Kit.Items.BATCH.get(id,1))
	return cost

static func _available(wallet:Dictionary,cost:Dictionary)->int:
	var count:=2147483647
	for key:String in cost:
		var held:=float(wallet.get(key,0.))
		# Five rounds share one bar. Repeated subtraction of 0.2 must not
		# leave the final round looking one floating-point step too costly.
		if not is_finite(held) or held<=0.:return 0
		count=mini(count,floori((held+.00000001)/float(cost[key])))
	return 0 if cost.is_empty() else count

static func _debit(wallet:Dictionary,cost:Dictionary)->void:
	for key:String in cost:wallet[key]=maxf(0.,float(wallet[key])-float(cost[key]))

# Apply the town's current order prices. Before its first market review a
# stock unit is worth one gold. Base retail covers that first gold per unit.
# The floor keeps even cross-town buy/craft/resell loops at a loss.
static func _price(owner:Dictionary,cost:Dictionary,base:int)->int:
	var units:=0.
	var local:=0.
	var quotes:Dictionary=owner.get("localQuotes",{})
	for key:String in cost:
		units+=float(cost[key])
		local+=float(quotes.get(key,1.))*float(cost[key])
	return maxi(base,ceili(local+maxf(0.,base-units)))

static func _source(shop:Dictionary,id:String,site:String)->Dictionary:
	var wallet:Dictionary=shop.wallet
	var inputs:=_inputs(id,site)
	var finished:=int(shop.realm.get("outfitterGoods",{}).get(id,0))
	if finished>0:
		return {"price":_price(shop.owner,inputs,Kit.item(id).price),"available":finished,"inputs":{},"finished":true}
	# A counter issues either an existing finished piece or one set of
	# ingredients. Alternative stocks are never debited together.
	var choices:Array[Dictionary]=[]
	var d:=Kit.item(id)
	if id in FORGED or (id in BRONZE and d.kind=="weapon"):
		choices.append({"fine_weapon":1.})
		if d.age>=2:choices.append({"weapons":1.})
	elif d.kind=="armor" and d.age>=1:
		choices.append({"fine_armour":1.})
	if id=="ration" and site in ["market","trading_post","merchant_house","taberna","inn","tavern","hall"]:
		choices.append({"meat":1.})
		choices.append({"fish":1.})
	if id in ["mil_shako","mil_team_coat"]:choices.append({"fine_garments":1.})
	if inputs.has("raw_hide"):
		var leather:=inputs.duplicate()
		leather.tanned_hide=leather.raw_hide
		leather.erase("raw_hide")
		choices.append(leather)
	choices.append(inputs)
	for choice:Dictionary in choices:
		var available:=_available(wallet,choice)
		if available>0:
			return {"price":_price(shop.owner,choice,d.price),"available":available,"inputs":choice,"finished":false}
	return {"price":_price(shop.owner,inputs,d.price),"available":0,"inputs":inputs,"finished":false}

static func quote(state:Dictionary,town:Dictionary,p:Dictionary,site:String,id:String)->Dictionary:
	if _offers(site,id):
		var shop:=_counter(state,town,p,site)
		if not shop.is_empty() and int(Kit.item(id).age)<=shop.age:return _source(shop,id,site)
	return {"price":0,"available":0,"inputs":{},"finished":false}

static func buy(state:Dictionary,town:Dictionary,p:Dictionary,site:String,id:String)->String:
	var shop:=_counter(state,town,p,site)
	if not _live(state,shop) or not _offers(site,id) or int(Kit.item(id).age)>shop.age:return _t("Not stocked here.")
	var offer:=_source(shop,id,site)
	if offer.available<=0:return _t("Sold out in this town.")
	if int(p.gold)<offer.price:return _t("Not enough gold.")
	if not Kit.add(p,id):return _t("Not enough pack space.")
	if offer.finished:
		var goods:Dictionary=shop.realm.outfitterGoods
		goods[id]=int(goods[id])-1
		if goods[id]==0:goods.erase(id)
	else:
		_debit(shop.wallet,offer.inputs)
	p.gold-=offer.price
	shop.wallet.gold=float(shop.wallet.get("gold",0.))+offer.price
	return _t("Bought %s for %d gold.")%[Kit.title(id),offer.price]

# Mend the principal material. A partial repair still consumes a quarter
# lot. The visit restores a whole piece once, including a broken one.
static func _repair_order(shop:Dictionary,p:Dictionary,site:String,uid:int)->Dictionary:
	var base:=Kit.repair_price(p,uid)
	if shop.is_empty() or base<=0 or not can_repair_at(site):return {}
	var s:=Kit.stack(p,uid)
	if not _offers(site,s.id) or int(Kit.item(s.id).age)>shop.age:return {}
	var materials:=_inputs(s.id,site)
	var key:String=materials.keys()[0]
	var cost:Dictionary={}
	cost[key]=maxf(.25,ceili(float(materials[key])*(100.-s.wear)/50.)*.25)
	if key=="raw_hide" and _available(shop.wallet,cost)==0:cost={"tanned_hide":cost[key]}
	if _available(shop.wallet,cost)==0:return {}
	return {"price":_price(shop.owner,cost,base),"inputs":cost}

static func repair_price(state:Dictionary,town:Dictionary,p:Dictionary,site:String,uid:int)->int:
	# Travellers compare several counters. Skip scanning the entire building
	# list for a business that cannot service this piece in the first place.
	if not can_repair_at(site) or not _offers(site,Kit.stack(p,uid).get("id","")):return 0
	return int(_repair_order(_counter(state,town,p,site),p,site,uid).get("price",0))

static func repair(state:Dictionary,town:Dictionary,p:Dictionary,site:String,uid:int)->String:
	var shop:=_counter(state,town,p,site)
	var order:=_repair_order(shop,p,site,uid)
	if order.is_empty() or not _live(state,shop):return _t("No suitable workshop or repair supplies here.")
	if int(p.gold)<order.price:return _t("Not enough gold.")
	var s:=Kit.stack(p,uid)
	_debit(shop.wallet,order.inputs)
	shop.wallet.gold=float(shop.wallet.get("gold",0.))+order.price
	p.gold-=order.price
	s.wear=100
	return _t("Repaired %s for %d gold.")%[Kit.title(s.id),order.price]

static func _bid(shop:Dictionary,p:Dictionary,site:String,uid:int)->Dictionary:
	var bid:=Kit.sell_price(p,uid)
	if shop.is_empty() or bid<=0:return {}
	var s:=Kit.stack(p,uid)
	if not _offers(site,s.id) or int(Kit.item(s.id).age)>shop.age:return {}
	var retail:=_price(shop.owner,_inputs(s.id,site),int(Kit.item(s.id).price))
	# Scarcity can raise a town's bid, but never above its resale ceiling.
	var intact:=maxi(1,floori(minf(retail*.35,Kit.item(s.id).price*.45)))
	bid=mini(bid,intact)
	# Keep intact goods separate from city raw materials. A merchant cannot
	# restock a worn blade at full strength unless a real repair is paid for.
	var cost:Dictionary={}
	if int(s.wear)<100:
		var order:=_repair_order(shop,p,site,uid)
		if order.is_empty():return {}
		cost=order.inputs
		bid=mini(bid,intact-int(order.price))
	if bid<=0 or float(shop.wallet.get("gold",0.))<bid or int(p.gold)>Kit.MAX_GOLD-bid:return {}
	if not _raw(s.id) and int(shop.realm.get("outfitterGoods",{}).get(s.id,0))>=50:return {}
	return {"price":bid,"inputs":cost}

# Cured hide can originate from raw or tanned local stock. Buying it back
# stocks a personal hide, so it cannot change the grade of public leather.
static func _raw(id:String)->bool:
	return id!="hide" and MATERIALS.has(id)

static func sell_price(state:Dictionary,town:Dictionary,p:Dictionary,site:String,uid:int)->int:
	if not _offers(site,Kit.stack(p,uid).get("id","")):return 0
	return int(_bid(_counter(state,town,p,site),p,site,uid).get("price",0))

static func sell(state:Dictionary,town:Dictionary,p:Dictionary,site:String,uid:int)->String:
	if Kit.is_equipped(p,uid):return _t("Unequip it first.")
	var shop:=_counter(state,town,p,site)
	var bid:=_bid(shop,p,site,uid)
	if bid.is_empty() or not _live(state,shop):return _t("No buyer for this item here.")
	var s:=Kit.stack(p,uid)
	var id:String=s.id
	Kit._take(p,s)
	_debit(shop.wallet,bid.inputs)
	if _raw(id):
		for key:String in MATERIALS[id]:
			shop.wallet[key]=float(shop.wallet.get(key,0.))+float(MATERIALS[id][key])
	else:
		if not shop.realm.has("outfitterGoods"):shop.realm.outfitterGoods={}
		var goods:Dictionary=shop.realm.outfitterGoods
		goods[id]=int(goods.get(id,0))+1
	shop.wallet.gold=float(shop.wallet.gold)-bid.price
	p.gold+=bid.price
	return _t("Sold %s for %d gold.")%[Kit.title(id),bid.price]
