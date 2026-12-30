extends SceneTree
const Combat=preload("res://scripts/folk_combat.gd")
const Raids=preload("res://scripts/raid_battle.gd")
const Rules=preload("res://scripts/mythic_rules.gd")
const Fighter=preload("res://scripts/folk_battle_view.gd")
const Duel=preload("res://scripts/folk_duel.gd")
const Sim=preload("res://scripts/battle_simulation.gd")

func _initialize():
	run.call_deferred()

const Field=preload("res://tests/kelden_formation.gd")

func test_encounter(kind:String,profile:String):
	var battle:=Field.make({"c":12,"r":15},[[kind,6,0,-10.,0.],["orc",6,1,10.,0.]])
	var sim:=Sim.new()
	for i in 600:
		sim.step(battle,1./6.)
		for man in battle.squads[1].men:
			if man.has("duelStrike"):
				assert(man.duelStrike==profile and man.duelNumber>0)
				return
	assert(false,"No orc contact against "+kind)

func test_thrower():
	var unit:=Combat.band("orc",3,1,1,6,true)
	var model:=Fighter.fighter(unit,1,19)
	root.add_child(model)
	var player:AnimationPlayer=model.get_meta("player")
	var hand:Node3D=model.get_meta("orc_gear")
	var man:={"id":"thrower","index":1,"attackTime":2.,"projectile":"stone","shot":{"x":0.,"z":0.,"toX":8.,"toZ":0.}}
	var view:=preload("res://scripts/battle_view.gd").new()
	root.add_child(view)
	view.set_process(false)
	view.host=root
	unit.men=[man]
	view.models["1:thrower"]=model
	view.battle={"squads":[unit],"elapsed":2.1}
	view.sync_projectiles()
	assert(view.shot_models.is_empty())
	Fighter.animate(model,man,2.1,false,false,false)
	assert(player.current_animation=="cast_stone" and hand.visible)
	var position:=player.current_animation_position
	Fighter.animate(model,man,2.1,false,true,false)
	assert(player.current_animation_position==position and player.speed_scale==0.)
	Fighter.animate(model,man,2.3,false,false,false)
	assert(not hand.visible and Fighter.stone_progress(.3)>0.)
	view.battle.elapsed=2.3
	view.sync_projectiles()
	var stone:MeshInstance3D=view.shot_models["1:thrower"]
	assert(stone.visible and stone.mesh==hand.get_child(0).mesh)
	view.battle.elapsed=3.
	view.sync_projectiles()
	assert(not stone.visible)
	view.free()
	Fighter.animate(model,man,3.,false,false,false)
	assert(hand.visible and player.speed_scale>0.)
	model.free()

class FieldTile extends Node3D:
	var visible_animals:Dictionary={}

func test_wildlife():
	var view:=preload("res://scripts/battle_view.gd").new()
	root.add_child(view)
	view.set_process(false)
	view.host=root
	var tile:=FieldTile.new()
	view.add_child(tile)
	var horse:=Node3D.new()
	tile.add_child(horse)
	tile.visible_animals[1]=horse
	for side in [-1,1]:
		var soldier:=Node3D.new()
		view.add_child(soldier)
		soldier.position=Vector3(8.*side,0.,0.)
		view.models[side]=soldier
	view.wilderness.watch(tile)
	view.wilderness.update(view,null,0.)
	assert(horse.position==Vector3.ZERO)
	for i in 45:view.wilderness.update(view,null,.1)
	assert(absf(horse.position.z)>17. and absf(horse.position.x)<1.)
	assert(view.models[1].position.x==8. and view.models[-1].position.x==-8.)
	view.free()

func run():
	test_wildlife()
	test_encounter("infantry","foot")
	test_encounter("knight","rider")
	test_encounter("troll","giant")
	test_thrower()
	assert(Combat.opponent({"kind":"knight"})=="rider")
	assert(Combat.opponent({"kind":"dragoon"},{"dismounted":true})=="foot")
	assert(Combat.opponent({"kind":"infantry","mythicKind":"troll"})=="giant")
	var orc:=Combat.band("orc",3,1,1,6)
	var model:=Fighter.fighter(orc,1,19)
	root.add_child(model)
	var player:AnimationPlayer=model.get_meta("player")
	var names:={}
	for target in ["foot","rider","giant"]:
		for attack in 2:
			var name:=Duel.stroke(player,"axe",target,attack)
			assert(name.begins_with("duel_") and not names.has(name))
			names[name]=true
			var anim:=player.get_animation(name)
			var track:=anim.find_track("Creature/Skeleton3D:spine_01",Animation.TYPE_ROTATION_3D)
			assert(track>=0 and anim.track_get_key_count(track)>3)
			var base:=player.get_animation("w_axe_"+Duel.SOURCES[target][attack])
			assert(not anim.rotation_track_interpolate(track,.47*anim.length).is_equal_approx(base.rotation_track_interpolate(track,.47*base.length)))
			assert(anim.rotation_track_interpolate(track,0).is_equal_approx(base.rotation_track_interpolate(track,0)))
			assert(Duel.stroke(player,"axe",target,attack)==name)
		Fighter.animate(model,{"index":1,"duelNumber":names.size(),"duelStrike":target,"attackTime":2.},2.1,false,false,false)
		assert(str(player.current_animation).contains(target))
	model.free()
	var site:=Rules.new_site("orc",7,Vector2i.ZERO,77,4)
	var state:={"mythicWorld":{"sites":[site],"raids":[{"site":7,"member":1}]},"armies":[{"id":2,"c":1,"r":1,"team":0}],"units":[{"kind":"knight","team":0,"hp":580.,"armyId":2}],"ages":[4]}
	# Loading a wounded camp from before the hardiness change preserves the ratio.
	site.settled=true
	site.erase("orcHardiness")
	site.members[0].maxHp=100.
	site.members[0].hp=50.
	Rules.advance_orcs(state,[],site,1.)
	assert(is_equal_approx(site.members[0].hp/site.members[0].maxHp,.5))
	var migrated:float=site.members[0].hp
	Rules.advance_orcs(state,[],site,1.)
	assert(migrated==site.members[0].hp)
	state.armies[0].hiddenInBandV274=true
	assert(Raids.create(state,[{"c":0,"r":0}],Callable(),{"orcSite":7},{"team":0,"id":-1},site,{"pressure":1})==null)
	state.armies[0].erase("hiddenInBandV274")
	site.members[3].hp=0.
	var before:float=site.members[0].hp
	var battle:Variant=Raids.create(state,[{"c":0,"r":0}],Callable(),{"orcSite":7},{"team":0,"id":-1},site,{"pressure":1})
	assert(battle!=null and battle.squads.size()==4)
	assert(battle.squads[3].kind=="slinger")
	assert(battle.squads[1].menAlive==7 and battle.squads[1].mythicKind=="orc")
	battle.squads[1].hp*=.5
	var saved:Dictionary=JSON.parse_string(JSON.stringify(battle))
	Raids.outcome(state,saved)
	assert(is_equal_approx(site.members[0].hp,before*.5))
	assert(site.members[1].hp==site.members[1].maxHp and site.members[3].hp==0.)
	assert(not site.cleared)
	# Settlement is idempotent and can never kill raiders away from home.
	saved.squads[1].hp=0.
	Raids.outcome(state,saved)
	assert(is_equal_approx(site.members[0].hp,before*.5))
	for u in battle.squads:
		if u.has("mythicKind"):u.hp=0.
	Raids.outcome(state,battle)
	assert(not site.cleared and site.members[1].hp>0.)
	state.mythicWorld.raids.clear()
	var last:Variant=Raids.create(state,[{"c":0,"r":0}],Callable(),{"orcSite":7},{"team":0,"id":-1},site,{"pressure":1})
	assert(last.squads.size()==2)
	last.squads[1].hp=0.
	Raids.outcome(state,last)
	assert(site.cleared and site.phase=="defeated")
	print("PASS three actual opponents, six strokes, cast, pause, migration, raid selection and saved wounds")
	quit()
