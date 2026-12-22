extends SceneTree
## Geometry and production scenery placement probes. Runs headless.
const Landform=preload("res://scripts/world_nature_meshes.gd")
const Art=preload("res://scripts/weathered_scenery.gd")
const Cover=preload("res://scripts/detail_ground_cover.gd")
const Coast=preload("res://scripts/coastal_habitats.gd")
const Ground=preload("res://scripts/detail_terrain.gd")
const Landscape=preload("res://scripts/detail_landscape.gd")
const SEED:=12345
var checks:=0
var failures:=0

func _initialize()->void:
	run.call_deferred()

func expect(ok:bool,reason:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("SCENIC_FAIL ",reason)

func mesh_tests()->void:
	# Stone blanks are carved once (small stones) or twice into finer faces.
	var budget:={"shingle":63*4,"shore_boulder":126*16,"shore_shelf":72*16,"driftwood":168,"bank_gravel":252*4,"ledge":151*16,"log":288}
	for kind:String in budget:
		for variant in (1 if kind in ["bank_gravel","log"] else 2):
			var mesh:=Art.mesh_for(kind,variant)
			expect(mesh==Art.mesh_for(kind,variant),"one mesh per kind/variant: "+kind)
			expect(mesh.get_surface_count()==1,"only one draw per populated prop batch: "+kind)
			var faces:=mesh.get_faces()
			var bounds:=mesh.get_aabb()
			expect(faces.size()/3<=int(budget[kind]) and faces.size()>24,"triangles in authored budget: "+kind+" "+str(faces.size()/3))
			expect(bounds.size.x>.4 and bounds.size.y>.24 and bounds.size.z>.4,"collapsed prop: "+kind)
			var radius:float=Cover.FOOTPRINTS.get(kind,1.)
			var max_horizontal:=0.
			for v:Vector3 in faces:
				max_horizontal=maxf(max_horizontal,Vector2(v.x,v.z).length())
			# Some tiny ground chips deliberately keep a small clipping radius
			# like grass; no large scenery may reach beyond its obstruction mask.
			if kind not in ["shingle","bank_gravel"]:expect(max_horizontal<=radius*1.06,"prop exceeds road/plot clearance: "+kind)
		if kind not in ["bank_gravel","log"]:
			expect(Art.mesh_for(kind,0).get_aabb()!=Art.mesh_for(kind,1).get_aabb(),"variants aren't identical: "+kind)

	for variant in 3:
		var atlas:=Landform.make("talus",variant,false)
		var detail:=Landform.make("talus",variant,true)
		var aabb:=atlas.get_aabb()
		var scene:=detail.get_aabb()
		expect(atlas.get_surface_count()==1 and detail.get_surface_count()==1,"fallen slabs must share one batch each")
		expect(detail.get_faces().size()<=512,"too many triangles in detail slabs")
		expect(scene.position.y<0. and scene.end.y>.4,"slab must be buried and have an exposed crown")
		expect(aabb.get_center().distance_to(scene.get_center())<.18,"atlas and detail must show the same rock")
		if variant>0:expect(atlas.get_aabb()!=Landform.make("talus",variant-1,false).get_aabb(),"fall debris shape repeated")

func coast_tile()->Vector2i:
	for r in range(50,150):
		for c in range(40,190):
			var tile:=Vector2i(c,r)
			var kind:=Coast.kind(Coast.local_at(tile,Vector2.ZERO),SEED)
			if kind==8:return tile
	return Vector2i.ZERO

func build(coastal:bool,fraction:=1.)->Node:
	var cover:=Cover.new()
	root.add_child(cover)
	var plain:Array=[]
	plain.resize(81);plain.fill(4.)
	var samples:=PackedVector4Array()
	for j in 17:
		for i in 17:
			var x:=(float(i)/16.-.5)*225.
			var z:=(float(j)/16.-.5)*195.
			var y:=x*.035+.34*sin(z*.029) if coastal else 2.85+1.6*smoothstep(29.,81.,absf(z))
			samples.append(Vector4(0.,0.,y,y))
	var river:Array=[]
	if not coastal:
		var ford:={"center":Vector2(0.,0.),"tangent":Vector2.RIGHT}
		river=[[Vector2(-110,0),Vector2(-20,0),6.,7.,ford],[Vector2(-20,0),Vector2(35,0),7.,7.,ford],[Vector2(35,0),Vector2(110,0),7.,9.,ford]]
	var tile:=coast_tile() if coastal else Vector2i(87,141)
	cover.setup(tile.x,tile.y,"grassland",plain,river,fraction,samples,[],SEED,coastal)
	cover.set_roads([[Vector2(-100,-48),Vector2(100,-48),2.]])
	cover.set_local_trails([[Vector2(-101,47),Vector2(102,47),1.2]])
	cover.set_areas([{"x":8.,"z":71.,"rx":6.,"rz":10.,"yaw":.5}])
	while cover.current<cover.jobs.size():cover._process(0.)
	return cover

func survey(cover:Node,names:Array)->Dictionary:
	var counts:Dictionary={}
	for j:Dictionary in cover.jobs:
		if j.name not in names:continue
		counts[j.name]=int(counts.get(j.name,0))+int(j.count)
		for i in j.points.size():
			var p:Vector2=j.points[i]
			var radius:float=j.radii[i]
			var tr:Transform3D=j.transforms[i]
			var y:=Ground.visual_rendered_height(cover.heights,cover.visual_heights,p.x,p.y)
			expect(not cover.blocked(p,radius),"prop in a road, ford, footpath, shore crossing, or plot: "+j.name)
			expect(is_finite(tr.origin.y) and absf(tr.origin.y-y)<.71,"unanchored prop: "+j.name)
			if j.name=="bank_gravel":expect(Landscape.near_water(p,cover.river_segments,1.4,10.) and not cover.land.ford_approach(p,radius),"gravel must touch a bank but stay outside ford lane")
			if j.name=="driftwood":expect(y>=.16 and y<=2.8,"wood drifted out of strandline")
	return counts

func transforms(cover:Node,names:Array)->Array:
	var result:Array=[]
	for j:Dictionary in cover.jobs:
		if j.name in names:result.append_array(j.transforms)
	return result

func dynamic_cover_test(cover:Node,names:Array)->void:
	var match_job:Dictionary={}
	for j:Dictionary in cover.jobs:
		if j.name in names and int(j.count)>0:
			match_job=j
			break
	expect(not match_job.is_empty(),"need a real placed prop to test live clearance")
	if match_job.is_empty():return
	var p:Vector2=match_job.points[0]
	var before:Transform3D=match_job.multi.get_instance_transform(0)
	cover.set_roads([[p-Vector2(30.,0),p+Vector2(30.,0),2.]])
	expect(cover.blocked(p,match_job.radii[0]),"new road must reserve the pose immediately")
	# Dummy rendering servers don't expose real transform buffers in headless.
	if DisplayServer.get_name()!="headless":
		expect(match_job.multi.get_instance_transform(0).basis.get_scale().is_zero_approx(),"multi instance not hidden under new route")
	cover.set_roads([])
	expect(not cover.blocked(p,match_job.radii[0]),"moving the road should reopen the prop footprint")
	if DisplayServer.get_name()!="headless":
		expect(before.is_equal_approx(match_job.multi.get_instance_transform(0)),"did not restore original stable transform")

func run()->void:
	mesh_tests()
	var coast:=build(true)
	var river:=build(false)
	var seaward:=["driftwood","shingle","shore_boulder","shore_shelf"]
	var inland:=["bank_gravel","ledge"]
	var a:=survey(coast,seaward)
	var b:=survey(river,inland)
	expect(int(a.get("driftwood",0))>=4,"coast lacks stranded driftwood")
	expect(int(a.get("shore_boulder",0))>=5,"coast lacks natural boulders")
	expect(int(b.get("bank_gravel",0))>=12,"riverbanks lack gravel patches")
	var coast_copy:=build(true)
	expect(transforms(coast,seaward)==transforms(coast_copy,seaward),"same seed produces different scenery after reload")
	var peripheral:=build(true,.12)
	var fringe:=survey(peripheral,seaward)
	expect(not fringe.has("driftwood"),"close-only debris exceeds peripheral batching budget")
	dynamic_cover_test(coast,["driftwood"])
	dynamic_cover_test(river,["bank_gravel"])
	print("SCENIC_TESTS ",checks," checks, ",failures," failures. Shore ",a," River ",b," Streamed ",fringe)
	quit(0 if failures==0 else 1)
