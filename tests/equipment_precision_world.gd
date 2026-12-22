extends SceneTree
## Starts a native campaign through its menu, uses the real town armourer,
## writes the paid pattern into the normal saved queue, and completes it.
## The city is granted test stocks and is advanced to the highest playable
## era in a temporary game. No live save or settings file is used.
const Workshop = preload("res://scripts/equipment_workshop.gd")
const Rules = preload("res://scripts/wardrobe_issue.gd")
const Research = preload("res://scripts/research_rules.gd")
const Train = preload("res://scripts/military_training.gd")
const Profiles = preload("res://scripts/forge_profiles.gd")
const KIND := "infantry"
var checks:=0
var failures:=0
func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",message)

func finish() -> void:
	print("PRECISION_WORLD checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)

func run() -> void:
	root.gui_embed_subwindows=true
	root.size=Vector2i(1280,720)
	TranslationServer.set_locale("et")
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene);current_scene=scene
	await process_frame
	var menu=scene.game_hud.game_menu
	menu.open_menu()
	menu.seed.text="4242"
	for i: int in menu.world_type.item_count:
		if menu.world_type.get_item_metadata(i)=="inland":menu.world_type.select(i)
	menu.difficulty.select(1)
	menu.start_new()
	var deadline:=Time.get_ticks_msec()+360000
	while scene.generation_thread!=null or not scene.pending_load.is_empty():
		if Time.get_ticks_msec()>deadline:
			check(false,"fresh test map loads in time");finish();return
		await process_frame
	menu.close_menu()
	scene.set_process(false);scene.paused=false
	var iter:=0
	while float(scene.game.time)<121.0 and iter<1200:
		scene._process(.25);iter+=1
		if iter%40==0:await process_frame
	# After the migration the player picks the town site.
	if not scene.city_created:
		scene.found_suggested_migration_city()
		for _f in 30:scene._process(0.25)
	var own:=-1
	for i: int in scene.game.cities.size():
		if int(scene.game.cities[i].team)==0:own=i;break
	check(own>=0,"native new game founded a player city")
	if own<0:finish();return
	scene.active_city_index=own
	scene.city_created=true
	var state: Dictionary=scene.game
	var city: Dictionary=state.cities[own]
	var age:=Research.MAX_AGE
	state.ages[0]=age
	for k: String in Research.DATA.data.techs:
		if int(Research.DATA.data.techs[k].age)<=age and k not in state.research[0].known:
			state.research[0].known.append(k)
	var definition: Dictionary=preload("res://scripts/economy_rules.gd").DATA.data.troops[KIND]
	for site: String in definition.requires:
		city.economy.buildings.append({"type":site,"ready":true,"team":0,"hp":100,"x":4,"z":1})
	var stock: Dictionary=city.economy.realms[0]
	stock.pop=85.
	for key: String in stock.resources:stock.resources[key]=100.
	city.equipmentPatterns={}
	var target:=-1
	for i: int in scene.unit_select.item_count:
		if scene.unit_select.get_item_metadata(i)==KIND:target=i;break
	check(target>=0,"Iron Age infantry in the real training list")
	if target<0:finish();return
	scene.unit_select.select(target)
	scene.open_armourer()
	for i in 4:await process_frame
	var workshop: Workshop
	for child: Node in scene.training_dialog.get_children():
		if child is Workshop:workshop=child;break
	check(is_instance_valid(workshop) and workshop.visible,"armourer command opens the real training sub-window")
	if not is_instance_valid(workshop):finish();return
	var before_credit:=float(stock.resources.iron)
	var draft: Dictionary={
		"head":"mil_iron_riveted_helm","body":"mil_mail_shirt","helmet_front":"cheeks",
		"forge_helmet":{"crown":"dome","height":58,"ornament":"ridge","sides":"ram","side_layout":"left","size":48},
		"armour_forge":{"mirror":false,"left_width":52,"right_width":34,"hem_length":58,"chest_curve":49,"cloth_tint":"forest","edge_tint":"ochre"}
	}
	if OS.get_cmdline_user_args().has("--precision-v2"):
		draft.helmet_front="arched"
		draft.forge_helmet.merge({"crown":"fluted","brow":"rope","nape":"mail","wear":61,"side_size":37,"side_angle":58,"trim_tone":"aged"},true)
		draft.armour_forge.merge({"chest_style":"chevron","left_shape":"crested","right_shape":"mantle","hem_shape":"rider","collar_style":"gorget","border_style":"vine","buckle_style":"round","drape_style":"fork","drape_length":39},true)
	workshop.replace(Rules.clean(KIND,draft))
	workshop.precision.toggle.button_pressed=true
	for i in 4:await process_frame
	check(workshop.actor.find_child("HelmetFront",true,false)!=null,"normal playable era renders the iron helmet")
	check(workshop.actor.find_child("ArmourForge",true,false)!=null,"iron shirt reflects custom shoulder and length")
	var author_snapshot:=workshop.draft.duplicate(true)
	workshop.designs.name_box.text="Taaramäe rüütaval"
	workshop.designs.keep()
	workshop.choose("helmet_front","open")
	workshop.designs.name_box.text="Taaramäe valve"
	workshop.designs.keep()
	workshop.replace(author_snapshot)
	check(workshop.designs.saved.size()==2,"one town can keep multiple named variants of the same kit")
	check(is_equal_approx(before_credit,float(stock.resources.iron)),"editing in actual town is free")
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty() and args[0].ends_with(".png") and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var pic:=root.get_texture().get_image();pic.convert(Image.FORMAT_RGB8)
		check(pic.save_png(args[0])==OK,"real city workshop screenshot")
	workshop.confirmed.emit()
	for i in 3:await process_frame
	check(city.equipmentPatterns.get(KIND,{})==author_snapshot,"confirm writes the actual city build plan")
	check(city.get("equipmentDesignBook",[]).size()==2,"confirm saves both remembered variants without another order")
	scene.open_kit_workshop()
	await process_frame
	var canceled: Workshop
	for child: Node in scene.training_dialog.get_children():
		if child is Workshop:canceled=child;break
	if is_instance_valid(canceled):
		canceled.designs.name_box.text="Ei peaks salvestuma"
		canceled.designs.keep()
		canceled.canceled.emit()
	await process_frame
	check(city.equipmentDesignBook.size()==2,"cancel does not store unconfirmed changes")
	scene.queue_selected_unit()
	var queue: Array=city.get("training",[])
	check(not queue.is_empty(),"real recruit control submits order: "+scene.training_status.text)
	if queue.is_empty():finish();return
	check(queue[-1].kitPattern==author_snapshot and float(stock.resources.iron)<before_credit,"confirmed order charges iron and records the exact design")
	var encoded:=JSON.stringify(state)
	var resumed: Dictionary=JSON.parse_string(encoded)
	var saved_town: Dictionary=resumed.cities[own]
	check(Rules.clean(KIND,saved_town.equipmentPatterns[KIND])==author_snapshot,"city pattern survives native campaign JSON")
	var book:=Workshop.DesignBook.scrub(saved_town.get("equipmentDesignBook",[]))
	check(book.size()==2 and book[0].name=="Taaramäe rüütaval","the design library survives normal JSON")
	if book.size()==2:
		var mixed:=Workshop.DesignBook.reuse(book[1].kit,author_snapshot,"head",KIND)
		check(mixed.helmet_front=="open" and mixed.armour_forge==author_snapshot.armour_forge,"component reuse replaces only helmet")
	saved_town.trainingAgent={"x":4.,"z":1.}
	saved_town.training[0].progress=saved_town.training[0].total
	var outcome:=Train.new().tick(resumed,saved_town,null,0.)
	check(outcome.has("completed") and Rules.clean(KIND,resumed.units.back().kitPattern)==author_snapshot,"new unit from actual town queue wears the design")
	finish()
