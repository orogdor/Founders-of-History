extends SceneTree
## Checks the production scatter / MultiMesh path, including real river and
## plot masks. No edits to game state are needed for the visuals.
const E=preload("res://scripts/woodland_ecology.gd")
const B=preload("res://scripts/detail_cover_batches.gd")
const F=preload("res://scripts/forest_scatter.gd")
const C=preload("res://scripts/detail_ground_cover.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Landscape=preload("res://scripts/detail_landscape.gd")
const Roads=preload("res://scripts/world_roads.gd")
const RouteMask=preload("res://scripts/woodland_road_mask.gd")
var errors:=0
var checks:=0
func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok: errors+=1;push_error(what)

func _initialize()->void:run.call_deferred()

func stand_tests()->void:
	var atlas:=Grid.center(90,136);var detail:=Vector2(90.*225.,136.*195.)
	var young:=0;var mature:=0;var contrast:=0.
	var min_d:=1.;var max_d:=0.
	for i in 60:
		var p:=Vector2((i%10-5)*17.,(i/10-3)*20.)
		var density:=F.canopy(detail.x+p.x,detail.y+p.y,12345)
		expect(absf(density-F.stand_at(atlas+p/Vector2(4.5,3.9),12345))<.00014,"Atlas/detail stand position differs")
		min_d=minf(min_d,density);max_d=maxf(max_d,density)
		contrast+=absf(F.canopy(detail.x+p.x+.05,detail.y+p.y,12345)-density)
		var age:=F.cohort_scale(density,float(i%13)/13.)
		young+=int(age<.65);mature+=int(age>1.)
	expect(max_d-min_d>.37 and contrast/60.<.003,"Clumps need broad, continuous variation")
	expect(young>0 and mature>0,"Expected edge saplings and mature canopies")
	var edge:=detail+Vector2(112.5,0.)
	expect(is_equal_approx(F.canopy(edge.x,edge.y,12345),F.canopy(detail.x+225.-112.5,detail.y,12345)),"Tile joins reset stand")

	var disks:=F.lip_glades({"at":Vector2(5,8),"yaw":0.0,"size":Vector3(6,9,5)})
	var landmarks=preload("res://scripts/landform_layout.gd")
	expect(landmarks.in_glade(Vector2(5,8),disks) and landmarks.in_glade(Vector2(2.2,8),disks),"Cascade lip/shoulder should remain readable")
	expect(not landmarks.in_glade(Vector2(5,0),disks) and not landmarks.in_glade(Vector2(5,18),disks),"No wide clearing behind/across the waterfall")

func road_tests()->void:
	var a:={"c":8,"r":8};var b:={"c":9,"r":8}
	var g:={"time":0.,"seed":0,"worldRoads":{},"roadRevision":0,"visionRevision":0,"explored":[{"8:8":true,"9:8":true}]}
	for i in 20:Roads.record_step(g,a,b,"caravan",0.)
	var roads:=RouteMask.new();var changed:=roads.refresh(g,false)
	var curve:Array=Roads.visual_network(g,g.explored[0],false)[0].points
	expect(not changed.is_empty() and roads.near(curve[5]) and not roads.near(curve[5]+Vector2(0,12)),"Atlas excludes the visible spline only")
	expect(roads.refresh(g,false).is_empty(),"Unchanged path can't rebuild more chunks")
	g.explored[0].erase("9:8");g.visionRevision+=1
	expect(not roads.refresh(g,false).is_empty() and not roads.near(curve[5]),"Unknown road must not leak via vegetation")

func geometry_tests()->void:
	for kind in ["fern","dry_tuft","bank_reed","leaf_litter"]:
		var mesh:=E.meadow_mesh(kind)
		expect(mesh==E.meadow_mesh(kind) and mesh.get_surface_count()==1,"Growing a patch must reuse one mesh: "+kind)
		expect(mesh.get_faces().size()<=(1600 if kind=="bank_reed" else 800) and mesh.get_aabb().size.y>0.02,"Empty or excessively detailed sub-meter plant: "+kind)
	expect(E.close_range("leaf_litter")<E.close_range("bank_reed") and E.close_range("ledge")==0.,"Distance should preserve landmark silhouettes")

func placement_tests()->void:
	var base:Array=[];base.resize(81);base.fill(4.)
	# One raised flat plateau from z=+22 northward, with scree at its foot.
	var relief:=PackedVector4Array()
	for j in 17:
		for i in 17:
			var y:=4.+18.*smoothstep(40.,61.,float(j)/16.*195.-97.5)
			relief.append(Vector4(0,0,y,0))
	var ford:={"center":Vector2(0.,0.),"tangent":Vector2.RIGHT}
	var river:Array=[[Vector2(-109,0),Vector2(-30,0),5.,5.,ford],[Vector2(-30,0),Vector2(35,0),5.,5.,ford],[Vector2(35,0),Vector2(110,0),5.,5.,ford]]
	var cover:=C.new();root.add_child(cover)
	cover.wetland_footprints=[{"position":Vector2(-48,-53),"size":Vector2(2.4,1.8),"yaw":.3}]
	var trees:Array=[]
	for i in 44:trees.append({"id":i,"x":(i%11)*15.-80.,"z":(i/11)*7.-41.,"kind":"tree","amount":22.})
	var before:=JSON.stringify(trees)
	cover.setup(90,136,"forest",base,river,1.,relief,trees,12345)
	cover.set_roads([[Vector2(44,-90),Vector2(44,91),2.]])
	cover.set_areas([{"x":-58.,"z":-20.,"rx":6.,"rz":9.,"yaw":.45}])
	cover.set_local_trails([[Vector2(-100,-28),Vector2(100,-28),1.2]])
	while cover.current<cover.jobs.size():cover._process(0.)
	expect(JSON.stringify(trees)==before,"Ecology must not create or consume resources in old saves")
	expect(not cover.land.bank_sites.is_empty() and not cover.land.scree_sites.is_empty(),"River, pond, plateau edge should yield real local anchors")
	expect(cover.land.ford_approach(Vector2(0,13)) and not cover.land.ford_approach(Vector2(44,13)),"Clear only the crossing corridor, not the whole riverbank")
	var counts:={};var grouped:=0;var woody:=0;var talus:=0;var chips:=0;var shore:=0;var pond:=0
	for job:Dictionary in cover.jobs:
		counts[job.name]=int(counts.get(job.name,0))+int(job.count)
		if job.batches!=null:
			grouped+=1
			expect(job.batches.groups.size()<=9 and job.batches.groups.size()>0,"Dense ground cover uses no more than nine draw clusters per type")
			for group:Dictionary in job.batches.groups.values():
				expect(group.node.visibility_range_end>0 and group.multi.visible_instance_count==group.transforms.size(),"Far cluster culling must be active with actual populated sizes")
		for i in job.points.size():
			var p:Vector2=job.points[i];var r:float=job.radii[i]
			expect(not cover.blocked(p,r),"Initial prop in reserved road, ford, pond or building: "+str(job.name))
			if job.name in ["fern","leaf_litter","stump","log"]:
				woody+=1;expect(cover.land.near_tree(p,12.),"Woodland species without a parent stand")
			if job.name=="stone":
				chips+=1;talus+=int(not E.separated(cover.land.scree_sites,p,10.05))
			if job.name=="bank_reed":
				shore+=int(Landscape.near_water(p,river,1.4,6.6));pond+=int(E.near_pool(p,cover.wetland_footprints,6.6))
				expect(Landscape.near_water(p,river,1.4,6.6) or E.near_pool(p,cover.wetland_footprints,6.6),"Wet reed escaped onto dry ground")
		if job.batches!=null and not job.points.is_empty():
			var p:Vector2=job.points[0];var cluster:Dictionary=job.batches.groups[job.batches.bins[0]];var slot:int=job.batches.indices[0]
			var old:Transform3D=cluster.transforms[slot];cover.show_instance(job,0,true)
			expect(cluster.transforms[slot].basis.get_scale().is_zero_approx(),"New plot didn't clear a quadrant")
			cover.show_instance(job,0,false);expect(cluster.transforms[slot].is_equal_approx(old),"Removed footprint didn't restore the clump")
	expect(grouped>=3 and woody>150 and shore>4 and pond>1,"Expected actual leaf/fern, river and pond vegetation: "+str(counts))
	expect(chips>0 and float(talus)/chips>.60,"Most pebbles should lie at the foot of the seeded slope")
	print("WOODLAND_FIELD ",counts," woodland=",woody," river/pool=",shore,"/",pond," scree=",talus,"/",chips," sector jobs=",grouped)
	cover.free()

func run()->void:
	stand_tests();road_tests();geometry_tests();placement_tests()
	print("WOODLAND_ECOLOGY_", "OK " if errors==0 else "FAIL ",checks," checks, ",errors," failures")
	quit(int(errors>0))
