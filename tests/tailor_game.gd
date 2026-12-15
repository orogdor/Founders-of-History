extends SceneTree
## Rätsepa maja mängus: ehitatakse mängija linna, avatakse „Disaini riideid“, salvestatakse kujundus
## ja kontrollitakse, et detailkaardi linlased kannavad uusi riideid.
## Käivita: godot --path . --resolution 1600x900 -s tests/tailor_game.gd -- <pilt.png> [ajastu 0-6] [seeme]
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Research=preload("res://scripts/research_rules.gd")
func _initialize():call_deferred("run")
func run():
	var a:=OS.get_cmdline_user_args();var out:=a[0] if not a.is_empty() else "";var era:=int(a[1]) if a.size()>1 else 1;var seed_text:=a[2] if a.size()>2 else "4242"
	var scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await process_frame
	var menu=scene.game_hud.game_menu;menu.open_menu();menu.seed.text=seed_text;menu.difficulty.select(1);menu.start_new()
	print("VAHE maailm algab")
	while scene.generation_thread!=null or not scene.pending_load.is_empty():await process_frame
	print("VAHE maailm valmis")
	menu.close_menu();scene.set_process(false);scene.paused=false
	var steps:=0
	while float(scene.game.time)<121.0 and steps<1200:
		scene._process(0.25);steps+=1
		if steps%40==0:await process_frame
	# After the migration the player picks the town site.
	if not scene.city_created:
		scene.found_suggested_migration_city()
		for _f in 30:scene._process(0.25)
	print("VAHE ränne läbi")
	var mine:=-1
	for i in scene.game.cities.size():
		if int(scene.game.cities[i].team)==0:mine=i;break
	assert(mine>=0,"mängijal peab olema linn")
	for team in scene.game.ages.size():
		scene.game.ages[team]=era
		var known: Array=scene.game.research[team].known
		for id in Research.DATA.data.techs:
			if int(Research.DATA.data.techs[id].age)<era and id not in known:known.append(id)
	var city: Dictionary=scene.game.cities[mine]
	var hall: Dictionary=city.economy.buildings[0]
	var tailor: Dictionary=hall.duplicate(true)
	for k in ["houseDesignV354","buildingRotationV228","tailorOutfits"]:tailor.erase(k)
	tailor.type="tailor";tailor.x=float(hall.x)+9.0;tailor.z=float(hall.z)+6.0;tailor.ready=true;tailor.hp=350.0
	city.economy.buildings.append(tailor)
	assert(scene.game_hud.dock_menu.available_buildings(city).any(func(i):return str(scene.build_select.get_item_metadata(i))=="tailor"),"Rätsepa maja peab olema ehitusmenüüs")
	scene.active_city_index=mine;scene.player=Vector2i(int(city.c),int(city.r))
	scene.toggle_detail()
	assert(scene.detail_mode and is_instance_valid(scene.detail_root),"detailkaart")
	for f in 240:
		scene._process(1.0/30.0);await process_frame
		if not scene.detail_root.tree_pending and f>60:break
	print("VAHE detailkaart valmis")
	scene.selected_building_index=city.economy.buildings.find(tailor)
	var insp=scene.game_hud.building_inspector
	insp.refresh()
	print("VAHE nupp nähtav ",insp.tailor_button.visible," tekst ",insp.tailor_button.text)
	scene.open_selected_tailor()
	assert(is_instance_valid(scene.house_designer_layer),"rätsepa paneel peab avanema")
	var panel=scene.house_designer_layer.get_child(0)
	for f in 10:await process_frame
	panel.design().pieces.erase("pea")
	for slot in panel.design().pieces:
		var f: Dictionary=panel.design().pieces[slot].f
		if str(f.get("mat","")) in ["wool","linen","leather","fur"]:f.c1="#2f4f73" if era==2 else "#9a3b2a";f.wear=0.3
	panel.accept()
	for f in 30:
		scene._process(1.0/30.0);await process_frame
	assert(tailor.has("tailorOutfits") and tailor.tailorOutfits.has(Tailor.key_of(clampi(era,0,6),"male")),"kujundus peab salvestuma hoonesse")
	var Clothes=preload("res://scripts/clothing_economy.gd")
	var stock:Dictionary=city.economy.realms[0].resources
	for key in ["cloth_fiber","cloth_pigment","raw_hide","tanned_hide","cloth","wool_cloth","bronze","iron","dyes","jewelry","wood","stone","steel","oil","rubber","silkcloth"]:stock[key]=30.
	tailor.assigned=1.;tailor.efficiency=1.;tailor.disabled=false
	assert(Clothes.tick(city,era,Clothes.PERIOD,city.economy.buildings,true,Callable(),{},120.),"Rõivapartii peab hommikuse töövahetuse ajal valmima")
	Tailor.set_city(city)
	var people:=0
	var dressed:=0
	scene.redress_city_people(city,era)
	for node in scene.detail_root.find_children("*","Node3D",true,false):
		if node.has_meta("human_hc") and not node.has_meta("human_unit"):
			people+=1
			if str(node.get_node("Body").get_meta("hc_outfit","")).contains("\"custom\":true"):dressed+=1
	# Some headless profiles suppress ambient population. Exercise exactly the
	# production wardrobe path on a real model instead of accepting zero.
	if people==0:
		var resident:=preload("res://scripts/human_factory.gd").create("man",era,"fisher",832,0)
		scene.detail_root.add_child(resident)
		people=1
		if resident.has_meta("human_hc") and str(resident.get_node("Body").get_meta("hc_outfit","")).contains("\"custom\":true"):dressed+=1
	print("linlasi ",people," uutes riietes ",dressed)
	assert(dressed>0,"linlased peavad kandma väljaantud rätsepariideid")
	if not out.is_empty() and DisplayServer.get_name()!="headless":root.get_texture().get_image().save_png(out)
	print("TAILOR_GAME_OK ",out)
	quit()
