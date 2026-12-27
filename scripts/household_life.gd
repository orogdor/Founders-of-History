extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Budget=preload("res://scripts/house_family_budget.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Trades=["smith","weaver","mason","pottery_kiln","tailor","carpenter","saw","jeweler","tannery","bronze_foundry","master_workshop","armor_workshop","bakery","mill","cartwright",
	"windmill","silk_weaver","powdermill","siegeworkshop","printer","perfumery","chocolatier",
	"steelworks","engineworks","autofactory","refinery","powerplant","electronics_factory","laboratory"]
const PROFESSIONS={"market":"Merchant","merchant_house":"Merchant","trading_post":"Merchant","trade_yard":"Merchant","farm":"Farmer","pasture":"Farmer","orchard":"Farmer","vegetable_garden":"Farmer","watchtower":"Guard","barracks":"Guard","gatehouse":"Guard","study":"Scholar","school":"Scholar","library":"Scholar","academy":"Scholar","child":"Child",
	"guildhall":"Guild officer","university":"Lecturer","scriptorium":"Scribe","public_school":"Schoolteacher",
	"high_school":"Secondary teacher","polytechnic":"Technical instructor","observatory":"Astronomer",
	"railstation":"Station agent","airfield":"Ground crew","oilwell":"Driller","nitrate":"Saltpetre worker",
	"silk_farm":"Silkworm rearer","spice_garden":"Spice grower","coffee_farm":"Coffee grower","cocoa_farm":"Cacao grower",
	"rubber_farm":"Rubber tapper","dairy":"Dairy worker","infirmary":"Healer","monastery":"Monastic scholar",
	"chapel":"Cleric","keep":"Guard","inn":"Innkeeper","harbor":"Harbour worker","dock":"Dockworker","fisher":"Fisher"}
const Skills:={"windmill":"Miller","silk_weaver":"Silk weaver","powdermill":"Powder maker",
	"siegeworkshop":"Siege engineer","printer":"Printer","perfumery":"Perfumer","chocolatier":"Chocolatier",
	"steelworks":"Steelworker","engineworks":"Machinist","autofactory":"Vehicle assembler","refinery":"Refinery operator",
	"powerplant":"Plant operator","electronics_factory":"Electronics technician","laboratory":"Researcher"}

static func trade_title(kind:String,skill:int,era:int)->String:
	if not Skills.has(kind):return "Master" if skill>=30 else "Artisan" if skill>=8 else "Apprentice"
	if skill<8:return "Trainee" if era>=5 else "Apprentice"
	if skill>=30:
		if kind=="laboratory":return "Senior researcher"
		if kind in ["steelworks","engineworks","autofactory","refinery","powerplant","electronics_factory"]:return "Shift supervisor"
		return "Master"
	return Skills[kind]

# The same family account survives a change of head. When the last member
# marries into a different family, move its assets, obligations and titles once.
static func succession(city:Dictionary,people:Array,shipments:Array=[])->void:
	Aside.breathe()
	var accounts:Dictionary=city.get("familyAccounts",{})
	var heirs:={}
	var present:={}
	for person:Dictionary in people:
		var family:=str(int(person.familyId))
		present[family]=true
		# Prefer a direct descendant to a marriage link. Resident IDs rise
		# in birth order, so a reordered census cannot change the heir.
		var claims:Dictionary={}
		if person.has("formerFamily"):claims[str(person.formerFamily)]=false
		for parent in person.get("parents",[]):claims[str(int(parent))]=true
		for estate:String in claims:
			if estate==family or not accounts.has(estate):continue
			var previous:Dictionary=heirs.get(estate,{})
			if not previous.is_empty():
				if previous.direct and not claims[estate]:continue
				if previous.direct==claims[estate] and int(previous.id)<=int(person.id):continue
			heirs[estate]={"family":family,"id":int(person.id),"direct":claims[estate]}
	for former:String in heirs:
		if present.has(former) or not accounts.has(former):continue
		var heir:String=heirs[former].family
		if not accounts.has(heir):accounts[heir]={"gold":0.}
		var source:Dictionary=accounts[former]
		var dest:Dictionary=accounts[heir]
		if source.get("nobleHouse",false):dest.nobleHouse=true
		# A change of head cannot trigger an extra market distribution.
		if float(source.get("nextExtra",0))>float(dest.get("nextExtra",0)):
			dest.nextExtra=source.nextExtra
			if source.has("lastExtra"):dest.lastExtra=source.lastExtra
		var inherited:=int(source.get("inheritances",0))+int(heirs[former].direct)
		dest.inheritances=int(dest.get("inheritances",0))+inherited
		if heirs[former].direct:
			city.inheritances=int(city.get("inheritances",0))+1
			dest.lastEstate={"gold":float(source.get("gold",0)),"debt":float(source.get("debt",0))+float(source.get("housingDebt",0)),"properties":0}
		for key in ["gold","debt","townCredit","housingDebt"]:
			dest[key]=float(dest.get(key,0))+float(source.get(key,0))
		for store in ["goods","privateMaterials"]:
			if not dest.has(store):dest[store]={}
			for key in source.get(store,{}):
				dest[store][key]=float(dest[store].get(key,0))+float(source[store][key])
		for ctx:Dictionary in [city]+city.get("districts",{}).values():
			for b:Dictionary in ctx.economy.buildings:
				if str(b.get("ownerFamily",""))!=former:continue
				b.ownerFamily=heir
				if heirs[former].direct and b.get("tenure")=="private":dest.lastEstate.properties+=1
		if str(city.get("exchange",{}).get("family",""))==former:city.exchange.family=heir
		for cargo:Dictionary in shipments:
			if cargo.get("to")==city.id and str(cargo.get("privateFamily",""))==former:
				cargo.privateFamily=heir
				dest.materialInTransit=true
		accounts.erase(former)

static func workplaces(city:Dictionary)->Dictionary:
	Aside.breathe()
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

# Keep existing matches first. Among adults with no remaining assignment,
# offer open trade jobs to workers who have practised that specific craft.
static func match_crafts(people:Array,life:Dictionary,taken:Dictionary)->Array:
	Aside.breathe()
	var openings:={}
	for i in life.jobs.size():
		var kind:String=life.jobKinds[i]
		if taken.has(i) or kind not in Trades:continue
		if not openings.has(kind):openings[kind]=[]
		openings[kind].append(i)
	if openings.is_empty():return people
	var matches:=[]
	for person:Dictionary in people:
		for kind:String in person.get("practice",{}):
			if openings.has(kind) and int(person.practice[kind])>0:
				matches.append({"person":person,"kind":kind,"skill":int(person.practice[kind])})
	if matches.is_empty():return people
	matches.sort_custom(func(a,b):return int(a.person.id)<int(b.person.id) if a.skill==b.skill else a.skill>b.skill)
	var assigned:={}
	for row:Dictionary in matches:
		var person:Dictionary=row.person
		var slots:Array=openings[row.kind]
		if slots.is_empty() or assigned.has(int(person.id)):continue
		var slot:int=slots.pop_front()
		person.job=life.jobs[slot]
		person.jobKind=row.kind
		taken[slot]=true
		assigned[int(person.id)]=true
	return people.filter(func(p):return not assigned.has(int(p.id)))

# Take the mentor snapshot before any experience is awarded. A newly
# promoted master can begin teaching on the following review.
static func teachers(people:Array,sites:Dictionary,known:Array)->Dictionary:
	Aside.breathe()
	var mentors:={}
	if "apprenticeship" not in known:return mentors
	for person:Dictionary in people:
		var kind:=str(person.get("jobKind",""))
		var job:Array=person.get("job",[])
		if job.size()<2 or kind not in Trades or int(person.get("practice",{}).get(kind,0))<30:continue
		var point:=Vector2i(job[0],job[1])
		var b:Dictionary=sites.get(point,{})
		if b.get("type")!=kind or b.get("disabled",false) or b.get("shopClosed",false) or float(b.get("assigned",0))<1.5:continue
		if not mentors.has(point) or int(person.id)<int(mentors[point].id):mentors[point]=person
	return mentors

static func work(person:Dictionary,city:Dictionary,job:Array,by_door:Dictionary,first:bool,mentors:Dictionary={},payroll:Variant=null)->void:
	Aside.breathe()
	var family:=str(int(person.familyId))
	var wallet:Dictionary=city.familyAccounts[family]
	var kind:=str(person.get("jobKind","unemployed"))
	var site:Dictionary=by_door.get(Vector2i(job[0],job[1]),{}) if job.size()>=2 else {}
	person.means=Budget.Society.social_class(wallet,int(city.get("reviewEra",0)))
	var era:=int(city.get("reviewEra",0))
	person.profession=PROFESSIONS.get(kind,"Labourer" if job.size()>=2 else "Unemployed")
	if kind=="infirmary" and era>=5:person.profession="Clinician"
	if kind=="school" and era>=3:person.profession="Schoolteacher"
	person.wage=0.
	person.wageGap=0.
	person.erase("mentorName")
	if job.size()<2:return
	var wage:=.55
	if kind in Trades:
		if site.get("type")!=kind or site.get("disabled",false) or site.get("shopClosed",false) or float(site.get("assigned",0))<=0.:
			person.profession="Unemployed"
			return
		if not person.has("practice"):person.practice={}
		var skill:=int(person.practice.get(kind,0))
		var mentor:Dictionary=mentors.get(Vector2i(job[0],job[1]),{})
		if skill<8 and not mentor.is_empty() and int(person.id)!=int(mentor.id):
			person.mentorName=mentor.givenName
			if not first:
				skill+=1
				city.lessonsGiven=int(city.get("lessonsGiven",0))+1
				if skill+1>=8:
					city.trainedArtisans=int(city.get("trainedArtisans",0))+1
					person.erase("mentorName")
		if not first:skill+=1
		person.practice[kind]=skill
		person.profession=trade_title(kind,skill,era)
		wage=.85 if skill>=30 else .65 if skill>=8 else .45
		site.skillBonus=maxf(float(site.get("skillBonus",0)),minf(.15,skill*.005))
	if first:return
	var stock:Dictionary=city.economy.realms[city.team].resources
	var payer:Dictionary=stock
	if site.has("tenure") and site.get("type","") in Trades:
		payer=city.familyAccounts.get(str(site.get("ownerFamily","")),stock)
		if is_same(payer,wallet):return
	var bills:Dictionary=payroll if payroll is Dictionary else {}
	var id:="public" if is_same(payer,stock) else str(site.ownerFamily)
	if not bills.has(id):bills[id]={"payer":payer,"cost":0.,"workers":[]}
	bills[id].cost+=wage
	bills[id].workers.append({"worker":person,"wallet":wallet,"due":wage})
	if payroll==null:pay_workers(city,bills)

# Fund each payroll before crediting any family. This prevents a worker's
# place in the resident array from deciding who is paid during a shortage.
static func pay_workers(city:Dictionary,bills:Dictionary)->void:
	Aside.breathe()
	var stock:Dictionary=city.economy.realms[city.team].resources
	city.unfundedWages=0.
	city.wagesPaid=0.
	for invoice:Dictionary in bills.values():
		var payer:Dictionary=invoice.payer
		var reserve:=maxf(15.,float(city.get("treasuryReserve",0))) if is_same(payer,stock) else 0.
		var paid:=minf(invoice.cost,maxf(0.,float(payer.get("gold",0))-reserve))
		payer.gold=float(payer.get("gold",0))-paid
		invoice.share=paid/float(invoice.cost)
		city.unfundedWages+=float(invoice.cost)-paid
		city.wagesPaid+=paid
	# A town's wage record changes gradually. No payroll means there is
	# no new information. A bad week can be repaired by paying in full.
	var total:=float(city.wagesPaid)+float(city.unfundedWages)
	if total>.00001:
		city.payReliability=lerpf(float(city.get("payReliability",1.)),float(city.wagesPaid)/total,.25)
	for invoice:Dictionary in bills.values():
		for row:Dictionary in invoice.workers:
			var pay:=float(row.due)*float(invoice.share)
			row.worker.wage=pay
			row.worker.wageGap=float(row.due)-pay
			row.wallet.gold=float(row.wallet.get("gold",0))+pay
			Budget.repayment(row.wallet,pay,stock)

# Count actual families once, after their wages, debts and rents have
# settled. Children share the household's circumstances and clothing.
static func census(city:Dictionary,people:Array,era:int)->void:
	var counts:={"Poor":0,"Modest":0,"Prosperous":0,"Landed elite":0}
	var classes:={}
	for person:Dictionary in people:
		var key:=str(int(person.familyId))
		if not classes.has(key):
			var wallet:Dictionary=city.familyAccounts.get(key,{})
			var rank:=Budget.Society.social_class(wallet,era)
			if rank=="Landed elite" and era in [3,4]:wallet.nobleHouse=true
			classes[key]=rank
			counts[rank]+=1
		person.means=classes[key]
	city.householdClasses=counts
