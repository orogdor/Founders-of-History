extends RefCounted

const Aside=preload("res://scripts/aside.gd")
const RoadSurface=preload("res://scripts/detail_period_path_materials.gd")
const Yard=preload("res://scripts/house_domestic_yard.gd")
const Cover=preload("res://scripts/detail_ground_cover.gd")
const Farming=preload("res://scripts/farming.gd")
const Fortifications=preload("res://scripts/fortification_profile.gd")
const APRONS := {"house":0.0,"market":3.5,"well":2.1,"warehouse":2.4,"merchant_house":1.8,
	"smith":2.2,"pottery_kiln":2.0,"mason":2.35,"saw":2.1,"bakery":1.7,"lumber":2.0}

static func draw(parent: Node3D, view: Node3D, nav: LocalNavigation, road_cells: Dictionary, offset: Vector2, age: int, variant: int, cleared: Array) -> void:
	if view.street_frontages.is_empty() and view.street_fields.is_empty() and view.street_walls.is_empty():
		return
	var pads:=SurfaceTool.new()
	pads.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paths:=SurfaceTool.new()
	paths.begin(Mesh.PRIMITIVE_TRIANGLES)
	var field_plots: Array = view.street_fields
	var tall: Array[Transform3D]=[]
	var brush: Array[Transform3D]=[]
	var footpaths: Array=[]
	var road_order:=roads_in_grid_order(road_cells,nav)
	for frontage: Dictionary in view.street_frontages:
		var at: Vector2=frontage.point
		var size: float=APRONS.get(frontage.kind,0.0)
		if size>0.0:
			var pad: Vector2=at if clear_ground(nav,view,at,field_plots) else frontage.public_entry
			if clear_ground(nav,view,pad,field_plots):
				paint_apron(pads,pad,size,view,nav,field_plots,offset)
		if not frontage.join:
			continue
		var start:=at
		if not clear_ground(nav,view,start,field_plots):
			# Some older lots keep a wider walking reservation than the house.
			# Find the first accessible cell directly outside their gate.
			for step in range(1,6):
				var exit:=at+Vector2(frontage.direction)*float(step)*0.4
				if clear_ground(nav,view,exit,field_plots):
					start=exit
					break
			if start==at:
				continue
		var target:=connection(nav,start,road_cells,field_plots,Vector2.ZERO,road_order)
		if target!=start:
			var width:=0.43
			var across:=(target-start).normalized().orthogonal()*width
			var steps:=maxi(1,ceili(start.distance_to(target)/1.0))
			for i in steps:
				var a:=start.lerp(target,float(i)/steps)
				var b:=start.lerp(target,float(i+1)/steps)
				RoadSurface.ribbon(paths,a,b,across,view.display_height,offset,0.034,0.0,0.0,i==0,i==steps-1)
			footpaths.append([start,target,width+0.12])
		if frontage.kind=="house":
			var direction: Vector2=frontage.direction
			seed_verge(tall,view,nav,at,direction,footpaths,road_cells,field_plots)
			add_brush(brush,view,nav,at-direction*0.26+direction.orthogonal()*1.65,road_cells,field_plots,0.54)
	for plot: Dictionary in field_plots:
		var yaw:=float(plot.get("buildingRotationV228",0.0)) if plot.get("freeRotationV243",false) else 0.0
		var direction:=Vector2.UP.rotated(-yaw)
		var center:=Vector2(plot.x,plot.z)
		var size:=Farming.field_size(plot)
		var depth:=float(size.depth)*0.5
		var width:=float(size.width)*0.5
		for side: float in [-1.0,1.0]:
			for across: float in [-0.78,-0.39,0.0,0.39,0.78]:
				var p:=center+direction*side*(depth+1.15)+direction.orthogonal()*width*across
				seed_verge(tall,view,nav,p,direction,footpaths,road_cells,field_plots)
				if Cover.hash_value(p.x,p.y,31)>0.26:
					add_brush(brush,view,nav,p+direction*side*0.82,road_cells,field_plots,0.85)
	add_neighbourhood_greenery(brush,tall,view,nav,road_cells,footpaths,field_plots)
	add_wall_verges(brush,tall,view,nav,road_cells,footpaths,field_plots)
	var gathering_places:=preload("res://scripts/neighbourhood_landmarks.gd").draw(parent,view,nav,road_cells,footpaths,field_plots,variant)
	for at: Vector2 in gathering_places:
		paint_apron(pads,at,2.2,view,nav,field_plots,offset)
	cleared.append_array(footpaths)
	add_surface(parent,pads,"WornWorkyards",Yard.soil_material(false))
	add_surface(parent,paths,"DoorstepFootpaths",RoadSurface.finish(age,1,variant,true))
	add_vegetation(parent,tall,"SettlementVerges",Cover.mesh_for("tall"))
	add_vegetation(parent,brush,"FieldAndYardBrush",Cover.mesh_for(BUSHES.get(str(view.tree_biome).trim_prefix("coastal_"),"rose"),1))

static func add_neighbourhood_greenery(brush: Array[Transform3D],tall: Array[Transform3D],view: Node3D,nav: LocalNavigation,roads: Dictionary,footpaths: Array,fields: Array) -> void:
	var homes: Array[Vector2]=[]
	var centers: Array[Vector2]=[]
	for frontage: Dictionary in view.street_frontages:
		if frontage.kind=="house":homes.append(frontage.point)
		elif frontage.kind in ["well","market"]:centers.append(frontage.public_entry)
	if homes.size()<3:
		return
	var tried: Dictionary={}
	var planted:=0
	for home: Vector2 in homes:
		var block:=Vector2i((home/8.0).floor())
		for offset: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var cell:=block+offset
			if tried.has(cell):
				continue
			tried[cell]=true
			var base:=Vector2(cell)*8.0
			var at:=base+Vector2(1.75+4.5*Cover.hash_value(base.x,base.y,13),1.75+4.5*Cover.hash_value(base.x,base.y,17))
			# Only plant useful green pockets between yards. Leave the space
			# around civic entrances and the full street width clear.
			if centers.any(func(center: Vector2):return center.distance_squared_to(at)<72.0):
				continue
			var nearby:=0
			for p: Vector2 in homes:
				if p.distance_squared_to(at)<360.0:
					nearby+=1
					if nearby>=2:
						break
			if nearby<2:
				continue
			var usable:=true
			for corner: Vector2 in [Vector2.ZERO,Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
				var p:=at+corner*2.35
				if roads.has(nav.index(p.x,p.y)) or not clear_ground(nav,view,p,fields) or (view.ground_cover!=null and view.ground_cover.blocked(p,0.65)):
					usable=false
					break
			if not usable:
				continue
			for i in 3:
				var p:=at+Vector2.from_angle(2.4*float(i)+Cover.hash_value(at.x,at.y,8))*1.28
				if not footpaths.any(func(path):return p.distance_to(Geometry2D.get_closest_point_to_segment(p,path[0],path[1]))<1.2):
					add_brush(brush,view,nav,p,roads,fields,0.7+0.29*Cover.hash_value(at.x,at.y,i+2))
			seed_verge(tall,view,nav,at,Vector2.UP,footpaths,roads,fields)
			planted+=1
			if planted>=10:
				return

static func add_wall_verges(brush: Array[Transform3D],tall: Array[Transform3D],view: Node3D,nav: LocalNavigation,roads: Dictionary,footpaths: Array,fields: Array) -> void:
	var pockets: Dictionary={}
	for wall: Dictionary in view.street_walls:
		var at:=Vector2(wall.x,wall.z)
		var pocket:=Vector2i((at/5.5).floor())
		if pockets.has(pocket) or Cover.hash_value(at.x,at.y,33)<0.48:
			continue
		pockets[pocket]=true
		var axis:=Vector2.from_angle(-Fortifications.angle(wall))
		var side:=axis.orthogonal()
		var outward: Vector2=at-view.street_center
		if side.dot(outward)<0.0:
			side=-side
		var lateral:=minf(Fortifications.span(wall)*0.37,2.4)
		var p:=at+side*(2.15+Cover.hash_value(at.x,at.y,45))+axis*lateral*(Cover.hash_value(at.x,at.y,6)-0.5)
		add_brush(brush,view,nav,p,roads,fields,0.82)
		seed_verge(tall,view,nav,p,side,footpaths,roads,fields)
		if pockets.size()>=26:
			return

static func clear_ground(nav: LocalNavigation,view: Node3D,at: Vector2,fields: Array) -> bool:
	Aside.breathe()
	return nav.is_open(at.x,at.y) and view.display_height(at.x,at.y)>0.08 and not in_field(at,fields)

static func in_field(at: Vector2,fields: Array) -> bool:
	for field: Dictionary in fields:
		if Farming.field_contains(field,{"x":at.x,"z":at.y},0.0):
			return true
	return false

# Most new settlements have far fewer visible road cells than the 23×23
# search window. Build their row-major coordinates once per redraw.
static func roads_in_grid_order(roads:Dictionary,nav:LocalNavigation)->Array[Vector2i]:
	var order:Array[Vector2i]=[]
	if roads.size()>=529:return order
	var indices:=roads.keys()
	indices.sort()
	for i:int in indices:
		if i<0 or i>=nav.mask.size():continue
		order.append(Vector2i(i%nav.width+nav.min_x,floori(float(i)/nav.width)+nav.min_z))
	return order

static func connection(nav: LocalNavigation,at: Vector2,roads: Dictionary,fields: Array,preview_front:=Vector2.ZERO,road_order:Array[Vector2i]=[]) -> Vector2:
	# A missing street is a grass verge. Look for an existing, visible path
	# within a few metres and never cross a wall, a field or a water gap.
	var sorted: Array[Vector3]=[]
	var cell:=Vector2i(at.round())
	if preview_front==Vector2.ZERO and roads.is_empty():return at
	if preview_front==Vector2.ZERO and not road_order.is_empty():
		Aside.breathe()
		for candidate:Vector2i in road_order:
			if absi(candidate.x-cell.x)>11 or absi(candidate.y-cell.y)>11:continue
			var distance:=Vector2(candidate).distance_squared_to(at)
			if distance<1.10:return at
			if distance<=121.0:sorted.append(Vector3(candidate.x,candidate.y,distance))
	else:
		for z in range(cell.y-11,cell.y+12):
			for x in range(cell.x-11,cell.x+12):
				var index:=nav.index(x,z)
				if preview_front!=Vector2.ZERO:
					if index<0 or nav.mask[index]==0 or nav.road_strength(index)<4.:continue
					if (Vector2(x,z)-at).dot(preview_front)<-.35:continue
				elif not roads.has(index):
					continue
				var distance:=Vector2(x,z).distance_squared_to(at)
				if distance<1.10:
					return at
				if distance<=121.0:
					sorted.append(Vector3(x,z,distance))
	sorted.sort_custom(func(a: Vector3,b: Vector3):return a.z<b.z)
	for p: Vector3 in sorted:
		Aside.breathe()
		var target:=Vector2(p.x,p.y)
		var across:=(target-at).normalized().orthogonal()*0.32
		var clear:=true
		for side: float in [-1.0,0.0,1.0]:
			var start:=at+across*side
			var finish:=target+across*side
			if not nav.clear_line({"x":start.x,"z":start.y},{"x":finish.x,"z":finish.y}):
				clear=false
				break
		if not clear:
			continue
		for i in range(ceili(sqrt(p.z))+1):
			if in_field(at.move_toward(target,float(i)),fields):
				clear=false
				break
		if clear:
			return target
	return at

static func paint_apron(surface: SurfaceTool, center: Vector2, radius: float, view: Node3D, nav: LocalNavigation, fields: Array, offset: Vector2) -> void:
	var rings: Array[PackedVector2Array]=[]
	for fraction: float in [0.0,0.38,0.72,1.0]:
		var points:=PackedVector2Array()
		for i in 12:
			var direction:=Vector2.from_angle(TAU*float(i)/12.0)
			var extent:=radius*(0.78+0.35*Cover.hash_value(center.x,center.y,i))
			var target:=center+direction*extent*fraction
			var steps:=ceili(center.distance_to(target)*2.0)
			var end:=center
			for step in range(1,steps+1):
				var at:=center.lerp(target,float(step)/steps)
				if not clear_ground(nav,view,at,fields):
					break
				end=at
			points.append(end)
		rings.append(points)
	var opacity:=[0.78,0.64,0.39,0.0]
	for ring in range(1,rings.size()):
		for i in 12:
			var j:=(i+1)%12
			for vertex: Vector2i in [Vector2i(ring-1,i),Vector2i(ring,j),Vector2i(ring,i),
				Vector2i(ring-1,i),Vector2i(ring-1,j),Vector2i(ring,j)]:
				var p: Vector2=rings[vertex.x][vertex.y]
				surface.set_normal(Vector3.UP)
				surface.set_uv((p+offset)*0.46)
				surface.set_color(Color(0.58,0.49,0.40,opacity[vertex.x]))
				surface.add_vertex(Vector3(p.x,view.display_height(p.x,p.y)+0.026,p.y))

static func seed_verge(result: Array[Transform3D],view: Node3D,nav: LocalNavigation,origin: Vector2,direction: Vector2,footpaths: Array,road_cells: Dictionary,fields: Array) -> void:
	if result.size()>=256:
		return
	var side:=direction.orthogonal()
	for i in 6:
		var spread:=(0.8+1.5*Cover.hash_value(origin.x,origin.y,i+2))*(-1.0 if i%2==0 else 1.0)
		var p:=origin+side*spread+direction*(Cover.hash_value(origin.x,origin.y,i+19)-0.25)
		if road_cells.has(nav.index(p.x,p.y)) or not clear_ground(nav,view,p,fields) or (view.ground_cover!=null and view.ground_cover.blocked(p,0.12)):
			continue
		var on_path:=false
		for trail: Array in footpaths:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p,trail[0],trail[1]))<float(trail[2])+0.16:
				on_path=true
				break
		if on_path:
			continue
		var factor:=0.92+0.52*Cover.hash_value(p.x,p.y,31)
		var basis:=Basis(Vector3.UP,TAU*Cover.hash_value(p.x,p.y,12)).scaled(Vector3(factor,factor*0.79,factor))
		result.append(Transform3D(basis,Vector3(p.x,view.display_height(p.x,p.y),p.y)))

## The bush that seeds itself along fields and yards in each landscape.
const BUSHES:={"desert":"saltbush","mesa":"saltbush","steppe":"sage","tundra":"juniper","taiga":"juniper","snow":"juniper","snow_mountain":"juniper","mountain":"juniper","jungle":"broadleaf"}

static func add_brush(result: Array[Transform3D],view: Node3D,nav: LocalNavigation,p: Vector2,road_cells: Dictionary,fields: Array,scale_factor: float) -> void:
	if result.size()>=70 or not clear_ground(nav,view,p,fields):
		return
	var radius:=0.66*scale_factor
	for offset: Vector2 in [Vector2.ZERO,Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		var at:=p+offset*radius
		if road_cells.has(nav.index(at.x,at.y)) or (view.ground_cover!=null and view.ground_cover.blocked(at,0.24)):
			return
	var factor:=scale_factor*(0.52+0.30*Cover.hash_value(p.x,p.y,107))
	var basis:=Basis(Vector3.UP,TAU*Cover.hash_value(p.x,p.y,313)).scaled(Vector3.ONE*factor)
	result.append(Transform3D(basis,Vector3(p.x,view.display_height(p.x,p.y),p.y)))

static func add_vegetation(parent: Node3D,transforms: Array[Transform3D],id: String,mesh: Mesh) -> void:
	if transforms.is_empty() or mesh==null:
		return
	var batches:=MultiMesh.new()
	batches.transform_format=MultiMesh.TRANSFORM_3D
	batches.mesh=mesh
	batches.instance_count=transforms.size()
	for i in transforms.size():
		batches.set_instance_transform(i,transforms[i])
	var node:=MultiMeshInstance3D.new()
	node.name=id
	node.multimesh=batches
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

static func add_surface(parent: Node3D,surface: SurfaceTool,id: String,material: Material) -> void:
	var mesh:=surface.commit()
	if mesh==null or mesh.get_surface_count()==0:
		return
	var node:=MeshInstance3D.new()
	node.name=id
	node.mesh=mesh
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

