extends Node3D
## Lahinguvaate väikesed efektid (ainult välimus, lahingu olekut ei muudeta):
## - tolm liikuvate sõdurite jalge all (kaamera lähedal),
## - maandunud nooled jäävad hetkeks maasse ja vajuvad siis ära,
## - tabatud sõdur nihkub löögist veidi tagasi,
## - tõrjel lööb sädemeid, püssilasul suudmetuli ja püssirohusuits (rivilaskel suitsupilv),
## - langenu või põgeneja relv kukub maha ja jääb lahinguväljale (vajub hiljem ära).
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
const SMOKE_MAX:=140
const SMOKE_LIFE:=3.4
const LITTER_MAX:=160
const LITTER_LIFE:=40.0
const LITTER_SINK:=3.0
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
var spark_size: Array=[]        # välgatuse suurus (säde väike, suudmetuli suur)
var smoke_pool: Array[MeshInstance3D]=[]
var smoke_state: Array=[]       # [vanus, kiirus (Vector3), suurus]
var smoke_cursor:=0
var litter: Array=[]            # [{node, age, from: Transform3D, to: Transform3D}]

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
		add_child(spark);spark_pool.append(spark);spark_age.append(-1.0);spark_size.append(0.5)
	# püssirohusuits: hall, tihe, laieneb ja kerkib aeglaselt
	var smoke_material:=material.duplicate() as StandardMaterial3D
	for i in SMOKE_MAX:
		var cloud:=MeshInstance3D.new();cloud.mesh=quad;cloud.material_override=smoke_material.duplicate()
		cloud.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;cloud.visible=false
		add_child(cloud);smoke_pool.append(cloud);smoke_state.append([-1.0,Vector3.ZERO,1.0])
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
		spark.scale=Vector3.ONE*(0.12+float(spark_size[i])*u)
		(spark.material_override as StandardMaterial3D).albedo_color.a=1.0-u
	for i in SMOKE_MAX:
		var state: Array=smoke_state[i]
		if float(state[0])<0.0:continue
		state[0]=float(state[0])+dt
		var u:=float(state[0])/SMOKE_LIFE
		var cloud:=smoke_pool[i]
		if u>=1.0:state[0]=-1.0;cloud.visible=false;continue
		state[1]=(state[1] as Vector3)*maxf(0.0,1.0-dt*1.6)+Vector3(0,0.06,0)*dt
		cloud.position+=(state[1] as Vector3)*dt+Vector3(0,0.22*dt,0)
		cloud.scale=Vector3.ONE*float(state[2])*(0.35+1.4*sqrt(u))
		(cloud.material_override as StandardMaterial3D).albedo_color=Color(0.84,0.84,0.82,0.62*(1.0-u)*(1.0-u))
	for item in litter.duplicate():
		var node: MeshInstance3D=item.node
		if not is_instance_valid(node):litter.erase(item);continue
		item.age=float(item.age)+dt
		var t:=clampf(float(item.age)/0.4,0,1)
		var from: Transform3D=item.from;var to: Transform3D=item.to
		var arc:=sin(t*PI)*0.15
		node.transform=Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(),t*t)),from.origin.lerp(to.origin,t*t)+Vector3(0,arc,0))
		var sink:=clampf((float(item.age)-LITTER_LIFE)/LITTER_SINK,0,1)
		if sink>0.0:node.position.y=to.origin.y-sink*0.3
		if sink>=1.0:node.queue_free();litter.erase(item)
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
		spark.visible=true;spark_age[i]=0.0;spark_size[i]=0.5

## Püssilask: suudmetuli ja suits (suits jääb rivi ette hõljuma, rivilaskel tekib pilv).
func muzzle(at: Vector3,direction: Vector3) -> void:
	var i:=spark_cursor;spark_cursor=(spark_cursor+1)%SPARK_MAX
	var flash:=spark_pool[i];flash.position=at+direction*0.15;flash.visible=true;spark_age[i]=0.0;spark_size[i]=1.1
	for k in 3:
		var j:=smoke_cursor;smoke_cursor=(smoke_cursor+1)%SMOKE_MAX
		var cloud:=smoke_pool[j]
		cloud.position=at+direction*(0.2+0.3*k)+Vector3(randf_range(-.1,.1),randf_range(-.05,.1),randf_range(-.1,.1))
		cloud.visible=true
		smoke_state[j]=[0.0,direction*(2.2-0.5*k)+Vector3(randf_range(-.2,.2),0.1,randf_range(-.2,.2)),0.8+0.3*k]

## Langenu või põgeneja relv kukub maha: lendab käest maapinnale ja jääb lapiti lebama.
func drop_weapon(mesh: Mesh,from: Transform3D) -> void:
	if mesh==null:return
	var node:=MeshInstance3D.new();node.mesh=mesh;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	var yaw:=randf()*TAU
	var along:=Vector3(sin(yaw),0,cos(yaw))
	var flat:=Basis(Vector3.UP,-along,along.cross(Vector3.UP))   # relva tasand maapinnaga rööbiti
	var spot:=from.origin+Vector3(randf_range(-0.5,0.5),0,randf_range(-0.5,0.5))
	var y:=float(ground.call(spot.x,spot.z)) if ground.is_valid() else 0.0
	var start:=Transform3D(from.basis.orthonormalized(),from.origin)
	litter.append({"node":node,"age":0.0,"from":start,"to":Transform3D(flat,Vector3(spot.x,y+0.025,spot.z))})
	node.transform=start
	if litter.size()>LITTER_MAX:
		var old: Dictionary=litter.pop_front()
		if is_instance_valid(old.node):old.node.queue_free()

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
