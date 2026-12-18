extends RefCounted

const Budget=preload("res://scripts/house_family_budget.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Trades=["smith","weaver","mason","pottery_kiln","tailor","carpenter","saw","jeweler","tannery","bronze_foundry","master_workshop","armor_workshop","bakery","mill","cartwright"]
const PROFESSIONS={"market":"Merchant","merchant_house":"Merchant","trading_post":"Merchant","trade_yard":"Merchant","farm":"Farmer","pasture":"Farmer","orchard":"Farmer","vegetable_garden":"Farmer","watchtower":"Guard","barracks":"Guard","gatehouse":"Guard","study":"Scholar","school":"Scholar","library":"Scholar","academy":"Scholar","child":"Child"}

# The same family account survives a change of head. When the last member
# marries into a different family, move its assets, obligations and titles once.
static func succession(city:Dictionary,people:Array,shipments:Array=[])->void:
	var accounts:Dictionary=city.get("familyAccounts",{})
	var heirs:={}
	var present:={}
	for person:Dictionary in people:
		var family:=str(int(person.familyId))
		present[family]=true
		if person.has("formerFamily"):heirs[str(person.formerFamily)]=family
		for parent in person.get("parents",[]):heirs[str(int(parent))]=family
	for former:String in heirs:
		if present.has(former) or not accounts.has(former):continue
		var heir:String=heirs[former]
		if not accounts.has(heir):accounts[heir]={"gold":0.}
		var source:Dictionary=accounts[former]
		var dest:Dictionary=accounts[heir]
		for key in ["gold","debt","townCredit","housingDebt"]:
			dest[key]=float(dest.get(key,0))+float(source.get(key,0))
		for store in ["goods","privateMaterials"]:
			if not dest.has(store):dest[store]={}
			for key in source.get(store,{}):
				dest[store][key]=float(dest[store].get(key,0))+float(source[store][key])
		for ctx:Dictionary in [city]+city.get("districts",{}).values():
			for b:Dictionary in ctx.economy.buildings:
				if str(b.get("ownerFamily",""))==former:b.ownerFamily=heir
		if str(city.get("exchange",{}).get("family",""))==former:city.exchange.family=heir
		for cargo:Dictionary in shipments:
			if cargo.get("to")==city.id and str(cargo.get("privateFamily",""))==former:
				cargo.privateFamily=heir
				dest.materialInTransit=true
		accounts.erase(former)

static func workplaces(city:Dictionary)->Dictionary:
	var by_door:={}
	for wallet:Dictionary in city.get("familyAccounts",{}).values():wallet.holdings=0
	for ctx:Dictionary in [city]+city.get("districts",{}).values():
		var offset:=Vector2i((int(ctx.c)-int(city.c))*225,(int(ctx.r)-int(city.r))*195)
		for b:Dictionary in ctx.economy.buildings:
			if not b.get("ready",false) or b.get("virtual",false) or not b.has("x"):continue
			b.skillBonus=0.
			var owner:Dictionary=city.get("familyAccounts",{}).get(str(b.get("ownerFamily","")),{})
			if b.get("tenure")=="private" and not owner.is_empty() and float(b.get("hp",0))>0:owner.holdings+=1
			var door:=Nav.door(b)
			by_door[Vector2i(roundi(door.x),roundi(door.z))+offset]=b
	return by_door

static func work(person:Dictionary,city:Dictionary,job:Array,by_door:Dictionary,first:bool)->void:
	var family:=str(int(person.familyId))
	var wallet:Dictionary=city.familyAccounts[family]
	var kind:=str(person.get("jobKind","unemployed"))
	var site:Dictionary=by_door.get(Vector2i(job[0],job[1]),{}) if job.size()>=2 else {}
	var wealth:=Budget.savings(wallet)-float(wallet.get("debt",0))
	person.means="Prosperous" if wealth>=38. else "Modest" if wealth>=6. else "Poor"
	person.profession=PROFESSIONS.get(kind,"Labourer" if job.size()>=2 else "Unemployed")
	person.wage=0.
	if int(wallet.get("holdings",0))>=2 and wealth>=80. and int(city.get("reviewEra",0))>=1:person.means="Landed elite"
	if job.size()<2:return
	var wage:=.55
	if kind in Trades:
		if not person.has("practice"):person.practice={}
		var skill:=int(person.practice.get(kind,0))
		if not first and float(site.get("assigned",0))>0:skill+=1
		person.practice[kind]=skill
		person.profession="Master" if skill>=30 else "Artisan" if skill>=8 else "Apprentice"
		wage=.85 if skill>=30 else .65 if skill>=8 else .45
		site.skillBonus=maxf(float(site.get("skillBonus",0)),minf(.15,skill*.005))
	if first:return
	var stock:Dictionary=city.economy.realms[city.team].resources
	var payer:Dictionary=stock
	if site.has("tenure") and site.get("type","") in Trades:
		payer=city.familyAccounts.get(str(site.get("ownerFamily","")),stock)
		if is_same(payer,wallet):return
	var pay:=minf(wage,maxf(0.,float(payer.get("gold",0))-(15. if is_same(payer,stock) else 0.)))
	payer.gold=float(payer.get("gold",0))-pay
	wallet.gold+=pay
	person.wage=pay
	Budget.repayment(wallet,pay,stock)
