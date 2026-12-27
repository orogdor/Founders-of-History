extends SceneTree
# Troop production and research cards must use the same discovery, including
# supplemental units whose requirements live on the troop rather than the tree.
const Screen=preload("res://scripts/research_screen.gd")
const Catalog=Screen.Catalog
const Research=Catalog.Rules
const Recruit=preload("res://scripts/military_recruitment.gd")
const Training=preload("res://scripts/military_training.gd")
const Military=preload("res://scripts/ai_military.gd")
const Availability=Recruit.AVAILABILITY
const Econ=Recruit.ECON
const SPECIAL:={"chariot":"wheel","arquebusier":"firearms","cuirassier":"gunpowder","field_cannon":"field_artillery","rifleman":"rifles","dragoon":"rifles","industrial_artillery":"rifles","tank":"combustion","motorized":"combustion"}
const PREVIOUS:={"dragoon":"cuirassier","industrial_artillery":"field_cannon"}
var checks:=0
var failures:=0
class Host extends Node:
 var city_created:=true
 var game:Dictionary
 func refresh_research_options():pass
 func update_research_status():pass
 func toggle_research_pause():pass

func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(label)

func world(kind:String,age:int)->Dictionary:
 var economy:=Econ.initial_state(3,"continents",2)
 economy.buildings=[]
 for facility:String in ["hall","stable","engineworks","steelworks","powdermill","autofactory","barracks","cartwright","siegeworkshop"]:
  economy.buildings.append({"team":1,"type":facility,"x":economy.buildings.size()*12.,"z":0.,"ready":true,"hp":1000.})
 var realm:Dictionary=economy.realms[1]
 realm.pop=80.
 realm.resources.bread=500.
 for key in ["wood","stone","iron","bronze","gunpowder","weapons","steel","machines","fuel","vehicles","carts","plank"]:realm.resources[key]=200.
 var city:={"id":1,"c":1,"r":2,"team":1,"economy":economy,"training":[],"districts":{}}
 var army:={"id":9,"team":1,"c":1,"r":2,"path":[]}
 var state:={"ages":[0,age],"cities":[city],"research":[Research.new_research(),Research.new_research()],"time":7500.,"units":[],"armies":[army],"seed":11}
 if PREVIOUS.has(kind):state.units.append({"team":1,"kind":PREVIOUS[kind],"armyId":9,"hp":100.})
 return state

func exercise(kind:String,tech:String)->void:
 var d:Dictionary=Econ.DATA.data.troops[kind]
 var age:=int(d.age)
 var state:=world(kind,age)
 var city:Dictionary=state.cities[0]
 var r:Dictionary=state.research[1]
 var route:=Catalog.Path.route(state,1,tech)
 check(not route.is_empty() and route.back()==tech,"Reachable discovery "+tech)
 if route.is_empty():return
 route.pop_back()
 r.known=route
 var stock:Dictionary=city.economy.realms[1].resources
 var before:=stock.duplicate()
 var town:={"buildings":city.economy.buildings,"resources":stock}
 check(Availability.unit_discovery(kind)==tech,"Effective requirement "+kind)
 check(kind not in Military.choices(state,1,city),"No premature AI order "+kind)
 var error:=str(Recruit.queue_land_unit(state,city,kind).get("error",""))
 check(Catalog.title(tech) in error,"Recruitment explains missing discovery for "+kind+" "+error)
 if PREVIOUS.has(kind):
  check(Availability.unit_successor(state,1,PREVIOUS[kind],town)==null,"No premature replacement "+kind)
  check(Recruit.queue_retraining(state,city,0,kind).has("error"),"No premature retraining "+kind)
 check(city.training.is_empty() and stock==before and city.economy.realms[1].pop==80.,"Locked "+kind+" leaves stock and residents untouched")
 check(Research.start_research(state,1,tech).has("ok"),"Research "+tech)
 r.progress[tech]=Research.research_cost(state,Research.DATA.data.techs[tech])-.01
 Research.tick_research(state,1.)
 check(tech in r.known and kind in Military.choices(state,1,city),"AI may commission "+kind+" after research")
 state.ages[1]=age-1
 check(kind not in Military.choices(state,1,city) and Recruit.queue_land_unit(state,city,kind).has("error"),"Age still required for "+kind)
 state.ages[1]=age
 if PREVIOUS.has(kind):
  check(Availability.unit_successor(state,1,PREVIOUS[kind],town)==kind,"Research enables replacement "+kind)
  var retrain:=state.duplicate(true)
  check(Recruit.queue_retraining(retrain,retrain.cities[0],0,kind).has("unit") and retrain.cities[0].economy.realms[1].pop==80.,"Retain residents on retraining "+kind)
 var result:=Recruit.queue_land_unit(state,city,kind)
 check(result.has("queued") and city.training.size()==1,"Paid order after discovering "+tech+" for "+kind+" "+str(result.get("error","")))
 if not result.has("queued"):return
 for key in d.cost:
  if key!="bread":check(is_equal_approx(before[key]-stock[key],d.cost[key]),"Single payment "+kind+" "+key)
 var loaded:Dictionary=JSON.parse_string(JSON.stringify(state))
 loaded.research[1].known.erase(tech)
 var old:Dictionary=loaded.cities[0].training.front()
 check(old.kind==kind and old.paidCost==result.queued.paidCost and Recruit.queue_land_unit(loaded,loaded.cities[0],kind).has("error") and loaded.cities[0].training.size()==1,"Keep old paid "+kind+" while checking new orders")

 # A save can also contain a fully trained, paid job awaiting deployment.
 # Missing modern discovery IDs must not retroactively revoke its unit.
 old.progress=old.total
 loaded.cities[0].trainingAgent={"x":0.,"z":0.}
 var done:=Training.new().tick(loaded,loaded.cities[0],null,0.)
 check(done.get("completed")==kind and loaded.cities[0].training.is_empty() and loaded.units.back().kind==kind,"Keep deployment of a pre-patch "+kind)

func panel_checks()->void:
 var host:=Host.new()
 host.game=preload("res://tests/research_tree.gd").state()
 root.add_child(host)
 var screen:=Screen.new()
 screen.host=host
 screen.theme=Screen.Ui.shared()
 host.add_child(screen)
 screen.open_screen()
 for kind:String in SPECIAL:
  check(kind in screen.catalog.units[SPECIAL[kind]],"Catalogue lists "+kind+" under "+SPECIAL[kind])
 for tech:String in ["wheel","gunpowder","firearms","field_artillery","renaissance","rifles","combustion","modernity","industrialization"]:
  screen.select_technology(tech)
  var contents:=screen.detail.get_parsed_text()
  var names:Array=screen.catalog.units[tech]
  check(screen.selected==tech,"Select "+tech)
  for kind:String in names:
   var label:=Research.translated(Econ.DATA.data.troops[kind].name)
   check(label in contents,tech+" displays "+label)
   var text:=screen.catalog.unit_line(kind,tech)
   for facility:String in Econ.DATA.data.troops[kind].requires:check(Catalog.name_of(facility) in text,"Lists "+facility+" for "+kind)
  if tech=="rifles":
   for kind:String in ["dragoon","industrial_artillery","rifleman"]:
    check(kind in names and tech in screen.catalog.filter_ids(5,"",Econ.DATA.data.troops[kind].name,host.game.research[0]),"Find "+kind+" under rifles")
  if tech=="industrialization":check("dragoon" not in names and "industrial_artillery" not in names and "line_infantry" in names,"Era alone does not grant dragoons or heavy artillery")
  if tech=="modernity":check("tank" in names and Catalog.title("combustion") in screen.catalog.unit_line("tank",tech),"Tank card links to its earlier engine requirement")
  if tech=="combustion":check("tank" in names and screen.tr(Catalog.AGE_NAMES[6]) in screen.catalog.unit_line("tank",tech),"Engine discovery states the tank's later age")
 host.free()

func run()->void:
 for kind:String in SPECIAL:exercise(kind,SPECIAL[kind])
 for kind:String in ["pikeman","line_infantry","modern_infantry","machinegun_team","rocket_team"]:
  var state:=world(kind,int(Econ.DATA.data.troops[kind].age))
  check(Availability.unit_discovery(kind).is_empty() and Recruit.queue_land_unit(state,state.cities[0],kind).has("queued"),"Age-only unit retained in older saves "+kind)
 panel_checks()
 print("UNIT_DISCOVERIES %d checks, %d failures"%[checks,failures])
 quit(1 if failures>0 else 0)

func _initialize()->void:
 run.call_deferred()
