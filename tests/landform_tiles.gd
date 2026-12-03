extends SceneTree

const Grid=preload("res://scripts/campaign_grid.gd")
const Art=preload("res://scripts/world_nature_meshes.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
var problems:Array[String]=[]

func check(condition:bool,message:String) -> void:
	if not condition:problems.append(message);push_error(message)

func _initialize():run.call_deferred()

func run():
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.begin_world_generation(12345)
	while scene.generation_thread!=null:await process_frame
	var veg=scene.world_vegetation
	var found:Dictionary={}
	var crossing:Array=[]
	var owners:Array=[]
	for index:int in scene.grid.size():
		var c:=index%Grid.COLS;var r:=floori(float(index)/Grid.COLS)
		var rows:Array=veg.layout.generate(scene,c,r)
		var tiles:Dictionary={}
		for row:Dictionary in rows:
			var tile:Variant=row.get("shore_owner",Grid.cell_at(row.at.x,row.at.y))
			if tile==null or not scene.grid[tile.y*Grid.COLS+tile.x].land:continue
			if not veg.visible_parts(tile.x,tile.y).has(row):continue
			if not found.has(row.kind):found[row.kind]=tile
			if row.kind=="outcrop":tiles[tile]=true
		if tiles.size()>=2 and crossing.is_empty():crossing=rows;owners=tiles.keys()
		if found.size()==Art.KINDS.size() and not crossing.is_empty():break
	for kind:String in Art.KINDS:
		check(found.has(kind),"Missing "+kind)
		if not found.has(kind):continue
		var tile:Vector2i=found[kind]
		var parent:=Node3D.new()
		var rows:Array=veg.visible_parts(tile.x,tile.y)
		var batches:Dictionary={}
		for k:String in Art.KINDS:
			for v in 3:batches["%s/%d"%[k,v]]=[]
		veg.add_landscape(batches,tile.x,tile.y)
		veg.add_detail_landforms(parent,tile.x,tile.y,Terrain.tile_heights(scene.grid,tile.x,tile.y),scene.detail_visual_for(tile.x,tile.y))
		var tally:=0
		var counts:Dictionary={}
		for child in parent.get_children():
			var node:=child as MultiMeshInstance3D
			if node==null:continue
			var key:String=node.get_meta("landform_key")
			var first:int=counts.get(key,0)
			counts[key]=first+node.multimesh.instance_count
			check(counts[key]<=batches[key].size(),"Different view counts "+key)
			tally+=node.multimesh.instance_count
			if DisplayServer.get_name()!="headless":
				for i in node.multimesh.instance_count:
					var atlas:Vector3=batches[key][first+i].transform.origin
					var detail:=node.multimesh.get_instance_transform(i).origin
					var overview:Vector2=Vector2(atlas.x,atlas.z)/veg.SCALE+Vector2(Grid.WORLD_CENTER_X,Grid.WORLD_CENTER_Z)
					var close:=Grid.center(tile.x,tile.y)+Vector2(detail.x/4.5,detail.z/3.9)
					check(overview.distance_to(close)<0.004,"View positions differ for "+key)
		check(tally==rows.size(),"Lost or duplicated features")
		parent.free()
	check(owners.size()>=2,"No landform crosses a tile border")
	for item:Dictionary in crossing:
		var count:=0
		if item.kind!="outcrop":continue
		for tile:Vector2i in owners:
			if veg.layout.for_tile(scene,tile.x,tile.y).has(item):count+=1
		var owner:Variant=item.get("shore_owner",Grid.cell_at(item.at.x,item.at.y))
		if owner in owners:check(count==1,"Duplicate or missing cross-tile piece")
	check_ridge_seams(scene,veg,crossing)
	check_cliff_ground(scene,crossing)
	check_falling_water()
	check_arch_opening()
	check_gorge_banks(veg.layout)
	check_escarpments(scene)
	check_terrace_profile(scene)
	print("LANDFORMS ",found," cross-tile ridge ",owners," errors ",problems.size())
	scene.free();quit(0 if problems.is_empty() else 1)

func ridge_end(mesh:Mesh,z:float) -> Array[Vector3]:
	var edge:Array[Vector3]=[]
	for p:Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if is_equal_approx(p.z,z) and not edge.has(p):edge.append(p)
	edge.sort_custom(func(a,b):return a.y<b.y)
	return edge

func check_ridge_seams(scene:Node,veg:Node,rows:Array) -> void:
	var joined:=0
	var terrain=preload("res://scripts/world_terrain.gd")
	for a:Dictionary in rows:
		if a.kind!="outcrop":continue
		for b:Dictionary in rows:
			if b.kind!="outcrop" or not a.b.is_equal_approx(b.a):continue
			var h0:float=terrain.mesh_elevation(scene.world_base_mesh_samples,a.a.x,a.a.y)
			var h1:float=terrain.mesh_elevation(scene.world_base_mesh_samples,a.b.x,a.b.y)
			var h2:float=terrain.mesh_elevation(scene.world_base_mesh_samples,b.b.x,b.b.y)
			var left:Transform3D=veg.ridge_transform(a,Vector2.ONE*.04,.04,h0,h1)
			var right:Transform3D=veg.ridge_transform(b,Vector2.ONE*.04,.04,h1,h2)
			var row_a:=ridge_end(Art.make("outcrop",a.variant,false),1.0)
			var row_b:=ridge_end(Art.make("outcrop",b.variant,true),-1.0)
			check(row_a.size()==row_b.size() and row_a.size()>6,"Incomplete cliff cross section")
			var offset:Vector2=(a.at-b.at)*.04
			for i in mini(row_a.size(),row_b.size()):
				check((left*row_a[i]+Vector3(offset.x,0,offset.y)).distance_to(right*row_b[i])<0.0002,"Visible split at tile or LOD boundary")
			joined+=1
	check(joined>=3,"No contiguous ridge checked")

func check_falling_water() -> void:
	for detail in [false,true]:
		var mesh:=Art.make("cascade",1,detail)
		var water:=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var mid_width:=0.0
		var top:=-INF
		var foot:=INF
		for p in water:
			top=maxf(top,p.y);foot=minf(foot,p.y)
			if p.y>.32 and p.y<.76:mid_width=maxf(mid_width,absf(p.x-.026)*2.0)
		check(mid_width>0.1 and mid_width<.24 and top-foot>.90,"Waterfall lost its narrow vertical silhouette")
		check(mesh.get_surface_count()==2 and mesh.get_aabb().size.x>1.8,"Missing solid cliff shoulders")

func check_arch_opening() -> void:
	for detail in [false,true]:
		for v in 3:
			var faces:=Art.make("sea_arch",v,detail).get_faces()
			for z:float in [.26,1.10,1.73]:
				var hits:=0
				var start:=Vector3(-2,.17,z)
				var end:=Vector3(2,.17,z)
				for i in range(0,faces.size(),3):
					if Geometry3D.segment_intersects_triangle(start,end,faces[i],faces[i+1],faces[i+2])!=null:
						hits+=1
				check(hits==0 if z==1.10 else hits>=2,"Sea arch lost its opening or foot")

func check_gorge_banks(layout:RefCounted) -> void:
	var river:Array=[]
	for i in 13:river.append({"x":i*4.,"z":0.,"width":4.})
	var banks:Array=[]
	layout.add_gorge(banks,river,13)
	check(banks.size()==12,"River gorge lacks a bank")
	for item:Dictionary in banks:
		var toward_channel:=Vector2(item.at.x,0)-Vector2(item.at)
		check(toward_channel.dot(item.across)>4.,"Gorge faces away from the water")
		check(Vector2(item.across).cross(Vector2(item.b)-Vector2(item.a))>0.,"Gorge cap has inverted lighting")

func check_cliff_ground(scene:Node,rows:Array) -> void:
	var world=preload("res://scripts/world_terrain.gd")
	var checked:=0
	for span:Dictionary in rows:
		if span.kind!="outcrop" or minf(span.crest_a,span.crest_b)<4.:continue
		var point:Vector2=span.at-span.across*span.size.x*.85
		var tile:Variant=Grid.cell_at(point.x,point.y)
		if tile==null:continue
		var local:Vector2=(point-Grid.center(tile.x,tile.y))*Vector2(4.5,3.9)
		var heights:=Terrain.tile_heights(scene.grid,tile.x,tile.y)
		var base:=Terrain.visual_rendered_height(heights,scene.detail_visual_for(tile.x,tile.y,true),local.x,local.y)
		var top:=Terrain.visual_rendered_height(heights,scene.detail_visual_for(tile.x,tile.y),local.x,local.y)
		var crest:=float(span.crest_a+span.crest_b)*.5
		check(top-base>=crest*3.8*.84,"Detail ground falls below the landward cliff rim")
		var atlas:float=world.mesh_elevation(scene.world_mesh_samples,point.x,point.y)
		var old:float=world.mesh_elevation(scene.world_base_mesh_samples,point.x,point.y)
		check(atlas-old>=crest*.04*.65,"Atlas ground falls below the landward cliff rim")
		checked+=1
	check(checked>0,"No exposed cliff rim sampled")
	var border_checks:=0
	var seen:Dictionary={}
	for span:Dictionary in rows:
		if span.kind!="outcrop":continue
		var owner:Variant=span.get("shore_owner",Grid.cell_at(span.at.x,span.at.y))
		if owner==null or seen.has(owner):continue
		seen[owner]=true
		for side in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
			var next:Vector2i=owner+side
			if next.x<0 or next.y<0 or next.x>=Grid.COLS or next.y>=Grid.ROWS:continue
			var ground:PackedVector4Array=scene.detail_visual_for(owner.x,owner.y)
			var bed:PackedVector4Array=scene.detail_visual_for(owner.x,owner.y,true)
			var other:PackedVector4Array=scene.detail_visual_for(next.x,next.y)
			var other_bed:PackedVector4Array=scene.detail_visual_for(next.x,next.y,true)
			for k in 17:
				var pos:=Vector2i(16 if side.x>0 else 0,k) if side.x!=0 else Vector2i(k,16 if side.y>0 else 0)
				var opp:Vector2i=pos-side*16
				var idx:=pos.y*17+pos.x
				var j:=opp.y*17+opp.x
				var raised:=ground[idx].z-bed[idx].z
				if raised<1.:continue
				check(absf(raised-(other[j].z-other_bed[j].z))<.001,"Shelf height changes at tile border")
				border_checks+=1
	check(border_checks>0,"No raised terrain tested across a tile border")

func check_escarpments(scene:Node) -> void:
	var belts=scene.cliff_ground.belts
	var tiles_by_belt:Dictionary={}
	for owner:Vector2i in belts.by_tile:
		for span:Dictionary in belts.by_tile[owner]:
			check(Grid.cell_at(span.at.x,span.at.y)==owner,"Wrong cliff tile owner")
			for point:Vector2 in [span.a,span.at,span.b]:
				check(belts.clearance(point)>span.size.x,"Rock extends into a river channel")
			if not span.has("belt"):continue
			if not tiles_by_belt.has(span.belt):tiles_by_belt[span.belt]={}
			tiles_by_belt[span.belt][owner]=true
	var longest:=0
	for tiles:Dictionary in tiles_by_belt.values():longest=maxi(longest,tiles.size())
	check(longest>=6,"No regional escarpment longer than five tiles")
	check(not belts.crossings.is_empty(),"No river cuts a regional escarpment")
	for hit:Dictionary in belts.crossings.values():
		check(belts.clearance(hit.at)<0.0,"Gorge placed outside the channel")
		check(scene.cliff_ground.terrace_sample(hit.at)==Vector3.ZERO,"Terrace crosses the riverbed")
		check(is_zero_approx(scene.cliff_ground.lift(hit.at)),"Raised terrain blocks the river")
	print("ESCARPMENTS ",tiles_by_belt.size()," longest (tiles) ",longest," river cuts ",belts.crossings.size())


func check_terrace_profile(scene:Node) -> void:
	var shelf:=preload("res://scripts/cliff_ground.gd").new()
	shelf.index_span(Vector2(0,-25),Vector2(0,25),Vector2.RIGHT,4.6,8.,8.,true)
	# On a downhill plane h=-x the two benches must meet a single downward face.
	var previous:=INF
	for x in range(-46,47):
		var point:=Vector2(x,0.)
		var sample:=shelf.terrace_sample(point)
		var height:=-point.x-sample.x
		check(height<=previous+.001,"A second slope created a freestanding ridge")
		previous=height
		if x in [-16,-5,5,16]:
			check(absf(absf(height)-20.7)<.001,"Ground fails to reach the lip or the toe")
		if absi(x)>21:check(sample==Vector3.ZERO,"Terrace changes distant terrain")
		check(is_zero_approx(shelf.lift(point)),"A separate bump remains under the terrace")
	var tile:=Vector2i(104,85)
	var wall:Dictionary={}
	for row:Dictionary in scene.world_vegetation.layout.for_tile(scene,tile.x,tile.y):
		if row.kind=="outcrop" and row.setting=="terrace" and (wall.is_empty() or row.crest_a>wall.crest_a):
			wall=row
	check(not wall.is_empty(),"Regression tile lacks its inland escarpment")
	if wall.is_empty():return
	var section:Array[Vector2]=[]
	for offset in [-12,-6,6,12]:
		var at:Vector2=wall.at+wall.across*offset
		var cell:Vector2i=Grid.cell_at(at.x,at.y)
		var local:Vector2=(at-Grid.center(cell.x,cell.y))*Vector2(4.5,3.9)
		var ground:PackedVector4Array=scene.detail_visual_for(cell.x,cell.y)
		var close:=Terrain.visual_rendered_height([],ground,local.x,local.y)
		var overview:=preload("res://scripts/world_terrain.gd").mesh_elevation(scene.world_mesh_samples,at.x,at.y)
		section.append(Vector2(close,overview))
	for view in 2:
		var drop:=section[1][view]-section[2][view]
		check(drop>0.1,"The cliff must connect higher ground to lower ground in both views")
		check(absf(section[0][view]-section[1][view])<drop*.1,"The upper terrace falls away behind the rim")
		check(absf(section[2][view]-section[3][view])<drop*.1,"The cliff toe does not meet the lower terrace")
	for row:Dictionary in scene.world_vegetation.visible_parts(tile.x,tile.y):
		check(row.kind!="outcrop" or row.setting!="terrace","Freestanding terrace mesh on tile 105,86")
