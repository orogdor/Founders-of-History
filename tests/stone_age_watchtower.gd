extends SceneTree
## Kiviajal ehitatakse ainult väikest puidust vahitorni (mängija ja AI); pronksiajast saab valida.
## godot --headless --path . -s tests/stone_age_watchtower.gd
const Profile=preload("res://scripts/fortification_profile.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Defense=preload("res://scripts/ai_stone_defenses.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Models=preload("res://scripts/fortification_models.gd")
const Walk=preload("res://scripts/wall_walk.gd")
var checks:=0
var failures:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(message)

func building(kind:String,x:=0.,z:=0.)->Dictionary:return {"type":kind,"x":x,"z":z,"hp":350.,"ready":true,"team":0}

func _initialize()->void:run.call_deferred()

func run()->void:
	check(Profile.watchtower_tier(1,0)==Profile.TIMBER_SMALL,"Stone Age forces the small watchtower")
	check(Profile.watchtower_tier(1,1)==1 and Profile.watchtower_tier(Profile.TIMBER_SMALL,2)==Profile.TIMBER_SMALL,"Later eras keep the player's size choice")
	var designed:={"type":"watchtower","woodFortTierV1757":1,"houseDesignV354":{"id":"watchtower@0"}}
	Profile.apply_watchtower_era(designed,0)
	check(Profile.small_tower(designed) and Profile.uses_model(designed),"A new Stone Age watchtower becomes the small model tower")
	var bronze:={"type":"watchtower","woodFortTierV1757":1}
	Profile.apply_watchtower_era(bronze,1)
	check(not Profile.small_tower(bronze),"Bronze Age watchtowers keep the regular size")
	var palisade:={"type":"palisade","woodFortTierV1757":1}
	Profile.apply_watchtower_era(palisade,0)
	check(int(palisade.woodFortTierV1757)==1,"The rule changes only watchtowers")
	# Väike torn on päriselt väiksem: jalam alla 3 m, platvormil kuus kaitsjakohta.
	var layout:=Profile.timber_tower_layout(true)
	check(float(layout.base.x)*2.<3. and float(layout.base.y)*2.<3. and Walk.capacity({"type":"watchtower","woodFortTierV1757":Profile.TIMBER_SMALL})==6,"The small tower has a compact footprint and six guard places")
	var model:=Models.create({"type":"watchtower","woodFortTierV1757":Profile.TIMBER_SMALL,"fortificationEra":0},0)
	var box:AABB=(model.get_child(0) as MeshInstance3D).mesh.get_aabb()
	check(box.size.x<3.8 and box.end.y<5.3,"The Stone Age lookout model stays small (%s)"%box)
	model.free()
	# AI kiviajal: kaitseplaani vahitorn ehitatakse väikesena.
	var town:Dictionary={"id":9,"name":"QA","team":0,"c":3,"r":3,"economy":Economy.initial_state(4,"continents",1),"world":{"resources":[]}}
	town.economy.realms[0].pop=12.
	town.economy.buildings=[building("hall"),building("house",-25,-15),building("house",-25,0),building("house",-25,15),building("well",0,20),building("hunter",20,20),building("lumber",20,-20)]
	for key in town.economy.realms[0].resources:town.economy.realms[0].resources[key]=100.
	var state:Dictionary={"ages":[0],"time":1000.,"seed":4}
	var nav:=Nav.new(-70,-70,141,141,func(_x,_z):return true);nav.rebuild(town.economy.buildings,[])
	var outline:=[{"x":-48.,"z":-48.},{"x":48.,"z":-48.},{"x":48.,"z":48.},{"x":-48.,"z":48.}]
	var plan:Dictionary={"version":177,"outlineV176":outline,"slots":[{"type":"watchtower","x":48.,"z":48.,"wallAngleV175":0.}]}
	Defense.tick(state,town,{"nav":nav},func(type):return "" if type in ["palisade","woodgate","watchtower"] else "locked",func():return plan)
	var towers:Array=town.economy.buildings.filter(func(b):return b.type=="watchtower")
	check(towers.size()==1,"Stone Age AI commissions the planned watchtower (%s)"%str(town.get("aiStoneDefenseStatusV166",{})))
	if towers.size()==1:check(Profile.small_tower(towers[0]) and int(towers[0].get("fortificationEra",-1))==0,"Stone Age AI builds only the small watchtower")
	print("STONE_AGE_WATCHTOWER %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
