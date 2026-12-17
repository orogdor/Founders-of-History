extends SceneTree
## Wild game breeds back, wolves thin it, an overhunted species leaves the tile
## for a while and then wanders back in.
const Game=preload("res://scripts/game_population.gd")

var failures:=0
var checks:=0

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func herds(kind: String,count: int) -> Dictionary:
	var resources: Array=[]
	for i in count:resources.append({"id":i,"kind":"game","species":kind,"x":i*10.0,"z":0.0,"amount":96.0,"capacity":96.0})
	return {"resources":resources,"revision":0}

func living(world: Dictionary) -> float:
	var total:=0.0
	for r: Dictionary in world.resources:
		if not r.get("removed",false):total+=float(r.amount)
	return total

func run(world: Dictionary,from: float,seconds: float,wolves:=0) -> float:
	var t:=from
	while t<from+seconds:
		t+=2.0
		Game.tick(world,t,2.0,wolves)
	return t

func _initialize() -> void:
	# A partly hunted herd breeds back towards its room and never above it.
	var world:=herds("deer",4)
	world.resources[0].amount=30.0
	run(world,0.0,1200.0)
	check(float(world.resources[0].amount)>60.0,"a hunted deer herd breeds back (%.1f)"%float(world.resources[0].amount))
	check(float(world.resources[1].amount)<=96.0,"a full herd stays at its room")
	# Hares breed faster than deer.
	var hares:=herds("hare",1);hares.resources[0].amount=30.0
	var deer:=herds("deer",1);deer.resources[0].amount=30.0
	run(hares,0.0,300.0);run(deer,0.0,300.0)
	check(float(hares.resources[0].amount)>float(deer.resources[0].amount),"hares recover faster than deer")
	# Wolves keep a herd below its room.
	world=herds("deer",2)
	run(world,0.0,3000.0,2)
	check(living(world)<190.0 and living(world)>20.0,"wolves thin but do not wipe out the deer (%.1f)"%living(world))
	# One herd hunted out while others live: it returns with a small group.
	world=herds("deer",4)
	world.resources[0].removed=true;world.resources[0].amount=0.0;world.resources[0].respawnAt=90.0
	run(world,0.0,100.0)
	check(not world.resources[0].removed and float(world.resources[0].amount)<40.0,"a hunted-out herd returns as a small group")
	# Overhunting: every herd gone. Nothing returns at first, then the
	# species wanders back after a long quiet time.
	world=herds("deer",4)
	for r: Dictionary in world.resources:
		r.removed=true;r.amount=0.0;r.respawnAt=90.0
	var t:=run(world,0.0,1000.0)
	check(living(world)==0.0,"an overhunted species is gone from the tile for a while")
	t=run(world,t,1200.0)
	check(living(world)>0.0,"the species wanders back in later (%.1f)"%living(world))
	t=run(world,t,6000.0)
	var back:=0
	for r: Dictionary in world.resources:
		if not r.get("removed",false):back+=1
	check(back==4,"all herd spots fill again over time (%d)"%back)
	# Thin population: a hunted spot waits until the rest has grown.
	world=herds("deer",6)
	for i in 6:
		var r: Dictionary=world.resources[i]
		if i==0:r.amount=5.0
		else:r.removed=true;r.amount=0.0;r.respawnAt=90.0
	run(world,0.0,100.0)
	var empty:=0
	for r: Dictionary in world.resources:
		if r.get("removed",false):empty+=1
	check(empty==5,"a thin population does not refill every spot at once")
	# Results are plain saved numbers.
	check(JSON.parse_string(JSON.stringify(world)) is Dictionary,"herd state is JSON-safe")
	print("GAME_POPULATION_CHECKS=%d FAILURES=%d" % [checks,failures])
	quit(1 if failures>0 else 0)
