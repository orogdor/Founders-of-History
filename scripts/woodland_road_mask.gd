extends RefCounted
## Campaign-map vegetation follows the actual visible road splines. Store them
## per tile and only invalidate chunks intersecting a road that changed.
const Grid=preload("res://scripts/campaign_grid.gd")
const Roads=preload("res://scripts/world_roads.gd")
var stamp := Vector3i(-1,-1,-1)
var tiles:Dictionary={}

func refresh(state:Dictionary,all_visible:bool)->Array[Vector2i]:
	var next:=Vector3i(int(state.get("roadRevision",0)),int(state.get("visionRevision",0)),int(all_visible))
	var changed:Array[Vector2i]=[]
	if next==stamp:return changed
	stamp=next
	var previous:=tiles;tiles={}
	if not state.get("worldRoads",{}).is_empty():
		for edge:Dictionary in Roads.visual_network(state,state.explored[0],all_visible):
			var radius:float=1.5+float([0.,.78,.90,1.05,1.575][int(edge.level)])
			for i in range(1,edge.points.size()):
				var a:Vector2=edge.points[i-1];var b:Vector2=edge.points[i]
				var low:Vector2=a.min(b)-Vector2.ONE*radius;var high:Vector2=a.max(b)+Vector2.ONE*radius
				var start:Vector2i=tile_for(low);var finish:Vector2i=tile_for(high)
				for z in range(start.y,finish.y+1):
					for x in range(start.x,finish.x+1):
						var key:=Vector2i(x,z)
						if not tiles.has(key):tiles[key]=[]
						tiles[key].append([a,b,radius*radius])
	for key:Vector2i in previous:
		if not tiles.has(key) or previous[key]!=tiles[key]:changed.append(key)
	for key:Vector2i in tiles:
		if not previous.has(key):changed.append(key)
	return changed

static func tile_for(p:Vector2)->Vector2i:
	return Vector2i(((p-Vector2(Grid.ORIGIN_X,Grid.ORIGIN_Z))/float(Grid.TILE)).floor())

func near(p:Vector2)->bool:
	if tiles.is_empty():return false
	for segment:Array in tiles.get(tile_for(p),[]):
		var a:Vector2=segment[0];var line:Vector2=segment[1]-a
		var t:=clampf((p-a).dot(line)/maxf(.0001,line.length_squared()),0.,1.)
		if p.distance_squared_to(a+line*t)<segment[2]:return true
	return false
