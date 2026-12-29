extends RefCounted

## A small view-space depth mask shared only by the trees in this battle.
## Project live models rather than squad centres, so a flanking soldier and
## a man on a wall can both be seen without opening the whole forest.
const SIZE:=Vector2i(256,144)
var image:=Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RF)
var texture:=ImageTexture.create_from_image(image)
var materials:Dictionary={}
var clock:=0.
var previous:=Transform3D.IDENTITY
var viewport_size:=Vector2.ZERO
var previous_fov:=0.

func material_for(source:Material)->Material:
	if not source is ShaderMaterial:return source
	if not materials.has(source):
		var local:=source.duplicate() as ShaderMaterial
		local.set_shader_parameter("battle_sight",texture)
		local.set_shader_parameter("battle_cutaway",true)
		materials[source]=local
	return materials[source]

func update(camera:Camera3D,models:Dictionary,delta:float)->void:
	var size:=camera.get_viewport().get_visible_rect().size
	if size.x<=0. or size.y<=0.:return
	clock-=delta
	var eye:=camera.get_camera_transform()
	if clock>0. and previous==eye and viewport_size==size and previous_fov==camera.fov:return
	clock=.08
	previous=eye
	viewport_size=size
	previous_fov=camera.fov
	image.fill(Color.BLACK)
	var scale:=Vector2(SIZE)/size
	var focal:=size.y/(2.*tan(deg_to_rad(camera.fov*.5)))
	var bounds:=Rect2i(Vector2i.ZERO,SIZE)
	for actor:Node3D in models.values():
		if not actor.visible:continue
		var point:=actor.global_position+Vector3.UP*1.12
		var depth:=eye.basis.z.dot(eye.origin-point)
		if depth<=camera.near:continue
		var center:=Vector2i(camera.unproject_position(point)*scale)
		var radius:=Vector2i((Vector2(1.9,2.4)*scale*focal/depth).ceil())+Vector2i(1,1)
		if not bounds.intersects(Rect2i(center-radius,radius*2+Vector2i.ONE)):continue
		# Three overlapping spans round the opening without a script loop
		# over pixels, even for an army close to the camera.
		var ink:=Color(depth+1.6,0,0)
		var cap:=maxi(1,roundi(radius.x*.48))
		var middle:=maxi(1,roundi(radius.y*.48))
		draw_span(center,Vector2i(cap,radius.y),bounds,ink)
		draw_span(center,Vector2i(radius.x,middle),bounds,ink)
		draw_span(center,Vector2i((Vector2(radius)*.81).round()),bounds,ink)
	texture.update(image)

func draw_span(center:Vector2i,extent:Vector2i,bounds:Rect2i,ink:Color)->void:
	var box:=Rect2i(center-extent,extent*2+Vector2i.ONE).intersection(bounds)
	if box.has_area():image.fill_rect(box,ink)
