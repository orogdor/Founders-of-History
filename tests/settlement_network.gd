extends SceneTree
const Villages=preload("res://scripts/village_economy.gd")
const Charter=preload("res://scripts/market_charter.gd")
const Frontier=preload("res://scripts/frontier_control.gd")
const History=preload("res://scripts/world_annals.gd")
const Policy=preload("res://scripts/realm_strategy.gd")
const Daily=preload("res://scripts/daily_town.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const District=preload("res://scripts/district_context.gd")
const People=preload("res://scripts/settlement_residents.gd")
var failures:=0
var checks:=0
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(what)
func _initialize()->void:
 run.call_deferred()
func run()->void:
 var cycle:={"ages":[0,0,0,0],"time":0.}
 var queue:=[]
 var order:=[]
 for i in 12:
  cycle.time+=6.
  Policy.schedule(cycle,queue)
  if not queue.is_empty() and i%3!=0:order.append(queue.pop_front())
 check(order.slice(0,6)==[1,2,3,1,2,3],"Every rival gets its turn even if a slot is missed")
 var state:={"seed":4242,"time":1800.,"ages":[2,2],"cities":[],"settlers":[],"villageWagons":[],"relations":{"0:1":{"status":"war"}},"explored":[{"3:0":true},{}]}
 var town:={"c":0,"r":0,"team":0,"name":"Alpha","id":0,"world":{"workers":{},"resources":[]},"economy":Economy.initial_state(4242,"inland",2)}
 state.cities.append(town)
 var realm:Dictionary=town.economy.realms[0]
 realm.pop=12
 for key in Charter.COST:realm.resources[key]=120.
 town.economy.buildings=[{"type":"hall","ready":true,"hp":100,"team":0,"x":1,"z":1}]
 var site:=District.create(town,Vector2i(3,0),{"workers":{},"resources":[]},4242,1800.)
 for kind in ["hunter","house","house","trading_post","house"]:
  site.economy.buildings.append({"type":kind,"team":0,"hp":100,"x":site.economy.buildings.size()*14,"z":10,"ready":true})
 Villages.review(town,1800.)
 check(site.village.kind=="Market town","Market criteria")
 var life:=People.prepare(town,1800.,2)
 Villages.review(town,1800.)
 check(site.village.population>0,"Occupied hamlet")
 check(site.village.population<=realm.pop,"No extra population")
 var mood:float=site.village.happiness
 var tavern:={"type":"taberna","team":0,"hp":100,"ready":true,"assigned":0.}
 site.economy.buildings.append(tavern)
 Villages.review(town,1800.)
 check(site.village.happiness==mood,"Vacant tavern offers no service")
 tavern.assigned=1.
 Villages.review(town,1800.)
 check(site.village.happiness==mood+4.,"Staffed taberna improves village mood")
 site.economy.buildings.pop_back()
 Villages.review(town,1800.)
 var before:float=realm.resources.wood
 Villages.deposit(site,realm.resources,"wood",6.)
 check(realm.resources.wood==before and site.villageStore.wood==6.,"Store before dispatch")
 Villages.dispatch(state,town,"3:0",site,func(_a,_b,_t,_p):return null)
 check(state.villageWagons.is_empty() and site.villageStore.wood==6.,"Blocked route")
 state.time+=30.
 Villages.dispatch(state,town,"3:0",site,func(_a,_b,_t,_p):return [{"c":2,"r":0},{"c":1,"r":0},{"c":0,"r":0}])
 check(state.villageWagons.size()==1 and site.villageStore.is_empty(),"Exactly one cargo")
 state.checkpoints={"1:0":1}
 state.nextVillageReview=state.time+500.
 Villages.tick(state,300.,Callable(),func(_step):return true)
 var waiting:Dictionary=state.villageWagons[0]
 check(waiting.c==2 and waiting.path.size()==2 and waiting.goods.wood==6.,"Stop at a blockade on the second link")
 state.checkpoints.clear()
 Villages.tick(state,1.,Callable(),func(_step):return true)
 check(waiting.c==2 and waiting.travelClock==1.,"No stored travel while blocked")
 var cart:Dictionary=JSON.parse_string(JSON.stringify(state.villageWagons[0]))
 realm.resources.wood=1.
 Villages.receive(town,cart,1830.)
 Villages.receive(town,cart,1830.)
 check(realm.resources.wood==7. and town.villageTrips==1,"Reloaded cargo once")
 realm.resources.wood=before
 state.villageWagons.clear()
 site.villageStore={"bread":8.}
 var guards:={"team":1,"count":2,"units":[{"rations":0.},{"rations":0.}]}
 Frontier.control(state,town,"3:0",site,guards)
 check(guards.units[0].rations==2. and site.villageStore.bread==4.,"Loot conserved")
 state.time+=50.
 Frontier.control(state,town,"3:0",site,guards)
 check(site.outpost.held,"Occupation")
 state.relations["0:1"].status="neutral"
 Frontier.control(state,town,"3:0",site,{})
 check(not site.has("outpost"),"Liberation")
 state.checkpoints={"3:0":1}
 check(not Frontier.blocked(state,0,site),"Peace opens roads")
 state.relations["0:1"].status="war"
 check(Frontier.blocked(state,0,site),"War closes roads")
 state.relations={}
 town.occupation={"acceptance":0.}
 Frontier.integrate(town,1200.)
 check(town.resistance==.5,"Assimilation")
 History.tick(state,{"3:0":town,"8:4":{"team":1}})
 check(state.eraMaps["2"].size()==1,"Unexplored land hidden")
 state.time+=60.
 state.ages[0]=3
 state.explored[0]["8:4"]=true
 History.tick(state,{"3:0":town,"8:4":{"team":1}})
 check(state.eraMaps["3"].size()==2 and state.eraMaps["2"].size()==1,"Frozen era boundaries")
 state.ages[0]=2
 Policy.review(state,1,false)
 check(Policy.focus(state,1)!="sea","No inland navy")
 var strategies:={}
 for seed_id in range(256):
  var scenario:={"time":0.,"seed":seed_id,"ages":[1,1],"cities":[],"relations":{}}
  Policy.review(scenario,1,true)
  strategies[Policy.focus(scenario,1)]=true
  if strategies.size()==Policy.NAMES.size():break
 check(strategies.size()==6,"All six strategies can emerge")
 var rival:={"team":1,"economy":{"realms":[{},{"foodShortage":true}]}}
 var crisis:={"time":0.,"seed":42,"ages":[1,1],"cities":[rival],"relations":{"0:1":{"status":"war"}}}
 Policy.review(crisis,1,true)
 check(rival.nationalFocus=="farms","Hunger takes priority over war")
 crisis.time=181.
 rival.economy.realms[1].foodShortage=false
 Policy.review(crisis,1,true)
 check(rival.nationalFocus=="army","Wartime mobilisation resumes")
 var base:={"activity":"idle","goal":Vector2.ZERO}
 var visitor:={"id":1,"jobKind":"farm"}
 var routine:={"places":{"market":[[5,6]],"age":2},"square":[0,0],"raining":true}
 check(Daily.plan(visitor,routine,0.,base,Vector2.ONE).activity=="shelter","Rain")
 routine.raining=false
 check(Daily.plan(visitor,routine,0.,base,Vector2.ONE).activity=="show_goods","Farmer")
 routine.places.merge({"inn":[[4,6]],"barracks":[[1,2]],"dock":[[4,9]],"warehouse":[[9,4]]})
 visitor.jobKind="dock"
 var work:={"activity":"work"}
 check(Daily.plan(visitor,routine,0.,work,Vector2.ONE).face==Vector2(4,9),"Dock cargo")
 visitor.jobKind="warehouse"
 check(Daily.plan(visitor,routine,0.,work,Vector2.ONE).face==Vector2(9,4),"Wagon cargo")
 check(Daily.plan(visitor,routine,600.,base,Vector2.ONE).activity=="lyre","Evening music")
 visitor.id=2
 check(Daily.plan(visitor,routine,600.,base,Vector2.ONE).activity=="drink","Tavern guest")
 visitor.adultAt=601.
 check(Daily.plan(visitor,routine,600.,{"activity":"play"},Vector2.ONE).activity=="play","Children keep playing")
 visitor.jobKind="barracks"
 check(Daily.plan(visitor,routine,8700.,work,Vector2.ONE).activity=="parade","Parade")
 visitor.jobKind="house"
 visitor.id=1
 check(Daily.plan(visitor,routine,1440.,base,Vector2.ONE).activity=="shopping","Market day")
 routine.places.festival=1600.
 check(Daily.plan(visitor,routine,1580.,base,Vector2.ONE).activity=="clap","Festival")
 check(Daily.plan(visitor,routine,1580.,{"activity":"panic"},Vector2.ONE).activity=="panic","Danger overrides festival")
 state.ages[0]=1
 check(not Charter.reason(state,town,site).is_empty(),"No early charter")
 state.ages[0]=2
 for p in life.people:
  p.familyId=p.id
  p.home=[689,10] if p.id<3 else [1,1]
 var copy:Dictionary=town.duplicate(true)
 copy.c=1
 state.cities=[copy]
 var suburb:Dictionary=copy.districts["3:0"]
 for p in copy.residentLife.people:
  if p.id<3:p.home=[464,10]
 check(not Charter.reason(state,copy,suburb).is_empty(),"Near alev needs an escort")
 suburb.village.guarded=true
 suburb.village.population=6
 copy.villageTrips=3
 check(Charter.reason(state,copy,suburb).is_empty(),"Protected charter near parent")
 state.cities=[town]
 var shop:Dictionary=site.economy.buildings[4]
 shop.ownerFamily="8"
 shop.tenure="private"
 check(not Charter.reason(state,town,site).is_empty(),"Keep remote private titles")
 shop.tenure="rented"
 check(Charter.reason(state,town,site).is_empty(),"Renters are not private owners")
 var result:=Charter.grant(state,town,site,Vector2(-20,0))
 check(result.has("city"),"Charter "+str(result.get("error","")))
 if result.has("city"):
  var child:Dictionary=result.city
  check(child.economy.realms[0].pop==3 and realm.pop==9 and life.people.size()==9,"Families transfer")
  check(not shop.has("ownerFamily"),"Release remote operator")
  check(town.districts.is_empty() and child.economy.buildings.size()==6 and not child.economy.buildings[0].has("virtual"),"One physical hall")
  check(realm.resources.wood==before-45 and child.economy.realms[0].resources.wood==20.,"No free starter resources")
  check(not Charter.grant(state,town,site,Vector2.ZERO).has("city"),"Stale charter blocked")
 var view:=VBoxContainer.new()
 root.add_child(view)
 History.show_in(view,JSON.parse_string(JSON.stringify(state)))
 check(view.get_child_count()==1,"History view survives JSON")
 var timeline:=view.get_child(0)
 var tabs:=timeline.get_child(0)
 tabs.get_child(0).pressed.emit()
 var early:int=timeline.get_child(1).texture.get_width()
 tabs.get_child(1).pressed.emit()
 check(timeline.get_child(1).texture.get_width()>early,"Era tabs switch independent map snapshots")
 view.free()
 print("NETWORK ",checks," checks, ",failures," failures")
 quit(1 if failures>0 else 0)
