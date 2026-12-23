extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## House title and town permission rules, and what a family will pay for the
## rented house it lives in. Rent and taxes are collected elsewhere.
const District=preload("res://scripts/district_context.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Budget=preload("res://scripts/house_family_budget.gd")

## A family values a house at what it would cost to build again with the
## period's materials at the family market's prices, worn down by damage.
## A home inside a standing town wall is worth a quarter more. Owning ends the
## rent, so the family pays up to a third above that value, and it keeps a
## small reserve for food.
const WALLED_PREMIUM:=1.25
const OWNING_PREMIUM:=4.0/3.0
const BUYER_RESERVE:=3.0
const FULL_HP:=350.0

static func house_value(building:Dictionary,walled:=false)->float:
	var cost:Dictionary=Economy.DATA.data.buildings.get("house",{}).get("cost",{}).duplicate()
	if int(building.get("houseUpgradeLevelV218",0))>=1:
		for good:String in cost:cost[good]=float(cost[good])*2.
	var value:=Budget.price(cost)
	value*=clampf(float(building.get("hp",FULL_HP))/FULL_HP,.4,1.)
	if walled:value*=WALLED_PREMIUM
	return snappedf(value,.5)

static func highest_offer(value:float)->float:
	return snappedf(value*OWNING_PREMIUM,.5)

static func builds_allowed(parent:Dictionary)->bool:
	return bool(parent.get("privateHomeConstruction",true))

# Older saves could set residentialGrowth without a player decision.
# Only a fresh, explicit town setting can delegate new home plots.
static func auto_plots_allowed(parent:Dictionary)->bool:
	if int(parent.get("team",-1))==0:return bool(parent.get("playerAutoHomePlots",false))
	return bool(parent.get("residentialGrowth",int(parent.get("team",-1))>0))

static func set_auto_plots_allowed(parent:Dictionary,enabled:bool)->void:
	if int(parent.team)!=0:return
	parent.playerAutoHomePlots=enabled
	withdraw_disabled_auto_plots(parent)

static func is_automatic_home_offer(lot:Dictionary)->bool:
	return lot.get("type","")=="house" and bool(lot.get("plannedByCity",false))

static func authorized(parent:Dictionary,lot:Dictionary)->bool:
	return not is_automatic_home_offer(lot) or auto_plots_allowed(parent)

static func may_settle_offer(parent:Dictionary,lot:Dictionary)->bool:
	return lot.get("type","")!="house" or (builds_allowed(parent) and authorized(parent,lot))

static func discard_unclaimed(parent:Dictionary,ctx:Dictionary)->void:
	if auto_plots_allowed(parent):return
	var lots:Array=ctx.get("landOffers",[])
	var kept:=lots.filter(func(lot:Dictionary):return not is_automatic_home_offer(lot))
	if kept.size()==lots.size():return
	ctx.landOffers=kept
	ctx.landRevision=int(ctx.get("landRevision",0))+1

static func withdraw_disabled_auto_plots(parent:Dictionary)->void:
	if auto_plots_allowed(parent):return
	for ctx:Dictionary in District.contexts(parent):
		discard_unclaimed(parent,ctx)

static func extensions_allowed(parent:Dictionary)->bool:
	return bool(parent.get("privateHomeExtensions",true))

# Supported upper storeys already exist in the Bronze Age housing catalogue.
static func upper_storey_allowed(age:int)->bool:
	return age>=1

static func structural_change(before:Dictionary,after:Dictionary)->bool:
	for key:String in ["rooms","inner","wallRuns","upper","roofForm","roofHeight","wallScale"]:
		if before.get(key)!=after.get(key):return true
	return false

static func rental(parent:Dictionary,building:Dictionary)->bool:
	return int(parent.get("team",-1))==0 and building.get("type", "")=="house" and building.get("tenure","")=="rented" and building.get("ready",false) and not building.get("disabled",false) and not building.get("virtual",false) and float(building.get("hp",0))>0.

static func address(parent:Dictionary,context:Dictionary,building:Dictionary)->Vector2i:
	var local:=Nav.door(building)
	return Vector2i(roundi(local.x)+(int(context.c)-int(parent.c))*225,roundi(local.z)+(int(context.r)-int(parent.r))*195)

static func offer_sale(parent:Dictionary,context:Dictionary,building:Dictionary,price:float)->bool:
	Aside.breathe()
	if not rental(parent,building) or not is_finite(price) or price<=0. or not District.contexts(parent).any(func(candidate):return is_same(candidate,context)):
		return false
	if not context.get("economy",{}).get("buildings",[]).any(func(candidate):return is_same(candidate,building)):return false
	var tenant:=str(building.get("ownerFamily",""))
	if tenant.is_empty() or not parent.get("familyAccounts",{}).has(tenant):return false
	var at:=address(parent,context,building)
	var occupied:bool=parent.get("residentLife",{}).get("people",[]).any(func(person):
		var home:Array=person.get("home",[])
		return home.size()==2 and Vector2i(roundi(home[0]),roundi(home[1]))==at and str(int(person.get("familyId",person.id)))==tenant)
	if not occupied:return false
	building.houseSaleOffer={"family":tenant,"price":price}
	return true

# Called by property review after confirming the buyer still lives in this home.
# No loan is created, and an offer never follows a replacement tenant.
static func review_sale(parent:Dictionary,building:Dictionary,resident_families:Dictionary,walled:=false)->bool:
	Aside.breathe()
	if rental(parent,building):building.houseValueV1=house_value(building,walled)
	if not building.has("houseSaleOffer"):return false
	var offer:Dictionary=building.houseSaleOffer
	var tenant:=str(offer.get("family",""))
	var price:=float(offer.get("price",0.))
	if not rental(parent,building) or not resident_families.has(tenant) or not is_finite(price) or price<=0.:
		building.erase("houseSaleOffer")
		return false
	# The family turns down a price above what the house is worth to it.
	if price>highest_offer(float(building.houseValueV1)):
		offer.status="too_high";return false
	var wallet:Dictionary=parent.get("familyAccounts",{}).get(tenant,{})
	if float(wallet.get("gold",0.))<price+BUYER_RESERVE:
		offer.status="saving";return false
	var stock:Dictionary=parent.economy.realms[parent.team].resources
	wallet.gold-=price
	stock.gold=float(stock.get("gold",0.))+price
	building.tenure="private"
	building.ownerFamily=tenant
	building.ownerAuto=true
	building.erase("houseSaleOffer")
	# Rebuild the resident title index on its normal next preparation.
	parent.residentLife.layoutAt=-1.
	return true
