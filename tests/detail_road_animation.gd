extends SceneTree
# Unchanging streets must not cause a mesh rebuild on every animation frame.
class Map extends Node:
	var game:={"cities":[],"ages":[1]}
	var reveal_all:=true
	var detail_root:Node

class Streets extends "res://scripts/detail_roads.gd":
	var count:=0
	func rebuild()->void:count+=1

var failures:=0
func check(ok:bool,why:String)->void:
	if not ok:
		push_error(why)
		failures+=1

func _initialize()->void:
	var map:=Map.new()
	var street:=Streets.new()
	street.host=map
	street.center=Vector2i(12,5)
	var town:={"c":12,"r":5,"team":0,"economy":{"buildings":[]}}
	var gate:={"type":"woodgate","x":8,"z":1,"hp":50}
	town.districts={"13:5":{"c":13,"r":5,"economy":{"buildings":[gate]}}}
	map.game.cities.append(town)
	for i in 180:
		town.economy.buildings.append({"type":"house","x":i%18*7,"z":i/18*9,"hp":100})
	street._process(0.)
	var start:=Time.get_ticks_usec()
	for frame in 600:street._process(1./60.)
	print("ROAD_CHECK_US ",Time.get_ticks_usec()-start)
	check(street.count==1,"Unchanged local roads rebuilt")
	gate.wallAxis=true
	for n in 16:street._process(1./60.)
	check(street.count==2,"A neighbouring district gate changed direction")
	map.game.ages[0]=2
	for n in 16:street._process(1./60.)
	check(street.count==3,"An age change should refresh road materials")
	map.game.roadRevision=11
	street._process(0.)
	check(street.count==4,"A new trade route is shown immediately")
	street.recenter(Vector2i(13,5))
	for n in 4:street._process(1./60.)
	check(street.count==4,"Keep the old road visible across the tile boundary")
	street._process(0.)
	check(street.count==5,"The next tile receives new streets after the handoff")
	street.free()
	map.free()
	print("DETAIL_ROAD_ANIMATION failures=",failures)
	quit(int(failures>0))
