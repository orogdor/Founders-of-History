extends SceneTree
const Builder=preload("res://scripts/builder_sim.gd")
const Forestry=preload("res://scripts/forestry.gd")
const Lumber=preload("res://scripts/lumber_production.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Gather=preload("res://scripts/gather_rules.gd")
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(message)
func _initialize()->void:
	var field:Dictionary={"type":"field","team":0,"x":0.,"z":0.,"width":48.,"depth":32.,"hp":350.,"ready":true}
	var world:Dictionary={"resources":[{"id":0,"kind":"tree","x":20.,"z":10.,"amount":0.,"removed":true,"respawnAt":5.},{"id":1,"kind":"tree","x":-21.,"z":-12.,"amount":24.,"removed":false},{"id":2,"kind":"berry","x":26.,"z":20.,"amount":0.,"removed":true,"capacity":12.,"respawnAt":5.}],"workers":{}}
	Builder.clear_footprint(world,field)
	check(world.resources[0].cleared and not world.resources[0].has("respawnAt"),"Clearing a field reserves already-cut stumps and removes scheduled regrowth")
	check(world.resources[1].removed and world.resources[1].cleared and world.resources[1].amount==0.,"The full field footprint is cleared, not only its center")
	check(not world.resources[2].get("cleared",false),"Vegetation outside the field remains available")
	world.resources[0].respawnAt=1.;world.resources[1].removed=false;world.resources[1].amount=24.
	Lumber.tick_resources({"time":10.},world,[field],10.,1.)
	check(world.resources[0].removed and world.resources[0].amount==0. and not world.resources[0].has("respawnAt"),"A legacy respawn timer cannot resurrect cleared farmland")
	check(world.resources[1].removed and world.resources[1].amount==0.,"A previously resurrected cleared tree is repaired")
	check(not world.resources[2].removed and world.resources[2].amount==12.,"Ordinary berry replenishment outside buildings remains intact")
	var forester:Dictionary={"type":"forester","team":0,"x":30.,"z":0.,"ready":true,"hp":350.}
	var economy:Dictionary={"time":10.,"buildings":[field,forester]}
	var nav:=Nav.new(-60,-60,121,121,func(_x,_z):return true)
	var empty_world:Dictionary={"resources":[],"workers":{},"forestCredits":{"0":0.},"forestryStats":{"cut":{"0":0.},"planted":{"0":0.}}}
	check(not Forestry.valid({"x":20.,"z":10.},economy,empty_world,forester,{},nav),"A forester cannot plant inside the far corner of an active field")
	check(Forestry.valid({"x":26.,"z":20.},economy,empty_world,forester,{},nav),"Unoccupied land outside the field remains plantable")
	var worker:Dictionary={"phase":"plantWork","site":{"x":20.,"z":10.},"reserved":16.,"team":0,"kind":"forester","x":22.,"z":10.,"work":20.}
	empty_world.workers["1"]=worker
	Forestry.plant(economy,empty_world,forester,30.,nav)
	check(empty_world.resources.is_empty() and worker.phase=="plantSeek" and empty_world.forestCredits["0"]==16.,"A pending illegal planting is cancelled and its tree reservation refunded")
	var natural:Dictionary={"resources":[{"id":42,"kind":"tree","x":20.,"z":10.,"amount":0.,"removed":true},{"id":43,"kind":"tree","x":26.,"z":18.,"amount":24.,"removed":false}],"workers":{}}
	for i in 100:Forestry.natural_regrowth({"time":3000.+i*30.},natural,30.,[field])
	check(natural.resources[0].removed,"Natural forest regrowth also respects the full field over repeated growth cycles")
	field.hp=0.
	check(Forestry.valid({"x":20.,"z":10.},economy,empty_world,forester,{},nav),"Destroyed farmland no longer blocks new planting")
	var camp:Dictionary={"type":"lumber","team":0,"x":-43.,"z":0.,"ready":true,"hp":350.}
	var tree:Dictionary={"id":5,"kind":"tree","x":39.,"z":1.,"amount":40.}
	var timber_economy:Dictionary={"time":0.,"buildings":[camp]}
	var woods:Dictionary={"resources":[tree],"workers":{}}
	var delivered:=0.
	for second in 500:
		timber_economy.time=second
		delivered+=Gather.gather_tree(timber_economy,woods,camp,1.,nav)
		if delivered>0.:break
	check(camp.get("timberSearchExpanded",false) and delivered>0. and tree.amount<40.,"An exhausted logging camp can walk to a farther stand, cut timber and carry a load home")
	check(is_equal_approx(delivered,(40.-float(tree.amount))*1.10),"One load yields exactly 10% more usable wood")
	check(is_equal_approx(float(woods.forestryStats.cut["0"]),40.-float(tree.amount)),"Only actual felled timber counts against forest cover")
	print("FIELD_FORESTRY ",checks," checks, ",failures," failures");quit(1 if failures else 0)
