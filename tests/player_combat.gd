extends SceneTree
## godot --headless -s res://tests/player_combat.gd
## Minimal streamed tiles with the real kit, raid, herd and sight code.
const Combat=preload("res://scripts/player_combat.gd")
const Enemies=preload("res://scripts/player_encounters.gd")
const Sight=preload("res://scripts/player_sight.gd")
const Kit=preload("res://scripts/player_kit.gd")

class View extends Node3D:
	var visible_animals:Dictionary={}
	var world_data:Dictionary={"resources":[]}
	var tree:=false
	func trunk_blocks(_from:Vector2,to:Vector2)->bool:
		return tree and absf(to.y+1.)<.30

class Living extends View:
	var wildlife_motion:=preload("res://scripts/wildlife_motion.gd").new()

class HerdView extends "res://scripts/detail_view.gd":
	func display_height(_x:float,_z:float)->float:return 0.

class Obstacle extends RefCounted:
	func herd_open(x:float,_z:float)->bool:return x<0.

class Leaf extends Node:
	var share:=0.

class Around extends Node3D:
	func tile_at(at:Vector2i)->Node:
		for tile:Node in get_children():
			if tile.get_meta("coords")==at:return tile
		return null

class Myths extends Node:
	const FolkCamp=preload("res://scripts/folk_camp.gd")
	var detail_tiles:=[]
	var models:Array=[]
	func blocks_walker(_x:float,_z:float)->bool:return false

class Host extends Node3D:
	var game:Dictionary
	var detail_root:View
	var mythic_world:Myths
	var paused:=false
	var menu_open:=false
	var simulation_paused:=false
	var ridge:=false
	func detail_rendered_height(_x:float,z:float)->float:
		return 2.5 if ridge and absf(z+1.)<.30 else 0.

class Walker extends Node:
	var pos:=Vector3.ZERO
	var yaw:=0.
	var pitch:=0.
	var host:Host
	var training_dummy:Node3D
	var blocked_everywhere:=false
	var bridge:Variant=null
	var pier:Variant=null
	func bridge_height(_x:float,_z:float)->Variant:return bridge
	func pier_height(_x:float,_z:float)->Variant:return pier
	var active:=true
	var book:=false
	func holds_clock()->bool:return book
	func current_tile()->Vector2i:return Vector2i(4,5)
	func blocked(_x:float,_z:float)->bool:return blocked_everywhere

var w:Walker
var host:Host
var c:RefCounted
var p:Dictionary
var stats:Dictionary
var checks:=0
var failures:=0
var town:Dictionary
var view:View

func _initialize()->void:
	call_deferred("run")

func run()->void:
	training()
	shooting()
	cover()
	wilderness()
	living_herd()
	scattering()
	streaming()
	defence()
	recovery()
	creatures()
	remaining_goblin()
	camp_damage()
	camp_models()
	outrider()
	cleanup()
	print("PLAYER_COMBAT checks=%d failures=%d"%[checks,failures])
	quit(1 if failures>0 else 0)

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func cleanup()->void:
	if is_instance_valid(c):c.reset()
	if is_instance_valid(host):host.free()

func setup(age:=0)->void:
	cleanup()
	w=Walker.new()
	host=Host.new()
	host.mythic_world=Myths.new()
	host.add_child(host.mythic_world)
	w.host=host
	host.add_child(w)
	view=View.new()
	host.detail_root=view
	host.add_child(view)
	root.add_child(host)
	c=Combat.new()
	p={"age":age}
	Kit.ensure(p,age)
	stats=Kit.stats(p)
	town={"id":5,"name":"Vale","team":0,"c":4,"r":5,"world":view.world_data,
		"economy":{"time":37.,"buildings":[],"realms":[{"resources":{"wood":2.}}]}}
	host.game={"time":110.,"ages":[age],"tileWorlds":{},"cities":[town],
		"mythicWorld":{"sites":[],"raids":[]},"raidsV276":[]}

func advance(dt:float,guard:=false,dodge:=false,sprint:=false)->Dictionary:
	if not host.paused and not host.menu_open and not host.simulation_paused:host.game.time+=dt
	return c.update(w,p,stats,dt,guard,dodge,sprint)

func dummy(range_m:float)->void:
	w.training_dummy=Node3D.new()
	view.add_child(w.training_dummy)
	w.training_dummy.position.z=-range_m

func ranged()->void:
	for stack:Dictionary in p.bag:
		if Kit.item(stack.id).get("ammo","")!="":
			p.gear.weapon=stack.uid
			break
	stats=Kit.stats(p)
	check(stats.ranged,"ranged weapon equipped")

func game_animal(species:String,range_m:float,amount:=96.,where:View=null)->Dictionary:
	var target:=view if where==null else where
	var r:={"kind":"game","species":species,"amount":amount,"capacity":96.,"id":18,
		"x":0.,"z":-range_m,"removed":false,"cleared":false}
	target.world_data.resources.append(r)
	var critter:=Node3D.new()
	target.add_child(critter)
	critter.position=Vector3(0.,0.,-range_m)
	target.visible_animals[r.id]=critter
	return r

func training()->void:
	setup()
	dummy(2.)
	check(c.target(w,p,stats).reach,"guard in melee reach")
	check(c.track(w,p,"practice") is Vector3,"training can be tracked")
	host.paused=true
	var before:=p.duplicate(true)
	check(c.attack(w,p,stats).is_empty() and advance(.5,true,true,true).is_empty() and p==before,"no action on pause")
	host.paused=false
	host.menu_open=true
	check(c.attack(w,p,stats).is_empty(),"menu protects input")
	host.menu_open=false
	host.simulation_paused=true
	check(c.attack(w,p,stats).is_empty(),"simulation stopped")
	host.simulation_paused=false
	w.book=true
	check(c.attack(w,p,stats).is_empty() and p==before,"no combat while the pack is open")
	w.book=false
	w.active=false
	check(c.attack(w,p,stats).is_empty() and p==before,"strategy mode cannot attack")
	w.active=true
	view.tree=true
	check(c.target(w,p,stats).is_empty(),"trunk blocks strike")
	view.tree=false
	host.ridge=true
	check(c.target(w,p,stats).is_empty(),"ridge blocks strike")
	host.ridge=false
	var first:Dictionary=c.attack(w,p,stats)
	check(first.hit and first.damage==stats.damage and p.stamina==100-stats.cost,"real strike and cost")
	check(c.attack(w,p,stats).is_empty(),"recovery")
	var ready:=float(p.combat.ready)
	p=JSON.parse_string(JSON.stringify(p))
	Kit.ensure(p,0)
	c.reset()
	check(c.attack(w,p,stats).is_empty() and p.combat.ready==ready,"recovery survives reload")
	check(is_equal_approx(c.recovery(p,ready-float(stats.delay)*.05),.05),"recovery still visible in last five percent")
	check(c.recovery(p,ready)==0. and c.recovery(p,ready-100.)==1.,"ring matches deadline and stays bounded")
	host.game.time+=stats.delay+.01
	check(c.attack(w,p,stats).hit,"second strike")
	host.game.time+=stats.delay+.01
	var result:Dictionary=c.attack(w,p,stats)
	check(result.get("kill")=="practice" and p.xp==8,"paid training")
	check(c.target(w,p,stats).is_empty(),"straw guard is down")
	host.game.time+=2.
	check(c.target(w,p,stats).hp==40,"guard reset")
	stats.damage=40
	for i in 4:
		p.stamina=100.
		host.game.time+=2.
		check(c.attack(w,p,stats).kill=="practice","can train after reward cap")
	check(p.xp==24,"daily experience cap")
	p.combat={}
	host.game.time+=2.
	check(c.attack(w,p,stats).kill=="practice" and p.xp==24,"revival cannot reset daily cap")
	host.game.time+=1440.
	check(c.attack(w,p,stats).kill=="practice" and p.xp==32,"experience resumes next day")

func shooting()->void:
	for age in 7:
		setup(age)
		ranged()
		dummy(10.)
		var count:=Kit.ammo(p)
		check(c.attack(w,p,stats).hit and Kit.ammo(p)==count-1,"ranged shot across eras")
		host.game.time+=2.
		w.yaw=PI
		check(not c.attack(w,p,stats).hit and Kit.ammo(p)==count-2,"miss still spends ammo")
		host.game.time+=2.
		w.yaw=0.
		w.training_dummy.position.z=-float(stats.range)-5.
		var far:Dictionary=c.attack(w,p,stats)
		check(not far.hit and not far.reach and Kit.ammo(p)==count-3,"out of range")
		host.game.time+=2.
		w.training_dummy.position.z=-10.
		Kit.remove(p,stats.ammoId,Kit.ammo(p))
		var energy:=float(p.stamina)
		check(not c.attack(w,p,stats).has("performed") and p.stamina==energy,"no free arrows")
	setup(5)
	ranged()
	stats.range*=1.25
	game_animal("wolf",76.)
	w.pitch=-.012
	check(c.track(w,p,"hunt")==null and c.attack(w,p,stats).hit,"empowered rifle can reach beyond compass")
	setup()
	ranged()
	dummy(10.)
	w.pitch=.10
	check(c.attack(w,p,stats).get("critical",false),"aimed high")
	setup()
	p.stamina=0.
	check(not c.attack(w,p,stats).has("performed"),"exhaustion")
	p.stamina=10.
	advance(.25,false,false,true)
	check(p.stamina<10. and p.stamina>0.,"sprint costs energy")
	advance(2.)
	check(p.stamina>10. and p.stamina<=100.,"recovery")
	p.stamina=3.
	check(advance(.25,false,false,true).sprinting,"last sprint")
	for i in 12:
		check(not advance(.125,false,false,true).sprinting,"held sprint waits for recovery")
	check(p.stamina>=10. and p.stamina<18.,"breath returns under held key")
	for i in 4:advance(.125,false,false,true)
	check(advance(.125,false,false,true).sprinting,"sprint resumes after threshold")
	p.hp=0.
	check(c.attack(w,p,stats).is_empty() and advance(1.).is_empty(),"no posthumous strikes")

func cover()->void:
	setup()
	ranged()
	dummy(8.)
	var wall:={"type":"palisade","x":0.,"z":-4.,"hp":100,"ready":true}
	town.economy.buildings.append(wall)
	check(c.target(w,p,stats).is_empty(),"wooden wall stops shots")
	wall.type="stonewall"
	wall.wallAngleV175=.38
	check(c.target(w,p,stats).is_empty(),"diagonal curtain wall stops shots")
	wall.hp=0
	check(c.target(w,p,stats).get("reach",false),"destroyed wall opens sight")
	wall.hp=100
	wall.type="woodgate"
	wall.wallAngleV175=0.
	var watch:=preload("res://scripts/gate_watch.gd").new()
	watch.name="GateWatch"
	view.add_child(watch)
	var leaf:=Leaf.new()
	watch.add_child(leaf)
	watch.gates=[{"at":Vector2(0.,-4.),"leaves":leaf}]
	check(c.target(w,p,stats).is_empty(),"closed gate")
	leaf.share=1.
	check(c.target(w,p,stats).get("reach",false),"open gate")
	check(not c.sight.reaches(Vector3(0,1.3,0.),Vector3(2.,1.3,-8.),w),"far gate jamb")
	check(not c.sight.reaches(Vector3(0,1.3,0.),Vector3(0,3.8,-8.),w),"far gate lintel")

func wilderness()->void:
	setup()
	var quarry:=game_animal("deer",1.7)
	check(c.track(w,p,"hunt") is Vector3 and c.track(w,p,"hostile")==null,"harmless game")
	view.visible_animals[18].hide()
	check(c.target(w,p,stats).is_empty(),"no invisible hits")
	view.visible_animals[18].show()
	town.world.workers={"8":{"kind":"hunter","phase":"work","resourceId":18}}
	check(c.target(w,p,stats).is_empty(),"hunter's engaged game is reserved")
	town.world.workers.clear()
	check(c.attack(w,p,stats).hit and quarry.amount==96.,"first wound")
	host.game.time+=1.
	c.reset()
	check(c.target(w,p,stats).hp==4.,"wound persists")
	check(c.attack(w,p,stats).kill=="hunt" and quarry.amount==72. and p.xp>0,"one harvest from shared herd")
	var xp:=int(p.xp)
	host.game.time+=1.
	c.reset()
	check(c.track(w,p,"hunt")==null and not c.attack(w,p,stats).hit and p.xp==xp,"no second loot from scattered herd")
	advance(48.)
	check(c.target(w,p,stats).hp==22.,"surviving herd returns")
	setup()
	game_animal("hare",1.4,6.)
	w.pitch=-.68
	var save:Dictionary=town.world.duplicate(true)
	view.world_data=save
	var real:Dictionary=town.world.resources[0]
	check(c.attack(w,p,stats).get("kill")=="hunt","small game")
	check(real.removed and real.amount==0. and real.respawnAt==127.,"depletion uses local economy clock")
	check(save.resources[0].amount==6. and town.world.revision==1,"mutates authoritative world only")

func living_herd()->void:
	setup()
	var live:=Living.new()
	view.free()
	view=live
	host.add_child(view)
	host.detail_root=view
	town.world=view.world_data
	var r:=game_animal("wolf",5.)
	var motion:=live.wildlife_motion
	motion.update(r,host.game.time,0.,[],{},null)
	w.blocked_everywhere=true
	advance(.125)
	var body:Dictionary=motion.animals[r.id]
	check(not body.has("heroGoal"),"predator respects barriers")
	w.blocked_everywhere=false
	advance(.125)
	check(body.get("pursueUntil",0)>host.game.time and not r.has("heroGoal"),"pursuit is transient")
	var step:=motion.update(r,host.game.time,.5,[],{},null)
	check(step.running and step.moving and step.z>-5. and step.z<=-4.55,"pursuit step bounded at low FPS")
	var step2:=motion.update(r,host.game.time+.28,.1,[],{},null)
	check(not step2.running and step2.z<step.z,"return to herd if player leaves")
	for i in 12:
		advance(.125)
		step=motion.update(r,host.game.time,.125,[],{},null)
		live.visible_animals[r.id].position.z=step.z
	check(step.z<-.9 and step.z>-1.6,"no stacking on hero")
	w.pitch=-.5
	stats.damage=999
	check(c.attack(w,p,stats).get("kill")=="hunt","kill moving animal")
	check(motion.update(r,host.game.time,.1,[],{},null).lying and live.visible_animals[r.id].visible,"short fall animation")
	advance(1.7)
	check(not live.visible_animals[r.id].visible,"scatter rest of herd")
	town.world.workers={"8":{"kind":"hunter","phase":"work","resourceId":r.id}}
	advance(.125)
	check(live.visible_animals[r.id].visible and c.track(w,p,"hunt")==null,"release body to worker")
	body.pursueUntil=host.game.time+2.
	step=motion.update(r,host.game.time,.1,[],{r.id:town.world.workers["8"]},null)
	check(not step.running and not step.lying and body.shot>=0.,"worker overrides pursuit")
	town.world.workers.clear()
	advance(.125)
	check(not live.visible_animals[r.id].visible,"worker leaves without new loot")
	advance(48.)
	check(live.visible_animals[r.id].visible and c.track(w,p,"hunt")!=null,"herd returns after timer")

func scattering()->void:
	setup()
	var live:=HerdView.new()
	host.add_child(live)
	var camera:=Camera3D.new()
	live.add_child(camera)
	camera.current=true
	var parent:=Node3D.new()
	live.add_child(parent)
	var r:={"id":5,"kind":"game","species":"bison","corridor":{"route":[{}],"heading":0.}}
	live.update_herd_followers(r,parent,null,100.,"walk")
	var pair:Array=live.herd_followers.get(5,[])
	check(pair.size()==2,"visible moving herd has two followers")
	if pair.size()!=2:return
	var first:Vector3=pair[0].position
	var second:Vector3=pair[1].position
	live.wildlife_motion.animals[5]={"fallUntil":100.+Enemies.Wildlife.HERO_FALL_SECONDS,"shot":-1.}
	live.update_herd_followers(r,parent,null,100.08,"death")
	check(pair[0].rotation.y>0. and pair[0].rotation.y<1.6,"calves turn gradually")
	live.update_herd_followers(r,parent,null,100.6,"death")
	check(pair[0].position.x>first.x+2. and pair[1].position.x<second.x-2.,"two calves run apart during hero kill")
	check(pair[0].rotation.y>0. and pair[1].rotation.y<0.,"calves turn toward escape")
	live.update_herd_followers(r,parent,Obstacle.new(),100.9,"death")
	check(not pair[0].visible and pair[1].visible,"scatter respects herd terrain")
	live.update_herd_followers(r,parent,null,101.2,"death")
	check(not pair[0].visible,"calf cannot reappear beyond barrier")
	live.wildlife_motion.animals[5].shot=101.
	live.update_herd_followers(r,parent,null,101.4,"death")
	check(pair[0].position==first and pair[1].position==second,"worker cues still take precedence")
	live.wildlife_motion.animals[5].shot=-1.
	live.update_herd_followers(r,parent,null,150.,"walk")
	check(pair[0].visible and pair[1].visible and pair[0].position==first and pair[1].position==second,"followers restored")

func streaming()->void:
	setup()
	w.pos=Vector3(112.,0.,0.)
	w.yaw=-PI*.5
	var around:=Around.new()
	around.name="NeighborTiles"
	view.add_child(around)
	var tile:=Node3D.new()
	tile.set_meta("coords",Vector2i(5,5))
	around.add_child(tile)
	tile.position=Vector3(225.,0.,0.)
	var neighbour:=View.new()
	neighbour.name="Nature"
	tile.add_child(neighbour)
	var quarry:=game_animal("deer",0.,96.,neighbour)
	quarry.x=-111.
	neighbour.visible_animals[18].position.x=-111.
	host.game.explored=[{"4:5":true}]
	check(c.target(w,p,stats).is_empty(),"uncharted animals stay hidden")
	host.game.explored[0]["5:5"]=true
	var wall:={"type":"palisade","x":-110.,"z":0.,"wallAngleV175":PI*.5,"hp":100,"ready":true}
	var rival:={"team":1,"c":5,"r":5,"world":neighbour.world_data.duplicate(true),"economy":{"buildings":[wall]}}
	host.game.cities=[rival]
	var from:=Sight.eye(w)
	var to:=from+Vector3.RIGHT*6.
	check(c.track(w,p,"hunt")==null and not c.attack(w,p,stats).hit,"no targeting through town fog")
	check(not rival.world.resources[0].has("heroHunt") and not quarry.has("heroHunt"),"neither hidden herd nor preview wounded")
	check(c.sight.reaches(from,to,w),"fogged wall cannot disclose itself")
	host.game.armies=[{"team":0,"c":4,"r":5}]
	check(c.track(w,p,"hunt") is Vector3 and not c.sight.reaches(from,to,w),"scouted town restores targets and cover")
	host.game.armies.clear()
	rival.team=0
	check(c.track(w,p,"hunt") is Vector3 and not c.sight.reaches(from,to,w),"own adjacent town remains visible")
	host.game.cities=[town]
	advance(1.)
	check(c.attack(w,p,stats).hit,"target over tile edge")
	check(is_same(host.game.tileWorlds.get("5:5"),neighbour.world_data),"hunted preview adopted in save")
	check(quarry.heroHunt.hp==4.,"wound persists across tile boundary")
	c.reset()
	around.free()
	check(c.target(w,p,stats).is_empty(),"no stale targets after unloading")

func defence()->void:
	for verb in ["none","guard","parry","roll","behind","retreat","cover"]:
		setup()
		game_animal("wolf",1.5)
		check(c.track(w,p,"hostile") is Vector3,"predator alert")
		var guard:bool=verb in ["guard","behind"]
		if verb=="behind":w.yaw=PI
		var ready:=advance(.01,guard)
		check(ready.get("incoming",0.)>0. and p.hp==100.,"telegraph "+verb)
		if verb=="retreat":w.pos.z=4.
		if verb=="cover":host.ridge=true
		var result:=advance(.50,guard or verb=="parry",verb=="roll")
		match verb:
			"none","behind":check(result.hurt>=10 and p.hp<100.,"unguarded")
			"guard":check(result.blocked and result.hurt>0 and result.hurt<10 and p.stamina<100.,"reduced damage")
			"parry":check(result.parried and p.hp==100.,"timed parry")
			"roll":check(result.evaded and result.dodging and p.hp==100. and p.stamina<100.,"dodge")
			"cover","retreat":check(result.evaded and p.hp==100.,"lost line of sight")
		var after:=float(p.hp)
		advance(.02)
		check(after==p.hp,"threat cooldown")
	setup()
	game_animal("snake",1.07)
	check(advance(.1).has("incoming") and advance(.5).has("hurt"),"snake reaches legs at pursuit distance")
	setup()
	var boar:=game_animal("boar",1.45)
	check(c.track(w,p,"hostile")==null,"boar not automatically hostile")
	c.attack(w,p,stats)
	check(boar.has("heroHunt") and c.track(w,p,"hostile") is Vector3,"wounded boar fights back")

func recovery()->void:
	setup()
	game_animal("wolf",1.3)
	var due:=advance(.10)
	check(due.has("incoming"),"threat before reset")
	c.reset()
	host.game.time+=20.
	check(not advance(.10).has("hurt") and p.hp==100,"stale attack cannot resolve on return")
	p.combat={"safeUntil":host.game.time+5.}
	check(advance(1.).get("recovering",0.)==4. and p.hp==100,"rescue grace")
	c.reset()
	check(advance(3.).get("recovering",0.)==1. and p.hp==100,"grace survives re-entry")
	check(advance(1.1).has("incoming"),"grace ends on time")
	check(advance(.5).has("hurt"),"threat resumes")
	p.combat={"safeUntil":host.game.time+5.}
	w.yaw=PI
	check(not c.attack(w,p,stats).hit and not p.combat.has("safeUntil"),"any swing breaks grace")
	check(advance(.1).has("incoming"),"fighting invites counterattack")
	setup()
	var dodge:=advance(.05,false,true)
	check(dodge.rolled and dodge.dodging,"roll starts")
	advance(.05)
	dodge=advance(.05,false,true)
	check(not dodge.get("rolled",false) and dodge.dodging and p.stamina==81.,"no mid-roll restart")
	dodge=advance(.4,false,true)
	check(not dodge.dodging and p.stamina==81.,"no repeat on held key")
	setup()
	game_animal("wolf",1.3)
	check(advance(.05).has("incoming"),"threat before despawn")
	view.visible_animals[18].queue_free()
	check(not advance(.5).has("hurt") and p.hp==100,"removed attacker cannot resolve a hit")

func creatures()->void:
	setup()
	var camp:=Enemies.Rules.new_site("goblin",9,Vector2i(4,5),123,0)
	var raid:={"kind":"goblin","team":0,"target":5,"id":48,"phase":"returning","cargo":{"wood":3.},"site":9,"member":0}
	host.game.mythicWorld.sites.append(camp)
	var model:=Node3D.new()
	view.add_child(model)
	model.position.z=-1.5
	model.set_meta("actor",{"raid":false,"site":camp,"member":0})
	host.mythic_world.models.append(weakref(model))
	check(c.target(w,p,stats).get("neutral",false),"can initiate attack on camp")
	check(c.track(w,p,"watch")==null and not advance(.1).has("incoming"),"neutral guards do not start a fight")
	var health:float=camp.members[0].hp
	var strike:Dictionary=c.attack(w,p,stats)
	check(strike.get("hit",false) and camp.members[0].hp<health and camp.angerTeam==0,"strike angers real camp")
	check(advance(.14).has("incoming"),"camp fights back")
	camp.angerTeam=-1
	p.combat.clear()
	host.game.time+=2.
	camp.phase="attack"
	camp.warnedArmy="1:4"
	check(c.target(w,p,stats).get("neutral",false),"unrelated war stays neutral")
	camp.warnedArmy="0:8"
	check(c.target(w,p,stats).kind=="monster","aggressive defender")
	check(c.track(w,p,"watch") is Vector3,"hostile creature fulfils watch contract")
	camp.truceUntil={"0":115.}
	check(c.target(w,p,stats).is_empty(),"truce")
	camp.truceUntil.clear()
	host.game.mythicWorld.raids.append(raid)
	check(c.target(w,p,stats).is_empty(),"home model cannot duplicate roaming member")
	model.set_meta("actor",{"raid":true,"data":raid})
	camp.members[0].hp=12.
	var result:Dictionary=c.attack(w,p,stats)
	check(result.kill=="monster" and camp.members[0].hp==0. and camp.members[1].hp>0.,"individual raider defeated")
	check(raid.cargo.is_empty() and host.game.mythicWorld.raids.is_empty(),"raid retired once")
	check(town.economy.realms[0].resources.wood==5.,"actual stolen cargo recovered")
	host.game.time+=2.
	check(not c.attack(w,p,stats).hit and town.economy.realms[0].resources.wood==5.,"no replay of theft")
	check(not camp.has("repulses"),"returning thief is not an assault")
	var band:={"kind":"goblin","team":0,"target":5,"id":49,"phase":"outbound","cargo":{},"site":9,"member":1}
	model.set_meta("actor",{"raid":true,"data":band})
	host.game.mythicWorld.raids.append(band)
	host.game.playerHero={"name":"Maret"}
	camp.members[1].hp=11.
	host.game.time+=2.
	check(c.attack(w,p,stats).get("kill")=="monster","intercept incoming raid")
	check(camp.repulses["0"].city==town.id and host.game.events.size()==1,"interception recorded by frontier rules")
	check("Maret" in host.game.events[0].text and host.game.events[0].c==town.c,"hero credited at the defended town")
	Enemies.repel(host.game,camp,band,host.game.time)
	check(host.game.events.size()==1,"single repulse event")
	var friendly:=Enemies.Rules.new_site("unicorn",10,Vector2i(4,5),12,2)
	friendly.angerTeam=0
	check(not Enemies.hostile(friendly,{},110.),"peaceful species")
	var orcs:=Enemies.Rules.new_site("orc",12,Vector2i(4,5),123,2)
	host.game.mythicWorld.sites.append(orcs)
	model.set_meta("actor",{"raid":false,"site":orcs,"member":0})
	host.game.time+=2.
	orcs.safeConduct={"0":{"until":host.game.time+100.}}
	check(c.target(w,p,stats).is_empty(),"honour orc safe passage")
	orcs.safeConduct.clear()
	for m:Dictionary in orcs.members:m.hp=0.
	orcs.members[0].hp=1.
	p.stamina=100.
	check(c.attack(w,p,stats).get("kill")=="monster" and orcs.cleared,"last defender clears orc camp")
	host.game.time+=2.
	check(c.target(w,p,stats).is_empty(),"no repeat reward for cleared camp")

	setup()
	var sleeping:=Enemies.Rules.new_site("goblin",20,Vector2i(4,5),123,1)
	host.game.mythicWorld.sites.append(sleeping)
	var lair:=Node3D.new()
	lair.name="Lair_goblin"
	view.add_child(lair)
	var hut:=Node3D.new()
	hut.set_meta("village_role","home")
	hut.position.z=-2.6
	lair.add_child(hut)
	host.mythic_world.detail_tiles=[{"node":weakref(view),"items":{"lair:20":lair}}]
	var hp:=Enemies.Rules.health(sleeping)
	var blow:Dictionary=c.attack(w,p,stats)
	check(blow.get("kind")=="camp" and blow.get("hit",false) and sleeping.angerTeam==0,"strike a hut to challenge a sleeping camp")
	check(hp==Enemies.Rules.health(sleeping) and not blow.has("kill"),"a hut cannot award a kill or hurt people behind cover")
	sleeping.truceUntil={"0":200.}
	check(c.target(w,p,stats).is_empty(),"no provoking through a protected hut")

func remaining_goblin()->void:
	setup()
	var camp:=Enemies.Rules.new_site("goblin",22,w.current_tile(),123,1)
	host.game.mythicWorld.sites.append(camp)
	for i in 3:
		var actor:=Node3D.new()
		view.add_child(actor)
		actor.position=Vector3(i*4.,0.,-1.5)
		actor.set_meta("actor",{"raid":false,"site":camp,"member":i})
		host.mythic_world.models.append(weakref(actor))
	stats.damage=120.
	for i in 2:
		w.pos.x=i*4.
		host.game.time+=3.
		var blow:Dictionary=c.attack(w,p,stats)
		check(blow.get("kill")=="monster" and blow.id=="camp:22:%d"%i,"individual goblin killed")
	check(not camp.cleared and Enemies.Rules.home_members(host.game,camp).size()==1,"surviving defender remains")
	w.pos.x=8.
	check(c.target(w,p,stats).get("id")=="camp:22:2","third goblin still targetable")
	check(advance(.14).has("incoming"),"last guard fights back")

func camp_damage()->void:
	setup()
	var camp:=Enemies.Rules.new_site("goblin",21,w.current_tile(),123,1)
	host.game.mythicWorld.sites.append(camp)
	var lair:=Node3D.new()
	# Streamed lairs need not retain the original Godot node name.
	lair.set_meta("camp_kind","goblin")
	view.add_child(lair)
	var hut:=Node3D.new()
	hut.position.z=-2.5
	lair.add_child(hut)
	Myths.FolkCamp.identify(hut,camp,"home","extra:0")
	host.mythic_world.detail_tiles=[{"node":weakref(view),"items":{"lair:21":lair}}]
	var hp:=Enemies.Rules.health(camp)
	var xp:=int(p.xp)
	stats.damage=35.
	var hit:Dictionary=c.attack(w,p,stats)
	check(hit.get("damage")==35 and hit.get("hp")==65. and hit.get("max")==100,"individual hut damage")
	check(Enemies.Rules.health(camp)==hp and not hit.has("kill"),"no damage through hut")
	check(c.attack(w,p,stats).is_empty(),"building hits obey cooldown")
	camp=JSON.parse_string(JSON.stringify(camp))
	host.game.mythicWorld.sites[0]=camp
	check(c.target(w,p,stats).get("hp")==65.,"damage survives loading")
	Enemies.Rules.hurt(camp,hp)
	check(camp.cleared and not Enemies.Rules.alive(camp),"defenders all down")
	for remaining in [30.,0.]:
		host.game.time+=3.
		p.stamina=100.
		hit=c.attack(w,p,stats)
		check(hit.get("hp")==remaining and not hit.has("kill"),"attack abandoned dwelling")
	check(hut.has_meta("ruined") and c.target(w,p,stats).is_empty(),"no further hits on rubble")
	check(not Sight.camp_blocks(host.mythic_world,Vector3.UP,Vector3(0,1,-6)),"ruin no longer provides cover")
	check(int(p.xp)==xp and camp.cleared,"no rewards or new guards for breaking walls")
	var rebuilt:=Node3D.new()
	Myths.FolkCamp.identify(rebuilt,camp,"home","extra:0")
	check(rebuilt.has_meta("ruined"),"rubble survives tile change")
	rebuilt.free()
	var other:=Node3D.new()
	other.position.z=-2.5
	lair.add_child(other)
	Myths.FolkCamp.identify(other,camp,"home","plot:4")
	check(c.target(w,p,stats).get("hp")==100.,"neighbour hut intact")

func camp_models()->void:
	const Habitats=preload("res://scripts/mythic_habitats.gd")
	const Kin=preload("res://scripts/folk_kin.gd")
	for style in ["sod","stilt"]:
		setup()
		var camp:=Enemies.Rules.new_site("goblin",23,w.current_tile(),123,1)
		camp.villageStyle=style
		host.game.mythicWorld.sites.append(camp)
		var lair:=Habitats.build(camp,true)
		lair.rotation.y=.17
		view.add_child(lair)
		host.mythic_world.detail_tiles=[{"node":weakref(view),"items":{"lair:23":lair}}]
		var ids:={}
		for house:Node3D in lair.get_children():
			if not house.has_meta("plot_id"):continue
			var key:String=house.get_meta("plot_id")
			check(not ids.has(key),"unique plot "+key)
			ids[key]=true
			var box:=Myths.FolkCamp.bounds(house,"goblin",Myths.FolkCamp.role_of(house))
			var start:=house.to_global(Vector3(0.,box.end.y*.53,box.end.z+.8))
			w.pos=start-Vector3.UP*1.49
			var dir:Vector3=-house.global_basis.z.normalized()
			w.yaw=atan2(-dir.x,-dir.z)
			w.pitch=asin(dir.y)
			host.game.time+=3.
			p.stamina=100.
			var blow:Dictionary=c.attack(w,p,stats)
			check(blow.get("id")=="lair:23:"+key and blow.get("damage",0)>0,style+" contact "+key)
		check(ids.size()>=7 and camp.buildingHp.size()==ids.size(),style+" all buildings hittable")
		Enemies.Rules.hurt(camp,Enemies.Rules.health(camp))
		var place:=Enemies.Rules.VillageLife.layout(camp)
		var elder:={"role":"elder","child":false}
		check(Kin.has_homes(camp),"families keep homes")
		check(Kin.plan(camp,3,elder,host.game.time,place).get("alarm",false),"shelter during alarm")
		check(Kin.plan(camp,3,elder,host.game.time+20.,place).act!="sleep","adult comes out after alarm")
		camp.buildingHp["plot:5"]=0.
		check(Kin.shelter(camp,place,3)!=place.beds[1],"no shelter in ruins")
		print("CAMP ",style," struck ",ids.keys())

func outrider()->void:
	setup()
	var raid:={"id":"west","from":7,"to":5,"start":30.,"eta":160.,"fc":4,"fr":4,"pressure":4,"men":4,"age":1}
	host.game.raidsV276.append(raid)
	advance(.05)
	check(not raid.has("outrider"),"no scout before approach")
	w.blocked_everywhere=true
	advance(16.)
	check(not raid.has("outrider"),"no scout in blocked land")
	w.blocked_everywhere=false
	advance(4.)
	check(raid.get("outrider",{}).get("hp",0)>0 and is_instance_valid(c.encounters.van.model),"approaching scout")
	w.bridge=1.5
	advance(.25)
	check(is_equal_approx(c.encounters.van.model.position.y,1.5),"outrider on bridge deck")
	w.bridge=null
	w.pier=2.
	advance(.25)
	check(is_equal_approx(c.encounters.van.model.position.y,2.),"outrider on pier")
	w.pier=null
	advance(.25)
	game_animal("wolf",1.3)
	check(c.track(w,p,"hostile").z>-2. and c.track(w,p,"watch").z<-10.,"watch compass ignores nearest predator")
	w.pos=Vector3(raid.outrider.x,0.,raid.outrider.z+1.6)
	var damage:Dictionary=c.attack(w,p,stats)
	check(damage.hit and damage.kind=="raider" and raid.pressure==4,"true bandit hit")
	c.reset()
	advance(1.)
	check(c.target(w,p,stats).hp==damage.hp,"outrider cannot reset")
	stats.damage=999
	check(c.attack(w,p,stats).kill=="raider" and raid.pressure==3 and raid.men==3,"weakens raid")
	advance(2.)
	check(c.track(w,p,"watch")==null,"watch compass forgets defeated raider")
	check(c.target(w,p,stats).is_empty() and raid.pressure==3 and host.game.raidsV276.size()==1,"defenders still required")
