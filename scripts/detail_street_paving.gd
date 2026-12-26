extends RefCounted

const Aside=preload("res://scripts/aside.gd")
const Paths=preload("res://scripts/detail_period_path_materials.gd")
const SAMPLES_PER_METRE:=6
## Density of the soft mask the road shader reads.
const SOFT_PER_METRE:=2
const PATCH_STEP:=0.75
const RADIUS:=1.43
const LANE_RADIUS:=1.08

## Before dressed paving a lane and a street are the same trodden bed, so both belong to one
## surface with one soft edge. Later only the busiest streets are paved.
static func joined(rank:int,age:int)->bool:
	return rank==4 or (rank==3 and age<2)

static func radius_for(rank:int)->float:
	return RADIUS if rank==4 else LANE_RADIUS

static var stamps: Dictionary={}

static func stamp(span: Vector2i,radius:=RADIUS) -> Dictionary:
	var key:=Vector3(span.x,span.y,radius)
	if stamps.has(key):
		return stamps[key]
	var tip:=Vector2(span*SAMPLES_PER_METRE)
	var padding:=ceili(radius*SAMPLES_PER_METRE)+2
	var origin:=Vector2i(mini(0,span.x*SAMPLES_PER_METRE),mini(0,span.y*SAMPLES_PER_METRE))-Vector2i.ONE*padding
	var size:=Vector2i(abs(span.x),abs(span.y))*SAMPLES_PER_METRE+Vector2i.ONE*(padding*2+1)
	var image:=Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var p:=Vector2(origin+Vector2i(x,y))+Vector2.ONE*0.5
			var closest:=Vector2.ZERO if span==Vector2i.ZERO else Geometry2D.get_closest_point_to_segment(p,Vector2.ZERO,tip)
			if p.distance_squared_to(closest)<pow(radius*SAMPLES_PER_METRE,2.0):
				image.set_pixel(x,y,Color.WHITE)
	var result:={"image":image,"origin":origin}
	stamps[key]=result
	return result

static func coverage(spots: Array, segments: Array, worn:=false) -> Dictionary:
	var bounds:=Rect2()
	var found:=false
	for spot: Dictionary in spots:
		if not joined(int(spot.rank),1 if worn else 2):continue
		var point:=Vector2(spot.pos.x,spot.pos.z)
		bounds=bounds.expand(point) if found else Rect2(point,Vector2.ZERO)
		found=true
	if not found:
		return {}
	bounds=bounds.grow(RADIUS+0.7)
	var base:=Vector2i((bounds.position*SAMPLES_PER_METRE).floor())
	var end:=Vector2i((bounds.end*SAMPLES_PER_METRE).ceil())
	var size:=end-base
	var image:=Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8)
	var cells: Dictionary={}
	# A capsule already covers both end discs. Stamp only isolated
	# points separately, especially when rebuilding long early streets.
	var connected:={}
	for segment: Dictionary in segments:
		if not joined(int(segment.rank),1 if worn else 2):continue
		Aside.breathe()
		var span:=Vector2i((Vector2(segment.b)-Vector2(segment.a)).round())
		paint(image,base,cells,segment.a,span,worn,radius_for(int(segment.rank)))
		connected[segment.a]=true
		connected[segment.a+Vector2(span)]=true
	for spot: Dictionary in spots:
		if not joined(int(spot.rank),1 if worn else 2):continue
		var at:=Vector2(spot.pos.x,spot.pos.z)
		if not connected.has(at):paint(image,base,cells,at,Vector2i.ZERO,worn,radius_for(int(spot.rank)))
	return {"image":image,"position":Vector2(base)/SAMPLES_PER_METRE,"size":Vector2(size)/SAMPLES_PER_METRE,"cells":cells}

static func paint(image: Image,base: Vector2i,cells: Dictionary,point: Vector2,span: Vector2i,worn: bool,radius:=RADIUS) -> void:
	var shape:=stamp(span,radius)
	var brush: Image=shape.image
	var origin: Vector2i=shape.origin
	var destination:=Vector2i((point*SAMPLES_PER_METRE).round())-base+origin
	image.blit_rect_mask(brush,brush,Rect2i(Vector2i.ZERO,brush.get_size()),destination)
	var reach:=Vector2(span)
	var lo:=Vector2i(((point+reach.min(Vector2.ZERO)-Vector2.ONE*(radius+0.32))/PATCH_STEP).floor())
	var hi:=Vector2i(((point+reach.max(Vector2.ZERO)+Vector2.ONE*(radius+0.32))/PATCH_STEP).floor())
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var cell:=Vector2i(x,z)
			if not worn:
				cells[cell]=0.
				continue
			# Use the nearest centreline for clay and gravel wear. Crossing
			# streets share one distance, without a new line at each stamp.
			var relative:=Vector2(cell)*PATCH_STEP-point
			var foot:=Vector2.ZERO if span==Vector2i.ZERO else Geometry2D.get_closest_point_to_segment(relative,Vector2.ZERO,reach)
			cells[cell]=minf(cells.get(cell,1.),relative.distance_squared_to(foot)/(radius*radius))

static func softened_mask(occupancy: Image) -> Image:
	# People walk on a one-metre grid, so the union has 45-degree corners. Averaging it
	# over some 1.3 m turns every bend and fork into a curve: .5 is the edge of the
	# street and 1 its middle. Leave the full-density occupancy intact for contains().
	var wide:=ceili(occupancy.get_width()/8.)*8;var deep:=ceili(occupancy.get_height()/8.)*8
	var mask:=Image.create_empty(wide,deep,false,Image.FORMAT_RGBA8)
	mask.blit_rect(occupancy,Rect2i(Vector2i.ZERO,occupancy.get_size()),Vector2i.ZERO)
	for i in 3:mask.resize(mask.get_width()/2,mask.get_height()/2,Image.INTERPOLATE_BILINEAR)
	mask.resize(wide*SOFT_PER_METRE/SAMPLES_PER_METRE,deep*SOFT_PER_METRE/SAMPLES_PER_METRE,Image.INTERPOLATE_CUBIC)
	return mask

static func attach_mask(material: ShaderMaterial,road: Dictionary,offset: Vector2) -> void:
	if not road.has("texture"):
		road.texture=ImageTexture.create_from_image(softened_mask(road.image))
	material.set_shader_parameter("paving_mask",road.texture)
	var origin: Vector2=road.position+offset
	var size:=(Vector2(road.image.get_size())/8.).ceil()*8./SAMPLES_PER_METRE
	material.set_shader_parameter("paving_rect",Vector4(origin.x,origin.y,size.x,size.y))

static func contains(road: Dictionary,point: Vector2) -> bool:
	if road.is_empty() or not Rect2(road.position,road.size).has_point(point):
		return false
	var pixel:=Vector2i(((point-Vector2(road.position))*SAMPLES_PER_METRE).floor())
	return road.image.get_pixelv(pixel).a>0.5

static func build(road: Dictionary,age: int,variant: int,offset: Vector2,height_at: Callable) -> MeshInstance3D:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices:Dictionary={}
	for cell: Vector2i in road.cells:
		Aside.breathe()
		for d: Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.ONE,Vector2i.DOWN]:
			var vertex:=cell+d
			if not indices.has(vertex):
				indices[vertex]=indices.size()
				var point:=Vector2(vertex)*PATCH_STEP
				var height:float=height_at.call(point.x,point.y)+.058
				var wear:=sqrt(float(road.cells.get(vertex,1.))) if age<2 else 0.
				Paths.vertex(surface,point,height,offset,wear,0.)
			surface.add_index(indices[vertex])
	var material:=Paths.finish(age,4,variant,true).duplicate() as ShaderMaterial
	material.set_shader_parameter("joined_paving",true)
	Aside.breathe()
	attach_mask(material,road,offset)
	Aside.breathe()
	material.render_priority=2
	var node:=MeshInstance3D.new()
	node.name="ContinuousStreetPaving"
	node.mesh=surface.commit()
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

