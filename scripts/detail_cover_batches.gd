extends RefCounted
## Partition only very dense, short vegetation. The engine can reject far
## patches before drawing their mesh; there is no per-blade per-frame scan.
const Ecology = preload("res://scripts/woodland_ecology.gd")
var groups: Dictionary = {}
var indices := PackedInt32Array()
var bins: Array[Vector2i] = []
var mesh: Mesh
var owner:Node3D
var kind:String
var target:int
var label:String

func _init(parent:Node3D,species:String,geometry:Mesh,total:int,prefix:String)->void:
	owner=parent; kind=species; mesh=geometry; target=total; label=prefix

static func wants(kind:String,target:int)->bool:
	if kind.begins_with("flower_") or kind in ["bilberry","heather"]:return target>=60
	return target>=180 and kind in ["grass","tall","rush","bank_reed","dry_tuft","leaf_litter","fern"]

static func ranges(node:MultiMeshInstance3D,kind:String,cell_radius:float)->void:
	var reach:=Ecology.close_range(kind)
	if reach<=0.:return
	node.visibility_range_end=reach+cell_radius
	node.visibility_range_end_margin=8.
	# Hysteresis with opaque geometry works in Compatibility, including on phones.
	node.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED

func make_group(key:Vector2i)->Dictionary:
	var multi:=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.use_colors=true;multi.mesh=mesh
	multi.instance_count=mini(target,maxi(18,ceili(target/7.)))
	multi.visible_instance_count=0
	var node:=MultiMeshInstance3D.new();node.name="%s_%d_%d"%[label,key.x,key.y]
	node.multimesh=multi;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var center:Vector2=(Vector2(key)+Vector2(.5,.5))*Ecology.SECTOR_SIZE-Ecology.TILE_SIZE*.5
	node.position=Vector3(center.x,0,center.y)
	ranges(node,kind,Ecology.SECTOR_SIZE.length()*.5)
	owner.add_child(node)
	var group:={"multi":multi,"node":node,"transforms":[],"colors":PackedColorArray(),"min_y":INF,"max_y":-INF}
	groups[key]=group
	return group

func append(transform:Transform3D,color:Color)->void:
	var key:=Ecology.sector(Vector2(transform.origin.x,transform.origin.z))
	var g:Dictionary=groups[key] if groups.has(key) else make_group(key)
	var multi:MultiMesh=g.multi;var node:Node3D=g.node
	var offset:=transform;offset.origin-=node.position
	var index:int=g.transforms.size()
	if index>=multi.instance_count:
		multi.instance_count=mini(target,maxi(index+1,multi.instance_count*2))
		for i in index:
			multi.set_instance_transform(i,g.transforms[i]);multi.set_instance_color(i,g.colors[i])
	var y:=offset.origin.y
	if y<g.min_y or y>g.max_y:
		g.min_y=minf(g.min_y,y);g.max_y=maxf(g.max_y,y)
		multi.custom_aabb=AABB(Vector3(-Ecology.SECTOR_SIZE.x*.5-5.,g.min_y-2.,-Ecology.SECTOR_SIZE.y*.5-5.),Vector3(Ecology.SECTOR_SIZE.x+10.,g.max_y-g.min_y+8.,Ecology.SECTOR_SIZE.y+10.))
	g.transforms.append(offset); g.colors.append(color)
	multi.set_instance_transform(index,offset);multi.set_instance_color(index,color);multi.visible_instance_count=index+1
	bins.append(key);indices.append(index)

func set_instance(index:int,transform:Transform3D,hidden:bool)->void:
	var g:Dictionary=groups[bins[index]];var offset:=transform;var node:Node3D=g.node;offset.origin-=node.position
	if hidden:offset.basis=Basis().scaled(Vector3.ZERO)
	var slot:=indices[index];g.transforms[slot]=offset
	var multi:MultiMesh=g.multi;multi.set_instance_transform(slot,offset)
