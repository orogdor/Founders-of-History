extends SceneTree

const Housing=preload("res://scripts/housing_rules.gd")
const Market=preload("res://scripts/land_market.gd")
const Properties=preload("res://scripts/city_properties.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
const Ops=preload("res://scripts/building_operations.gd")
const Model=preload("res://scripts/house_plan_model.gd")

var failures:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,message:String)->void:
	if ok:return
	failures+=1
	push_error(message)

func property_flow()->void:
	var economy:=Economy.initial_state(31,"inland",1)
	economy.realms[0].pop=8.
	var home:={"type":"house","x":20.,"z":20.,"team":0,"ready":true,"hp":350.,"tenure":"rented","ownerAuto":false,
		"houseDesignV354":Sites.design("house@2",0,0),"retainedLot":[{"x":-14.,"y":-14.},{"x":14.,"y":-14.},{"x":14.,"y":14.},{"x":-14.,"y":14.}]}
	economy.buildings=[{"type":"hall","x":0.,"z":0.,"hp":350.,"ready":true},home]
	var city:={"id":9,"team":0,"c":3,"r":3,"economy":economy}
	var state:={"time":100.,"ages":[2],"cities":[city]}
	Properties.tick(state,city)
	var tenant:=str(home.get("ownerFamily",""))
	check(not tenant.is_empty(),"An occupied player home gets a tenant from the resident roster")
	if tenant.is_empty():return
	check(not Housing.offer_sale(city,city,home,NAN) and not Housing.offer_sale(city,city,home,0.),"Sale terms require an entered positive finite price")
	check(not Housing.offer_sale(city,city,home.duplicate(true),18.),"An offer must refer to the real building, not a copied record")
	city.familyAccounts[tenant].gold=40.
	check(Housing.offer_sale(city,city,home,30.),"The ruler can name a price for the current tenant")
	state.time=161.;Properties.tick(state,city)
	check(home.tenure=="rented" and str(home.houseSaleOffer.get("status",""))=="too_high","A family turns down a price far above the house's value")
	check(float(home.get("houseValueV1",0.))>0. and Housing.highest_offer(float(home.houseValueV1))<30.,"The house has a value and a highest acceptable offer")
	city.familyAccounts[tenant].gold=4.
	check(Housing.offer_sale(city,city,home,15.),"The ruler can lower the price")
	state.time=222.;Properties.tick(state,city)
	check(home.tenure=="rented" and home.has("houseSaleOffer") and str(home.houseSaleOffer.get("status",""))=="saving" and city.propertyRent>0.,"An unfunded offer waits and the house stays rented")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(state))
	city=saved.cities[0];home=city.economy.buildings[1]
	check(home.houseSaleOffer.family==tenant and home.houseSaleOffer.price==15.,"Pending offers survive JSON saves")
	var wallet:Dictionary=city.familyAccounts[tenant];wallet.gold=20.
	var rent:=float(city.propertyRent)
	var treasury:Dictionary=city.economy.realms[0].resources
	var before:=float(treasury.gold)+float(wallet.gold)
	var lot:Array=home.retainedLot.duplicate(true)
	saved.time=283.;Properties.tick(saved,city)
	check(home.tenure=="private" and home.ownerFamily==tenant and not home.has("houseSaleOffer"),"Review transfers the title to the actual tenant")
	check(is_equal_approx(treasury.gold+wallet.gold,before) and is_equal_approx(wallet.gold,4.92),"The exact agreed amount is paid once, with existing property tax unchanged")
	check(is_equal_approx(city.propertyRent,rent) and home.retainedLot==lot,"Sale stops rent and leaves the plot intact")
	city.privateHomeExtensions=false
	check(Ops.house_upgrade_preview(saved,city,home).get("error","").contains("paused"),"A private owner's extension obeys the town restriction")
	var existing:Dictionary=home.houseDesignV354
	var higher:=existing.duplicate(true);higher.wallScale=float(existing.wallScale)+10.
	check(Ops.home_redesign_error(saved,city,home,existing,higher).contains("paused"),"The designer cannot bypass the town's private extension restriction")
	var furnished:=existing.duplicate(true);furnished.items.append({"type":"basket","point":{"x":465,"y":305}})
	check(Ops.home_redesign_error(saved,city,home,existing,furnished).is_empty(),"Town extension restrictions still allow furnishing")
	city.privateHomeConstruction=false
	check(not Housing.builds_allowed(city) and Housing.builds_allowed({}),"Household construction defaults to allowed in older games")
	# A new tenant cannot buy at the outgoing family's old terms.
	var replacement:=home.duplicate(true);replacement.tenure="rented";replacement.houseSaleOffer={"family":tenant,"price":2.}
	check(not Housing.review_sale(city,replacement,{"different-family":true}) and not replacement.has("houseSaleOffer"),"Replacing the tenant cancels the outstanding offer")

func plot_flow()->void:
	var points:=PackedVector2Array([Vector2(-13,-12),Vector2(12,-12),Vector2(12,-4),Vector2(5,-4),Vector2(5,12),Vector2(-13,10)])
	var lot:=Market.drawn_home_lot(points)
	check(not lot.is_empty() and Market.polygon(lot)==points,"A concave player outline is retained, not replaced with a rectangle")
	if lot.is_empty():return
	check(Market.polygon(JSON.parse_string(JSON.stringify(lot)))==points,"Plot corners survive a save and reload")
	check(Market.drawn_home_lot(PackedVector2Array([Vector2.ZERO,Vector2(8,8),Vector2(0,8),Vector2(8,0)])).is_empty(),"Crossing plot sides are rejected")
	var nav:=LocalNavigation.new(-24,-24,49,49,func(_x,_y):return true)
	var fit:=Sites.fit_automatic("house@2",Vector2(lot.x,lot.z),[0.],nav,[],[],{"wood":99.},[0],PackedVector4Array(),4.,false,Callable(),Callable(),Market.polygon(lot),true)
	check(fit.has("design") and Geometry2D.clip_polygons(fit.get("parcel",PackedVector2Array()),points).is_empty(),"A proportionate house and an accessible yard fit within the drawn title")
	var tiny:=PackedVector2Array([Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)])
	check(Sites.fit_automatic("house@2",Vector2.ZERO,[0.],nav,[],[],{},[0],PackedVector4Array(),4.,false,Callable(),Callable(),tiny,true).has("error"),"A strict plot cannot spill outside its surveyed boundary as a fallback")

func storey_flow()->void:
	var plan:=Sites.design("house@1",0,0)
	var yard:=PackedVector2Array([Vector2(60,40),Vector2(900,40),Vector2(900,580),Vector2(60,580)])
	check(Ops.upper_household_extension(plan,yard,0).is_empty(),"Stone Age construction cannot gain an automatic upper floor")
	var upper:=Ops.upper_household_extension(plan,yard,1)
	check(upper.has("design") and upper.design.rooms==plan.rooms and upper.design.yard==plan.yard and upper.design.upper.has("stairs"),"A later upper floor preserves the ground plan and provides stairs")
	if upper.has("design"):
		var model:=Model.from_design(upper.design)
		check(model.find_child("SecondStorey",true,false)!=null,"The upper room is part of the rendered model")
		model.free();Model.clear_cache()

func run()->void:
	property_flow()
	plot_flow()
	storey_flow()
	print("HOUSING_DESIGN_FAILURES=",failures)
	quit(1 if failures else 0)
