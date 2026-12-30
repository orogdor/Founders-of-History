extends SceneTree
## godot --headless -s tests/map_control_regression.gd
const Marker=preload("res://scripts/player_map.gd")
const Fixture=preload("res://tests/hero_passage_fixture.gd")
const Ground=preload("res://scripts/detail_ground_cover.gd")
const Moves=preload("res://scripts/combat_moves.gd")
const Towns=preload("res://scripts/world_towns.gd")
const Neighbours=preload("res://scripts/detail_neighbors.gd")
const Navigation=preload("res://scripts/local_navigation.gd")

class Coast extends Towns:
	func dry(point:Vector2)->bool:return point.x<3.

class TestWorld extends Node:
	var fixture:=Fixture.make()
	var game:Dictionary=fixture.state
	var grid:Array=fixture.grid
	var detail_mode:=false
	var fpv_walker:={"active":false,"placed":false,"model":Node3D.new()}
	var status:=""
	var nav:Navigation
	func merchant_land_path(a:Dictionary,b:Dictionary,team:int)->Variant:return fixture.pathfinder.call(a,b,team)
	func ensure_sea_distances()->PackedInt32Array:return fixture.distances
	func update_status(text:String,_record:=true)->void:status=text
	func detail_unit_nav(_tile:Vector2i,_source:int)->Variant:return nav

var failures:=0
func check(ok:bool,message:String)->void:
	if not ok:
		failures+=1
		push_error(message)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	check_pick()
	var cover:=Ground.new()
	var path:=[Vector2(-30,.44),Vector2(30,.44),.17,1]
	cover.local_trail_index=Ground.index_segments([path])
	check(cover.on_cleared_way(Vector2(0.,.44)),"A footpath between coarse samples")
	check(not cover.on_cleared_way(Vector2(0.,1.4)),"Grass away from the footpath")
	cover.road_index=Ground.index_segments([[Vector2(0,-25),Vector2(0,25),2.]])
	check(cover.on_cleared_way(Vector2(-1.99,13.7)),"Road verge")
	cover.free()

	var coast:=Coast.new()
	var home:={"type":"house","x":9.,"z":0.,"hp":100.,"ready":true}
	var place:={"age":2,"buildings":[home],"center":Vector2.ZERO,"shift":Vector2.ZERO,"reach":2.,"far":.85}
	coast.fit_dry_ground(place)
	for zoom in [4.,8.,14.,30.,70.,140.]:
		var form:=Towns.stretch(place,zoom)
		check(form.scale>=1. and 2.*form.scale+form.shift.x<3.,"Dry house at zoom "+str(zoom))
	coast.free()

	var world:=TestWorld.new()
	var p:Dictionary=world.game.playerHero
	p.hp=80.
	p.location.x=0.
	p.location.z=0.
	var money:=float(p.gold)
	var cell:=Vector2i(1,2)
	var view:=Node3D.new()
	view.set_script(preload("res://scripts/detail_view.gd"))
	view.tree_cell=cell
	view.set_meta("detail_context","village:17")
	var neighbors:=Neighbours.new()
	world.game.landmarks=[{"id":17,"kind":"village","c":1,"r":2}]
	check(neighbors.can_keep_town(world,cell,view),"Same village")
	check(not neighbors.can_keep_town(world,Vector2i(2,2),view),"Wrong coordinates")
	world.game.landmarks.clear()
	check(not neighbors.can_keep_town(world,cell,view),"Village removed")
	view.free()
	neighbors.free()
	var cells:=PackedByteArray()
	cells.resize(400)
	cells.fill(1)
	for z in range(2,20):cells[z*20+11]=0
	world.nav=Navigation.from_base_mask(-10,-10,20,20,cells)
	p.localWalk={"x":4.,"z":0.}
	for i in 200:
		if not p.has("localWalk"):break
		Marker.advance_local(world,p,.05)
		check(world.nav.is_open(p.location.x,p.location.z),"Walk around blocked ground")
	check(not p.has("localWalk") and absf(p.location.x-4.)<.2,"Local arrival")
	Marker.order(world,Vector2i(8,2))
	check(not p.has("passage"),"Do not set out for unexplored foreign land")
	world.game.explored[0]["2:2"]=true
	Marker.order(world,Vector2i(2,2))
	check(p.has("passage") and p.passage.title=="Aster","Book an accessible town")
	if p.has("passage"):
		Marker.Travel.Passage.tick(world.game,p,world.grid,world.fixture.distances,120.)
		check(Marker.Journey.tile_of(p.location)==Vector2i(2,2) and p.gold==money,"Walking costs no fare")
	world.fpv_walker.model.free()
	world.free()

	for weight in [.33,.48,.59]:
		var last:=-1.
		for i in 73:
			var timed:=Moves.stroke_time(i*.01,.36,.72,weight)
			check(timed>last,"Stroke always advances")
			if i in [0,36,72]:check(is_equal_approx(timed,i*.01),"Contact and endpoints stay fixed")
			last=timed
	print("MAP CONTROL failures=",failures)
	quit(failures)

class SelectionScene extends Node:
	var camera:=Camera3D.new()
	var army_select:=OptionButton.new()
	var army_markers:Dictionary={}
	var game:={"armies":[{"id":7,"team":0,"c":0,"r":0},{"id":9,"team":1,"c":0,"r":0}],
			"units":[{"team":0,"armyId":7,"hp":70.}]}
	var zoom:=18.
	var drag_origin:=Vector2.ZERO
	var army_command_mode:=false
	var settler_command_mode:=false
	var ship_command_mode:=false
	var selected_entity:="tile"
	func refresh_army_options():pass
	func update_army_markers():pass
	func update_status(_text:String):pass

func check_pick()->void:
	root.size=Vector2i(1280,720)
	var scene:=SelectionScene.new()
	root.add_child(scene)
	scene.add_child(scene.camera)
	scene.add_child(scene.army_select)
	scene.camera.position=Vector3(0,2,9)
	var campaign=preload("res://scripts/campaign_army_selection.gd").new()
	var troops=preload("res://scripts/detail_travellers.gd").new()
	scene.add_child(troops)
	troops.host=scene
	for i in 2:
		var actor:=Node3D.new()
		scene.add_child(actor)
		actor.position.x=i*3.
		scene.army_markers[i]=actor
	var soldier:Node3D=scene.army_markers[0]
	var top:=scene.camera.unproject_position(Vector3.UP*.62)-Vector2(0,13.)
	check(top.distance_to(scene.camera.unproject_position(Vector3.RIGHT*3.))>36.,"Armies have separate screen areas at "+str(scene.get_viewport().get_visible_rect()))
	check(campaign.pick(scene,top,false,false) and campaign.ids.has(7),"Select the army by its shield")
	check(not campaign.pick(scene,scene.camera.unproject_position(Vector3.RIGHT*3.),false,false),"No enemy orders")
	soldier.hide()
	check(not campaign.pick(scene,top,false,false),"Ignore hidden armies")
	soldier.show()
	troops.entries["unit:0"]={"root":soldier,"actor":scene.game.units[0],"team":0,"people":[]}
	var shoulder:=scene.camera.unproject_position(Vector3.UP*1.6)
	check(troops.select_near(Vector2(15,9),shoulder)==0,"Select the visible figure above its ground point")
	scene.game.units[0]=scene.game.units[0].duplicate()
	check(troops.select_near(Vector2.ZERO,shoulder)==-1,"A stale index must not select a replacement")
	scene.free()
