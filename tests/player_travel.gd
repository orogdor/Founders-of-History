extends SceneTree
## Use real walker input, book buttons, purchasing and the campaign fleet.
## Only the geography and facilities are staged to guarantee two continents.
const Fixture=preload("res://tests/hero_passage_fixture.gd")
const Travel=preload("res://scripts/player_travel.gd")
const Journey=preload("res://scripts/player_journey.gd")
const Session=preload("res://scripts/player_session.gd")
const Walker=preload("res://scripts/fpv_walker.gd")
const Naval=preload("res://scripts/naval_rules.gd")

class World extends Node:
	var game:Dictionary
	var grid:Array
	var player:=Vector2i(2,2)
	var detail_inspection:=false
	var detail_mode:=true
	var menu_open:=false
	var paused:=false
	var simulation_paused:=false
	var battle_view:Node
	var generation_thread:Thread
	var detail_root:=Node3D.new()
	var game_hud:=Control.new()
	var camera:=Camera3D.new()
	var zoom:=40.
	var camera_target:=Vector3.ZERO
	var fixture:Dictionary
	var status:=""
	func _ready()->void:
		fixture=Fixture.make()
		game=fixture.state
		grid=fixture.grid
		add_child(game_hud)
		add_child(detail_root)
		add_child(camera)

	func merchant_land_path(a:Dictionary,b:Dictionary,team:int)->Variant:return fixture.pathfinder.call(a,b,team)
	func ensure_sea_distances()->PackedInt32Array:return fixture.distances
	func update_status(text:String,_record:=true)->void:status=text
	func detail_rendered_height(_x:float,_z:float)->float:return 0.
	func refresh_fog()->void:pass
	func toggle_detail()->void:detail_mode=not detail_mode
	func update_camera()->void:pass

var world:=World.new()
var walker:=Walker.new()
var s:=Session.new()
var errors:=0
var checks:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(message)

func _initialize()->void:
	run.call_deferred()

func key(code:Key)->void:
	for down:bool in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.pressed=down
		root.push_input(event,true)

func click(id:String)->void:
	var button:Button=s.book.canvas.get_node_or_null(id)
	check(button!=null and not button.disabled,"expected enabled button "+id)
	if button==null:return
	var center:=button.get_global_rect().get_center()
	var move:=InputEventMouseMotion.new()
	move.position=center
	move.global_position=center
	root.push_input(move,true)
	for down:bool in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=center
		event.global_position=center
		event.pressed=down
		root.push_input(event,true)
	await process_frame

func photo(id:String)->void:
	if DisplayServer.get_name()=="headless" or OS.get_environment("OUTFOLDER").is_empty():return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("OUTFOLDER").path_join(id+".png"))

func round_trip()->Dictionary:
	# Production save writer and reader, including schema validation.
	# Generation is intentionally absent so our two test islands stay put.
	var main=load("res://scripts/main.gd")
	for city:Dictionary in world.game.cities:
		city.world={"resources":[]}
		city.economy.cargo=[]
	var file:="user://crossing-%d.json"%Time.get_ticks_usec()
	var data:={"city_created":true,"game":world.game,"schema":1,"source":"2d9ff3999235ba8c95afa57d0cc0a245090ffc9d"}
	var result:Dictionary=main.write_save_file(data,file,"",false)
	check(result.ok and result.get("hash","")!="","save voyage to disk")
	# Do not mount a second Main scene. Its _ready would change the
	# running campaign's grid dimensions and start its own map cursor.
	var snapshot:Variant=main.normalize_saved_game(main.read_partial_json(file)) if result.ok else null
	var valid:bool=main.valid_save_data(snapshot)
	check(valid,"campaign loader validates the save")
	if result.ok:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	return snapshot.game if valid else {}

func run()->void:
	if "--et" in OS.get_cmdline_user_args():TranslationServer.set_locale("et")
	root.size=Vector2i(1280,720)
	root.add_child(world)
	walker.host=world
	world.add_child(walker)
	walker.survey_controls.hide()
	walker.add_child(s)
	walker.hero=s
	s.setup(walker)
	var p:Dictionary=world.game.playerHero
	p.name="Asta"
	p.gold=120
	s.p=p
	s.live=true
	s.refresh_gear()
	walker.tile=world.player
	walker.active=true
	walker.placed=true
	walker.bar.show()
	var town:Dictionary=world.game.cities[0]
	var wallet:Dictionary=town.economy.realms[0].resources
	wallet.merge({"bread":1.,"cloth":2.,"wood":10.,"raw_hide":5.,"iron":10.,"bronze":5.})
	var stall:={"type":"market","x":-25.,"z":1.,"ready":true,"hp":100.,"assigned":2.,"team":0}
	town.economy.buildings.append(stall)
	var door:=Journey.door(stall)
	walker.pos=Vector3(door.x,0.,door.y)
	world.game.ships.append(Fixture.ship(9))
	world.game.cities[0].name="Kivisadam"
	world.game.cities[1].name="Kasevere"
	Fixture.Campaign.reveal(world.game,0,2,2)
	Fixture.Campaign.reveal(world.game,0,7,2)
	await process_frame
	key(KEY_I)
	await process_frame
	check(s.service.get("site")=="market","only the nearby public entrance")
	await click("Tab_shop")
	await click("Item_ration")
	var before:=Journey.Kit.count(p,"ration")
	var price:=int(Journey.Merchants.quote(world.game,town,p,"market","ration").price)
	await photo("market")
	await click("Buy")
	check(price>0 and p.gold==120-price and wallet.gold==20+price,"city receives payment exactly once")
	check(Journey.Kit.count(p,"ration")==before+1 and wallet.bread==0.,"last food taken from city")
	check(s.book.canvas.get_node("Buy").disabled,"sold out")
	stall.type="smith"
	door=Journey.door(stall)
	walker.pos=Vector3(door.x,0.,door.y)
	s.show_book("shop")
	await process_frame
	await click("Item_spear_iron")
	await photo("smith")
	await click("Buy")
	check(Journey.Kit.count(p,"spear_iron")>0 and wallet.iron<10.,"real weapon")
	stall.type="tailor"
	door=Journey.door(stall)
	walker.pos=Vector3(door.x,0.,door.y)
	s.show_book("shop")
	await process_frame
	await click("Item_hide_boots")
	await photo("tailor")
	await click("Buy")
	check(Journey.Kit.count(p,"hide_boots")>0 and wallet.raw_hide<5.,"real boots")
	key(KEY_T)
	await process_frame
	check(s.book.page=="travel" and s.book.journeys.size()==2,"T offers both ships")
	if s.book.journeys.size()!=2:
		finish()
		return
	await click("NextRoute")
	var chosen:Dictionary=s.book.journeys[s.book.route_index]
	var money:=int(p.gold)
	await photo("crossing")
	await click("Depart")
	check(not walker.active and not walker.placed and not world.detail_mode,"world view on departure")
	check(p.has("passage") and p.passage.ship==chosen.ship and p.gold==money-chosen.fare,"selected ship reserved and fare held")
	if not p.has("passage"):
		finish()
		return
	walker.start()
	await process_frame
	var ticket:ConfirmationDialog=world.game_hud.get_node_or_null("HeroJourney")
	check(ticket!=null and not ticket.get_ok_button().disabled and not walker.active,"H checks journey")
	if ticket!=null:
		ticket.confirmed.emit()
		ticket.hide()
	await process_frame
	check(p.gold==money and not p.has("passage"),"cancel before boarding")
	check(not world.game.ships.any(func(v):return v.has("passageId")),"both boats free")
	# Start again with the same real button. No second charge when the
	# simulated campaign is serialised at sea and restored.
	walker.active=true
	walker.placed=true
	walker.bar.show()
	world.detail_mode=true
	s.live=true
	key(KEY_T)
	await process_frame
	await click("Depart")
	var loaded:=false
	for tick in 220:
		world.game.time+=1.
		Naval.tick_fleet(world.game,world.grid,world.fixture.distances,1.)
		Travel.advance(world,1.)
		if not p.has("passage"):break
		if p.passage.phase=="sail" and not loaded:
			world.game=round_trip()
			if world.game.is_empty():
				finish()
				return
			p=world.game.playerHero
			loaded=true
			walker.start()
			await process_frame
			ticket=world.game_hud.get_node_or_null("HeroJourney")
			check(ticket!=null and ticket.get_ok_button().disabled,"cannot walk away at sea")
	check(loaded and not p.has("passage") and p.location.c==7 and p.location.r==2,"land on the other continent")
	check(p.gold==money-chosen.fare and not world.game.ships.any(func(v):return v.has("passageId")),"one paid fare and freed boat")
	check(Journey.Kit.count(p,"ration")==before+1 and not walker.placed,"pack survives, no duplicate at origin")
	finish()

func finish()->void:
	print("PLAYER TRAVEL checks=",checks," failures=",errors)
	world.queue_free()
	quit(1 if errors>0 else 0)
