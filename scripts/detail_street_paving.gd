extends RefCounted

const Paths=preload("res://scripts/detail_period_path_materials.gd")
const SAMPLES_PER_METRE:=6
const PATCH_STEP:=0.75
const RADIUS:=1.43
static var stamps: Dictionary={}

static func stamp(span: Vector2i) -> Dictionary:
	if stamps.has(span):
		return stamps[span]
	var tip:=Vector2(span*SAMPLES_PER_METRE)
	var padding:=ceili(RADIUS*SAMPLES_PER_METRE)+2
	var origin:=Vector2i(mini(0,span.x*SAMPLES_PER_METRE),mini(0,span.y*SAMPLES_PER_METRE))-Vector2i.ONE*padding
	var size:=Vector2i(abs(span.x),abs(span.y))*SAMPLES_PER_METRE+Vector2i.ONE*(padding*2+1)
	var image:=Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var p:=Vector2(origin+Vector2i(x,y))+Vector2.ONE*0.5
			var closest:=Vector2.ZERO if span==Vector2i.ZERO else Geometry2D.get_closest_point_to_segment(p,Vector2.ZERO,tip)
			if p.distance_squared_to(closest)<pow(RADIUS*SAMPLES_PER_METRE,2.0):
				image.set_pixel(x,y,Color.WHITE)
	var result:={"image":image,"origin":origin}
	stamps[span]=result
	return result

static func coverage(spots: Array, segments: Array) -> Dictionary:
	var bounds:=Rect2()
	var found:=false
	for spot: Dictionary in spots:
		if int(spot.rank)!=4:continue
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
	for spot: Dictionary in spots:
		if int(spot.rank)==4:
			paint(image,base,cells,Vector2(spot.pos.x,spot.pos.z),Vector2i.ZERO)
	for segment: Dictionary in segments:
		if int(segment.rank)==4:
			paint(image,base,cells,segment.a,Vector2i((Vector2(segment.b)-Vector2(segment.a)).round()))
	return {"image":image,"position":Vector2(base)/SAMPLES_PER_METRE,"size":Vector2(size)/SAMPLES_PER_METRE,"cells":cells}

static func paint(image: Image,base: Vector2i,cells: Dictionary,point: Vector2,span: Vector2i) -> void:
	var shape:=stamp(span)
	var brush: Image=shape.image
	var origin: Vector2i=shape.origin
	var destination:=Vector2i((point*SAMPLES_PER_METRE).round())-base+origin
	image.blit_rect_mask(brush,brush,Rect2i(Vector2i.ZERO,brush.get_size()),destination)
	var reach:=Vector2(span)
	var lo:=Vector2i(((point+reach.min(Vector2.ZERO)-Vector2.ONE*(RADIUS+0.32))/PATCH_STEP).floor())
	var hi:=Vector2i(((point+reach.max(Vector2.ZERO)+Vector2.ONE*(RADIUS+0.32))/PATCH_STEP).floor())
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			cells[Vector2i(x,z)]=true

static func attach_mask(material: ShaderMaterial,road: Dictionary,offset: Vector2) -> void:
	if not road.has("texture"):
		road.texture=ImageTexture.create_from_image(road.image)
	material.set_shader_parameter("paving_mask",road.texture)
	var origin: Vector2=road.position+offset
	material.set_shader_parameter("paving_rect",Vector4(origin.x,origin.y,road.size.x,road.size.y))

static func contains(road: Dictionary,point: Vector2) -> bool:
	if road.is_empty() or not Rect2(road.position,road.size).has_point(point):
		return false
	var pixel:=Vector2i(((point-Vector2(road.position))*SAMPLES_PER_METRE).floor())
	return road.image.get_pixelv(pixel).a>0.5

static func build(road: Dictionary,age: int,variant: int,offset: Vector2,height_at: Callable) -> MeshInstance3D:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heights: Dictionary={}
	for cell: Vector2i in road.cells:
		for d: Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.ONE,Vector2i.DOWN]:
			var vertex:=cell+d
			var point:=Vector2(vertex)*PATCH_STEP
			if not heights.has(vertex):
				heights[vertex]=height_at.call(point.x,point.y)+0.058
			Paths.vertex(surface,point,heights[vertex],offset,0.0,0.0)
	var material:=Paths.finish(age,4,variant,true).duplicate() as ShaderMaterial
	material.set_shader_parameter("joined_paving",true)
	attach_mask(material,road,offset)
	material.render_priority=2
	var node:=MeshInstance3D.new()
	node.name="ContinuousStreetPaving"
	node.mesh=surface.commit()
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

