extends SceneTree
const Navigation=preload("res://scripts/local_navigation.gd")
const Gates=preload("res://scripts/ai_road_gates.gd")

func _initialize():
 var nav=Navigation.new(-10,-10,21,21,func(_x,z):return z==0)
 var hall={"type":"hall","x":-20,"z":0,"hp":100,"accessEntry":{"x":-8,"z":0}}
 var buildings=[hall];nav.rebuild(buildings,[])
 var workers={"builder":{"x":8,"z":0,"carried":1}}
 assert(not nav.preserves_access({"type":"house","x":0,"z":0},buildings,workers,[]),"A house must not close the only route to a worker")
 assert(nav.preserves_access({"type":"house","x":0,"z":9},buildings,workers,[]),"A house away from the route should be allowed")
 var meadow=Navigation.new(-10,-10,21,21,func(_x,_z):return true)
 meadow.rebuild(buildings,[])
 assert(meadow.preserves_access({"type":"house","x":0,"z":0},buildings,workers,[]),"An open perimeter must let workers go around a new house")
 var covered={"builder":{"x":0,"z":0,"carried":1}}
 assert(not meadow.preserves_access({"type":"house","x":0,"z":0},buildings,covered,[]),"An open perimeter must not hide a worker covered by the house")
 var road := [{"x":31.0,"z":25.0,"strength":18.0},{"x":31.0,"z":41.0,"strength":18.0},{"x":300.0,"z":33.0,"strength":150.0}]
 var wall := {"x":31.0,"z":33.0,"wallAngleV175":0.0}
 var relevant := Gates.nearby_traffic(Gates.traffic_buckets(road),wall)
 assert(relevant.size()==2 and Gates.road_crosses(wall,relevant),"A gate must recognize traffic crossing a boundary between road buckets")
 print("AI_ACCESS_OK")
 quit()
