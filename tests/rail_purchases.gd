extends "res://tests/late_roads.gd"
# Exercise the real municipal planner, household purchases, city bills and
# track charges. Sites, alignment and the passage of construction time are
# fixtures. Nothing replenishes the initial municipal or household goods.
const Rail=Works.Rail
const District=Works.District
const Market=preload("res://scripts/land_market.gd")
const Planner=preload("res://scripts/ai_build_planning.gd")
const Era=preload("res://scripts/era_economy.gd")

func city_build_error(city:Dictionary,kind:String)->String:
 return Rules.urban_rule(game,city,{"mountain":false},kind,false,false,Rail.owned_works(city))

func place_ai_building(city:Dictionary,_rt:Dictionary,kind:String,_parent:Dictionary,_preview:bool,_tries:int)->bool:
 var site:=Vector2(12.+city.economy.buildings.size()*9.,24.)
 var order:=Econ.place_building(District.build_economy(city,city),1,kind,site,func(_x,_y,_team):return true,Callable(),true)
 if not order.has("building"):return false
 city.economy.buildings.append(order.building)
 return true

func survey()->void:
 game.time+=121.
 Rail.survey(self,1,Freight.RAIL_SPAN,Freight.track_cost)

func shop(city:Dictionary)->void:
 var stock:=Merchants.city_stock(city)
 var requests:={}
 Merchants.rail_orders(game,city,requests)
 for key:String in requests:
  var missing:=float(requests[key])-float(stock.get(key,0))
  if missing>0.:Market.buy_for_planner(city,key,minf(missing,8.))

func setup_towns()->void:
 reset(6,["steelmaking","steam_engine","railways","modernity"])
 game.shipments=[]
 game.units=[]
 game.seed=1234
 for city:Dictionary in game.cities:
  city.economy.buildings.append(building("smelter"))
  var stock:=Merchants.city_stock(city)
  stock.gold=5000.
  stock.steel=0.
  stock.machines=0.
  stock.iron=0.
  city.familyAccounts={"9":{"gold":0.,"goods":{"iron":80.,"steel":72. if city.id==2 else 46.,"machines":15. if city.id==2 else 17.}}}
 game.cities[0].districts["6:5"]={"c":6,"r":5,"team":1,"economy":{"buildings":[building("steelworks"),building("engineworks")]}}

func eligibility()->void:
 setup_towns()
 var a:Dictionary=game.cities[0]
 var b:Dictionary=game.cities[1]
 check(not Rules.urban_rule(game,a,{"mountain":false},"railstation",false).is_empty() and city_build_error(a,"railstation").is_empty(),"Use the working engine works in the nearby district")
 a.districts["6:5"].team=2
 check(not city_build_error(a,"railstation").is_empty(),"A lost district cannot qualify a station")
 a.districts["6:5"].team=1
 connected=false
 survey()
 check(not a.has("railPlan") and not b.has("railPlan"),"Disconnected settlements acquire no rail order")
 connected=true
 b.c=51
 survey()
 check(not a.has("railPlan"),"No speculative workshop beyond track range")
 b.c=11
 b.tradeDisabled=true
 survey()
 check(not b.has("railPlan"),"No orders under embargo")
 b.tradeDisabled=false
 survey()
 check(a.railPlan.target.steel==46. and a.railPlan.target.machines==17. and b.railPlan.target.iron==35.,"Fund the six-tile line once plus one station and the second town's missing steelworks")
 check(Merchants.city_stock(a).steel==0. and Market.available(a,"steel")==46.,"Survey cannot transfer any private goods")
 var requests:={}
 Merchants.rail_orders(game,a,requests)
 check(requests.iron>=Merchants.demand(game,a).iron+20.,"The supplier can purchase a batch for export over its own needs")
 var ordinary:=a.duplicate(true)
 Market.review_prices(ordinary,[])
 Market.review_prices(a,[],requests)
 check(a.localQuotes.machines>ordinary.localQuotes.machines,"The existing price review sees the current machine order")
 for i in 10:shop(a)
 check(Merchants.city_stock(a).iron==80. and Market.available(a,"iron")==0. and Merchants.city_stock(b).iron==0.,"The order buys iron, but it does not teleport to the second town")
 var targets:={a.id:Merchants.demand(game,a),b.id:Merchants.demand(game,b)}
 Merchants.renew_supply(game,b,game.cities,targets)
 check(b.get("supplyAgreements",{}).get("iron",{}).get("source")==a.id,"The normal caravan order points to the industrial supplier")
 b.team=0
 check(Rail.active(game,b).is_empty() and Rail.active(game,a).is_empty(),"No project survives foreign capture or targets the player")
 b.team=1
 game.time+=166.
 check(Rail.active(game,b).is_empty(),"Old orders expire while surveys are suspended")
 a.transitionReserve={"steel":35.,"machines":17.5}
 b.transitionReserve={"stone":20.}
 var old:Dictionary=JSON.parse_string(JSON.stringify(game))
 Works.Research.restore_progress(old)
 check(not old.cities[0].has("transitionReserve") and not old.cities[1].has("transitionReserve"),"A loaded Modern realm owes no future milestone")
 game.ages[1]=5
 Works.Research.restore_progress(game)
 check(a.has("transitionReserve") and not Era.pay_era_cost(game,1,"modernity").paid and a.has("transitionReserve"),"An unpaid era and its shares survive reload")
 for i in 5:shop(b)
 check(Merchants.city_stock(b).steel==0.,"Expired project cannot spend more gold")
 check(Market.buy_for_planner(b,"machines",.5)==.5 and Era.pay_era_cost(game,1,"modernity").paid,"Buy the exact missing share to pay the whole final balance")
 check(not a.has("transitionReserve") and not b.has("transitionReserve"),"Free both shares immediately upon payment")

func corridor()->void:
 setup_towns()
 var a:Dictionary=game.cities[0]
 var b:Dictionary=game.cities[1]
 for work:String in ["steelworks","engineworks"]:
  survey()
  check(b.railPlan.work==work,"Request one stage of the production chain "+work)
  for i in 6:shop(b)
  var choice:Variant=Planner.new().choose(game,b,func(kind):return city_build_error(b,kind))
  check(choice!=null and choice.type==work and choice.essential_supply,"The post-transition planner builds "+work)
  if choice==null or choice.type!=work:return
  check(place_ai_building(b,{},work,b,false,16),"Paid prerequisite "+work)
  check(Rail.active(game,b).is_empty(),"Stop purchasing an order already paid for")
  b.economy.buildings.back().ready=true
 survey()
 check(not Works.plan_infrastructure(self,a),"The survey does not place an orphan station on credit")
 for i in 8:
  shop(a)
  shop(b)
 game.time+=121.
 check(Works.plan_infrastructure(self,a) and Works.plan_infrastructure(self,b),"Order both paid stations")
 check(Freight.build_rails(game,merchant_land_path)==0,"Construction remains necessary")
 for city:Dictionary in [a,b]:
  city.economy.buildings.back().ready=true
  check(is_equal_approx(Merchants.city_stock(city).gold+city.familyAccounts["9"].gold,5000.),"Each household gets exactly the city's payment")
 check(Freight.build_rails(game,merchant_land_path)==1 and game.railEdges.size()==6,"Fund the actual six-step link")
 for city:Dictionary in [a,b]:
  var stock:=Merchants.city_stock(city)
  check(is_zero_approx(stock.steel+stock.machines+Market.available(city,"steel")+Market.available(city,"machines")),"The terminal, engine works and track consumed the exact opening stock")
 check(Merchants.city_stock(b).stone==290. and Merchants.city_stock(b).plank==360.,"The second town paid for all prerequisites")
 check(Freight.build_rails(game,merchant_land_path)==0,"No second track bill")

func fractional_toll()->void:
 setup_towns()
 game.landmarks=[]
 var a:Dictionary=game.cities[0]
 var b:Dictionary=game.cities[1]
 var src:=Merchants.city_stock(a)
 var dst:=Merchants.city_stock(b)
 # After paying road tolls on an earlier load, Runsten still needs
 # 0.4225 iron to pay the whole 35-iron bill.
 dst.iron=34.5775
 survey()
 var floor_iron:=float(Merchants.demand(game,a).iron)
 src.iron=floor_iron
 var available:=Market.available(a,"iron")
 shop(a)
 check(src.iron==floor_iron+1. and Market.available(a,"iron")==available-1.,"Procure one saleable whole unit above the supplier's reserve")
 Merchants.plan(game,merchant_land_path)
 check(game.shipments.size()==1,"Dispatch a cart to cover the final fraction")
 if game.shipments.size()!=1:return
 var cargo:Dictionary=game.shipments[0]
 var toll:=float(cargo.fees[0].goods.iron)
 check(cargo.to==b.id and is_equal_approx(cargo.goods.iron+toll,1.) and is_equal_approx(toll,.05),"Load one unit and pay the ordinary five-percent toll")
 check(is_equal_approx(src.iron,floor_iron+toll) and dst.iron==34.5775,"The last unit is dispatched, not instantly credited")
 shop(a)
 check(is_equal_approx(src.iron,floor_iron+toll),"Do not order the final batch twice while a cart is on its way")

func _initialize()->void:
 eligibility()
 fractional_toll()
 corridor()
 print("RAIL_PURCHASES %d checks, %d failures"%[checks,failures])
 quit(1 if failures>0 else 0)
