extends SceneTree
## godot --headless -s tests/research_interaction.gd
const Screen=preload("res://scripts/research_screen.gd")
const Fixtures=preload("res://tests/research_tree.gd")
const ThemeFactory=preload("res://scripts/ui_theme.gd")

class Host extends Node:
	var city_created:=true
	var simulation_paused:=false
	func toggle_simulation_pause():simulation_paused=not simulation_paused
	var game:Dictionary
	func refresh_research_options():pass
	func update_research_status():pass
	func toggle_research_pause():game.research[0].paused=not game.research[0].paused

var host:=Host.new()
var panel:=Screen.new()
var failed:=0
var checks:=0

func _initialize():run.call_deferred()

func check(ok:bool,what:String):
	checks+=1
	if not ok:
		failed+=1
		push_error(what+" at "+str(root.size))

func settle():
	for frame in 4:await process_frame

func tap(target:Control):
	var center:=target.get_global_rect().get_center()
	check(target.is_visible_in_tree() and root.get_visible_rect().has_point(center),"inaccessible "+str(target.name))
	for down in [true,false]:
		var touch:=InputEventScreenTouch.new()
		touch.pressed=down
		touch.position=center
		Input.parse_input_event(touch)
		await process_frame
	await settle()

func resize_to(dimensions:Vector2i):
	root.size=dimensions
	await settle()
	var boxes:=[panel.elements.heading,panel.elements.summary,panel.elements.close,panel.elements.auto,panel.elements.pause,panel.tabs,panel.search,panel.filter,
		panel.elements.focus,panel.elements.minus,panel.elements.plus,panel.scroll,panel.elements.art,panel.elements.title,panel.elements.state,
		panel.detail,panel.elements.start,panel.elements.queue,panel.elements.route]+panel.queue_buttons
	var checked:=[]
	for node:Control in boxes:
		if not node.is_visible_in_tree():continue
		var rect:=node.get_global_rect()
		check(root.get_visible_rect().grow(1.).encloses(rect),"outside "+str(node.name)+" "+str(rect))
		for other:Control in checked:
			check(not rect.grow(-1.).intersects(other.get_global_rect().grow(-1.)),"overlap "+str(node.name)+" "+str(other.name)+" "+str(rect)+" "+str(other.get_global_rect()))
		checked.append(node)
	check(panel.scroll.size.y>=95 and panel.detail.size.y>=50,"cannot read details")

func selection_visible()->bool:
	if not panel.card_buttons.has(panel.selected):return false
	var rect:Rect2=panel.card_buttons[panel.selected].get_global_rect()
	return panel.scroll.get_global_rect().grow(1.).encloses(rect)

func run():
	TranslationServer.set_locale("et")
	root.size=Vector2i(375,667)
	root.add_child(host)
	host.game=Fixtures.state()
	panel.host=host
	panel.theme=ThemeFactory.shared()
	host.add_child(panel)
	await settle()
	panel.open_screen()
	await resize_to(root.size)
	var r:Dictionary=host.game.research[0]
	check(panel.elements.start.visible and not panel.elements.queue.visible,"duplicate initial action")
	var first:=panel.selected
	var point:=panel.scroll.get_global_rect().get_center()
	var wheel:=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed=true
	wheel.position=point
	Input.parse_input_event(wheel)
	await settle()
	check(panel.scroll.scroll_horizontal>0 and panel.scroll.scroll_vertical==0,"wheel must pan horizontally")
	panel.scroll.scroll_horizontal=0
	for key:String in panel.card_buttons:
		var rect:Rect2=panel.card_buttons[key].get_global_rect()
		if key!=first and panel.scroll.get_global_rect().encloses(rect):
			point=rect.get_center()+Vector2(rect.size.x*.34,0)
			break
	var finger:=InputEventScreenTouch.new()
	finger.pressed=true
	finger.position=point
	Input.parse_input_event(finger)
	await process_frame
	for i in 6:
		var swipe:=InputEventScreenDrag.new()
		swipe.relative=Vector2(-19,0)
		swipe.screen_relative=swipe.relative
		swipe.position=point+swipe.relative*(i+1)
		Input.parse_input_event(swipe)
		await process_frame
	finger.pressed=false
	finger.position=point-Vector2(114,0)
	Input.parse_input_event(finger)
	await settle()
	check(panel.scroll.scroll_horizontal>0 and panel.selected==first,"horizontal swipe selects a card or fails to pan")
	panel.choose_age(0)
	await settle()
	panel.filter.select(panel.filter_keys.find("timeline"))
	panel.branch_changed(panel.filter.selected)
	await settle()
	await tap(panel.age_buttons[2])
	check(panel.selected=="iron" and panel.card_buttons.size()==Screen.DATA.data.techs.size() and selection_visible(),"jump within timeline")
	check("Ajalooline tähtsus · 5/5" in panel.detail.get_parsed_text() and "Pronksiaeg · avastusi 0/46" in panel.detail.get_parsed_text(),"rank and prior age goal")
	var iron_card:Button=panel.card_buttons.iron
	panel.refresh()
	check(iron_card==panel.card_buttons.iron,"unchanged timeline rebuilt its cards")
	check("Baashind 205  ·  Tähtsuse mõju +18" in panel.detail.get_parsed_text(),"missing price breakdown")
	for rank in range(1,6):
		panel.filter.select(panel.filter_keys.find("rank"+str(rank)))
		panel.branch_changed(panel.filter.selected)
		check(not panel.card_buttons.is_empty(),"empty rank filter")
		for id:String in panel.card_buttons:
			check(int(Screen.DATA.data.techs[id].importance)==rank,"wrong historical rank "+id)
	panel.filter.select(0)
	panel.branch_changed(0)
	panel.choose_age(0)
	await settle()
	await tap(panel.elements.start)
	check(r.active==first,"start")
	await tap(panel.elements.pause)
	check(r.paused,"pause")
	await tap(panel.elements.pause)
	check(not r.paused,"resume")
	await tap(panel.age_buttons[1])
	check(panel.age==1,"age button")
	panel.select_technology("tenement_frames")
	await settle()
	check(panel.age==2 and panel.route.size()>5,"follow link across eras")
	await tap(panel.elements.focus)
	check(selection_visible(),"selected goal outside path")
	check(panel.focus_goal=="tenement_frames" and panel.card_buttons.has("bronze"),"path mode")
	await tap(panel.elements.focus)
	check(panel.focus_goal.is_empty(),"return to age")
	await tap(panel.elements.route)
	check(r.active==first and r.queue.size()==4,"fill remaining places")
	await tap(panel.queue_buttons[1])
	check(r.queue.size()<4,"remove")
	await tap(panel.queue_buttons[0])
	check(panel.selected==first,"return to active research")
	await resize_to(Vector2i(720,360))
	var before:=panel.zoom_level
	await tap(panel.elements.plus)
	check(panel.zoom_level>before,"zoom")
	panel.search.text="teater"
	panel.query_changed(panel.search.text)
	await settle()
	check(panel.card_buttons.has("philosophy"),"building search")
	await tap(panel.card_buttons.philosophy)
	check(panel.selected=="philosophy","select search result")
	panel.search.text="mõdu"
	panel.query_changed(panel.search.text)
	await settle()
	check(panel.age==1 and panel.selected=="bronze","product selected in wrong age")
	check(panel.detail.get_parsed_text().begins_with("Turukaubad") and "2 × Mesi → Mõdu" in panel.detail.get_parsed_text(),"matching recipe not shown")
	panel.search.text="õpipoisid"
	panel.query_changed(panel.search.text)
	await settle()
	check(panel.selected=="apprenticeship" and "+15%" in panel.detail.get_parsed_text(),"find apprenticeship and its national benefit")
	host.game.cities[0].economy.buildings=[{"type":"scriptorium","ready":true,"hp":10.},{"type":"library","ready":true,"hp":10.}]
	panel.update_live(r)
	var points:=panel.detail.get_parsed_text()
	check("Kirjutajate kool ×2" in points and "Raamatukogu ×1.5" in points and "60 × 0.5 × 2 × 1.5 = 90.0" in points and "0,5 punkti minutis" in points,"city contribution and translated discovery points")
	host.game.cities[0].economy.buildings.clear()
	panel.search.text="xxxxyz"
	panel.query_changed(panel.search.text)
	await settle()
	check(panel.elements.empty.visible and not panel.elements.route.visible and panel.detail.get_parsed_text().is_empty(),"empty results")
	await tap(panel.age_buttons[6])
	check(panel.age==6 and panel.elements.start.disabled and panel.elements.queue.disabled and not panel.elements.route.disabled,"modern research offers a route without skipping prerequisites")
	await tap(panel.age_buttons[0])
	panel.filter.select(1)
	panel.branch_changed(1)
	await settle()
	for id:String in panel.card_buttons:
		check(id!=first and id not in r.queue and Screen.Research.tech_block(r,id)=="","ready filter")
	if not panel.card_buttons.is_empty():
		var second:=panel.selected
		await resize_to(Vector2i(390,844))
		await tap(panel.elements.queue)
		check(second in r.queue,"add topic")
	await resize_to(Vector2i(1366,768))
	panel.choose_age(0)
	panel.select_technology("tenement_frames")
	await settle()
	check(selection_visible(),"selected goal outside age")
	await tap(panel.elements.focus)
	check(selection_visible(),"selected goal outside long path")
	await tap(panel.elements.focus)
	check(selection_visible(),"goal missing after returning from path")
	panel.filter.select(panel.filter_keys.find("timeline"))
	panel.branch_changed(panel.filter.selected)
	panel.choose_age(1)
	await settle()
	check(panel.selected=="bronze" and selection_visible(),"new graph still uses previous scroll limits")
	check(panel.scroll.get_h_scroll_bar().max_value>=panel.graph_space.custom_minimum_size.x-1.,"cannot reach last era")
	await resize_to(Vector2i(1280,720))
	await resize_to(Vector2i(1024,600))
	await resize_to(Vector2i(800,600))
	await resize_to(Vector2i(640,360))
	await resize_to(Vector2i(568,320))
	await resize_to(Vector2i(320,568))
	await resize_to(Vector2i(360,640))
	await tap(panel.elements.close)
	check(not panel.visible,"close")
	root.size=Vector2i(1280,720)
	host.game=Fixtures.state()
	var manual:Dictionary=host.game.research[0]
	host.simulation_paused=true
	manual.known=["stone_tools"]
	panel.ask_next("stone_tools","woodworking")
	await settle()
	check(panel.visible and panel.selected=="woodworking" and manual.active==null,"suggestion is not a selection")
	await tap(panel.elements.auto)
	check(not panel.visible and not host.simulation_paused and manual.autoContinue,"opt into automatic choices")
	panel.open_screen()
	await settle()
	await tap(panel.elements.auto)
	check(not manual.autoContinue,"return to manual choices")
	print("RESEARCH_INTERACTION ",checks," checks · ",failed," failures")
	quit(1 if failed>0 else 0)
