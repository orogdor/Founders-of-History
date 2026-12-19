extends SceneTree
const Marker=preload("res://scripts/world_marker_models.gd")
const Ports=preload("res://scripts/port_view.gd")
const Models=preload("res://scripts/period_ship_visuals.gd")
class Beach extends Node3D:
	func display_height(_x:float,z:float)->float:return .49 if z>3 else -.6
var camera:=Camera3D.new()
var world:=Beach.new()
var art:=Ports.new()
func _initialize():call_deferred("run")
func shot(id:String,pos:Vector3,target:Vector3,w:float):
	camera.size=w
	camera.position=pos
	camera.look_at(target)
	for i in 2:await RenderingServer.frame_post_draw
	print("PHOTO ",id)
	var picture:=root.get_texture().get_image()
	picture.resize(192,192,Image.INTERPOLATE_LANCZOS)
	var path:=OS.get_cmdline_user_args()[0].path_join(id+".webp")
	if picture.save_webp(path,false,.95)!=OK:
		push_error(path)
		quit(1)
func vessel(kind:String,age:int,pos:Vector3,angle:float,length:float,moving:=true):
	var boat:=Node3D.new()
	world.add_child(boat)
	boat.position=pos
	boat.rotation.y=angle
	Marker.add_ship(boat,kind,0,age,true)
	boat.scale=Vector3.ONE*length/(float(Marker.KEELS[kind])*.04)
	Marker.animate_ship(boat,{"id":1,"path":[1] if moving else []},5.7)
func run():
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(320,320)
	root.add_child(world)
	root.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.current=true
	root.msaa_3d=Viewport.MSAA_4X
	var env:=Environment.new()
	camera.environment=env
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("dfecff")
	env.ambient_light_energy=.62
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-49,-38,0)
	sun.light_energy=1.25
	sun.light_color=Color("ffe2b7")
	sun.shadow_enabled=true
	world.add_child(sun)
	var sea:=MeshInstance3D.new()
	sea.mesh=PlaneMesh.new()
	sea.scale=Vector3.ONE*250
	var paint:=ShaderMaterial.new()
	paint.shader=Shader.new()
	paint.shader.code="""shader_type spatial;
void fragment(){
vec2 p=UV*500.;
float t=sin(p.x*3.+sin(p.y*8.))*.3+sin(p.y*14.+sin(p.x*3.))*.2+sin(p.x*.8+p.y*.47)*.33;
ALBEDO=mix(vec3(.015,.095,.15),vec3(.078,.37,.38),smoothstep(-1.5,1.3,t));
ROUGHNESS=.75;
}"""
	sea.material_override=paint
	world.add_child(sea)
	for kind:String in Marker.KEELS:
		vessel(kind,2,Vector3.ZERO,1.05,10.)
		await shot(kind,Vector3(0,18,24),Vector3(0,1.1,0),12.8)
		world.get_child(-1).queue_free()
		await process_frame
	var pier:=MeshInstance3D.new()
	pier.mesh=Ports.Pier.mesh()
	pier.position.y=.22
	world.add_child(pier)
	var dock:={"type":"dock","x":0.,"z":0.,"ready":true,"hp":100,"assigned":0,"harborOffice":true,"fittings":{}}
	var city:={"c":1,"r":1,"team":0,"economy":{"buildings":[dock]}}
	for item in ["office","quay","slip","beacon","hoist"]:
		dock.fittings={} if item=="office" else {item:true}
		art.update(world,city,3.,2)
		var focus:Vector3={"office":Vector3(2.7,2.,4.),"slip":Vector3(-2.5,2.,1.4),"quay":Vector3(0,0,-3.),"beacon":Vector3(-1.83,3.,-5.),"hoist":Vector3(2.,2.,-3.)}[item]
		var angle:=Vector3(12,9,-18) if item in ["office","hoist"] else Vector3(-12,10,-16)
		await shot(item,focus+angle,focus,7.2)
	quit()
