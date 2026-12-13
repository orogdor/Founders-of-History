extends SceneTree
const Neighbors=preload("res://scripts/detail_neighbors.gd")
const Cover=preload("res://scripts/detail_ground_cover.gd")
const Nav=preload("res://scripts/local_navigation.gd")
class View extends Node3D:
	var ground_cover:Node
	var world_data:Dictionary={}
	func display_height(_x:float,_z:float)->float:return 3.
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)
func _initialize()->void:
	var nav:=Nav.new(-50,-45,101,91,func(_x,_z):return true)
	var world:={}
	nav.bind_world(world)
	nav.record_traffic({"x":-20.,"z":0.},{"x":20.,"z":0.},90.)
	nav.heat_last.erase(str(nav.index(5.,0.)))
	var before:=world.duplicate(true)
	for era in [0,2]:
		var view:=View.new()
		view.world_data=world.duplicate(true)
		view.ground_cover=Cover.new()
		view.add_child(view.ground_cover)
		view.ground_cover.set_roads([[Vector2(30,-10),Vector2(30,10),1.]])
		Neighbors.draw_saved_trails(view,Vector2i(12,13),nav,era,10.)
		var roads=view.get_node("NeighborStreetSnapshot")
		check(roads.get_child_count()>0 and roads.center==Vector2i(12,13),"Local road mesh survives as the tile leaves focus")
		check(roads.process_mode==Node.PROCESS_MODE_DISABLED,"A neighbouring city must not run a second traffic loop")
		check((roads.paved_surface!=null)==(era==2),"Neighbour keeps the local era's road surface")
		check(view.ground_cover.blocked(Vector2.ZERO) and view.ground_cover.blocked(Vector2(30,0)),"Local and world roads both clear grass in the neighbouring tile")
		check(world==before,"A neighbour must not alter or redate stored traffic")
		view.free()
	print("STREET_NEIGHBOR ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)
