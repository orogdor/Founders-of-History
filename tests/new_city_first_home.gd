extends SceneTree
const Econ=preload("res://scripts/economy_rules.gd")
const Labor=preload("res://scripts/labor_allocation.gd")
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;push_error(message)
func building(type:String)->Dictionary:
 return {"type":type,"team":1,"ready":true,"hp":350.,"x":0.,"z":0.}
func _initialize()->void:
 var econ:=Econ.initial_state(42,"inland",2)
 var stock:Dictionary=econ.realms[1].resources
 econ.realms[1].pop=4.
 stock.wood=50.;stock.stone=30.;stock.clay=0.;stock.plank=0.;stock.bread=50.;stock.water=50.
 var clay:=building("claypit")
 var saw:=building("saw")
 var hunter:=building("hunter")
 econ.buildings=[building("hall"),building("well"),building("lumber"),hunter,saw,clay]
 var city:={"id":42,"team":1,"c":0,"r":0,"economy":econ,"world":{"resources":[]}}
 var state:={"ages":[0,2],"research":[{},{}],"time":500.}
 Labor.allocate(state,city)
 check(float(clay.assigned)>=.25,"An Iron Age settlement staffs the clay pit to build its first house")
 check(float(hunter.assigned)>0.,"First-home supply does not displace the food producer")
 stock.clay=5.
 Labor.allocate(state,city)
 check(float(clay.assigned)==0.,"The special priority ends when starter clay is available")
 stock.clay=0.
 econ.buildings.append({"type":"house","team":1,"ready":false,"hp":350.,"x":12.,"z":0.})
 Labor.allocate(state,city)
 check(float(clay.assigned)==0.,"An already started home does not trigger another starter-clay reservation")
 print("NEW_CITY_FIRST_HOME checks=",checks," failures=",failures)
 quit(1 if failures else 0)
