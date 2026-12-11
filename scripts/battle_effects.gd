extends Node3D
## Lahinguvaate väikesed efektid (ainult välimus, lahingu olekut ei muudeta):
## - tolm liikuvate sõdurite jalge all (kaamera lähedal),
## - maandunud nooled jäävad hetkeks maasse ja vajuvad siis ära,
## - tabatud sõdur nihkub löögist veidi tagasi.
## Kõik kasutavad piiratud kogumeid (pool), et suur lahing ei koormaks.

const DUST_MAX:=160
const DUST_LIFE:=1.25
const DUST_EVERY:=0.33          # sekundit ühe sõduri tolmupahvakute vahel
const DUST_DISTANCE:=70.0       # kaugemal tolmu ei tehta
const ARROW_MAX:=140
const ARROW_LIFE:=14.0
const ARROW_SINK:=2.0
const SPARK_MAX:=48
const SPARK_LIFE:=0.22
const RECOIL_DISTANCE:=0.32
const RECOIL_TIME:=0.35

var ground: Callable            # (x,z) -> kõrgus
var dust_pool: Array[MeshInstance3D]=[]
var dust_state: Array=[]        # [vanus, algne suurus] iga pahvaku kohta (vanus<0 = vaba)
var dust_cursor:=0
var dust_clock: Dictionary={}   # sõduri võti -> aeg järgmise pahvakuni
var arrows: Array=[]            # [{node, age, y}]
var arrow_mesh: Mesh
var arrow_material: StandardMaterial3D
var landed: Dictionary={}       # lasu võti -> true (iga nool jääb maha üks kord)
var recoils: Dictionary={}      # sõduri võti -> [suund (Vector3), vanus]
var spark_pool: Array[MeshInstance3D]=[]
var spark_age: Array=[]         # vanus (<0 = vaba)
var spark_cursor:=0

func _ready() -> void:
	var quad:=QuadMesh.new();quad.size=Vector2(1,1)
	var material:=StandardMaterial3D.new()
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo=true
	material.albedo_texture=puff_texture()
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.no_depth_test=false
	for i in DUST_MAX:
		var puff:=MeshInstance3D.new();puff.mesh=quad;puff.material_override=material.duplicate()
		puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;puff.visible=false
		add_child(puff);dust_pool.append(puff);dust_state.append([-1.0,1.0])
	# sädemed tõrjel (relv relva või kilbi vastu): lühike hele välgatus
	var flash:=StandardMaterial3D.new()
	flash.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;flash.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	flash.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;flash.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	flash.albedo_texture=puff_texture();flash.albedo_color=Color(1.0,0.82,0.45,1.0)
	for i in SPARK_MAX:
		var spark:=MeshInstance3D.new();spark.mesh=quad;spark.material_override=flash.duplicate()
		spark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;spark.visible=false
		add_child(spark);spark_pool.append(spark);spark_age.append(-1.0)
	var shaft:=CylinderMesh.new();shaft.top_radius=.018;shaft.bottom_radius=.018;shaft.height=.75;shaft.radial_segments=5;shaft.rings=1
	arrow_mesh=shaft
	arrow_material=StandardMaterial3D.new();arrow_material.albedo_color=Color("8a6f4d");arrow_material.roughness=1.0

## Pehme ümar tolmupahvak (heledam keskelt, servas läbipaistev).
static func puff_texture() -> Texture2D:
	var size:=32;var image:=Image.create(size,size,false,Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d:=Vector2(x-size/2.0+.5,y-size/2.0+.5).length()/(size/2.0)
			var a:=clampf(1.0-d,0.0,1.0);a=a*a*(3.0-2.0*a)
			image.set_pixel(x,y,Color(1,1,1,a*.85))
	return ImageTexture.create_from_image(image)

func update(dt: float,models: Dictionary,battle: Dictionary,eye: Vector3) -> void:
	if dt<=0.0:return
	var now:=float(battle.get("elapsed",0.0))
	# tolm liikuvatelt sõduritelt
	for unit in battle.get("squads",[]):
		if unit.get("reserve",false) or unit.get("retreated",false):continue
		for man in unit.get("men",[]):
			if not man.get("moving",false) or float(man.get("hp",0))<=0:continue
			var key:=str(int(unit.team))+":"+str(man.id)
			if not models.has(key):continue
			var model: Node3D=models[key]
			if not model.visible or model.global_position.distance_squared_to(eye)>DUST_DISTANCE*DUST_DISTANCE:continue
			var wait: float=float(dust_clock.get(key,randf()*DUST_EVERY))-dt
			if wait<=0.0:
				puff(model.global_position,float(man.get("elevation",0))>0.5)
				wait+=DUST_EVERY*(0.8+randf()*0.5)
			dust_clock[key]=wait
	for i in DUST_MAX:
		var state: Array=dust_state[i]
		if float(state[0])<0.0:continue
		state[0]=float(state[0])+dt
		var t:=float(state[0])/DUST_LIFE
		var node:=dust_pool[i]
		if t>=1.0:state[0]=-1.0;node.visible=false;continue
		node.scale=Vector3.ONE*float(state[1])*(0.55+1.1*t)
		node.position.y+=dt*0.35
		(node.material_override as StandardMaterial3D).albedo_color.a=0.5*(1.0-t)*minf(1.0,t*6.0)
	for i in SPARK_MAX:
		if float(spark_age[i])<0.0:continue
		spark_age[i]=float(spark_age[i])+dt
		var u:=float(spark_age[i])/SPARK_LIFE
		var spark:=spark_pool[i]
		if u>=1.0:spark_age[i]=-1.0;spark.visible=false;continue
		spark.scale=Vector3.ONE*(0.12+0.5*u)
		(spark.material_override as StandardMaterial3D).albedo_color.a=1.0-u
	# maasse jäänud nooled
	for i in range(arrows.size()-1,-1,-1):
		var arrow: Dictionary=arrows[i]
		var node: Node3D=arrow.node
		arrow.age=float(arrow.age)+dt
		var sink:=clampf((float(arrow.age)-ARROW_LIFE)/ARROW_SINK,0.0,1.0)
		node.position.y=float(arrow.y)-sink*.6
		if sink>=1.0:node.queue_free();arrows.remove_at(i)
	# tagasilöögid
	for key in recoils.keys():
		recoils[key][1]=float(recoils[key][1])+dt
		if float(recoils[key][1])>=RECOIL_TIME:recoils.erase(key)
	if landed.size()>4000:landed.clear()

## Tõrje sädemed (kilbi või relvaga löögi kinni püüdmine).
func clash(at: Vector3) -> void:
	for k in 2:
		var i:=spark_cursor;spark_cursor=(spark_cursor+1)%SPARK_MAX
		var spark:=spark_pool[i]
		spark.position=at+Vector3(randf_range(-.08,.08),randf_range(-.06,.08),randf_range(-.08,.08))
		spark.visible=true;spark_age[i]=0.0

## Üks tolmupahvak jalgade juures (müüril seisjatel mitte).
func puff(at: Vector3,on_wall: bool) -> void:
	if on_wall:return
	var i:=dust_cursor;dust_cursor=(dust_cursor+1)%DUST_MAX
	var node:=dust_pool[i]
	var y: float=ground.call(at.x,at.z) if ground.is_valid() else at.y
	node.position=Vector3(at.x+randf_range(-.25,.25),y+.25,at.z+randf_range(-.25,.25))
	node.visible=true
	var material:=node.material_override as StandardMaterial3D
	material.albedo_color=Color(0.62,0.55,0.44,0.0)
	dust_state[i]=[0.0,randf_range(.55,.9)]

## Nool maandus: jääb kaldu maasse (sihtmärgi lähedale, mitte sihtmärgi sisse).
func arrow_landed(shot_key: String,at: Vector3,direction: Vector3) -> void:
	if landed.has(shot_key):return
	landed[shot_key]=true
	if arrows.size()>=ARROW_MAX:
		var oldest: Dictionary=arrows.pop_front();oldest.node.queue_free()
	var spot:=at+Vector3(randf_range(-1.1,1.1),0,randf_range(-1.1,1.1))
	var y: float=ground.call(spot.x,spot.z) if ground.is_valid() else at.y
	var node:=MeshInstance3D.new();node.mesh=arrow_mesh;node.material_override=arrow_material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fall:=direction;fall.y=-absf(fall.y)-0.9;fall=fall.normalized()
	add_child(node)
	node.quaternion=Quaternion(Vector3.UP,-fall)
	var lifted:=y+.22   # pool noolest jääb maapinnast välja
	node.position=Vector3(spot.x,lifted,spot.z)
	arrows.append({"node":node,"age":0.0,"y":lifted})

## Tabatud sõdur: nihkub löögi suunast eemale ja tuleb tagasi.
func recoil(key: String,away: Vector3) -> void:
	away.y=0.0
	if away.length_squared()<0.0001:return
	recoils[key]=[away.normalized(),0.0]

func recoil_offset(key: String) -> Vector3:
	if not recoils.has(key):return Vector3.ZERO
	var t:=float(recoils[key][1])/RECOIL_TIME
	return (recoils[key][0] as Vector3)*RECOIL_DISTANCE*sin(PI*clampf(t,0,1))*(1.0-t*.3)
