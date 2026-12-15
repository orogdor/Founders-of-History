extends SceneTree
const Nav=preload("res://scripts/local_navigation.gd")
const FULL_TILE:=Vector2i(265,235)
var checks:=0
var failures:=0
var rng:=RandomNumberGenerator.new()

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func _initialize()->void:
	rng.seed=55544
	test_boundaries()
	test_edits()
	print("NAVIGATION_DIRTY_ZONES checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)

func point(x:int,z:int)->Dictionary:
	return {"x":x,"z":z}

func test_boundaries()->void:
	# Both a zone boundary and four-zone intersection bisect this corridor.
	var work:=Nav.new(0,0,50,40,func(x:int,z:int):return z==20 or (x==19 and z==19))
	var a:=point(1,20)
	var b:=point(48,20)
	var first:Variant=work.walk_route(a,b)
	check(first!=null and first.size()==48,"One route must cross all five columns")
	var original_grid:=work.walking_grid
	work.paint(20.,20.,0.,0.,false)
	check(work.walk_route(a,b)==null,"A blocked zone boundary must break connectivity")
	work.rebuild([],[])
	check(work.walk_route(a,b)==first,"Reopening the corridor must restore the exact route")
	check(is_same(original_grid,work.walking_grid),"An edit must not recreate the populated grid")
	# With no route request between them, all changes must still accumulate.
	work.paint(10.,20.,0.,0.,false)
	work.paint(30.,20.,0.,0.,false)
	var near:Variant=work.walk_route(point(11,20),point(29,20))
	check(near!=null,"The segment between the two barriers is still walkable")
	check(work.walking_grid.is_point_solid(Vector2i(10,20)) and work.walking_grid.is_point_solid(Vector2i(30,20)),"Both dirty zones must update in the same graph")
	work.rebuild([],[])
	check(work.walk_route(a,b)==first,"Removing obstacles reopens both dirty zones")
	check(not work.walking_grid.is_point_solid(Vector2i(10,20)) and not work.walking_grid.is_point_solid(Vector2i(30,20)),"Cleared cells must not remain solid")

func test_edits()->void:
	var size:=FULL_TILE
	var origin:=Vector2i(-132,-117)
	var terrain:=func(x:int,z:int):return posmod(x,31)>2 or posmod(z,21)<4
	var work:=Nav.new(origin.x,origin.y,size.x,size.y,terrain)
	var world:={"heat":{},"heatLast":{}}
	work.bind_world(world)
	for x in range(-120,125):
		var i:=work.index(x,0)
		if work.mask[i]==1:
			world.heat[str(i)]=71.0
			world.heatLast[str(i)]=1.0
	work.trail_time=18.0
	check(work.walk_route(point(-91,0),point(90,0))!=null,"Warm the weighted graph")
	var original_grid:=work.walking_grid
	var sites:=[]
	for step in 18:
		if step%3==2:
			if not sites.is_empty():sites.pop_front()
		else:
			var x:=origin.x+int((step%5+1)*size.x/5)-1
			var z:=origin.y+int(((step*3)%4+1)*size.y/4)-1
			sites.append({"type":"house","x":x,"z":z,"ready":true})
		work.trail_time=18.0+step*17.0
		work.rebuild(sites,[])
		if step%4==1:
			# Some players construct several buildings before anyone reroutes.
			work.paint(17.,8.,3.,1.,false)
		var fresh:=Nav.from_base_mask(origin.x,origin.y,size.x,size.y,work.mask.duplicate())
		fresh.bind_world(world.duplicate(true))
		fresh.trail_time=work.trail_time
		for i in 12:
			var from:=point(rng.randi_range(-128,125),rng.randi_range(-115,112))
			var to:=point(rng.randi_range(-128,125),rng.randi_range(-115,112))
			check(work.walk_route(from,to)==fresh.walk_route(from,to),"Edited grid differs from full fresh build at step %d, query %d"%[step,i])
		check(is_same(original_grid,work.walking_grid),"Full graph reallocated on edit %d"%step)
		var cell_parity:=true
		for row in size.y:
			for col in size.x:
				if work.walking_grid.is_point_solid(origin+Vector2i(col,row))!=(work.mask[row*size.x+col]==0):
					cell_parity=false
					break
			if not cell_parity:break
		check(cell_parity,"At least one cell still has stale collision after edit %d"%step)
