extends SceneTree
const Detail = preload("res://scripts/detail_view.gd")
const Designer = preload("res://scripts/house_plan_panel.gd")

class FlatDetail extends Detail:
	func display_height(_x: float, _z: float) -> float: return 0.0

class NarrowStreet:
	func is_open(x: float, z: float) -> bool: return x >= 0.0 and absf(z) <= 1.5
	func clear_line(_a: Dictionary, b: Dictionary) -> bool: return is_open(b.x,b.z)

var errors := []
func check(ok: bool, message: String) -> void:
	if not ok:
		errors.append(message)
		push_error(message)

func _initialize() -> void: run.call_deferred()

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode=code
	event.pressed=true
	root.push_input(event)
	event=event.duplicate()
	event.pressed=false
	root.push_input(event)

func run() -> void:
	var host = load("res://main.tscn").instantiate()
	root.add_child(host)
	host.set_process(false)
	host.detail_mode=true
	host.menu_open=false
	host.game_hud.game_menu.hide()
	var walker = host.fpv_walker
	var fov: float=host.camera.fov
	walker.placed=true
	walker.tile=walker.current_tile()
	for cursor_released in [false,true]:
		walker.start()
		check(walker.active,"Could not start walking")
		if cursor_released:
			key(KEY_TAB)
			walker.names_button.grab_focus()
		key(KEY_ESCAPE)
		check(not walker.active and not host.menu_open and not walker.bar.visible,"Esc was intercepted while walking")
		check(host.game_hud.visible and is_equal_approx(host.camera.fov,fov),"Strategy view did not return")
	walker.placed=false
	walker.start()
	key(KEY_ESCAPE)
	check(not walker.placing and not host.menu_open,"Esc failed to cancel placement")
	var panel:=Designer.new()
	root.add_child(panel)
	panel.open_design("house@2","Elamu")
	panel.toggle_walk()
	panel.walk_button.grab_focus()
	key(KEY_ESCAPE)
	check(not panel.preview.walking and not panel.is_queued_for_deletion(),"Esc failed to leave house walk mode")
	panel.free()
	host.queue_free()
	await process_frame
	var detail:=FlatDetail.new()
	root.add_child(detail)
	var city:={"c":0,"r":0,"world":{"workers":{}},"economy":{"cargo":[]},"builderAgents":[]}
	for i in 6:
		city.world.workers[str(i)]={"kind":"farm","x":0.0,"z":0.0}
	city.builderAgents=[{"x":0.0,"z":0.0}]
	city.trainingAgent={"x":0.0,"z":0.0}
	city.economy.cargo=[{"portCargoId":1,"x":0.0,"z":0.0}]
	var nav:=NarrowStreet.new()
	var saved:Dictionary=city.duplicate(true)
	var previous: Array=[]
	for frame in 3:
		if frame==2:
			for agent in city.builderAgents+[city.trainingAgent]+city.world.workers.values()+city.economy.cargo:
				agent.x+=0.1
		detail.update_builder(city,frame,2)
		detail.update_trainer(city,frame,2)
		detail.update_workers(city,frame,2,nav)
		var points: Array=[]
		for actor in detail.builder_people+[detail.trainer_person]+detail.worker_models.values():
			var p:=Vector2(actor.position.x,actor.position.z)
			check(nav.is_open(p.x,p.y),"Person placed off the street")
			for q in points: check(p.distance_to(q)>=0.779,"People overlap at the door")
			points.append(p)
		check(points.size()==9,"Missing people")
		if frame==0: check(city==saved,"Visual spacing changed simulation data")
		if frame==1: check(points==previous,"Standing people changed places")
		if frame==2:
			for i in points.size(): check(points[i].is_equal_approx(previous[i]+Vector2(0.1,0)),"Moving group lost its spacing")
		previous=points
	detail.free()
	print("PEOPLE_AND_ESCAPE_OK" if errors.is_empty() else str(errors))
	quit(0 if errors.is_empty() else 1)
