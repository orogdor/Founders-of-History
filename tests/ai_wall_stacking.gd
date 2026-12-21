extends SceneTree
## A timber section that was upgraded to masonry must not be ordered again
## on the same spot, and copies in older saves are cleared exactly once.
const Defenses=preload("res://scripts/ai_stone_defenses.gd")
var failures:=0
func check(ok:bool,what:String)->void:
	if ok:return
	failures+=1;push_error(what)
func wall(type:String,x:float,ready:=true,hp:=350.)->Dictionary:
	return {"type":type,"x":x,"z":0.,"hp":hp,"ready":ready,"team":1,"wallAngleV175":0.,"palisadeSpanV167":7.,"drawnWallV175":true}
func _initialize()->void:
	var slot:={"type":"palisade","x":0.,"z":0.,"wallAngleV175":0.,"palisadeSpanV167":7.,"drawnWallV175":true}
	check(Defenses.slot_occupied(slot,[wall("palisade",0.)]),"Timber on its own section")
	check(Defenses.slot_occupied(slot,[wall("stonewall",0.)]),"Upgraded masonry still fills the timber section")
	check(Defenses.slot_occupied(slot,[wall("stonewall",0.,false)]),"A section under construction is taken")
	check(not Defenses.slot_occupied(slot,[]),"An empty section is free")
	check(not Defenses.slot_occupied(slot,[wall("stonewall",7.)]),"The neighbouring section does not fill it")
	check(not Defenses.slot_occupied(slot,[wall("stonewall",0.,true,0.)]),"A destroyed wall must be rebuilt")
	check(Defenses.slot_occupied({"type":"woodgate","x":0.,"z":0.},[{"type":"gatehouse","x":0.,"z":0.,"hp":500.,"ready":true}]),"An upgraded gate fills the gate site")
	var walls:Array=[{"type":"hall","x":40.,"z":0.,"hp":1200.,"ready":true,"team":1},wall("palisade",0.),wall("stonewall",0.),wall("stonewall",0.,false),wall("stonewall",7.),wall("stonewall",0.)]
	var city:={"id":1,"team":1,"c":0,"r":0,"world":{"resources":[],"revision":0},"economy":{"buildings":walls,"realms":[{"resources":{}},{"resources":{}}]}}
	check(Defenses.clear_stacked_walls({"ages":[0,1],"units":[{"team":1,"hp":10.,"garrison":{"c":0,"r":0,"x":0.,"z":0.}}],"cities":[city]},city)==3,"Three surplus copies removed")
	check(walls.size()==3 and walls.any(func(b):return b.type=="stonewall" and b.x==0. and b.ready),"The finished masonry section remains")
	print("AI_WALL_STACKING failures=",failures);quit(1 if failures else 0)
