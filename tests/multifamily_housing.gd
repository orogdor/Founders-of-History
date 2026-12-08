extends SceneTree
const Multi=preload("res://scripts/multifamily_housing.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
const Budget=preload("res://scripts/house_family_budget.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const Properties=preload("res://scripts/city_properties.gd")
const Families=preload("res://scripts/resident_families.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;push_error(label)
func _initialize()->void:
 var stock:={"wood":300.,"stone":300.,"clay":300.,"plank":300.,"cutstone":300.,"gold":0.}
 var wallet:={"gold":500.}
 var state:={"ages":[2],"research":[{"known":["iron_markets"]}]}
 var city:={"team":0,"economy":{"realms":[{"pop":60.}]}}
 var at:=Vector2.ZERO
 while posmod(hash(Vector2i(at)),3)!=0:at.x+=1.
 var plot:Dictionary=preload("res://scripts/historical_streets.gd").street_plot(at,Vector2.DOWN)
 var polygon:PackedVector2Array=preload("res://scripts/land_market.gd").polygon(plot)
 var fit:=Sites.fit_automatic("house@2",at,[0.],null,[],[],stock,[1],PackedVector4Array(),1.8,false,Callable(),Callable(),polygon,false,true)
 check(fit.has("design"),"A larger Roman home fits its surveyed plot")
 if not fit.has("design"):quit(1);return
 var quote:=Budget.quote(2,1,stock,wallet,{},true)
 var previous:=float(quote.fee)
 var plan:Dictionary=fit.design
 check(Multi.offer(state,city,at,1,plan,quote,stock,wallet),"A funded later Roman street house can add a rented upper room")
 check(plan.get("upper",{}).has("stairs") and float(quote.fee)>previous,"The storey has access and a real extra material cost")
 check(plan.upper.openings.any(func(o):return o.type=="door" and o.point==plan.upper.stairs.end),"The upper stair reaches an actual upper-floor door")
 var model=load("res://scripts/house_plan_model.gd").new()
 root.add_child(model)
 model.rebuild(plan)
 check(model.get_node_or_null("SecondStorey")!=null and model.find_child("SecondFloorStair",true,false)!=null,"The upper room and its staircase render as part of the building")
 model.queue_free()
 var b:={"type":"house","streetHome":true,"housingUnitsV1":2,"houseDesignV354":plan,"ready":true,"hp":100}
 check(Econ.house_capacity(b)==4.,"Two units provide housing for four people")
 var restored:Dictionary=JSON.parse_string(JSON.stringify(b))
 check(Econ.house_capacity(restored)==4. and restored.houseDesignV354.upper.has("stairs"),"A two-unit dwelling survives a JSON save and load")
 var bronze:Dictionary={"ages":[1],"research":[{"known":["iron_markets"]}]}
 var early:=Sites.design("house@2",1,0)
 check(not Multi.offer(bronze,city,at,1,early,Budget.quote(2,1,stock,wallet,{},true),stock,wallet),"Roman rental rooms do not appear in the Bronze Age")
 state.research[0].known=[]
 check(not Multi.offer(state,city,at,1,early,Budget.quote(2,1,stock,wallet,{},true),stock,wallet),"The iron-era market prerequisite is required")
 state.research[0].known=["iron_markets"]
 check(not Multi.offer(state,city,at,1,early,Budget.quote(2,1,stock,{}, {},true),stock,{"gold":0.}),"Families cannot add a storey they cannot afford")
 var tenant:={"gold":10.};var landlord:={"gold":10.};var treasury:={"gold":0.};var town:={}
 Properties.collect_private_tenant(town,tenant,landlord,treasury)
 check(is_equal_approx(tenant.gold,9.6) and is_equal_approx(landlord.gold,10.32) and is_equal_approx(treasury.gold,.08),"Rent goes to the private landlord and tax to the town")
 check(is_equal_approx(tenant.gold+landlord.gold+treasury.gold,20.),"Rental payments conserve gold")
 var rented_city:={"familyAccounts":{"1":{"gold":10.},"3":{"gold":10.}}}
 var public_stock:={"gold":0.}
 Properties.collect_multi_dues(rented_city,{"tenure":"rented"},"1",{"1":true,"3":true},public_stock)
 check(is_equal_approx(public_stock.gold,.8) and is_equal_approx(rented_city.propertyRent,.64),"Both households pay rent and tax once in a public rental")
 var owned_city:={"familyAccounts":{"1":{"gold":10.},"3":{"gold":10.}}}
 var private_stock:={"gold":0.}
 Properties.collect_multi_dues(owned_city,{"tenure":"private"},"1",{"1":true,"3":true},private_stock)
 check(is_equal_approx(private_stock.gold,.16) and is_equal_approx(owned_city.familyAccounts["1"].gold,10.24) and is_equal_approx(owned_city.familyAccounts["3"].gold,9.6),"The private owner receives rent while the town receives both taxes")
 var life:={"homes":[[0,0],[0,0],[0,0],[0,0]],"square":[0,0],"familyHomes":{"1":{"door":[0,0],"beds":4}},"people":[{"id":1,"familyId":1},{"id":2,"familyId":1},{"id":3,"familyId":3},{"id":4,"familyId":3}]}
 Families.assign_homes(life)
 check(life.people.all(func(p):return p.home==[0,0]),"Two families can live at the same address")
 var limited:={"homes":[[0,0],[0,0],[0,0],[0,0],[0,0],[0,0]],"square":[9,9],"familyHomes":{"1":{"door":[0,0],"beds":4}},"unitLimits":{"0,0":2},"people":[{"id":1,"familyId":1},{"id":2,"familyId":1},{"id":3,"familyId":3},{"id":4,"familyId":3},{"id":5,"familyId":5}]}
 Families.assign_homes(limited)
 check(limited.people[4].home==[9,9],"A third family cannot overbook a two-unit building")
 var neighbors:={"unitLimits":{"0,0":2},"people":[{"id":1,"familyId":1,"home":[0,0],"partnerId":-1,"parents":[],"adultAt":-1.},{"id":3,"familyId":3,"home":[0,0],"partnerId":-1,"parents":[],"adultAt":-1.}]}
 Families.settle({"id":1},neighbors,0.)
 check(neighbors.people[0].familyId==1 and neighbors.people[1].familyId==3,"Unrelated tenants sharing a building remain distinct families")
 var hall_family:={"homes":[[9,9],[9,9],[0,0],[0,0],[0,0],[0,0]],"square":[9,9],"familyHomes":{"1":{"door":[0,0],"beds":4}},"unitLimits":{"0,0":2},"people":[{"id":1,"familyId":1},{"id":2,"familyId":1},{"id":3,"familyId":3,"home":[9,9]},{"id":4,"familyId":3,"home":[9,9]}]}
 Families.assign_homes(hall_family)
 check(hall_family.people[2].home==[0,0] and hall_family.people[3].home==[0,0],"A family at the hall can move together into the vacant rented unit")
 print("MULTIFAMILY checks=",checks," failures=",failures)
 quit(1 if failures else 0)
