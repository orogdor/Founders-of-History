extends RefCounted
## Mineral places on the campaign map: the rocks of mine_ground.gd, drawn larger so that
## they can be read from above, and the works of a mine in the middle of its yard.
const Land:=preload("res://scripts/mine_ground.gd")
const Rock:=preload("res://scripts/rock_kit.gd")
const SCALE:=.04
## [distances, stones] against their true size: from above, a dense crown of large rock
## reads as a hill. A yard needs a little more room.
static func grow(place:Dictionary)->Vector2:return Vector2(2.5,3.5) if place.worked else Vector2(2.4,4.5)

## `kits` gathers the stones of all places with one mineral and one band of distance.
static func collect(kits:Dictionary,place:Dictionary,band:int,spot:Callable)->void:
	var key:=[band,place.good]
	if not kits.has(key):kits[key]=Rock.new()
	var turn:=Basis(Vector3.UP,place.yaw);var g:=grow(place);var unit:=SCALE/4.2*g.y
	for stone:Array in Land.rocks(place.good,int(place.size),int(place.variant),place.worked):
		var pose:Transform3D=stone[2]
		# Gravel cannot be seen from this height.
		if stone[0]=="stones" and pose.basis.get_scale().x<.50:continue
		var p:=turn*pose.origin
		var at:Vector3=spot.call(place.at+Vector2(p.x,p.z)*g.x/4.2)
		kits[key].add(stone[0],stone[1],Transform3D((turn*pose.basis).scaled(Vector3.ONE*unit),at+Vector3.UP*pose.origin.y*unit*.8),at.y,stone[3])

static func yard(place:Dictionary)->Vector2:
	return place.at+Vector2(sin(place.yaw),cos(place.yaw))*(Land.foot(place.good,int(place.size))+1.)*grow(place).x/4.2

static func install(root:Node3D,host:Node,kits:Dictionary)->void:
	for key:Array in kits:
		var node:=Node3D.new();node.name="MineralRocks";root.add_child(node)
		kits[key].install(node,key[1],"Rock",0.,0.,4.*SCALE/4.2)
		for part:Node3D in node.get_children():
			node.remove_child(part);root.add_child(part)
			part.set_meta("town_band",key[0]);part.set_meta("last_zoom",170.)
			host.world_vegetation.show_batch(part)
		node.queue_free()
