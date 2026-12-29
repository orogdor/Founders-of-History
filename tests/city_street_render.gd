extends SceneTree
const Trails=preload("res://scripts/detail_trails.gd")
const Cover=preload("res://scripts/detail_ground_cover.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Streets=preload("res://scripts/town_streets.gd")
const Materials=preload("res://scripts/detail_period_path_materials.gd")
const Paving=preload("res://scripts/detail_street_paving.gd")
var checks:=0
var failures:=0
class View extends Node3D:
	var ground_cover:Node
	func display_height(_x:float,_z:float)->float:return 3.
class Host extends Node:
	var detail_root:Node
	var detail_inspection:=true
	var player:=Vector2i.ZERO
	var city_created:=true
	var settler_mode:=false
	var city_nav:LocalNavigation
	var local_nav:LocalNavigation
	var city_runtimes:Dictionary={}
	var game:Dictionary={}
	var elapsed:=0.
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(message)
func test_taper()->void:
	var path:=SurfaceTool.new()
	path.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slope:=func(x:float,_z:float)->float:return x*.17
	Materials.ribbon(path,Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN*.6,slope,Vector2.ZERO,.02,.18,0.,true,true)
	var arrays:=path.commit_to_arrays()
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var middle:=0
	var ends:=0
	for i in points.size():
		var p:=points[i]
		var terminal:=is_zero_approx(p.x) or is_equal_approx(p.x,1.)
		check(absf(p.y-(p.x*.17+.02))<.001,"Taper must follow the slope")
		if terminal:
			ends+=1
			check(colors[i].r==0.,"Square exposed end")
		else:
			middle+=1
			check(colors[i].r==1. and colors[i].a==1.,"One-cell path vanished or lost wear")
	check(ends>0 and middle>0,"Missing tip or centre geometry")

func _initialize()->void:run.call_deferred()
func site(x:float,z:float,type:="house")->Dictionary:return {"type":type,"x":x,"z":z,"hp":300.,"ready":true}
func test_trail_reuse()->void:
	var host:=Host.new()
	var view:=View.new()
	var cover:=Cover.new()
	host.add_child(view)
	view.ground_cover=cover
	view.add_child(cover)
	host.detail_root=view
	host.detail_inspection=false
	host.elapsed=1000.
	host.game={"ages":[0],"cities":[{"team":0,"c":0,"r":0}]}
	var nav:=Nav.new(-10,-10,21,21,func(_x,_z):return true)
	nav.bind_world({})
	host.city_nav=nav
	var trails:=Trails.new()
	trails.host=host
	view.add_child(trails)
	for x in 4:
		var key:=str(nav.index(x,0))
		nav.heat[key]=5. if x==3 else 14.+x
		nav.heat_last[key]=0. if x==3 else 1000.
	nav.heat[str(nav.index(5,0))]=2. # Undated legacy cell.
	var saved:=nav.trail_world.duplicate(true)
	trails._process(.01)
	check(trails.last_layout.count(2)==3 and trails.last_layout.count(1)==0,"Saved time must already hide abandoned paths on the first frame")
	check(nav.trail_time==0. and nav.trail_world==saved,"Reading a paused view must not change the simulation")
	var mesh:=trails.get_child(0)
	var stamp:=cover.trail_layout_stamp
	nav.heat[str(nav.index(0,0))]=20.
	nav.trail_world.trailChanges=1.
	trails._process(2.)
	check(not mesh.is_queued_for_deletion() and cover.trail_layout_stamp==stamp,"Reordered traffic with identical ranks must reuse roads and vegetation")
	nav.heat[str(nav.index(2,0))]=30.
	nav.trail_world.trailChanges=2.
	trails._process(2.)
	check(mesh.is_queued_for_deletion() and trails.last_layout[nav.index(2,0)]==3,"Widening a trail invalidates the mesh")
	host.elapsed+=11.
	trails._process(11.)
	check(trails.last_layout[nav.index(2,0)]==2,"A quiet street still decays with simulation time")
	nav.mask[nav.index(1,0)]=0
	nav.revision+=1
	trails._process(2.)
	check(trails.last_layout[nav.index(1,0)]==0,"A changed navigation mask removes a blocked path immediately")
	host.game.ages[0]=1
	mesh=trails.get_child(-1)
	trails._process(2.)
	check(mesh.is_queued_for_deletion(),"New period replaces the road material even at the same rank")
	# A busy tile can replace a pending draw, or leave the neighbourhood
	# entirely, before the worker hands its meshes back to the main thread.
	var layout:=trails.last_layout.duplicate()
	layout[nav.index(0,0)]=4
	var view_id:=view.get_instance_id()
	var target_id:=trails.get_instance_id()
	trails.drawing=42
	trails.unchanged(41)
	var stale:=trails.compose(nav,1,layout)
	var paving:Node=stale.paved
	check(is_instance_valid(paving),"Stale request has a new paving surface")
	Trails.deliver(target_id,stale,41,view_id,nav,nav.revision,1,0,layout)
	check(trails.drawing==42 and not is_instance_valid(paving) and not is_instance_valid(stale.stage),"Superseded paving must be freed without cancelling the new request")
	var detached:=trails.compose(nav,1,layout)
	paving=detached.paved
	host.free()
	Trails.deliver(target_id,detached,42,view_id,nav,nav.revision,1,0,layout)
	check(not is_instance_valid(paving) and not is_instance_valid(detached.stage),"An unloaded tile must release every unpublished road mesh")

	var crowded:=Nav.new(0,0,65,65,func(_x,_z):return true)
	for i in range(Trails.MAX_SPOTS,-1,-1):crowded.heat[str(i)]=10.
	var ranks:=Trails.visible_ranks(crowded,0.)
	check(ranks.count(1)==Trails.MAX_SPOTS and ranks[Trails.MAX_SPOTS]==0,"Equal-strength overflow uses a stable cell order")
	crowded.heat[str(Trails.MAX_SPOTS)]=11.
	ranks=Trails.visible_ranks(crowded,0.)
	check(ranks[Trails.MAX_SPOTS]==1 and ranks[Trails.MAX_SPOTS-1]==0,"A busier path stays visible above the cap")

func run()->void:
	test_trail_reuse()
	var small:Array=[site(0,0,"hall"),site(-18,-16),site(0,-18),site(18,-16),site(-18,10),site(18,10),site(0,28,"well")]
	var sparse:=Streets.connections(small)
	check(sparse.size()==small.size()-1,"A seven-building hamlet has one connected street tree without triangles")
	var reached:Dictionary={0:true}
	for i in small.size():
		for link:Dictionary in sparse:
			if reached.has(link.fromIndex):reached[link.toIndex]=true
			if reached.has(link.toIndex):reached[link.fromIndex]=true
	check(reached.size()==small.size(),"Sparse streets still connect every inhabited building")
	var points:=[]
	for building:Dictionary in small:var door:=Nav.door(building);points.append(Vector2(door.x,door.z))
	var crossing:=false
	for link:Dictionary in sparse:
		if Streets.crosses_link(sparse,points,int(link.fromIndex),int(link.toIndex)):crossing=true
	check(not crossing,"Initial street tree has no crossing diagonal connections")
	small.append(site(0,-36))
	var extended:=Streets.connections(small,sparse)
	var kept:=0
	for before:Dictionary in sparse:
		if extended.any(func(after):return before.from==after.from and before.to==after.to):kept+=1
	check(kept==sparse.size() and extended.size()==sparse.size()+1,"One new house adds one branch and preserves the existing street corridors")
	var block:=[]
	for z in 4:
		for x in 4:block.append(site(x*18.,z*18.))
	var grid_links:=Streets.connections(block)
	check(grid_links.size()<=block.size() and grid_links.all(func(link):return Streets.distance(Nav.door(link.from),Nav.door(link.to))<=22.),"A larger block has only short neighbours and at most one useful local loop")
	var corridor:=Nav.new(-50,-40,101,81,func(_x,_z):return true);corridor.bind_world({})
	for x in range(-32,33):corridor.heat[str(corridor.index(x,8))]=80.;corridor.heat_last[str(corridor.index(x,8))]=0.
	var trip:Dictionary={"from":site(-30,-6),"to":site(30,-6)}
	Streets.traveled(corridor,trip,1.)
	check(trip.route.filter(func(point):return int(point.z)==8).size()>=20,"Automatic traffic reuses an existing nearby lane instead of cutting another parallel path")
	check(Materials.local_surface_for(0,4)=="period_cutClay","Stone Age main lanes use compacted clay")
	check(Materials.local_surface_for(1,4)=="period_aegeanGravel","Bronze Age main streets use gravel")
	check(Materials.local_surface_for(2,4)=="period_romanBasalt","The most used Roman street is paved")
	check(Materials.local_surface_for(3,4)=="period_pavingSetts","The medieval main street uses setts")
	check(Materials.local_surface_for(6,4)=="period_asphalt","Modern main streets use asphalt")
	check(bool(Materials.finish(2,2,0,true).get_shader_parameter("dirt_track")),"Local side paths stay earthen")
	check(not bool(Materials.finish(2,4,0,true).get_shader_parameter("dirt_track")),"Heavy Roman traffic renders stone in detail view")
	check(not bool(Materials.finish(1,4,0).get_shader_parameter("dirt_track")),"Constructed world roads retain their deliberate historical surfacing")
	var nav:=Nav.new(-70,-70,141,141,func(_x,_z):return true)
	nav.bind_world({})
	var buildings:=Discoveries.village_layout({"id":"village-3","kind":"village"})
	nav.rebuild(buildings,[])
	var links:=Trails.seed_village_tracks(nav,buildings)
	check(not links.is_empty() and not nav.heat.is_empty(),"An inhabited landmark receives established footways between actual buildings")
	var visible:=0;var solid:=0
	for key in nav.heat:
		if nav.road_strength(int(key))>=4.:visible+=1
		if nav.mask[int(key)]==0:solid+=1
	check(visible>=50,"A village has continuous visible dirt tracks rather than empty grass")
	check(solid==0,"Established village tracks never cross solid building footprints")
	var cover:=Cover.new()
	cover.set_roads([[Vector2(20,-10),Vector2(20,10),1.]])
	cover.set_local_trails([[Vector2(-20,0),Vector2(10,0),.75]])
	check(cover.blocked(Vector2.ZERO) and cover.blocked(Vector2(20,0)),"World roads and local footways both clear grass")
	check(not cover.blocked(Vector2(0,4)),"Local footways do not clear adjacent lawns")
	check(cover.blocked(Vector2(0,1.3),.7),"Large ground-cover objects respect the footway's full clearance")
	cover.set_roads([])
	check(cover.blocked(Vector2.ZERO) and not cover.blocked(Vector2(20,0)),"World-road refresh preserves independent local footway clearance")
	cover.set_local_trails([])
	check(not cover.blocked(Vector2.ZERO),"Abandoned local tracks can restore ground cover")
	var view:=View.new();view.ground_cover=cover;view.add_child(cover)
	var host:=Host.new();host.detail_root=view;host.add_child(view)
	var district:Dictionary={"id":7,"districtOf":7,"c":3,"r":2,"team":1}
	host.game={"ages":[0,2],"cities":[{"id":7,"team":1,"c":2,"r":2,"districts":{"3:2":district}}]}
	host.city_runtimes={"7":{"nav":nav},"7:3:2":{"nav":nav}}
	var trails:=Trails.new();trails.host=host;trails.center=Vector2i(3,2);view.add_child(trails)
	check(trails.find_nav()==nav and trails.local_age()==2,"Inspected districts resolve their own runtime and era")
	trails.center=Vector2i(2,2)
	trails._process(.01)
	check(trails.get_child_count()==0,"A rival town nobody sees shows no streets without houses")
	host.game.settlers=[{"team":0,"c":2,"r":3}]
	trails._process(.01)
	check(trails.get_child_count()>0 and trails.last_change>=0,"Saved streets render on the first frame even while inspecting a paused city")
	check(not cover.local_trail_index.is_empty(),"Rendered local streets immediately clear grass through the spatial index")
	var paved_spots: Array=[]
	var paved_links: Array=[]
	var junction_nav:=Nav.new(-50,-45,101,91,func(_x,_z):return true)
	# Check the complete mesher, since a junction fan can otherwise
	# silently put an opaque disc underneath a fading end.
	var short_track:=PackedByteArray()
	short_track.resize(junction_nav.width*junction_nav.height)
	for x in 3:short_track[junction_nav.index(x,0)]=2
	trails.rebuild(junction_nav,1,short_track)
	var track:MeshInstance3D=trails.get_child(-1)
	var track_data:=track.mesh.surface_get_arrays(0)
	var track_points:PackedVector3Array=track_data[Mesh.ARRAY_VERTEX]
	var track_colors:PackedColorArray=track_data[Mesh.ARRAY_COLOR]
	check(track_points.size()>=4,"Short path missing")
	for i in track_points.size():
		var px:=track_points[i].x
		check(px>=0. and px<=2.,"Patch extends past the trail end")
		if is_zero_approx(px) or is_equal_approx(px,2.):check(track_colors[i].r<.01,"Opaque cap at trail end")
		check(track_colors[i].g>.99,"A single lane does not have overlapping tracks")
	var square:={}
	for z in 3:
		for x in 3:
			var index:=junction_nav.index(x,z)
			if x<2:trails.add_link(square,index,Vector2i.RIGHT,{"rank":2})
			if z<2:trails.add_link(square,index,Vector2i.DOWN,{"rank":2})
	var weights:=Trails.overlapping_tracks(square,junction_nav.width)
	check(weights.size()==9,"Shared grass on a well-trodden yard")
	check(weights[junction_nav.index(0,0)]<weights[junction_nav.index(1,0)] and weights[junction_nav.index(1,0)]<weights[junction_nav.index(1,1)],"Wear increases towards the common centre")
	square[junction_nav.index(0,0)][Vector2i.RIGHT].rank=4
	check(not Trails.overlapping_tracks(square,junction_nav.width).has(junction_nav.index(0,0)),"A paved lane is not an overlapping dirt track")
	for direction: Vector2i in [Vector2i.UP,Vector2i.RIGHT,Vector2i.ONE,Vector2i.LEFT]:
		for i in 7:
			var p:=direction*i
			junction_nav.heat[str(junction_nav.index(p.x,p.y))]=90.0
			paved_spots.append({"rank":4,"pos":{"x":p.x,"z":p.y}})
			if i>0:paved_links.append({"rank":4,"a":Vector2(p-direction),"b":Vector2(p)})
	var mask:=Paving.coverage(paved_spots,paved_links)
	var center_pixel:=Vector2i(((Vector2.ZERO-Vector2(mask.position))*Paving.SAMPLES_PER_METRE).floor())
	var straight_pixel:=center_pixel+Vector2i(Paving.SAMPLES_PER_METRE*3,0)
	var diagonal_pixel:=center_pixel+Vector2i.ONE*Paving.SAMPLES_PER_METRE*4
	var grass_pixel:=center_pixel+Vector2i(-4,4)*Paving.SAMPLES_PER_METRE
	check(mask.image.get_pixelv(center_pixel).a==1.0 and mask.image.get_pixelv(straight_pixel).a==1.0 and mask.image.get_pixelv(diagonal_pixel).a==1.0,"Four-way paving has one continuous interior including the diagonal branch")
	check(mask.image.get_pixelv(grass_pixel).a==0.0,"The junction leaves grass outside the joined footprint")
	var original:PackedByteArray=mask.image.get_data()
	var blended:=Paving.softened_mask(mask.image)
	var shaded:=0
	for y in blended.get_height():
		for x in blended.get_width():
			var opacity:=blended.get_pixel(x,y).a
			if opacity>0. and opacity<1.:shaded+=1
	check(shaded>0,"Paved boundary has no gradual transition")
	check(blended.get_pixelv(center_pixel*Paving.SOFT_PER_METRE/Paving.SAMPLES_PER_METRE).a>.98 and blended.get_pixelv(grass_pixel*Paving.SOFT_PER_METRE/Paving.SAMPLES_PER_METRE).a<.02,"Street shoulders spill into intersections or vacant lots")
	check(mask.image.get_data()==original,"Rendering must not soften the logical street footprint")
	for age in [0,1]:
		trails.rebuild(junction_nav,age)
		var early:=trails.paved_surface
		check(is_instance_valid(early),"Missing continuous clay or gravel street")
		if not early:continue
		var distance:PackedVector2Array=early.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
		var min_dist:=1.
		var max_dist:=0.
		for uv in distance:
			min_dist=minf(min_dist,uv.x)
			max_dist=maxf(max_dist,uv.x)
		check(min_dist<.05 and max_dist>.95,"Early paving lost its trodden centre or cart tracks")
		check(early.material_override.get_shader_parameter("traffic_wear").y>0. if age==1 else early.material_override.get_shader_parameter("traffic_wear").y==0.,"Wrong age for cart wheels")
		var base:Texture2D=Materials.finish(age,4,Materials.variant_at(trails.center),true).get_shader_parameter("albedo_map")
		check(early.material_override.get_shader_parameter("albedo_map")==base,"Paving replaced the historical surface")
	var fan:=SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	trails.draw_disc(fan,Vector2.ZERO,1.,func(x,z):return .21*x+.14*z,Vector2.ZERO)
	var verts:PackedVector3Array=fan.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	for v in verts:check(absf(v.y-(.21*v.x+.14*v.z+.018))<.001,"Bend lost contact with the slope")
	trails.rebuild(junction_nav,2)
	var paved: Node=trails.paved_surface
	check(is_instance_valid(paved) and paved.name=="ContinuousStreetPaving","Roman paving is drawn with one terrain-conforming surface")
	trails.rebuild(junction_nav,2)
	check(trails.paved_surface==paved,"Unchanged paving reuses its mesh and coverage")
	var town:Dictionary={"id":1,"team":0,"economy":{"buildings":buildings,"realms":[{"pop":10.}]}}
	var traffic_nav:=Nav.new(-70,-70,141,141,func(_x,_z):return true);traffic_nav.bind_world({});traffic_nav.rebuild(buildings,[])
	var runtime:Dictionary={"nav":traffic_nav}
	for seconds in range(7,3601,7):Streets.tick(town,7.,func(_city):return runtime,float(seconds))
	var developed:=0
	for key in traffic_nav.heat:
		if traffic_nav.road_strength(int(key))>=4.:developed+=1
	check(developed>=50,"Ten-person towns develop worn roads in an hour despite traffic sampling and decay")
	host.free()
	test_taper()
	print("CITY_STREET_RENDER ",checks," checks, ",failures," failures");quit(1 if failures else 0)
