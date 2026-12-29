extends SceneTree
const Survey=preload("res://scripts/mine_survey.gd")
const Rules=preload("res://scripts/city_build_rules.gd")
class Host extends Node:
	var detail_mode:=true
	var detail_inspection:=false
	var selected:=Vector2i(16,16)
	var player:=Vector2i(10,10)
	var detail_root:Node
	var territory_allocation:={"national":{"11:10":{"team":2}}}
	var reveal_all:=false
	var game:={"cities":[],"explored":[{}],"tileWorlds":{}}
	var build_placement_mode:=true
	var battle_view:Node
	var build_select:=OptionButton.new()
	var detail_world_previews:Dictionary={}
	func can_build_on_detail()->bool:return true
	func preview_key(x:int,y:int)->String:return "%d:%d"%[x,y]
	func detail_rendered_height(x:float,z:float)->float:return x+z

var failures:=0
var checks:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func rock(kind:String)->Dictionary:
	return {"resources":[{"kind":kind,"id":2,"depositSite":true,"amount":50.,"x":5.,"z":-12.}]}

func _initialize()->void:
	var h:=Host.new()
	var survey:=Survey.new()
	h.build_select.add_item("Mine")
	h.build_select.set_item_metadata(0,"mine")
	var world:=rock("ore")
	h.game.cities.append({"world":world,"team":0,"c":10,"r":10,"economy":{"buildings":[]}})
	for key in ["10:10","11:10","9:11","10:11","9:10","11:11","9:9"]:
		h.game.explored[0][key]=true
		h.game.tileWorlds[key]=rock("ore")
	h.game.tileWorlds.erase("9:11")
	h.detail_world_previews["9:11"]=rock("ore")
	h.game.tileWorlds["10:11"]=rock("tin")
	h.game.tileWorlds["9:10"].resources[0].removed=true
	h.game.tileWorlds["11:11"].resources[0].amount=0.
	h.game.tileWorlds["9:9"].resources[0].depositSite=false
	h.game.tileWorlds["10:9"]=rock("ore")
	var before:=h.game.duplicate(true)
	check(survey.update(h,.01),"scan on start")
	check(survey.marks.size()==3,"ignore exhausted, hidden, ordinary rock and mismatched deposits")
	for mark in survey.marks:
		match mark.tile:
			Vector2i(10,10):check(mark.ink==Survey.OWN and mark.point.length()==13.,"own iron distance")
			Vector2i(11,10):check(mark.ink==Survey.FOREIGN and mark.point==Vector2(230.,-12.),"foreign eastern tile")
			Vector2i(9,11):check(mark.ink==Survey.WILD and mark.point==Vector2(-220.,183.),"neutral diagonal")
			_:check(false,"wrong tile")
	var extent:=Vector2(120,120)
	check(survey.pick(extent,extent*.5+Vector2(230.,-12.)*Survey.pixels(extent)).ink==Survey.FOREIGN,"map picks correct tile")
	check(survey.pick(extent,Vector2.ZERO).is_empty(),"click outside site does nothing")
	check(before==h.game,"preview does not reveal or generate")
	check(not survey.update(h,.01),"no re-scan on every camera frame")
	h.game.cities[0].economy.buildings.append({"type":"mine","hp":30})
	check(survey.update(h,.4) and survey.marks.size()==2,"occupied deposit expires")
	h.build_select.set_item_metadata(0,"tinmine")
	check(survey.update(h,.01) and survey.marks.size()==1,"instant resource change")
	for id in Survey.Sites.TYPES:
		var ore:String=Survey.Sites.TYPES[id]
		check(not Survey.available(rock(ore),[],id).is_empty(),"survey "+id)
		check(Rules.can_survey(id,Rules.missing_deposit(ore)) and not Rules.can_survey(id,"Research: X"),"survey only waives local absence "+id)
	h.build_placement_mode=false
	check(survey.update(h,.01) and survey.marks.is_empty(),"cancel clears survey")
	h.build_select.free()
	h.free()
	print("MINE SURVEY ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
