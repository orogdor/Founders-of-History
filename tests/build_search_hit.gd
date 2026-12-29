extends SceneTree
# Replays the bronze town with all ten build categories.
const Dock=preload("res://scripts/dock_menu.gd")

class Host extends Node:
	var build_select:=OptionButton.new()

var failures:=0
func check(ok:bool,description:String)->void:
	if not ok:
		push_error(description)
		failures+=1

func _initialize()->void:
	run.call_deferred()

func run()->void:
	root.size=Vector2i(1280,720)
	var host:=Host.new()
	root.add_child(host)
	host.add_child(host.build_select)
	host.build_select.hide()
	var available:=[]
	for type in ["house","farm","lumber","harbor","barracks","school","bridge"]:
		var i:=host.build_select.item_count
		host.build_select.add_item(type)
		host.build_select.set_item_metadata(i,type)
		available.append(i)
	for width in [584.,600.,740.223,812.8606,1185.539]:
		var dock:=Dock.new()
		dock.host=host
		root.add_child(dock)
		dock.set_process(false)
		dock.show()
		dock.size=Vector2(width,384.)
		dock.scroller.position.y=146. if width<600 else 124.
		dock.make_build_filters("",available)
		await process_frame
		await process_frame
		var search:Control=dock.build_filters.get_node("BuildSearch")
		var rect:=search.get_global_rect()
		check(dock.category_bar.get_child_count()==10,"Missing category")
		check(rect.end.x<=dock.search.get_global_rect().position.x and dock.search.get_global_rect().end.x<=width,"Search outside dock")
		for item in dock.category_bar.get_children():
			check(not item.get_global_rect().intersects(rect),"Search overlaps "+item.tooltip_text+" at "+str(width))
		var point:=rect.get_center()
		var motion:=InputEventMouseMotion.new()
		motion.position=point
		root.push_input(motion,true)
		for state in [true,false]:
			var click:=InputEventMouseButton.new()
			click.button_index=MOUSE_BUTTON_LEFT
			click.position=point
			click.global_position=point
			click.pressed=state
			root.push_input(click,true)
		await process_frame
		check(dock.search.has_focus() and dock.build_category=="all","Click did not focus search at "+str(width))
		dock.queue_free()
		await process_frame
	host.queue_free()
	await process_frame
	print("Build search 5 widths, failures: ",failures)
	quit(1 if failures>0 else 0)
