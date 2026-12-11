extends SceneTree
const Clothes=preload("res://scripts/clothing_economy.gd")
const Needs=preload("res://scripts/city_needs.gd")
var failures:=0
func check(ok: bool,description: String) -> void:
	if not ok:
		failures+=1
		printerr(description)
func workshop(kind: String) -> Dictionary:
	return {"type":kind,"ready":true,"hp":100,"assigned":1.,"efficiency":1.}
func _initialize() -> void:
	var stock: Dictionary={"wood":20.,"bread":50.,"water":50.,"grain":12.}
	var realm: Dictionary={"pop":7,"resources":stock}
	var tailor:=workshop("tailor")
	var buildings: Array=[tailor]
	var city: Dictionary={"team":0,"wellbeingHouseholds":{"capacity":8.,"food":0.,"water":0.,"services":0},"economy":{"realms":[realm],"buildings":buildings}}
	check(Clothes.quality_cap(0)==1 and Clothes.quality_cap(1)==1 and Clothes.quality_cap(2)==2,"Era limits")
	check(Clothes.recipe(0,2,{},5).cost.has("tanned_hide") and not Clothes.recipe(0,2,{},5).cost.has("cloth"),"Stone Age can never require later materials")
	check(Clothes.recipe(1,2,{},5).cost.has("cloth") and not Clothes.recipe(1,2,{},5).cost.has("iron"),"Bronze Age uses linen, not iron")
	check(Clothes.recipe(2,2,{},5).cost.has("iron") and Clothes.recipe(2,2,{},5).cost.has("wool_cloth"),"Iron Age master recipe")
	var initial:=float(Needs.calculate(city,0).happiness_target)
	check(not Clothes.tick(city,0,45.,buildings) and not city.has("clothingV1"),"A shortfall cannot issue clothing")
	Clothes.collected(stock,"lumber",25.,7.)
	Clothes.collected(stock,"hunter",10.,7.)
	check(float(stock.raw_hide)>0 and float(stock.cloth_fiber)>0,"Actual deliveries give textile byproducts")
	var old_fiber:=float(stock.cloth_fiber)
	city.residentLife={"workPhases":{"tailor":[0.]}}
	check(not Clothes.tick(city,0,1.,buildings,true,Callable(),{},955.) and float(tailor.get("tailorProgressV1",0.))==0.,"Stock delivered at night waits for the scheduled tailor")
	check(not Clothes.tick(city,0,1.,buildings,true,Callable(),{},250.) and float(tailor.get("tailorProgressV1",0.))==0.,"The lunch break cannot cut a prepaid garment")
	check(not Clothes.tick(city,0,1.,buildings,true,Callable(),{},60.) and is_equal_approx(tailor.tailorProgressV1,3.),"Fresh materials begin real work on the next shift at the balanced daily rate")
	check(Clothes.tick(city,0,14.,buildings,true,Callable(),{},74.),"Finishing the shift work consumes the materials and issues the batch")
	check(int(Clothes.summary(city,7).count)==5 and float(stock.cloth_fiber)<old_fiber,"Only first lot is paid and issued")
	check(float(Needs.calculate(city,0).happiness_target)>initial,"Worn clothes feed the actual city happiness")
	check(Clothes.tick(city,0,45.,buildings,true,Callable(),{},119.) and int(Clothes.summary(city,7).count)==7,"Second lot supplies remaining two residents")
	check(is_equal_approx(float(stock.cloth_fiber),old_fiber-7*.55),"Partial lot pays for only two")
	var no_repeat:=float(stock.cloth_fiber)
	check(not Clothes.tick(city,0,300.,buildings) and is_equal_approx(no_repeat,float(stock.cloth_fiber)),"A covered town is not charged again")
	var tailor2:=workshop("tailor")
	var pasture:=workshop("pasture")
	var weaver:=workshop("weaver")
	var order={"2_male":{"pieces":{"shirt":{"id":"fixture","f":{"mat":"linen","c1":"#2f4f73","wear":0.}}}}}
	tailor2.tailorOrderV1=1
	tailor2.tailorOutfits=order
	tailor2.tailorQualityV1=2
	var iron_stock={"cloth":25.,"cloth_fiber":25.,"iron":20.}
	var iron_buildings=[tailor2,pasture,weaver]
	var iron_city={"team":0,"economy":{"realms":[{"pop":5,"resources":iron_stock}],"buildings":iron_buildings}}
	check(not Clothes.tick(iron_city,2,45.,iron_buildings),"Master lot cannot be paid before there is enough wool")
	check(Clothes.tick(iron_city,2,45.,iron_buildings),"Pasture sheep and weaver make wool cloth for the next lot")
	var lot:Dictionary=iron_city.clothingV1.lots[0]
	check(lot.designs["2_male"].pieces.shirt.f.c1!="#2f4f73","A missing dye actually changes the issued color")
	check(lot.quality>85.,"Master garment quality applies")
	var reloaded:Dictionary=JSON.parse_string(JSON.stringify(iron_city))
	# Restore the canonical building dictionary references after decoding.
	var saved_buildings:Array=reloaded.economy.buildings
	check(not Clothes.tick(reloaded,2,60.,saved_buildings),"Loaded covered town does not duplicate its issue")
	reloaded.economy.realms[0].resources.dyes=5.
	check(Clothes.tick(reloaded,2,45.,saved_buildings),"A newly delivered dye allows replacement by the requested design")
	check(reloaded.clothingV1.lots[0].designs["2_male"].pieces.shirt.f.c1=="#2f4f73","Paid requested color survives serialization")
	check(float(Clothes.summary(reloaded,5).happiness)>float(Clothes.summary(city,7).happiness),"Better clothes increase happiness more")
	var legacy_building:=workshop("tailor")
	legacy_building.tailorOutfits=order
	var legacy:=Clothes.legacy_population({"team":0,"economy":{"realms":[{"pop":4}]}},[legacy_building])
	check(int(legacy.lots[0].count)==4 and float(legacy.lots[0].quality)==50.,"An old visual outfit remains visibly worn without granting a happiness bonus")
	if failures==0:print("CLOTHING_ECONOMY_OK")
	quit(1 if failures>0 else 0)
