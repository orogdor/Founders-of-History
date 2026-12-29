extends SceneTree
## godot --headless -s res://tests/hero_outfitters.gd
const Shop=preload("res://scripts/hero_outfitters.gd")
const Kit=Shop.Kit
const Items=Kit.Items
var checks:=0
var failures:=0

func check(result:bool,message:String)->void:
	checks+=1
	if not result:
		failures+=1
		push_error(message)

func hero(age:int,gold:=1000)->Dictionary:
	var p:={"age":age,"gold":gold,"bag":[]}
	Kit.ensure(p,age)
	return p

func building(site:String)->Dictionary:
	return {"type":site,"team":1,"ready":true,"hp":100.,"assigned":1.}

func city(sites:Array,stock:Dictionary)->Dictionary:
	var buildings:=[]
	for site:String in sites:buildings.append(building(site))
	return {"team":1,"id":80,"c":1,"r":3,"economy":{"buildings":buildings,
		"realms":[{"resources":{"gold":600.,"fine_weapon":20.}},{"resources":stock}]},
		"familyAccounts":{"2":{"gold":700.,"goods":{"cloth":8.,"meat":12.}}}}

func state_for(town:Dictionary,age:int)->Dictionary:
	return {"ages":[6,age],"cities":[town]}

func catalog()->void:
	var rich:Dictionary=Shop.Economy.data.start.duplicate()
	for key:String in rich:rich[key]=100.
	var town:=city(Shop.VENDORS.keys(),rich)
	for age in 7:
		var state:=state_for(town,age)
		var p:=hero(age)
		var all:={}
		var before:=state.duplicate(true)
		for site:String in Shop.sites(town):
			var offered:=Shop.stock(state,town,p,site)
			for id:String in offered:
				all[id]=true
				var deal:=Shop.quote(state,town,p,site,id)
				check(not Kit.item(id).keepsake and Kit.item(id).age<=age and deal.available>0,"real supply for %s / %s / %d"%[site,id,age])
				check(deal.price>=Kit.item(id).price and not deal.inputs.is_empty(),"positive inputs and resale floor "+id)
		for id:String in Kit.shop(age):check(all.has(id),"vendor exists in era %d for %s"%[age,id])
		check(state==before and p==hero(age),"catalogue never moves goods or coins")

func shops()->void:
	var goods:={"gold":3.25,"iron":2.,"wood":.5}
	var town:=city(["smith","tailor","market","hall","hunter"],goods)
	var state:=state_for(town,2)
	var p:=hero(2)
	var smith:Dictionary=town.economy.buildings[0]
	check("gladius" in Shop.stock(state,town,p,"smith") and "arming_sword" not in Shop.stock(state,town,p,"smith"),"local age gates")
	check("mil_mail_shirt" in Shop.stock(state,town,p,"tailor") and "gladius" not in Shop.stock(state,town,p,"tailor"),"tailor offers armour")
	check("ration" in Shop.stock(state,town,p,"market") and "mil_mail_shirt" not in Shop.stock(state,town,p,"market"),"market offers provisions")
	check("gladius" not in Shop.stock(state,town,p,"hall"),"town hall is not a smith")
	check(Shop.quote(state,town,p,"market","ration").available==0,"private meat not public")
	check(Shop.quote(state,town,p,"tailor","cloth").available==0,"private cloth not public")
	check(Shop.quote(state,town,p,"smith","gladius").available==1,"one blade in the public store")
	for invalid in [{"team":0},{"assigned":0.},{"ready":false},{"virtual":true},{"hp":0},{"disabled":true},{"shopClosed":true}]:
		var broken:=smith.duplicate()
		broken.merge(invalid,true)
		town.economy.buildings[0]=broken
		var before:=state.duplicate(true)
		Shop.buy(state,town,p,"smith","gladius")
		check("smith" not in Shop.sites(town) and Shop.stock(state,town,p,"smith").is_empty() and state==before and p==hero(2),"ineligible vendor "+str(invalid))
	town.economy.buildings[0]=smith
	var before:=state.duplicate(true)
	for site:String in ["","tannery","hall","tailor","mill"]:
		Shop.buy(state,town,p,site,"gladius")
	for id:String in ["carbine","oak_pin","waystone","bronze_mark","unknown","ration"]:
		Shop.buy(state,town,p,"smith",id)
	check(state==before and p==hero(2),"wrong era or seller refused")
	p.age=1
	check(Shop.quote(state,town,p,"smith","gladius").price==0,"earlier visitor")
	p.age=2
	state.ages[1]=1
	check(Shop.stock(state,town,p,"smith").is_empty(),"future building rejected")
	state.ages[1]=2
	var base:=Shop.quote(state,town,p,"smith","gladius")
	var snapshot:=town.duplicate(true)
	Shop.buy(state,snapshot,p,"smith","gladius")
	check(snapshot==town and p.bag.is_empty(),"copied town cannot supply duplicate goods")
	town.localQuotes={"iron":4.25}
	var dear:=Shop.quote(state,town,p,"smith","gladius")
	check(dear.price>base.price and dear.inputs=={"iron":2.,"wood":.5},"local material price")
	p.gold=dear.price-1
	before=state.duplicate(true)
	Shop.buy(state,town,p,"smith","gladius")
	check(p.bag.is_empty() and p.gold==dear.price-1 and state==before,"no credit")
	p.gold+=1
	Kit.add(p,"wood",64)
	Shop.buy(state,town,p,"smith","gladius")
	check(p.gold==dear.price and state==before and Kit.count(p,"gladius")==0,"full pack cannot drain stock")
	Kit.remove(p,"wood",64)
	Shop.buy(state,town,p,"smith","gladius")
	check(goods.iron==0. and goods.wood==0. and goods.gold==3.25+dear.price and Kit.count(p,"gladius")==1 and p.gold==0,"exact funds and ingredients")
	check(town.economy.realms[0]==before.cities[0].economy.realms[0] and town.familyAccounts==before.cities[0].familyAccounts,"other owners untouched")
	var rival:=hero(2)
	before=state.duplicate(true)
	Shop.buy(state,town,rival,"smith","gladius")
	check(state==before and rival==hero(2),"no second sale on stale stock")
	check(Shop.quote(state,town,p,"smith","gladius").available==0 and "gladius" in Shop.stock(state,town,p,"smith"),"sold-out item stays visible")
	goods.fine_weapon=1.
	goods.weapons=1.
	goods.iron=2.
	goods.wood=.5
	Shop.buy(state,town,rival,"smith","gladius")
	check(goods.fine_weapon==0 and goods.weapons==1 and goods.iron==2 and goods.wood==.5,"one master weapon, no duplicate material charge")
	Shop.buy(state,town,rival,"smith","gladius")
	check(goods.weapons==0 and goods.iron==2 and Kit.count(rival,"gladius")==2,"one ordinary finished weapon")

func alternatives()->void:
	var goods:={"gold":50.,"tanned_hide":2.,"wood":0.}
	var town:=city(["hunter","tannery","smith"],goods)
	var state:=state_for(town,2)
	var p:=hero(2)
	Shop.buy(state,town,p,"hunter","hide_shield")
	check(p.bag.is_empty() and goods.tanned_hide==2.,"leather substitution still requires the frame")
	goods.wood=2.
	var shield:=Shop.quote(state,town,p,"hunter","hide_shield")
	check(shield.available==1 and shield.inputs=={"wood":2.,"tanned_hide":1.},"complete alternate recipe")
	Shop.buy(state,town,p,"hunter","hide_shield")
	check(goods.wood==0. and goods.tanned_hide==1. and Kit.count(p,"hide_shield")==1,"consume chosen leather and wood once")
	Shop.buy(state,town,p,"tannery","hide")
	Shop.sell(state,town,p,"tannery",p.bag.back().uid)
	check(goods.tanned_hide==0. and not goods.has("raw_hide") and Shop.quote(state,town,p,"tannery","hide").finished,"resale cannot convert types of hide")
	Kit.add(p,"gladius")
	var uid:=int(p.bag.back().uid)
	var normal:=Shop.sell_price(state,town,p,"smith",uid)
	town.localQuotes={"iron":7.}
	var scarce:=Shop.sell_price(state,town,p,"smith",uid)
	check(scarce>normal and scarce<=Kit.sell_price(p,uid),"local resale price respects the item ceiling")
	var before:=state.duplicate(true)
	var coins:=int(p.gold)
	Shop.sell(state,town.duplicate(true),p,"smith",uid)
	check(p.gold==coins and state==before and Kit.count(p,"gladius")==1,"no sale to a stale town")

func ammunition()->void:
	var goods:={"gold":0.,"iron":3.,"gunpowder":.75}
	var town:=city(["powdermill"],goods)
	var state:=state_for(town,4)
	var p:=hero(4)
	for i in 15:
		var deal:=Shop.quote(state,town,p,"powdermill","shot")
		check(deal.available==15-i,"every purchased round counted exactly")
		Shop.buy(state,town,p,"powdermill","shot")
	var exhausted:=state.duplicate(true)
	Shop.buy(state,town,p,"powdermill","shot")
	check(state==exhausted and Kit.count(p,"shot")==15,"no free extra round")
	check(goods.iron>=0. and goods.gunpowder>=0. and is_zero_approx(goods.iron) and is_zero_approx(goods.gunpowder),"whole batches of metal and powder consumed")

func resale()->void:
	var goods:={"gold":100.25,"iron":1.}
	var town:=city(["smith","tailor","market"],goods)
	var state:=state_for(town,3)
	var p:=hero(3)
	Kit.add(p,"arming_sword")
	var uid:=int(p.bag.front().uid)
	Kit.use(p,uid)
	var before:=state.duplicate(true)
	Shop.sell(state,town,p,"smith",uid)
	check(p.bag.size()==1 and state==before,"equipped item cannot be sold")
	Kit.use(p,uid)
	var value:=Shop.sell_price(state,town,p,"smith",uid)
	goods.gold=value-.25
	Shop.sell(state,town,p,"smith",uid)
	check(p.bag.size()==1 and goods.gold==value-.25,"merchant cannot overdraw")
	goods.gold=value+.25
	Shop.sell(state,town,p,"smith",uid)
	Shop.sell(state,town,p,"smith",uid)
	check(p.gold==1000+value and goods.gold==.25 and goods.iron==1. and p.bag.is_empty(),"seller paid once")
	state=JSON.parse_string(JSON.stringify(state))
	town=state.cities[0]
	goods=town.economy.realms[1].resources
	var q:=hero(3)
	var deal:=Shop.quote(state,town,q,"smith","arming_sword")
	check(deal.finished and deal.available==1 and deal.price>value,"finished item persists in one public collection")
	Shop.buy(state,town,q,"smith","arming_sword")
	check(Shop.quote(state,town,q,"smith","arming_sword").available==0 and goods.iron==1. and Kit.count(q,"arming_sword")==1,"other hero buys returned sword once")
	check(p.gold+q.gold+goods.gold==2000+value+.25,"both purses plus treasury conserved")
	Kit.add(p,"wood",2)
	uid=int(p.bag.front().uid)
	Shop.sell(state,town,p,"market",uid)
	check(goods.wood==1 and Kit.count(p,"wood")==1,"raw material to city stock")
	var gold:=int(p.gold)
	Shop.buy(state,town,p,"market","wood")
	check(goods.wood==0 and Kit.count(p,"wood")==2 and p.gold<gold-1,"single material returned only once")
	p.gold=Kit.MAX_GOLD
	before=state.duplicate(true)
	Shop.sell(state,town,p,"market",uid)
	check(state==before and Kit.count(p,"wood")==2,"sale must fit purse")

func repairs()->void:
	var goods:={"gold":500.,"iron":0.}
	var town:=city(["smith","market"],goods)
	var state:=state_for(town,3)
	var p:=hero(3)
	Kit.add(p,"gladius")
	var s:Dictionary=p.bag.front()
	s.wear=70
	var before:=state.duplicate(true)
	Shop.repair(state,town,p,"smith",s.uid)
	Shop.sell(state,town,p,"smith",s.uid)
	check(state==before and s.wear==70 and p.bag.size()==1 and p.gold==1000,"no minting worn stock without repair supplies")
	goods.iron=2.
	check(Shop.repair_price(state,town,p,"market",s.uid)==0,"specialist required")
	var price:=Shop.repair_price(state,town,p,"smith",s.uid)
	var bid:=Shop.sell_price(state,town,p,"smith",s.uid)
	p.gold=price-1
	Shop.repair(state,town,p,"smith",s.uid)
	check(price>0 and goods.iron==2 and s.wear==70,"repair cannot overdraw")
	p.gold+=1
	Shop.repair(state,town,p,"smith",s.uid)
	Shop.repair(state,town,p,"smith",s.uid)
	check(s.wear==100 and p.gold==0 and goods.iron<2. and goods.gold==500+price,"real material and fee paid once")
	check(Shop.sell_price(state,town,p,"smith",s.uid)-price<=bid,"no repair resale profits")
	s.wear=70
	var prior:=float(goods.iron)
	Shop.sell(state,town,p,"smith",s.uid)
	check(p.gold==bid and p.bag.is_empty() and goods.iron<prior,"merchant repairs a used item with town materials")
	var deal:=Shop.quote(state,town,p,"smith","gladius")
	check(deal.finished and deal.available==1 and deal.price>bid,"only one restored blade")

func district()->void:
	var goods:={"gold":.5,"bread":1.}
	var town:=city(["hall"],goods)
	var state:=state_for(town,1)
	var village:={"c":2,"r":3,"districtOf":80,"team":1,"economy":{
		"buildings":[building("market")],"realms":town.economy.realms}}
	town.districts={"2:3":village}
	town.localQuotes={"bread":4.}
	var p:=hero(1)
	check(Shop.quote(state,town,p,"market","ration").available==0,"a district counter is local")
	var offer:=Shop.quote(state,village,p,"market","ration")
	check(offer.available==1 and offer.price>Kit.item("ration").price,"district uses parent market quote")
	var stale:=village.duplicate(true)
	Shop.buy(state,stale,p,"market","ration")
	check(p==hero(1) and goods.bread==1.,"detached district cannot supply an item")
	Shop.buy(state,village,p,"market","ration")
	check(goods.bread==0. and goods.gold==.5+offer.price and Kit.count(p,"ration")==1,"one meal, one parent stock")
	p.hp=80.
	p.stamina=10.
	Kit.use(p,p.bag.front().uid)
	check(p.hp==88. and p.stamina==52. and p.bag.is_empty(),"a bought ration heals and restores stamina")

func workshop()->void:
	check(Shop.can_craft_at("bandage","") and Shop.can_craft_at("arrow","hunter") and not Shop.can_craft_at("unknown","smith"),"basic fieldcraft")
	check(Shop.can_craft_at("spear_bronze","bronze_foundry") and not Shop.can_craft_at("warhammer","bronze_foundry"),"bronze foundry")
	check(Shop.can_craft_at("shot","powdermill") and not Shop.can_craft_at("shot","market"),"powder mill")
	check(Shop.can_craft_at("bolt","crossbow_range") and not Shop.can_craft_at("bolt","hall"),"crossbow range")
	var goods:Dictionary=Shop.Economy.data.start.duplicate()
	for key:String in goods:goods[key]=100.
	goods.gold=500.
	var town:=city(["smith","market","master_workshop"],goods)
	var state:=state_for(town,6)
	for id:String in Items.RECIPES:
		var p:=hero(6)
		var gold:=float(goods.gold)
		var gathered:=0
		var rule:=Kit.requirement(id)
		if not rule.is_empty():
			Kit.reward(p,Kit.xp_for_level(1+int(rule.rank)),0)
			for i in int(rule.rank):Kit.spend(p,rule.skill)
		for material:String in Items.RECIPES[id]:
			var qty:=int(Items.RECIPES[id][material])
			if material in ["herb","fang"]:
				check(Shop.quote(state,town,p,"market",material).available==0,"field ingredient stays special")
				Kit.add(p,material,qty)
				gathered+=int(Kit.item(material).price)*qty
			else:
				for i in qty:Shop.buy(state,town,p,"market",material)
			check(Kit.count(p,material)==qty,"bought exact ingredient "+material)
		var vendor:="market" if Kit.item(id).kind=="supply" else "master_workshop"
		check(Shop.can_craft_at(id,"master_workshop") and Kit.can_craft(p,id,6),"shared crafting gates "+id)
		Kit.craft(p,id,6)
		var count:=int(Items.BATCH.get(id,1))
		check(Kit.count(p,id)==count,"shared recipe result "+id)
		if id!="fang_necklace":
			var uid:=int(p.bag.front().uid)
			for i in count:Shop.sell(state,town,p,vendor,uid)
			check(p.bag.is_empty(),"entire batch sold "+id)
		# Field finds have value. Even selling the whole batch cannot fund
		# its next full set of ingredients, including any gathering effort.
		check(p.gold<1000+gathered and float(goods.gold)+p.gold==gold+1000,"no profit or missing money "+id)

func _initialize()->void:
	catalog()
	shops()
	alternatives()
	ammunition()
	resale()
	repairs()
	district()
	workshop()
	print("HERO_OUTFITTERS checks=%d failures=%d"%[checks,failures])
	quit(1 if failures>0 else 0)
