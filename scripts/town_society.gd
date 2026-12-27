extends RefCounted

const Access=preload("res://scripts/market_access.gd")
const Taxes=preload("res://scripts/trade_policy.gd")

const ESTATE_WEALTH:=80.
const AID:=2.
const AID_PERIOD:=300.
const EXTRA_FOODS:=["vegetables","nuts","milk","fish","meat","fruit","grapes","honey","dates","olives","bananas"]
const STAGES:=["Calm","Petition","Tax strike","Revolt"]

# Town construction credit helps buy a home. It cannot pay for food,
# dyes or an estate, and debts take priority over discretionary spending.
static func disposable(wallet:Dictionary)->float:
	return maxf(0.,float(wallet.get("gold",0))-float(wallet.get("housingDebt",0))-float(wallet.get("debt",0)))

static func social_class(wallet:Dictionary,era:int)->String:
	var wealth:=disposable(wallet)
	var estates:=int(wallet.get("holdings",0))
	if era>=1 and ((estates>=2 and wealth>=ESTATE_WEALTH) or (era in [3,4] and estates>0 and wallet.get("nobleHouse",false))):
		return "Landed elite"
	return "Prosperous" if wealth>=38. else "Modest" if wealth>=6. else "Poor"

static func label(rank:String,era:int)->String:
	if rank=="Landed elite":
		if era>=6:return TranslationServer.translate("Business owners")
		if era==5:return TranslationServer.translate("Proprietors")
		if era>=3:return TranslationServer.translate("Nobility")
	if rank=="Modest":return TranslationServer.translate("Middle class")
	return TranslationServer.translate(rank)

# Small discretionary orders at the same staffed market as the family
# meal. Earlier goods remain on sale. A household spends only spare gold
# and leaves enough stock for the next two ordinary market distributions.
const ORDERS:=[
	["silkcloth","sugar","cinnamon","cloves","spiced_wine"],
	["perfume","tea","cacao_drink"],
	["chocolate"],
	["electronics"]]
static func buy_extra(city:Dictionary,realm:Dictionary,wallet:Dictionary,era:int,rank:String)->void:
	var now:=float(city.get("reviewTime",0))
	if era<3 or now<float(wallet.get("nextExtra",0)) or realm.get("needsShortage",false):return
	var budget:=minf(disposable(wallet)-8.,.08 if rank=="Modest" else .18)
	if budget<=0.:return
	var stock:Dictionary=realm.resources
	var reserve:=.04*float(realm.get("pop",0))
	var choice:=""
	var best:=-INF
	for period in range(mini(era,6)-2):
		for good:String in ORDERS[period]:
			if float(stock.get(good,0))<reserve+.02 or not Access.eligible(good,era):continue
			var price:=float(city.get("localQuotes",{}).get(good,1.))
			if price<=0. or price*.02>budget:continue
			var score:=float(period)+(price if rank!="Modest" else -price)
			if wallet.get("lastExtra",{}).get("good")==good:score-=5.
			if score>best:best=score;choice=good
	if choice.is_empty():return
	var cost:=.02*float(city.get("localQuotes",{}).get(choice,1.))
	stock[choice]-=.02
	stock.gold=float(stock.get("gold",0))+cost
	wallet.gold-=cost
	wallet.lastExtra={"good":choice,"at":now,"cost":cost}
	wallet.nextExtra=now+300.
	Access.record(realm,choice)

# The purchase replaces part of the current meal. A closed market, empty
# purse or missing product always falls back to the ordinary ration.
static func order(city:Dictionary,realm:Dictionary,wallet:Dictionary,meal:float)->float:
	if meal<=.00001 or wallet.is_empty() or realm.get("foodShortage",false):return 0.
	var era:=int(city.get("reviewEra",0))
	var rank:=social_class(wallet,era)
	if era>=3:buy_extra(city,realm,wallet,era,rank)
	var budget:=minf(disposable(wallet)-6.,float({"Modest":.04,"Prosperous":.12,"Landed elite":.18}.get(rank,0.)))
	if budget<=0.:return 0.
	var stock:Dictionary=realm.resources
	var preferred:=""
	var best:=-INF
	for food:String in EXTRA_FOODS:
		if float(stock.get(food,0))<.1 or not Access.eligible(food,era):continue
		var price:=float(city.get("localQuotes",{}).get(food,1.))
		if price<=0.:continue
		var score:=-price if rank=="Modest" else price
		if food==wallet.get("lastDish",{}).get("food"):score-=2.
		if score>best:
			preferred=food
			best=score
	if preferred.is_empty():return 0.
	var nutrition:=float(Access.ECONOMY.data.food_nutrition[preferred])
	var unit_price:=float(city.get("localQuotes",{}).get(preferred,1.))
	var servings:=minf(meal*.35/nutrition,minf(float(stock[preferred]),budget/unit_price))
	var cost:=servings*unit_price
	if servings<=.00001:return 0.
	stock[preferred]-=servings
	stock.gold=float(stock.get("gold",0))+cost
	wallet.gold-=cost
	wallet.lastDish={"food":preferred,"cost":cost,"at":float(city.get("reviewTime",0))}
	Access.record(realm,preferred)
	return servings*nutrition

static func stage(city:Dictionary)->int:
	var pressure:=float(city.get("unrest",0))
	return 3 if pressure>=80. else 2 if pressure>=55. else 1 if pressure>=30. else 0

static func levy_share(city:Dictionary)->float:
	return [1.,1.,.5,0.][stage(city)]

# One review per simulation minute in both loaded and distant towns.
# Poverty alone never triggers revolt. A poor town with reliable supplies
# can recover without a treasury, even if its ruler cannot afford relief.
static func review(city:Dictionary,now:float,happiness:float,reliability:float)->String:
	var realm:Dictionary=city.economy.realms[city.team]
	var before:=stage(city)
	var causes:=[]
	if realm.get("foodShortage",false):causes.append("Food shortage")
	if realm.get("waterShortage",false):causes.append("Water shortage")
	if float(city.get("resistance",0.))>.35:causes.append("Foreign occupation")
	if int(city.get("crowdedMinutes",0))>=4:causes.append("Overcrowding")
	if reliability<.55 and float(city.get("unfundedWages",0))>.01:causes.append("Unpaid wages")
	if Taxes.rate(city,"household")>.1:causes.append("High household tax")
	var change:=-9.
	if realm.pop>=8 and happiness<55. and not causes.is_empty():
		var poor:=int(city.get("householdClasses",{}).get("Poor",0))
		change=clampf((55.-happiness)*.23+float(causes.size())*2.+minf(2.,float(poor)*4./realm.pop),2.,12.)
	if now<float(city.get("reliefUntil",0)):change-=4.
	city.unrest=clampf(float(city.get("unrest",0))+change,0.,100.)
	city.grievances=causes if city.unrest>0. else []
	var current:=stage(city)
	if current==before:return ""
	if current==3:city.revoltCount=int(city.get("revoltCount",0))+1
	if before==3:return TranslationServer.translate("The revolt has ended. Residents are paying part of the household tax again.")
	if current==2:return TranslationServer.translate("A tax strike has halved household receipts.")
	if current==1:return TranslationServer.translate("Families are petitioning the council. Check their grievances.") if before==0 else TranslationServer.translate("The tax strike has ended. Families still have grievances.")
	if current==3:return TranslationServer.translate("Residents have revolted. They refuse household and property taxes.")
	return TranslationServer.translate("The town is calm again.")

static func recipients(city:Dictionary)->Array:
	var accounts:Dictionary=city.get("familyAccounts",{})
	var helped:={}
	for person:Dictionary in city.get("residentLife",{}).get("people",[]):
		var key:=str(int(person.get("familyId",person.id)))
		if helped.has(key) or not accounts.has(key):continue
		if social_class(accounts[key],int(city.get("reviewEra",0)))=="Poor":helped[key]=true
	return helped.keys()

# Pay actual families from the town treasury, once per five minutes.
static func relieve(city:Dictionary,now:float)->int:
	if now<float(city.get("reliefUntil",0)):return 0
	var families:=recipients(city)
	var stock:Dictionary=city.economy.realms[city.team].resources
	var cost:=AID*families.size()
	if families.is_empty() or float(stock.get("gold",0))<cost:return 0
	stock.gold-=cost
	for key:String in families:
		var wallet:Dictionary=city.familyAccounts[key]
		wallet.gold=float(wallet.get("gold",0))+AID
	city.reliefUntil=now+AID_PERIOD
	city.familyAid=float(city.get("familyAid",0))+cost
	return families.size()
