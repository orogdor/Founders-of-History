extends RefCounted

const Aside=preload("res://scripts/aside.gd")
const Kit=preload("res://scripts/iron_age_mesh.gd")
const Fixtures=preload("res://scripts/iron_age_fixtures.gd")
const Props=preload("res://scripts/bronze_worksite_visuals.gd")
const Farming=preload("res://scripts/farming.gd")
static var models: Dictionary={}

static func model(id: String, variant: int) -> Array:
	var key := id+str(posmod(variant,3))
	if models.has(key): return models[key]
	var kit:=Kit.new()
	kit.variation=posmod(variant,3)
	match id:
		"homes":
			Fixtures.orchard_tree(kit)
			kit.planted_bed(true)
			for x: float in [-0.57,0.57]:
				kit.beam(Vector3(x,-0.10,0.85),Vector3(x,0.39,0.85),0.095)
			kit.block(Vector3(0,0.43,0.85),Vector3(1.60,0.13,0.35),"wood")
		"market":
			kit.shade(false)
			kit.cover=false
			for pos: Vector2 in [Vector2(-0.46,0.10),Vector2(0.23,0.25),Vector2(0.66,-0.26)]:
				kit.vessel(Vector3(pos.x,0.0,pos.y),[Vector2(0.13,0.0),Vector2(0.24,0.23),Vector2(0.22,0.48),Vector2(0.12,0.58),Vector2(0.14,0.64),Vector2(0.10,0.64),Vector2(0.10,0.53)],"earth",0,12)
		"craft":
			kit.trestle()
			for i in 3:
				var z:=0.62+0.19*float(i%2)
				var y:=0.09+0.15*float(i/2)
				kit.beam(Vector3(-0.75,y,z),Vector3(0.87,y,z+0.025),0.095,"wood",0.085)
	models[key]=kit.meshes()
	return models[key]

static func draw(parent: Node3D,view: Node3D,nav: LocalNavigation,roads: Dictionary,paths: Array,fields: Array,variant: int) -> Array[Vector2]:
	var occupied: Array[Vector2]=[]
	if view.neighbourhoods.is_empty():return occupied
	var trees: Dictionary={}
	for transforms: Array in view.tree_transforms.values():
		Aside.breathe()
		for pose: Transform3D in transforms:
			if pose.basis.y.is_zero_approx():continue
			var p:=Vector2(pose.origin.x,pose.origin.z)
			var bucket:=Vector2i((p/8.0).floor())
			if not trees.has(bucket):trees[bucket]=[]
			trees[bucket].append(p)
	for group: Dictionary in view.neighbourhoods:
		var id: String=group.id
		var site: Dictionary=group.anchor
		var door:=LocalNavigation.door(site)
		var start:=Vector2(door.x,door.z)
		for frontage: Dictionary in view.street_frontages:
			if frontage.kind==site.type and start.distance_squared_to(frontage.public_entry)<0.01:
				start=frontage.point
				break
		var face:=Vector2(site.x,site.z).direction_to(start)
		if face.is_zero_approx(): face=Vector2.DOWN
		var candidates: Array[Vector2]=[]
		for entrance: Vector2 in [start,Vector2(door.x,door.z)]:
			var outward:=Vector2(site.x,site.z).direction_to(entrance)
			if outward.is_zero_approx():outward=face
			for forward: float in [2.2,4.7,7.4]:
				for side: float in [-3.2,3.2,-5.8,5.8]:
					candidates.append(entrance+outward*forward+outward.orthogonal()*side)
		# A front door can face a field or a forest. Look around both flanks
		# before giving up a neighbourhood's meeting place.
		var center:=Vector2(site.x,site.z)
		for radius: float in [8.0,11.0,14.0,17.0]:
			for i in 16:
				candidates.append(center+face.rotated(TAU*i/16.0)*radius)
		for at in candidates:
			Aside.breathe()
			if under_trees(at,trees) or not usable(at,view,nav,roads,paths,fields,occupied):continue
			var root:=Node3D.new()
			root.name="Neighbourhood_"+id
			root.position=Vector3(at.x,view.display_height(at.x,at.y),at.y)
			root.rotation.y=atan2(face.x,face.y)
			parent.add_child(root,true)
			Props.install(root,model(id,variant),Vector3.ZERO,"StreetFurniture")
			occupied.append(at)
			break
	return occupied

static func under_trees(at: Vector2,trees: Dictionary) -> bool:
	var cell:=Vector2i((at/8.0).floor())
	for dz in range(-1,2):
		for dx in range(-1,2):
			for tree: Vector2 in trees.get(cell+Vector2i(dx,dz),[]):
				if tree.distance_squared_to(at)<16.0:return true
	return false

static func usable(at: Vector2,view: Node3D,nav: LocalNavigation,roads: Dictionary,paths: Array,fields: Array,occupied: Array[Vector2]) -> bool:
	for other in occupied:
		if other.distance_squared_to(at)<12.0: return false
	for path: Array in paths:
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at,path[0],path[1]))<1.5+float(path[2]):return false
	var height: float=view.display_height(at.x,at.y)
	for dz in range(-2,3):
		Aside.breathe()
		for dx in range(-2,3):
			var p:=at+Vector2(dx,dz)
			if not nav.is_open(p.x,p.y) or roads.has(nav.index(p.x,p.y)):return false
			if abs(dx)>1 or abs(dz)>1:continue
			var y: float=view.display_height(p.x,p.y)
			if y<0.10 or absf(y-height)>0.19:return false
			if view.ground_cover!=null and view.ground_cover.blocked(p,0.32):return false
			for field: Dictionary in fields:
				if Farming.field_contains(field,{"x":p.x,"z":p.y},0.3):return false
	return true
