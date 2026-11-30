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
	var veg=scene.world_vegetation
	var found:Dictionary={}
	var crossing:Array=[]
	var owners:Array=[]
	for index:int in scene.grid.size():
		var c:=index%Grid.COLS;var r:=floori(float(index)/Grid.COLS)
		var rows:Array=veg.layout.generate(scene,c,r)
		var tiles:Dictionary={}
		for row:Dictionary in rows:
			var tile:Variant=Grid.cell_at(row.at.x,row.at.y)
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
		for node:MultiMeshInstance3D in parent.get_children():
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
		var owner:Variant=Grid.cell_at(item.at.x,item.at.y)
		if owner in owners:check(count==1,"Duplicate or missing cross-tile piece")
	print("LANDFORMS ",found," cross-tile ridge ",owners," errors ",problems.size())
	scene.free();quit(0 if problems.is_empty() else 1)
