extends SceneTree
const Cover=preload("res://scripts/detail_ground_cover.gd")
const Art=preload("res://scripts/meadow_islands.gd")
var failures:=0
func _initialize()->void:
	run.call_deferred()
func expect(ok:bool,msg:String)->void:
	if not ok:
		failures+=1
		printerr("MEADOW_FAIL ",msg)
func stand(kind:String,share:=1.)->Node:
	var rows:Array=[]
	rows.resize(81);rows.fill(7.)
	var cover:=Cover.new()
	root.add_child(cover)
	cover.setup(90,125,kind,rows,[],share,PackedVector4Array(),[],12345)
	cover.set_areas([{"x":32.,"z":15.,"rx":17.,"rz":10.,"yaw":.27}])
	cover.set_roads([[Vector2(7,-91),Vector2(7,91),2.]])
	cover.set_local_trails([[Vector2(-105,-36),Vector2(105,-36),1.2]])
	while cover.current<cover.jobs.size():cover._process(0.)
	return cover
func scan(cover:Node)->Dictionary:
	var batches:=0
	var plants:=0
	var rocks:=0
	var exact:Array=[]
	for job:Dictionary in cover.jobs:
		if job.name not in Art.NAMES and job.name!="meadow_rock":continue
		batches+=1
		for i in job.points.size():
			var p:Vector2=job.points[i]
			var radius:float=job.radii[i]
			expect(not cover.blocked(p,radius),"placed inside a road, trail or plot")
			var nearest:=INF
			for a:Vector2 in cover.meadow_sites:nearest=minf(nearest,p.distance_to(a))
			expect(nearest<15.,"unclustered decorative prop")
			exact.append(job.transforms[i])
		if job.name=="meadow_rock":rocks+=int(job.count)
		else:plants+=int(job.count)
	return {"batches":batches,"plants":plants,"rocks":rocks,"exact":exact}
func run()->void:
	var central:=scan(stand("grassland"))
	var copy:=scan(stand("grassland"))
	var outer:=scan(stand("grassland",.12))
	var taiga:=scan(stand("taiga"))
	for name in Art.NAMES:
		var mesh:=Art.mesh_for(name)
		expect(mesh==Art.mesh_for(name) and mesh.get_surface_count()==1 and mesh.get_aabb().size.y>1.3,"single cached readable mesh")
	expect(central.plants>45 and central.rocks>=3 and central.batches==4,"center should expose distinct vegetation groups and rocks")
	expect(central.exact==copy.exact,"deterministic positions")
	expect(outer.plants>1 and outer.batches==2,"peripheral tile must fit the two-batch budget")
	expect(taiga.plants==0 and taiga.rocks==0,"open-meadow feature overwrote forest")
	print("MEADOW_ISLANDS ",central.plants," plants and ",central.rocks," rock group instances; outer batches ",outer.batches,", ",failures," failures")
	quit(1 if failures else 0)
