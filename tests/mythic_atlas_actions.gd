extends SceneTree
# Uses real atlas controls. An optional output directory captures their rendered bounds.
const Atlas=preload("res://scripts/mythic_ui.gd")
const Rules=preload("res://scripts/mythic_rules.gd")
class Host extends Node:
	var game:Dictionary
	var game_hud:Control
	var paused:=false
	var simulation_paused:=false
	var menu_open:=false
	var detail_mode:=false
	var house_designer_layer:Node
	var fpv_walker:Node
	var battle_view:Node
	var status:=""
	func update_status(message:String)->void:status=message
class World extends Node:
	func seen(site:Dictionary)->bool:return site.discovered
class Hud extends Control:
	var elements:Dictionary={"resource_layer":Control.new()}
	var dock_menu:=Control.new()
	var research_screen:=Control.new()
	var building_inspector:=Control.new()
	var stores_panel:=Control.new()
	var tile_panel:=Control.new()
	func _ready()->void:
		for node:Control in [elements.resource_layer,dock_menu,research_screen,building_inspector,stores_panel,tile_panel]:
			add_child(node)
			node.hide()

var bad:=0
var host:=Host.new()
var atlas:=Atlas.new()

func check(ok:bool,label:String)->void:
	if ok:return
	push_error(label)
	bad+=1

func show_panel(label:String)->void:
	for frame in 4:await process_frame
	var panel:Rect2=atlas.inspector.get_global_rect()
	check(panel.encloses(atlas.action_row.get_global_rect()),"Actions clipped "+label)
	check(atlas.inspector_scroll.get_h_scroll_bar().max_value<=panel.size.x,"Text overflow "+label)
	if OS.get_cmdline_user_args().is_empty():return
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image().get_region(Rect2i(panel))
	check(image.save_png(OS.get_cmdline_user_args()[0]+"/"+label+".png")==OK,"Save "+label)

func _initialize()->void:run.call_deferred()

func run()->void:
	# The headless display defaults to a 64×64 window.
	if DisplayServer.get_name()=="headless":
		root.size=Vector2i(1280,720)
		root.content_scale_size=root.size
		root.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
	TranslationServer.set_locale("et")
	var elder:=Rules.new_site("orc",1,Vector2i(12,9),9,1)
	elder.discovered=true
	elder.campStores={"food":15.,"wood":22.}
	var hidden:=Rules.new_site("orc",2,Vector2i(16,12),9,1)
	var next:=Rules.new_site("orc",3,Vector2i(16,10),9,1)
	next.discovered=true
	var troll:=Rules.new_site("troll",4,Vector2i(17,10),9,1)
	troll.discovered=true
	var stock:={"wood":5.,"iron":10.}
	var town:={"id":1,"c":15,"r":10,"team":0,"name":"Koidula","economy":{"realms":[{"resources":stock}],"buildings":[]}}
	host.game={"time":500.,"cities":[town],"ages":[1],"settlers":[{"team":0,"c":12,"r":10}],"mythicWorld":{"sites":[elder,hidden,next,troll],"raids":[]}}
	root.add_child(host)
	host.game_hud=Hud.new()
	host.add_child(host.game_hud)
	host.add_child(World.new())
	atlas.world=host.get_child(1)
	atlas.host=host
	host.add_child(atlas)
	atlas.show_site(elder)
	check(atlas.terms_label.text.contains("Koidula") and atlas.next_nest.visible,"No town quote or clan selection")
	await show_panel("orkide-vahetus")
	host.simulation_paused=true
	atlas.refresh_site()
	check(atlas.action_row.get_child(1).disabled,"Barter enabled while paused")
	atlas.act("barter")
	check(stock.iron==10.,"Charged while paused")
	host.simulation_paused=false
	atlas.refresh_site()
	atlas.action_row.get_child(1).pressed.emit()
	check(stock.iron==8. and atlas.action_row.get_child(1).disabled,"First button press")
	await show_panel("labipaas")
	host.game.time+=181.
	atlas.refresh_site()
	atlas.action_row.get_child(1).pressed.emit()
	check(stock.iron==6. and Rules.Frontier.standing(elder,0,host.game.time)==2,"Second button press")
	await show_panel("patrull")
	atlas.next_nest.pressed.emit()
	check(atlas.selected_id==3,"Atlas revealed a hidden camp")
	atlas.show_site(troll)
	await show_panel("troll")
	print("ATLAS_ACTIONS failures=",bad," ",host.status)
	host.queue_free()
	await process_frame
	quit(1 if bad else 0)
