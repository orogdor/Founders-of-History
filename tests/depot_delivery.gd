extends SceneTree

const Nav=preload("res://scripts/local_navigation.gd")
const Builder=preload("res://scripts/builder_sim.gd")
const District=preload("res://scripts/district_builders.gd")

func _initialize()->void:
	var depot:={"type":"hall","ready":true,"hp":200.,"x":0.,"z":0.}
	var job:={"type":"house","x":14.,"z":-9.}
	var cart:={"x":14.,"z":0.,"c":1,"r":2}
	var floor_map:=Nav.new(-22,-22,45,45,func(_x,_z):return true)
	floor_map.rebuild([depot],[])
	assert(floor_map.loading_bay(depot,cart)==floor_map.nearest(Nav.door(depot)))
	# A fenced front court with no pedestrian opening on its outside.
	floor_map.paint(-5,7,0,2,false)
	floor_map.paint(5,7,0,2,false)
	floor_map.paint(0,9,5,0,false)
	assert(not floor_map.reachable(cart,floor_map.nearest(Nav.door(depot))))
	var bay:Variant=floor_map.loading_bay(depot,cart)
	assert(bay!=null and bay.x==6 and bay.z==0)
	assert(Builder.depot_reachable(depot,cart,floor_map.nearest(Nav.door(job)),floor_map))
	var ctx:={"c":1,"r":2}
	assert(District.local_depot_access(ctx,depot,ctx,job,cart,func(_tile,_worker):return floor_map))
	# The last leg from a neighboring tile must use the same loading faces.
	var west:=Nav.new(-22,-22,45,45,func(_x,_z):return true)
	var other:={"c":0,"r":2}
	var walker:={"c":0,"r":2,"team":0,"x":-8.,"z":0.}
	District.travel({},walker,ctx,.1,func(p):return other if p.x==0 else ctx,func(tile,_w):return west if tile.c==0 else floor_map,func(_w,_t,_team):return [ctx],Nav.door(depot),depot)
	assert(walker.districtCrossing.has("exit") and floor_map.reachable(walker.districtCrossing.entry,bay))
	var courier:=floor_map.clone_for_agent()
	assert(not courier.move(cart,bay,.1,4.,true))
	assert(courier.move(cart,bay,10.,4.,true))
	assert(is_equal_approx(cart.x,6.) and is_equal_approx(cart.z,0.))
	var cut:=Nav.new(-22,-22,45,45,func(x,_z):return x!=9)
	cut.rebuild([depot],[])
	cart.x=14.
	assert(cut.loading_bay(depot,cart)==null)
	assert(not Builder.depot_reachable(depot,cart,cart,cut))
	assert(not District.local_depot_access(ctx,depot,ctx,job,cart,func(_tile,_worker):return cut))
	print("DEPOT_DELIVERY_OK")
	quit()
