extends RefCounted
## Orkide, goblinite ja trollide liikumise ja pilgu loomulikkus külas (mythic_world.gd külaharu).
## Ainult välimus: päevakava (mythic_village_life.gd), simulatsioon ja salvestus jäävad samaks.
##
## - Igal elanikul oma tempo (±12 %). Paigalt hakatakse liikuma kiirendades ja sihtkoha lähedal
##   pidurdatakse; kõnniklipi kiirus järgib tegelikku kiirust, nii et jalad ei libise.
## - Kõndija hoiab teistest umbes meetri kaugusele (ei kõnni teistest läbi).
## - Kohale jõudes seisatakse hetk (0,8–2,2 s) enne töö algust; istumast tõustakse enne minekut.
## - Pea: lõkke ääres vaatavad kuulajad parajasti rääkijat ja rääkija vaatab kordamööda kuulajaid;
##   kõndija heidab pilgu lähedalt möödujale; seisatanu vaatab ringi. Kael ja pea pööratakse pärast
##   animatsiooni (animatsiooni edasiliigutamine on käsitsi, et järjekord oleks kindel).

const Folk=preload("res://scripts/folk.gd")
const PACE_SPREAD:=0.12
const ACCEL:=2.4              # m/s²
const PERSONAL:=1.05          # m: nii lähedale teisele kõndija ei lähe
const SITTING:=["sit","eat"]
const HEAD_LIMIT:=0.9         # rad keha suhtes
const LOOK_DISTANCE:=45.0     # kaugemal pead ei pöörata (ei paista)

static func pace(site_id: int,member: int) -> float:
	return 1.0+PACE_SPREAD*(2.0*float(posmod(site_id*31+member*17,97))/96.0-1.0)

## Tõusmise ja seisatamise viivitused. Tagastab "rise" (veel ei hakka minema), "settle" (seisab
## enne tööd) või "".
static func pause_state(model: Node3D,wants_walk: bool,act: String,now: float,member: int) -> String:
	var was: bool=bool(model.get_meta("was_walking",false))
	if wants_walk and not was and not model.has_meta("rise_until") and str(model.get_meta("last_act","")) in SITTING:
		model.set_meta("rise_until",now+0.7)
	if model.has_meta("rise_until"):
		if now<float(model.get_meta("rise_until")) and wants_walk:return "rise"
		model.remove_meta("rise_until")
	if was and not wants_walk:model.set_meta("settle_until",now+0.8+fposmod(member*0.73,1.4))
	model.set_meta("was_walking",wants_walk)
	if not wants_walk:model.set_meta("last_act",act)
	if not wants_walk and now<float(model.get_meta("settle_until",-1.0)):return "settle"
	return ""

## Liigub sihtpunkti poole kiirendades ja pidurdades ning tõukub teistest kõndijatest eemale.
## Tagastab uue asukoha; tegelik kiirus jääb metaandmesse "walk_speed".
static func move(model: Node3D,here: Vector2,target: Vector2,goal: Vector2,top: float,delta: float,others: Array) -> Vector2:
	var speed:=float(model.get_meta("walk_speed",0.0))
	var left:=here.distance_to(goal)
	var want:=top*clampf(left/1.4,0.3,1.0) if left>0.3 else 0.0
	speed=move_toward(speed,want,ACCEL*(2.2 if top>2.5 or speed>2.5 else 1.)*delta)
	model.set_meta("walk_speed",speed)
	var next:=here.move_toward(target,speed*delta)
	if speed>0.05:
		var push:=Vector2.ZERO
		for other: Vector2 in others:
			var d:=next.distance_to(other)
			if d<PERSONAL and d>0.001:push+=(next-other)/d*(PERSONAL-d)
		next+=push.limit_length(0.6)*minf(1.0,delta*3.0)
	return next

## Kuhu elanik vaatab (maailmapunkt) või null (pea otse, nt töö ajal).
## circle: lõkke ääres istujad [{member, head}], heads: kõigi elanike pead {member: Vector3}.
static func look_target(member: int,act: String,state: String,walking: bool,now: float,site_id: int,me: Vector3,heading: float,eye: float,circle: Array,heads: Dictionary) -> Variant:
	if act in SITTING and not walking and state=="" and circle.size()>=2:
		var speaker: int=int(circle[posmod(floori(now/5.5)+site_id,circle.size())].member)
		for c: Dictionary in circle:
			if c.get("tells",false):speaker=int(c.member)
		if speaker==member:
			# rääkija vaatab kordamööda kuulajaid
			var listeners: Array=circle.filter(func(c):return int(c.member)!=member)
			return listeners[posmod(floori(now/1.9)+member,listeners.size())].head
		for c: Dictionary in circle:
			if int(c.member)==speaker:return c.head
	if walking:
		if fposmod(now*0.37+member*1.3,4.0)>1.4:return null
		var best: Variant=null;var best_d:=4.5
		for other in heads:
			if int(other)==member:continue
			var d:=(heads[other] as Vector3).distance_to(me)
			if d<best_d:best_d=d;best=heads[other]
		return best
	if state=="settle" or act in ["guard_idle"]:
		var angle:=heading+sin(now*0.45+member*2.1)*0.75
		return me+Vector3(sin(angle),0,cos(angle))*5.0+Vector3.UP*eye
	return null

## Pöörab kaela ja pead vaatesihi poole (sujuvalt, kuni HEAD_LIMIT keha suhtes). Kutsuda pärast
## animatsiooni edasiliigutamist samal kaadril.
static func turn_head(model: Node3D,target: Variant,eye: float,dt: float) -> void:
	var skeleton: Skeleton3D=model.get_meta("villager_skeleton") if model.has_meta("villager_skeleton") else null
	if skeleton==null or not is_instance_valid(skeleton):
		skeleton=model.find_child("Skeleton3D",true,false) as Skeleton3D
		if skeleton==null:return
		model.set_meta("villager_skeleton",skeleton)
	var want_yaw:=0.0;var want_pitch:=0.0
	if target is Vector3:
		var local:Vector3=model.global_transform.affine_inverse()*(target as Vector3)
		var flat:=Vector2(local.x,local.z).length()
		if flat>0.05:
			var yaw:=atan2(local.x,local.z)
			if absf(yaw)<2.3:   # selja taha ei väänata
				want_yaw=clampf(yaw,-HEAD_LIMIT,HEAD_LIMIT)
				want_pitch=clampf(atan2(local.y-eye,flat),-0.4,0.3)
	var follow:=1.0-exp(-clampf(dt,0.0,0.2)*4.0)
	var yaw_now:=lerpf(float(model.get_meta("head_yaw",0.0)),want_yaw,follow)
	var pitch_now:=lerpf(float(model.get_meta("head_pitch",0.0)),want_pitch,follow)
	model.set_meta("head_yaw",yaw_now);model.set_meta("head_pitch",pitch_now)
	if absf(yaw_now)<0.01 and absf(pitch_now)<0.01:return
	var camera:=model.get_viewport().get_camera_3d() if model.is_inside_tree() else null
	if camera!=null and camera.global_position.distance_squared_to(model.global_position)>LOOK_DISTANCE*LOOK_DISTANCE:return
	var head:=Folk.bone(skeleton,"head");var neck:=Folk.bone(skeleton,"neck")
	if head<0:return
	var to_skeleton:=skeleton.global_transform.basis.inverse()*model.global_transform.basis
	var up:=(to_skeleton*Vector3.UP).normalized();var side:=(to_skeleton*Vector3.RIGHT).normalized()
	var turns: Array=[]
	if neck>=0:turns.append([neck,up,yaw_now*0.4])
	turns.append([head,up,yaw_now*(0.6 if neck>=0 else 1.0)])
	turns.append([head,side,-pitch_now])
	var frames: Array=[]
	for t in turns:frames.append(skeleton.get_bone_global_pose(t[0]).basis.orthonormalized())
	for i in turns.size():
		var t: Array=turns[i];var g: Basis=frames[i]
		var local_rot:=Basis(skeleton.get_bone_pose_rotation(t[0]))
		var spin:=g.inverse()*Basis(t[1],t[2])*g
		skeleton.set_bone_pose_rotation(t[0],(local_rot*spin).orthonormalized().get_rotation_quaternion())
