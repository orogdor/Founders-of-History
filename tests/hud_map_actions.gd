extends SceneTree
# godot --headless -s tests/hud_map_actions.gd
# This fixture does not need a save or write player settings.

class Fixture extends Node:
	var detail_mode:=false
	var detail_inspection:=false
	var city_created:=false
	var settler_mode:=false
	var selected_entity:="settler"
	var selected:=Vector2i(-1,-1)
	var player:=Vector2i(1,1)
	var reveal_all:=false
	var battle_view:Variant=null
	var settler_select:=OptionButton.new()
	var army:Variant=null
	var game:={"cities":[],"settlers":[{"team":0,"c":1,"r":1}],"explored":[{}],"units":[]}
	var order:=""
	func selected_army() -> Variant:return army
	func begin_army_order() -> void:order="move"
	func toggle_auto_explore() -> void:order="explore"
	func open_selected_tile() -> void:order="tile"
	func select_player_settler() -> void:order="settler"
	func toggle_detail() -> void:detail_mode=not detail_mode
	func toggle_fog() -> void:reveal_all=not reveal_all

var failures:=0
var checks:=0
var hud

func _initialize():
	run.call_deferred()

func check(ok:bool,what:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func rows() -> Dictionary:
	hud.rebuild_map_actions()
	var result:Dictionary={}
	var menu:PopupMenu=hud.map_actions
	for index in menu.item_count:
		var id:=menu.get_item_id(index)
		result[id]=menu.get_item_text(index)
	check(result.size()==menu.item_count,"Every item has a unique ID")
	check(not result.has(7),"First army must never be selected from map layers")
	return result

func run():
	TranslationServer.set_locale("et")
	var host:=Fixture.new()
	host.add_child(host.settler_select)
	hud=load("res://scripts/web_hud.gd").new()
	hud.host=host
	hud.map_actions=PopupMenu.new()
	hud.add_child(hud.map_actions)
	hud.map_actions.id_pressed.connect(hud.map_action)
	hud.resource_overlay=load("res://scripts/world_resource_overlay.gd").new()
	hud.add_child(hud.resource_overlay)
	var menu:=rows()
	check(menu[100]=="Maailmakaart" and menu.has(3) and not menu.has(6),"Migration opens the settler, not a city")
	check(not menu.has(9) and not menu.has(5) and not menu.has(10),"No hidden rival, unset tile or walking on the world map")
	host.city_created=true
	host.selected_entity="city"
	host.selected=Vector2i(2,2)
	host.game.cities=[{"team":0,"c":1,"r":1},{"team":1,"c":8,"r":9}]
	host.game.settlers.clear()
	host.settler_select.disabled=true
	menu=rows()
	check(not menu.has(2) and not menu.has(5) and not menu.has(9),"No settler, hidden tile and distant rival")
	hud.map_actions.id_pressed.emit(1)
	check(rows()[1]!=menu[1] and rows().has(5),"Fog caption follows state and revealed tile becomes available")
	host.reveal_all=false
	host.game.explored[0]["2:2"]=true
	host.game.settlers.append({"team":1,"c":2,"r":1})
	host.settler_select.add_item("Test")
	host.settler_select.disabled=false
	menu=rows()
	check(menu.has(2) and menu.has(5) and menu.has(6) and menu.has(9),"Rebuild restores currently available commands")
	hud.map_actions.id_pressed.emit(5)
	check(host.order=="tile","Row reordering preserves tile action")
	host.settler_mode=true
	host.selected=host.player
	host.game.explored[0]["1:1"]=true
	check(rows().has(5),"A second settler can open their own tile")
	host.settler_mode=false
	host.army={"id":5,"team":0}
	check(not rows().has(4),"A stale army selection cannot hijack a city")
	host.selected_entity="army"
	menu=rows()
	check(menu.has(4) and not menu.has(8),"No exploration command without a scout")
	host.game.units.append({"team":0,"armyId":5,"kind":"scout","hp":100})
	menu=rows()
	check(menu.has(8),"Scout action is available")
	host.army.autoExplore=true
	check(rows()[8]!=menu[8],"Active scout shows stop action")
	hud.map_actions.id_pressed.emit(8)
	check(host.order=="explore","Explorer command still dispatches to explorer")
	host.army.embarked=1
	menu=rows()
	check(not menu.has(4) and not menu.has(8),"Embarked army gets no land orders")
	host.detail_mode=true
	host.army.erase("embarked")
	host.game.settlers.clear()
	menu=rows()
	check(menu[100]=="Detailkaart" and menu.has(0) and menu.has(6) and menu.has(10) and menu.has(11),"Detail navigation, walking, resources, cities")
	check(not menu.has(1) and not menu.has(4) and not menu.has(5) and not menu.has(8),"No world-only commands in detail")
	hud.map_actions.id_pressed.emit(0)
	check(not hud.resource_overlay.manual and rows()[0]!=menu[0],"Local resource panel does not change saved world-layer preference")
	hud.map_actions.id_pressed.emit(11)
	check(not host.detail_mode,"World command returns to world")
	TranslationServer.set_locale("en")
	check(rows()[100]=="World map","English labels are available")
	hud.free()
	host.free()
	print("HUD_MAP_ACTIONS ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)
