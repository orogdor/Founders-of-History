extends SubViewport
## Small pictures of single pieces for the armoury's choice cards, drawn one per frame and kept.
const HC=preload("res://scripts/hc_body.gd")
const Attire=preload("res://scripts/attire.gd")
const Arms=preload("res://scripts/heritage_arms.gd")
const FRAMES:={"head":[1.72,.52],"coif":[1.62,.62],"hair":[1.66,.62],"beard":[1.62,.42],"neck":[1.47,.42],"feet":[.16,.62],"socks":[.48,1.05],"legs":[.60,1.25],"belt":[1.02,.60],"arms":[1.12,1.0],"armarm":[1.40,.75],"torso":[1.10,1.30],"armor":[1.12,1.25],"outer":[.98,1.55],"gambeson":[1.05,1.30]}
static var kept: Dictionary={}
var queue: Array=[]
var busy:=false
var stage:=Node3D.new()
var camera:=Camera3D.new()

func _ready() -> void:
	size=Vector2i(176,176);own_world_3d=true;transparent_bg=true;msaa_3d=Viewport.MSAA_4X;render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(stage)
	var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color(0,0,0,0);env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("c9d2d6");env.ambient_light_energy=.6
	camera.environment=env;camera.projection=Camera3D.PROJECTION_ORTHOGONAL;add_child(camera)
	for spec in [[Vector3(-36,-32,0),.95,"fff0de"],[Vector3(-20,140,0),.5,"b9d6e2"]]:
		var light:=DirectionalLight3D.new();light.rotation_degrees=spec[0];light.light_energy=spec[1];light.light_color=Color(spec[2]);add_child(light)

## Fills `target` now when the picture is known, otherwise as soon as it is drawn.
func request(slot: String,id: String,era: int,target: TextureRect) -> void:
	var key:="%s:%s:%d"%[slot,id,era]
	if kept.has(key):target.texture=kept[key];return
	if DisplayServer.get_name()=="headless":return
	queue.append([key,slot,id,era,target])
	if not busy:work()

func work() -> void:
	busy=true
	while not queue.is_empty():
		var job: Array=queue.pop_front()
		if not is_instance_valid(job[4]):continue
		if not kept.has(job[0]):
			for child in stage.get_children():child.free()
			build(job[1],job[2],job[3])
			render_target_update_mode=SubViewport.UPDATE_ONCE
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			if not is_inside_tree():return
			kept[job[0]]=ImageTexture.create_from_image(get_texture().get_image())
		if is_instance_valid(job[4]):job[4].texture=kept[job[0]]
	busy=false

func build(slot: String,id: String,era: int) -> void:
	if slot in ["weapon","shield"]:
		var mi:=MeshInstance3D.new()
		if slot=="weapon":
			mi.mesh=Arms.weapon(id,Transform3D(Basis(Vector3(0,0,1),Vector3(1,0,0),Vector3(0,1,0)),Vector3.ZERO),"card")
		else:
			mi=Arms.shield("infantry",era,0,{"attire":{"shield":{"shape":id,"field":"plain","c1":"#8a4a34"}}});mi.rotation.y=-.45
		stage.add_child(mi)
		var box:=mi.get_aabb();var c:=box.get_center();var tall:=maxf(box.size.x,box.size.y)
		if slot=="weapon" and tall>1.2:c.y=box.end.y-.42;tall=.80 # The head of a long weapon says what it is.
		if slot=="weapon" and tall<=1.0:mi.rotation.z=-.5;c=Basis(Vector3.BACK,-.5)*c
		camera.size=tall*1.12;camera.position=c+Vector3(0,0,4);camera.rotation=Vector3.ZERO;return
	var body:=HC.build("man",3,1.,true);stage.add_child(body);var skeleton:=HC.find_skeleton(body)
	for arm in [["upperarm_l",-1.25],["upperarm_r",1.25]]:
		var b:=skeleton.find_bone(arm[0]);var rest:=skeleton.get_bone_global_rest(b);var up:=skeleton.get_bone_global_rest(skeleton.get_bone_parent(b))
		skeleton.set_bone_pose_rotation(b,(up.basis.inverse()*(Basis(Vector3.BACK,arm[1])*rest.basis)).get_rotation_quaternion())
	if slot in ["hair","beard"]:
		var app: Dictionary=body.get_meta("hc_app");app.hair="#5c3f27";HC.groom_heritage(body,app,[id if slot=="hair" else "cropped",id if slot=="beard" and id!="none" else ""])
	else:
		var design: Dictionary={"era":era,"sex":"male","pieces":{}};Attire.put(design,id)
		preload("res://scripts/tailor_outfits.gd").apply(body,design)
		for mesh in HC.meshes(skeleton):mesh.visible=str(mesh.name).begins_with("Tailor_")
	var frame: Array=FRAMES.get(slot,[1.,1.9]);body.rotation.y=-.42
	camera.size=frame[1];camera.position=Vector3(0,frame[0],4);camera.rotation=Vector3.ZERO
