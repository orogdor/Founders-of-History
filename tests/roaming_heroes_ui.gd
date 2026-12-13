extends SceneTree

const Dock = preload("res://scripts/dock_menu.gd")
const Heroes = preload("res://scripts/roaming_heroes.gd")
const Notices = preload("res://scripts/town_notice_board.gd")

class BoardHost extends Node:
	var game: Dictionary
	var result := ""
	func update_status(message:String,_record:=true) -> void:
		result=message

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var host := BoardHost.new()
	root.add_child(host)
	var city := {"id":7,"team":0,"c":4,"r":7,"name":"Taaramäe","economy":{"realms":[{"resources":{"bread":30.,"gold":40.}}]}}
	var raid := {"id":"bronzeRaid","to":7,"pressure":6,"start":99.,"eta":140.}
	host.game={"time":100.,"ages":[1],"cities":[city],"raidsV276":[raid]}
	Heroes.tick(host.game,0.1,false,func(_from,_to,_team):return [],func(_p):return true)
	var dock := Dock.new()
	dock.host=host
	# Exercise the real notice renderer without opening the whole city dock.
	dock.hide()
	var feed:=VBoxContainer.new()
	root.add_child(feed)
	dock.populate_notice_items(feed)
	var choices:=feed.find_children("*","Button",true,false)
	var supply: Button
	var hired:=false
	var declined:=false
	for button: Button in choices:
		if button.text=="Provide 4 bread":supply=button
		if button.text=="Hire for 20 gold":hired=true
		if button.text=="Decline":declined=true
	var fail:=not (supply!=null and hired and declined and Notices.unread(host.game)==1)
	if supply!=null:supply.pressed.emit()
	var hero:Dictionary=Heroes.heroes(host.game)[0]
	if hero.answer!="supplies" or Heroes.resources(city).bread!=30. or host.result.is_empty():fail=true
	host.game.time=101.
	Heroes.tick(host.game,0.1,false,func(_from,_to,_team):return [],func(_p):return true)
	if Heroes.resources(city).bread!=26. or Heroes.fee(hero,7)!=15 or not raid.has("heroCoverV1"):fail=true
	dock.free()
	print("ROAMING_HEROES_UI: ", "FAIL" if fail else "PASS")
	quit(1 if fail else 0)
