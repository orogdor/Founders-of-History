extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Economy=preload("res://scripts/economy_rules.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
const VALUE:={"plank":1.5,"bronze":3.,"cutstone":2.,"gems":5.}
const Society=preload("res://scripts/town_society.gd")
const LUXURY_WEALTH:=Society.ESTATE_WEALTH

static func parent_of(state:Dictionary,city:Dictionary)->Dictionary:
	if city.has("districtOf"):
		for parent:Dictionary in state.get("cities",[]):
			if parent.id==city.districtOf:return parent
	return city

# Give unprovided households first choice, then the family able to pay most.
static func sponsor(city:Dictionary)->String:
	Aside.breathe()
	var accounts:Dictionary=city.get("familyAccounts",{})
	var titles:Dictionary={}
	for ctx:Dictionary in [city]+city.get("districts",{}).values():
		for b:Dictionary in ctx.economy.buildings:
			if b.type=="house" and b.has("ownerFamily") and float(b.get("hp",0))>0:
				var id:=str(b.ownerFamily)
				titles[id]=int(titles.get(id,0))+1
	var chosen:=""
	for id:String in accounts:
		if chosen.is_empty() or int(titles.get(id,0))<int(titles.get(chosen,0)) or (titles.get(id,0)==titles.get(chosen,0) and savings(accounts[id])>savings(accounts[chosen])):chosen=id
	return chosen

static func savings(wallet:Dictionary)->float:
	return maxf(0.,float(wallet.get("gold",0))+float(wallet.get("townCredit",0))-float(wallet.get("housingDebt",0)))

static func price(cost:Dictionary)->float:
	var value:=0.
	for good:String in cost:value+=float(cost[good])*float(VALUE.get(good,1.))
	return snappedf(value,.01)

static func shell_cost(age:int,shape:int,stock:Dictionary)->Dictionary:
	if age==2:return Sites.roman_cost(shape,stock)
	var cost:Dictionary=Sites.RECIPES[Sites.recipe(stock)].duplicate()
	for good:String in cost:cost[good]=ceilf(float(cost[good])*[1.,1.65,2.8][shape]*2.)*.5
	return cost

# Families supplying their own labour build these small one-room shells.
static func street_materials(full_cost:Dictionary)->Dictionary:
	var cost:Dictionary={}
	for good:String in full_cost:cost[good]=maxf(.5,ceilf(float(full_cost[good])*.76)*.5)
	return cost

static func package(age:int,shape:int,stock:Dictionary,wallet:Dictionary,street_home:=false)->Dictionary:
	Aside.breathe()
	var original:=shell_cost(age,shape,stock)
	var local_name:=("Timber and clay plaster" if shape==0 else "Plastered stone walls") if age==2 else ["Timber walls","Stone walls","Clay plaster","Board cladding"][Sites.recipe(stock)] as String
	var standard_wall:String=Sites.SITE_FINISHES[age][Sites.recipe(stock)] if age>0 and age!=2 else ""
	var candidates:Array=[{"cost":original,"wall":standard_wall,"name":local_name}]
	var units:int=[12,24,44][shape]
	var timber={"wood":ceilf(units*.75)*.5,"clay":ceilf(units*.25)*.5}
	var stone={"wood":ceilf(units*.25)*.5,"stone":ceilf(units*.9)*.5}
	var boards={"plank":units*.5}
	var finishes:Array=Sites.SITE_FINISHES[age] if age not in [0,2] else ["wood","romanTravertine" if age==2 else "stone","plaster","plank"]
	candidates[0].material=Sites.recipe(stock)
	candidates.append_array([{"cost":timber,"wall":finishes[0],"material":0,"name":"Timber walls with clay infill"},{"cost":stone,"wall":finishes[1],"material":1,"name":"Masonry of local stone"},{"cost":boards,"wall":finishes[3],"material":3,"name":"Board-clad timber walls"}])
	var best:Dictionary=candidates[0]
	var best_score:=INF
	for entry:Dictionary in candidates:
		if street_home:entry.cost=street_materials(entry.cost)
		if not Economy.can_afford(stock,entry.cost):continue
		var share:=0.
		for good:String in entry.cost:share=maxf(share,float(entry.cost[good])/maxf(1.,stock.get(good,0)))
		var score:=price(entry.cost)*(.65 if savings(wallet)<38. else .12)+share*12.
		if is_same(entry,candidates[0]):score-=1.5
		if entry.material==wallet.get("preferredMaterial",-1):score-=2. if savings(wallet)>=38. else .5
		if score<best_score:best_score=score;best=entry
	return best

static func shapes(age:int,wallet:Dictionary,stock:Dictionary,prestige_lot:=false,street_home:=false)->Array:
	# A family with a landed estate may also commission a large house
	# on an ordinary plot. Placement still has to fit and be authorized.
	var landed:=Society.social_class(wallet,age)=="Landed elite"
	if prestige_lot or landed:
		var expensive:Dictionary=package(age,2,stock,wallet,street_home).cost
		if Society.disposable(wallet)>=maxf(LUXURY_WEALTH if landed else 100.,price(expensive)*2.5) and Economy.can_afford(stock,expensive):return [2,1,0]
	var middle:Dictionary=package(age,1,stock,wallet,street_home).cost
	if Economy.can_afford(stock,middle) and savings(wallet)>=price(middle):return [1,0]
	return [0]

static func quote(age:int,shape:int,stock:Dictionary,wallet:Dictionary,original:Dictionary={},street_home:=false)->Dictionary:
	Aside.breathe()
	var choice:=package(age,shape,stock,wallet,street_home)
	var cost:Dictionary=choice.cost.duplicate() if original.is_empty() else original.duplicate()
	var label:String=choice.name if original.is_empty() else "Rebuilding an existing house"
	var finish:=""
	var budget:=savings(wallet)
	var better:=cost.duplicate()
	better.cutstone=float(better.get("cutstone",0))+(2. if street_home else 3.)
	if budget>=maxf(38.,price(better)+8.) and Economy.can_afford(stock,better):
		cost=better;label+=" · cut stone"
		finish="aegeanSlab" if age==1 else "romanTravertine" if age==2 else "pavingSetts"
	return {"cost":cost,"fee":price(cost),"finish":finish,"label":label,"wall":choice.wall if original.is_empty() else ""}

static func apply_finish(plan:Dictionary,quote_data:Dictionary)->void:
	plan.familyFinish=quote_data.label
	if not str(quote_data.get("wall","")).is_empty():plan.wallStyle=quote_data.wall
	if not str(quote_data.finish).is_empty():plan.yardSurface=quote_data.finish

# A masonry courtyard is an optional paid improvement, not a free default
# for every household. A family retains the ordinary open plot if it cannot
# afford the additional materials.
static func add_courtyard_wall(quote_data:Dictionary,stock:Dictionary,wallet:Dictionary,plan:Dictionary={})->bool:
	Aside.breathe()
	if savings(wallet)<38.:return false
	var extra:Dictionary={"stone":4.,"wood":2.}
	var boundary:Array=plan.get("yard",[])
	if boundary.size()>=3 and Sites.Fits.data.has(str(plan.get("id",""))):
		var perimeter:=0.
		# Price only buildable stretches. A street house can replace most
		# of the front wall, or have no room left for an enclosure at all.
		var survey:=plan.duplicate()
		if not preload("res://scripts/household_courtyards.gd").enclose(survey):return false
		for edge:Dictionary in survey.fences:
			perimeter+=Sites.Geometry.point(edge.a).distance_to(Sites.Geometry.point(edge.b))
		perimeter*=float(Sites.Fits.data[plan.id].scale[0])/Sites.Geometry.PX_PER_M
		extra={"stone":maxi(4,ceili(perimeter*.4)),"wood":maxi(2,ceili(perimeter*.05))}
	var combined:Dictionary=quote_data.cost.duplicate()
	for good:String in extra:combined[good]=float(combined.get(good,0.))+float(extra[good])
	var fee:=price(combined)
	if savings(wallet)<fee or not Economy.can_afford(stock,combined):return false
	quote_data.cost=combined
	quote_data.fee=fee
	quote_data.label+=" · "+TranslationServer.translate("courtyard wall")
	return true

# Building materials are already reserved by the ordinary construction system.
# A family pays the town for them; a starter home alone can be bought on credit.
static func pay(city:Dictionary,key:String,fee:float,building:Dictionary)->void:
	Aside.breathe()
	if key.is_empty() or not city.get("familyAccounts",{}).has(key):
		building.unclaimedHousingCost=fee
		return
	var wallet:Dictionary=city.familyAccounts[key]
	var credit:=minf(float(wallet.get("townCredit",0)),fee)
	wallet.townCredit=float(wallet.get("townCredit",0))-credit
	var paid:=minf(float(wallet.gold),fee-credit)
	wallet.gold-=paid
	var stock:Dictionary=city.economy.realms[city.team].resources
	stock.gold=float(stock.get("gold",0))+paid
	if paid+credit<fee:wallet.housingDebt=float(wallet.get("housingDebt",0))+fee-paid-credit
	if not building.get("ready",false):
		building.housingPurchase=fee
	building.ownerFamily=key
	building.ownerName=building.get("ownerName","Family "+key)

static func repayment(wallet:Dictionary,paycheck:float,treasury:Dictionary)->void:
	var payment:=minf(paycheck*.35,float(wallet.get("housingDebt",0)))
	if payment<=0.:return
	wallet.gold-=payment;treasury.gold+=payment;wallet.housingDebt-=payment

static func luxury_good(age:int)->String:
	return "bronze" if age==1 else "gems"

# Materials bought abroad belong to the family even if it changes house.
static func finish_court(city:Dictionary,b:Dictionary,age:int)->String:
	Aside.breathe()
	if age<1 or b.type!="house" or not b.get("houseDesignV354",{}).has("lotOrigin"):return ""
	var plan:Dictionary=b.houseDesignV354
	if plan.has("luxuryInlay"):return ""
	var wallet:Dictionary=city.get("familyAccounts",{}).get(str(b.get("ownerFamily","")),{})
	if wallet.get("materialInTransit",false):return "The family's materials are on the way."
	var good:=luxury_good(age)
	var held:Dictionary=wallet.get("privateMaterials",{})
	var owned:=float(held.get(good,0))
	var outstanding:float=maxf(0.,2.-owned)
	if savings(wallet)<LUXURY_WEALTH and owned<2.:return ""
	var stock:Dictionary=city.economy.realms[city.team].resources
	var fee:=4.+price({good:outstanding})
	if stock.get(good,0.)<outstanding:
		wallet.materialOrder=good
		return "The family is waiting for materials from the merchant."
	if float(wallet.gold)<fee:return "The family is saving for the master's fee."
	stock[good]=float(stock.get(good,0))-outstanding
	held[good]=maxf(0.,owned-2.);wallet.privateMaterials=held
	wallet.gold-=fee;stock.gold=float(stock.get("gold",0))+fee
	wallet.erase("materialOrder")
	plan.yardSurface=["stone","aegeanSlab","romanMosaic","medievalMasonry","pavingSetts","pavingSetts","boardConcrete"][clampi(age,0,6)]
	plan.luxuryInlay=good
	plan.familyFinish="Stone road with bronze kerbs" if age==1 else "Stone mosaic with gemstone accents" if age==2 else "Courtyard paving laid by a master"
	b.ownerInvestments=int(b.get("ownerInvestments",0))+1
	return "valmis"
