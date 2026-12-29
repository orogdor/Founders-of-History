extends SceneTree
## No renderer or user save is needed. Tests campaign state on both sides of
## a JSON save boundary, with an enemy preceding the capital in city order.
const J=preload("res://scripts/player_journey.gd")
const Kit=preload("res://scripts/player_kit.gd")
var checks:=0
var failures:=0

func expect(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func settlement(team:int,x:int)->Dictionary:
	return {"name":"Northport","c":x,"r":2,"team":team,"id":x+7,"world":{"resources":[
		{"id":2,"kind":"tree","amount":42,"x":1.,"z":2.},
		{"id":3,"kind":"berry","amount":7,"x":3.,"z":2.},
		{"id":5,"kind":"stone","amount":840,"x":6.,"z":2.}]},
		"economy":{"buildings":[{"type":"hall","ready":true,"hp":100,"x":.2,"z":1.2}],
			"realms":[{"resources":{"gold":704,"wood":50}}]}}

func state_for(age:int)->Dictionary:
	return {"time":1200.,"ages":[age],"cities":[settlement(1,1),settlement(0,2),settlement(0,4)],
		"explored":[{"1:2":true,"2:2":true,"3:2":true,"4:2":true}]}

func run(age:int,origin:String)->void:
	var state:=state_for(age)
	var hero:=J.enter(state)
	var city:=J.capital(state)
	var tile:=J.tile_of(city)
	var before:=JSON.stringify(state.cities)
	var now:=float(state.time)
	var tag:="%d %s "%[age,origin]
	expect(tile==Vector2i(2,2),tag+"first friendly town is capital")
	expect(J.destination(state,hero)==tile,tag+"new hero starts at home")
	expect(J.counter(city,J.door(J.hall_of(city))).get("shop",false),tag+"hall service")
	expect(J.counter(city,J.door(J.hall_of(city)),func(_at:Vector2):return false).is_empty(),tag+"no service through a wall")
	expect(J.counter(city,Vector2(70,0)).is_empty(),tag+"no remote orders")
	expect(J.counter(state.cities[0],J.door(J.hall_of(city))).is_empty(),tag+"no enemy sales")
	J.swear(hero,"  Astrid [the Brave]  ",origin,now)
	expect(hero.name=="Astrid the Brave",tag+"trim and clean character name")
	var perks:Dictionary=hero.skills.duplicate()
	J.swear(hero,"Copy","warden",now)
	expect(hero.name=="Astrid the Brave" and hero.skills==perks and hero.points==0,tag+"starting perks only once")
	J.auto_bind(hero)
	for i in range(1,5):expect(not J.shortcut(hero,i).is_empty(),tag+"belt %d"%i)
	J.save_place(hero,Vector2i(3,2),Vector3(-101.,3.,79.),.52,.04)
	expect(J.destination(state,hero)==Vector2i(3,2),tag+"resume on explored neighbour")
	var restored:Dictionary=JSON.parse_string(JSON.stringify(state))
	hero=J.enter(restored)
	expect(hero.skills==perks,tag+"character growth restored")
	expect(J.wanted_position(hero,Vector2i(3,2))==Vector3(-101.,3.,79.),tag+"hero feet survive save")
	var preview_before:=hero.duplicate(true)
	var swap:=J.shortcut(hero,1 if Kit.stats(hero).ranged else 2)
	var after:=J.compare(hero,swap,now)
	expect(not after.is_empty() and after.weapon==swap.id and after.ranged!=Kit.stats(hero).ranged,tag+"preview a weapon swap")
	expect(J.compare(hero,{"id":"knife_flint"},now).weapon=="knife_flint",tag+"preview shopping")
	expect(hero==preview_before and J.compare(hero,{"id":"bandage"},now).is_empty(),tag+"preview never changes live state")
	expect(J.shortcut(hero,2).id==Kit.Items.RANGED[age],tag+"restored ranged slot")
	restored.explored[0].erase("3:2")
	expect(J.destination(restored,hero)==tile,tag+"fall back if land unknown")
	J.did_kill(hero,"practice",now)
	J.did_kill(hero,"practice",now)
	expect(Kit.count(hero,"bronze_mark")==1,tag+"no extra badge")
	J.reply(hero,city,"trail",now)
	J.gather(state,hero,tile,Vector2(1,2))
	expect(hero.quest.found==1 and J.find_source(state,hero,tile,Vector2(1,2),.5).is_empty(),tag+"one pickup per source")
	var later:=state.duplicate(true)
	later.time+=361.
	var test_hero:Dictionary=JSON.parse_string(JSON.stringify(hero))
	expect(J.find_source(later,test_hero,tile,Vector2(1,2),.5,"",true).is_empty(),tag+"scout compass skips a renewed source")
	J.gather(later,test_hero,tile,Vector2(1,2))
	J.did_kill(test_hero,"raider",later.time)
	expect(test_hero.quest.found==1 and test_hero.chapter=="expedition",tag+"scout credit requires new locations")
	J.gather(state,hero,tile,Vector2(3,2))
	J.gather(state,hero,tile,Vector2(6,2))
	expect(hero.chapter=="report",tag+"field quest")
	J.reply(hero,city,"oak",now)
	var gold:int=hero.gold
	J.reply(hero,city,"oak",now)
	expect(hero.gold==gold and Kit.count(hero,"oak_pin")==1 and J.standing(hero,city)==8,tag+"report exactly once")
	expect(J.standing(hero,state.cities[2])==0,tag+"separate town standing")
	J.observe(hero,tile,"farm",now)
	J.observe(hero,tile,"farm",now)
	expect(hero.chapter=="road",tag+"distinct sites required")
	J.observe(hero,Vector2i(3,2),"",now)
	expect(hero.chapter=="vow",tag+"a road crossing counts")
	J.reply(hero,city,"stone",now)
	expect(Kit.count(hero,"waystone")==1 and hero.chapter=="watch",tag+"road reward")
	J.contract(hero,city,"bundle",now)
	expect(J.issuer(state,hero)==city,tag+"contract points to its issuer")
	city.team=2
	expect(J.issuer(state,hero).is_empty(),tag+"no misleading marker for captured hall")
	city.team=0
	expect(J.issuer(state,hero)==city,tag+"recapture restores contract")
	expect(J.delivery_ready(hero),tag+"wood contract ready")
	J.contract(hero,state.cities[2],"turn_in",now)
	expect(J.delivery_ready(hero),tag+"different issuer cannot settle")
	var wood:=Kit.count(hero,"wood")
	var purse:=int(hero.gold)
	var bank:=J.treasury(city)
	bank.gold=0.
	J.contract(hero,city,"turn_in",now)
	expect(J.delivery_ready(hero) and Kit.count(hero,"wood")==wood and hero.gold==purse,tag+"unpaid delivery stays with the hero")
	bank.gold=704
	J.contract(hero,city,"turn_in",now)
	J.contract(hero,city,"turn_in",now)
	expect(Kit.count(hero,"wood")==wood-3 and hero.assists==1,tag+"hand in once")
	J.contract(hero,city,"watch",now)
	expect(hero.delivery.is_empty(),tag+"cooldown")
	J.contract(hero,city,"watch",now+124.)
	J.did_kill(hero,"hunt",now+125.)
	expect(not J.delivery_ready(hero),tag+"wildlife does not count as a hostile")
	J.did_kill(hero,"raider",now+126.)
	expect(J.delivery_ready(hero),tag+"defender reward now possible")
	J.contract(hero,city,"abandon",now+127.)
	expect(hero.assists==1 and hero.delivery.is_empty(),tag+"abandon pays nothing")
	var original_stats:=Kit.stats(hero)
	J.invoke(hero,now)
	J.invoke(hero,now+1.)
	expect(hero.powerUntil==now+10.,tag+"power cooldown")
	expect(J.effective(hero,now+11.)==original_stats,tag+"power wears off")
	var stack_count:int=hero.bag.size()
	hero.hp=0.
	var old_gold:int=hero.gold
	J.revive(hero,now)
	J.revive(hero,now)
	expect(hero.deaths==1 and hero.hp>0 and hero.location.is_empty(),tag+"return to capital once")
	expect(hero.gold==old_gold-ceili(old_gold*.1) and hero.bag.size()==stack_count,tag+"loss limited to purse")
	expect(bank.gold==697,tag+"issuer pays once")
	bank.gold=704
	expect(JSON.stringify(state.cities)==before,tag+"no other treasury or harvest mutations")
	for i in 35:J.note(hero,float(i),"Log")
	expect(hero.log.size()==J.JOURNAL_LIMIT,tag+"bounded history")

class FieldView extends Node:
	var world_data:Dictionary={}
	func nature_hidden(r:Dictionary)->bool:return r.id==1

func collection_checks()->void:
	var state:=state_for(1)
	var p:=J.enter(state)
	J.swear(p,"Paju","ranger",0.)
	var city:=J.capital(state)
	var tile:=J.tile_of(city)
	var view:=FieldView.new()
	view.world_data={"resources":[
		{"id":1,"kind":"berry","x":1.,"z":0.,"amount":9.},
		{"id":2,"kind":"tree","x":2.,"z":0.,"amount":9.,"cleared":true},
		{"id":3,"kind":"stone","x":3.,"z":0.,"amount":9.}]}
	var n:=Kit.count(p,"flint")
	J.gather(state,p,tile,Vector2.ZERO,view)
	expect(Kit.count(p,"flint")==n+1,"hidden berry and cleared wood do not mask visible flint")
	expect(J.find_source(state,p,tile,Vector2.ZERO,6.,"",false,view).is_empty(),"only rendered sources can be gathered")
	view.free()
	Kit.deposit_gold(p,p.gold)
	p.hp=28.
	J.rest(p,city,5.)
	expect(p.hp==28. and p.gold==0 and Kit.chest_gold(p)>0,"depositing coins does not bypass the cost of lodging")
	J.credit(p,city,12)
	J.rest(p,city,5.)
	expect(p.hp>28. and p.gold==0,"high local standing still grants free lodging")
	for era in 7:
		expect("herb" not in Kit.shop(era),"traders do not sell all contract ingredients")

func _initialize()->void:
	collection_checks()
	J.Grid.set_size(Vector2i(12,10))
	for age in 7:
		for id:String in J.CALLINGS:run(age,id)
	print("PLAYER JOURNEY checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
