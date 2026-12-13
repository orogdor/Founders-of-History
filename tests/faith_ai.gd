extends SceneTree
# godot --headless --path . -s tests/faith_ai.gd
const Planner=preload("res://scripts/ai_build_planning.gd")
const Rules=preload("res://scripts/city_build_rules.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Market=preload("res://scripts/land_market.gd")
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(message)

func town(team:=1)->Dictionary:
 var city:Dictionary={"team":team,"id":2,"c":1,"r":3,"world":{"resources":[]},"economy":Economy.initial_state(4,"continents",2),"faithV1":{"path":["nature"],"points":4.}}
 var realm:Dictionary=city.economy.realms[team]
 realm.pop=12.
 for key in ["bread","wood","stone","water","plank"]:realm.resources[key]=90.
 for kind in ["hall","well","lumber","hunter","quarry","study","house","house","house","house","house"]:
  city.economy.buildings.append({"team":team,"type":kind,"ready":true,"hp":100.})
 return city

func pick(city:Dictionary,age:=1,excluded:Array=[],open:=false)->String:
 var state:Dictionary={"ages":[age,age],"time":1700.,"cities":[city],"research":[{"known":["commerce"]},{"known":["commerce"]}],"units":[]}
 var rule=func(kind):
  if not open and kind not in Planner.WORSHIP:return "locked"
  return Rules.urban_rule(state,city,{"mountain":false},kind,false,false,city.economy.buildings)
 var planner:=Planner.new()
 var result:Variant=planner.choose(state,city,rule,excluded)
 return "" if result==null else result.type

func _initialize()->void:
 for age in 3:
  var city:=town()
  var kind:String=Planner.WORSHIP[age]
  check(pick(city,age)==kind,"Preferred affordable venue: "+kind)
  check(not Market.should_offer(kind,12,false),"City builds the venue, not a private offer")
  city.economy.buildings.append({"type":kind,"hp":5.,"ready":false,"team":1})
  check(pick(city,2)=="","No duplicate while under construction")
  city.economy.buildings.back().ready=true
  check(pick(city,2)=="","No duplicate once ready")
 check(pick(town(0))=="","Never order human construction")
 check(pick(town(),2,["faith_school"])=="shrine","Failed survey falls back to affordable earlier site")
 var city:=town()
 city.erase("faithV1")
 check(pick(city)=="","No tradition in a legacy city")
 city=town()
 var realm:Dictionary=city.economy.realms[1]
 for key in ["foodShortage","waterShortage","housingShortage"]:
  realm[key]=true
  check(pick(city)=="","No prestige during "+key)
  realm.erase(key)
 for key in ["bread","water","wood","stone"]:
  var saved:Dictionary=realm.resources.duplicate()
  realm.resources={key:0.}
  for k in ["bread","water","wood","stone"]:
   if k!=key:realm.resources[k]=90.
  check(pick(city)=="","No prestige without "+key)
  realm.resources=saved
 realm.resources.wood=35.
 check(pick(city,0)=="","No spending the civilian reserve")
 realm.resources.wood=36.
 check(pick(city,0)=="sacred_site","Enough wood after leaving 24")
 var ready:=town()
 ready.economy.realms[1].pop=23.
 for i in 3:ready.economy.buildings.append(ready.economy.buildings.back().duplicate())
 for kind in ["civic_watch_house","market","cellar","barracks","mason","warehouse","trading_post","pasture","forester","archery","tannery","saw","fisher"]:
  ready.economy.buildings.append({"team":1,"type":kind,"hp":100.,"ready":true})
 check(pick(ready,1,[],true)=="weaver","Missing basic cloth still takes priority")
 ready.economy.buildings.append({"team":1,"type":"weaver","hp":100.,"ready":true,"workerLimit":1})
 check(pick(ready,1,[],true)=="shrine","Established town chooses a shrine using normal urban rules")
 check(pick(town(),1,[],true)=="market","Real first market outranks a shrine")
 print("FAITH_AI checks=",checks," failures=",failures)
 quit(1 if failures>0 else 0)
