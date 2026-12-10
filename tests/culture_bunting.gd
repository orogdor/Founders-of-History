extends SceneTree
# Temporary decor belongs to a real staffed event. It does not update the sim.
const B=preload("res://scripts/culture_bunting.gd")
const C=preload("res://scripts/city_culture.gd")
const E=preload("res://scripts/economy_rules.gd")
const V=preload("res://scripts/village_life.gd")
class DryGround:
	extends Node3D
	func display_height(x: float,z: float) -> float:return 1.0+x*.015+z*.01
var failures:=0
func check(ok:bool,msg:String)->void:
	if not ok:
		failures+=1
		push_error(msg)
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var terrain:=DryGround.new()
	root.add_child(terrain)
	var mesh:=B.draw(Vector2(0,0),Vector2.RIGHT,"fair",terrain.display_height,func(_p):return true)
	check(mesh!=null and mesh.mesh.get_surface_count()==1,"Fair bunting batches all flags and posts in one mesh")
	if mesh!=null:
		check(mesh.mesh.surface_get_array_index_len(0)/3<=300,"Fixture stays cheap")
		mesh.free()
	check(B.draw(Vector2.ZERO,Vector2.DOWN,"fair",func(_x,_z):return -1.,func(_p):return true)==null,"No posts in water")
	check(B.draw(Vector2.ZERO,Vector2.DOWN,"fair",terrain.display_height,func(_p):return false)==null,"No posts outside the streamed tile")
	var v:=V.new()
	terrain.add_child(v)
	v.set_process(false)
	var e:=E.initial_state(4295,"tectonic",1)
	var market:={"type":"market","x":-6.0,"z":1.0,"ready":true,"assigned":1.0,"efficiency":1.0,"hp":100.0,"team":0}
	var stage:={"type":"theater","x":7.0,"z":3.0,"ready":true,"assigned":1.0,"efficiency":1.0,"hp":100.0,"team":0,"buildingRotationV228":PI/3.}
	e.buildings=[market,stage]
	e.realms[0].resources={"bread":110.,"gold":80.}
	var city:={"id":1,"c":1,"r":1,"team":0,"foundedAt":0.0,"economy":e}
	C.remember(city,"founding",0.0)
	v.site=city
	v.site_id="city:1"
	v.update_event_markers(0.0)
	check(v.pennants.is_empty(),"Idle venues have no temporary signs")
	check(not C.host_fair(city,e.buildings,2,1.0,{}).has("error") and C.perform(city,e.buildings,"founding").is_empty(),"Use the real culture event actions")
	var simulation_before:=JSON.stringify(city)
	v.update_event_markers(1.0)
	check(v.get_node_or_null("MarketFairBunting")!=null and v.get_node_or_null("TheaterPerformanceBunting")!=null,"Each real event gets a single flag line")
	var market_mesh:=v.get_node_or_null("MarketFairBunting")
	v.update_event_markers(3.0)
	check(market_mesh==v.get_node_or_null("MarketFairBunting"),"Stable venue reuses its mesh")
	check(simulation_before==JSON.stringify(city),"The view never writes game state")
	stage.disabled=true
	v.update_event_markers(5.0)
	await process_frame
	check(v.get_node_or_null("TheaterPerformanceBunting")==null and v.get_node_or_null("MarketFairBunting")!=null,"Disabled venue is removed independently")
	city.cultureV1.fairLeft=0.
	v.update_event_markers(7.0)
	await process_frame
	check(v.pennants.is_empty() and v.get_child_count()==0,"No leftover flags when events end")
	terrain.free()
	print("CULTURE_BUNTING failures=",failures)
	quit(failures)
