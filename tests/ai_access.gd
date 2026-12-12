extends SceneTree
const Navigation=preload("res://scripts/local_navigation.gd")
const Gates=preload("res://scripts/ai_road_gates.gd")

func _initialize():
 var nav=Navigation.new(-10,-10,21,21,func(_x,z):return z==0)
 var hall={"type":"hall","x":-20,"z":0,"hp":100,"accessEntry":{"x":-8,"z":0}}
 var buildings=[hall];nav.rebuild(buildings,[])
 var banks:=Navigation.new(-24,-24,49,49,func(x,_z):return abs(x)>2)
 banks.rebuild(buildings,[])
 var gate:={"x":12,"z":0}
 assert(not banks.can_supply_home(gate,buildings),"An open plot on an isolated bank cannot receive building materials")
 assert(banks.can_supply_home({"x":-12,"z":2},buildings),"A gate on the near bank stays eligible")
 var store:={"type":"warehouse","x":16,"z":12,"hp":100,"ready":true}
 banks.rebuild([hall,store],[])
 assert(banks.can_supply_home(gate,[hall,store]),"A reachable local warehouse may supply a separated district")
 assert(banks.can_supply_home(gate,[]),"Do not disable cross-tile deliveries to districts without a hall")
 var workers={"builder":{"x":8,"z":0,"carried":1}}
 assert(not nav.preserves_access({"type":"house","x":0,"z":0},buildings,workers,[]),"A house must not close the only route to a worker")
 assert(nav.preserves_access({"type":"house","x":0,"z":9},buildings,workers,[]),"A house away from the route should be allowed")
 var meadow=Navigation.new(-10,-10,21,21,func(_x,_z):return true)
 meadow.rebuild(buildings,[])
 assert(meadow.preserves_access({"type":"house","x":0,"z":0},buildings,workers,[]),"An open perimeter must let workers go around a new house")
 var covered={"builder":{"x":0,"z":0,"carried":1}}
 assert(not meadow.preserves_access({"type":"house","x":0,"z":0},buildings,covered,[]),"An open perimeter must not hide a worker covered by the house")
 var porch={"type":"lumber","x":9,"z":8,"hp":100,"accessEntry":{"x":4,"z":0}}
 var village:=Navigation.new(-24,-24,49,49,func(_x,_z):return true)
 var trees:=[{"kind":"tree","x":0,"z":0,"amount":10},{"kind":"stone","x":-20,"z":20,"amount":10}]
 village.rebuild([hall,porch],trees)
 assert(village.is_site_open(0,0) and not village.is_open(0,0),"Construction can clear a tree without erasing its walking collision")
 assert(not village.is_site_open(-20,20),"A fixed deposit still obstructs construction")
 assert(village.preserves_access({"type":"house","x":0,"z":0},[hall,porch],{},[]),"A covered doorway waypoint can move onto the neighboring approach")
 assert(not village.preserves_access({"type":"house","x":0,"z":0},[hall,porch],{"worker":{"x":4,"z":0,"carried":1}},[]),
  "A worker carrying goods cannot be relocated by shifting a doorway waypoint")
 var road := [{"x":31.0,"z":25.0,"strength":18.0},{"x":31.0,"z":41.0,"strength":18.0},{"x":300.0,"z":33.0,"strength":150.0}]
 var wall := {"x":31.0,"z":33.0,"wallAngleV175":0.0}
 var relevant := Gates.nearby_traffic(Gates.traffic_buckets(road),wall)
 assert(relevant.size()==2 and Gates.road_crosses(wall,relevant),"A gate must recognize traffic crossing a boundary between road buckets")
 print("AI_ACCESS_OK")
 quit()
