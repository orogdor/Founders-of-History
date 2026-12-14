extends SceneTree
const Notices=preload("res://scripts/town_notice_board.gd")
var failures:=0
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,desc:String)->void:
	if ok:return
	failures+=1;push_error(desc)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():push_error("Pass the native test campaign save");quit(2);return
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene=scene
	await process_frame
	scene.load_partial(args[0])
	var deadline:=Time.get_ticks_msec()+180000
	while scene.generation_thread!=null or not scene.pending_load.is_empty():
		if Time.get_ticks_msec()>deadline:push_error("Failed to load");quit(2);return
		await process_frame
	check(scene.city_created,"Native gameplay scene loaded")
	var hud=scene.game_hud
	hud.game_menu.close_menu()
	var dock=hud.dock_menu
	scene.set_process(false)
	var town:Dictionary=scene.game.cities[scene.active_city_index]
	Notices.mark_read(scene.game);hud.update_notice_reminder(0.)
	Notices.post(scene.game,"ui-fixture:raid","raid",town,"Goblinid on teel.")
	hud.update_notice_reminder(0.)
	check(hud.notice_badge.visible and hud.notice_badge.text=="1","New notice shows visible unread count")
	check(hud.notice_hint.visible,"New notice shows a dismissible prompt")
	var paused_before:bool=scene.simulation_paused
	hud.notice_hint.pressed.emit()
	check(dock.visible and dock.kind=="journal" and dock.journal_board,"Reminder opens the board in normal HUD")
	check(scene.simulation_paused==paused_before,"Opening board does not pause simulation")
	check(dock.row.find_children("*","Button",true,false).any(func(button):return button.text=="Näita kaardil"),"Board offers a real map action")
	dock.notice_done(int(Notices.items(scene.game)[0].id))
	hud.update_notice_reminder(0.)
	check(not hud.notice_badge.visible and Notices.items(scene.game).size()>=1,"Read clears badge but keeps notice")
	dock.show_journal_page(false)
	check(not dock.journal_board,"Full journal remains available")
	dock.close_menu()
	var event:Dictionary=Notices.items(scene.game)[0]
	dock.notice_action(event,"map")
	check(scene.selected==Vector2i(event.c,event.r),"Map action actually focuses event coordinates")
	print("TOWN_NOTICE_UI 8 checks, ",failures," failures")
	quit(0 if failures==0 else 1)
