extends Node3D
## Linna koduloomad detailvaates (ainult välimus: majandust, toitu ega salvestust ei mõjuta).
##
## - Kanad nokivad majade hoovides: kõnnivad paarisammu, nokivad, kraabivad. Kui inimene tuleb
##   lähemale kui 2,2 m, pagevad nad tiibu lehvitades eemale. Öösel on kanad kanalas (peidus).
##   Kanu on alates pronksiajast (Euroopasse jõudsid kanad pronksi- ja rauaajal).
## - Koer (igal ajastul, umbes igal kolmandal majal) lebab ukse ees, tõuseb ja vaatab möödujat,
##   käib vahel hoovis ringi nuuskimas ja tuleb ukse juurde tagasi.
## Hoov leitakse maja ümbert vabalt maalt, mis pole tallatud tänav. Kaamerast kaugemal kui 55 m
## loomi ei uuendata ega näidata.

const Dog=preload("res://scripts/scout_dog.gd")
const Navigation=preload("res://scripts/local_navigation.gd")
const HOUSES:=["house","merchant_house"]
const SHOW_DISTANCE:=55.0
const FLEE_RADIUS:=2.2
const DOG_ALERT:=3.5

var view: Node3D                 # detail_view (display_height)
var homes: Dictionary={}         # maja võti -> {hens: Array, dog: Dictionary}
var stamp:=""
static var meshes: Dictionary={}
static var materials: Dictionary={}

static func noise(a: int,b: int) -> float:
	var h: int=((a*73856093)^(b*19349663))&0x7fffffff
	h=(h*2654435761)&0xffffffff
	return float((h^(h>>15))&0xffff)/65535.0

static func mesh(name: String) -> Mesh:
	if meshes.has(name):return meshes[name]
	var m: Mesh
	match name:
		"body":var s:=SphereMesh.new();s.radius=0.11;s.height=0.2;s.radial_segments=10;s.rings=6;m=s
		"head":var s:=SphereMesh.new();s.radius=0.045;s.height=0.09;s.radial_segments=8;s.rings=5;m=s
		"comb":var b:=BoxMesh.new();b.size=Vector3(0.015,0.035,0.05);m=b
		"beak":var c:=CylinderMesh.new();c.top_radius=0.0;c.bottom_radius=0.014;c.height=0.035;c.radial_segments=5;m=c
		"leg":var c:=CylinderMesh.new();c.top_radius=0.007;c.bottom_radius=0.007;c.height=0.09;c.radial_segments=4;m=c
		"tail":var b:=BoxMesh.new();b.size=Vector3(0.05,0.1,0.06);m=b
		"wing":var b:=BoxMesh.new();b.size=Vector3(0.02,0.08,0.14);m=b
	meshes[name]=m
	return m

static func material(c: Color) -> StandardMaterial3D:
	var key:=c.to_html()
	if not materials.has(key):
		var mat:=StandardMaterial3D.new();mat.albedo_color=c;mat.roughness=0.95;materials[key]=mat
	return materials[key]

static func part(parent: Node3D,name: String,color: Color,at: Vector3,rot:=Vector3.ZERO,scale_:=Vector3.ONE) -> MeshInstance3D:
	var node:=MeshInstance3D.new();node.mesh=mesh(name);node.material_override=material(color)
	node.position=at;node.rotation=rot;node.scale=scale_;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

## Kana (nina +Z suunas, umbes 0,35 m pikk): keha, saba, tiivad, pea harja ja nokaga, jalad.
static func build_hen(seed: int) -> Dictionary:
	var plumage: Color=[Color(0.93,0.9,0.82),Color(0.55,0.32,0.16),Color(0.72,0.45,0.2),Color(0.16,0.15,0.14),Color(0.85,0.75,0.55)][posmod(seed,5)]
	var root:=Node3D.new();root.name="Hen"
	var body:=Node3D.new();body.position.y=0.13;root.add_child(body)
	part(body,"body",plumage,Vector3.ZERO,Vector3.ZERO,Vector3(0.85,0.9,1.15))
	part(body,"tail",plumage.darkened(0.15),Vector3(0,0.07,-0.11),Vector3(-0.5,0,0))
	var wings: Array=[]
	for side in [-1.0,1.0]:
		var wing:=Node3D.new();wing.position=Vector3(0.085*side,0.02,0);body.add_child(wing)
		part(wing,"wing",plumage.darkened(0.08),Vector3(0.0,0,0));wings.append(wing)
	var neck:=Node3D.new();neck.position=Vector3(0,0.06,0.09);body.add_child(neck)
	var head:=Node3D.new();head.position=Vector3(0,0.05,0.02);neck.add_child(head)
	part(head,"head",plumage,Vector3.ZERO)
	part(head,"comb",Color(0.8,0.12,0.1),Vector3(0,0.045,0.005))
	part(head,"beak",Color(0.88,0.68,0.2),Vector3(0,-0.005,0.05),Vector3(PI*0.5,0,0))
	var legs: Array=[]
	for side in [-1.0,1.0]:
		var hip:=Node3D.new();hip.position=Vector3(0.03*side,-0.06,0);body.add_child(hip)
		part(hip,"leg",Color(0.85,0.65,0.25),Vector3(0,-0.045,0));legs.append(hip)
	return {"node":root,"body":body,"neck":neck,"wings":wings,"legs":legs}

## Hoovi keskpunkt: vaba maa maja ümber, mis pole tallatud tänav ega ukse ees.
static func yard(nav,house: Vector2,door: Vector2) -> Variant:
	var best: Variant=null;var best_score:=-INF
	for ring: float in [5.0,6.2,7.4]:
		for i in 12:
			var p: Vector2=house+Vector2.from_angle(TAU*i/12.0)*ring
			if not nav.is_open(p.x,p.y):continue
			var k: int=nav.index(p.x,p.y)
			if k>=0 and nav.road_level(nav.road_strength(k))>=1:continue
			var score: float=p.distance_to(door)-ring*0.3
			if score>best_score:best_score=score;best=p
	return best

## city: linna andmed (hooned), nav: linna LocalNavigation, people: inimeste asukohad (Vector2).
func update(city: Dictionary,time: float,delta: float,nav,era: int,hour: float,people: Array,eye: Vector3) -> void:
	if view==null or nav==null:return
	var houses: Array=[]
	for b: Dictionary in city.get("economy",{}).get("buildings",[]):
		if str(b.get("type","")) in HOUSES and b.get("ready",false) and float(b.get("hp",1))>0 and absf(float(b.x))<112.5 and absf(float(b.z))<97.5:houses.append(b)
	var next_stamp:="%d:%d" % [era,houses.size()]   # uuesti ainult siis, kui majad muutuvad (mitte iga navigatsiooni muutusega)
	for b in houses:next_stamp+=":%d,%d" % [roundi(float(b.x)),roundi(float(b.z))]
	if next_stamp!=stamp:rebuild(houses,nav,era);stamp=next_stamp
	var night: bool=hour>=21.0 or hour<6.0
	for key in homes:
		var home: Dictionary=homes[key]
		var near: bool=Vector2(eye.x,eye.z).distance_to(home.house)<SHOW_DISTANCE
		for hen: Dictionary in home.hens:
			(hen.node as Node3D).visible=near and not night
			if near and not night:step_hen(hen,home,time,delta,nav,people)
		if not home.dog.is_empty():
			(home.dog.node as Node3D).visible=near
			if near:step_dog(home.dog,time,delta,nav,people,night)

func rebuild(houses: Array,nav,era: int) -> void:
	for key in homes:
		for hen in homes[key].hens:(hen.node as Node3D).queue_free()
		if not homes[key].dog.is_empty():(homes[key].dog.node as Node3D).queue_free()
	homes.clear()
	for b: Dictionary in houses:
		var house:=Vector2(float(b.x),float(b.z))
		var seed:=roundi(float(b.x)*31.0+float(b.z)*17.0)
		var door_d: Dictionary=Navigation.door(b)
		var door:=Vector2(float(door_d.x),float(door_d.z))
		var home:={"house":house,"door":door,"hens":[],"dog":{}}
		var anchor: Variant=yard(nav,house,door) if era>=1 else null
		if anchor!=null:
			for i in posmod(seed,4)+(1 if era>=2 else 0):
				var hen:=build_hen(seed+i*7)
				add_child(hen.node)
				var at: Vector2=(anchor as Vector2)+Vector2.from_angle(i*2.4)*0.8
				hen.merge({"anchor":anchor,"at":at,"target":at,"next":0.0,"flee_until":-1.0,"heading":noise(seed,i)*TAU,"phase":noise(seed+1,i)*10.0})
				home.hens.append(hen)
		if noise(seed,99)<0.34:
			var dog:=Dog.new();dog.name="HouseDog";add_child(dog)
			var spot:=door+(door-house).normalized()*0.9
			if not nav.is_open(spot.x,spot.y):spot=door
			home.dog={"node":dog,"bed":spot,"at":spot,"target":spot,"next":40.0+noise(seed,7)*40.0,"heading":atan2((door-house).x,(door-house).y),"mode":"rest"}
		homes[str(seed)]=home

func ground(p: Vector2) -> float:
	return maxf(0.0,float(view.display_height(p.x,p.y)))

func nearest_person(p: Vector2,people: Array) -> Variant:
	var best: Variant=null;var best_d:=INF
	for q: Vector2 in people:
		var d:=q.distance_to(p)
		if d<best_d:best_d=d;best=q
	return best

func step_hen(hen: Dictionary,home: Dictionary,time: float,delta: float,nav,people: Array) -> void:
	var at: Vector2=hen.at;var anchor: Vector2=hen.anchor
	var person: Variant=nearest_person(at,people)
	var moving:=false;var speed:=0.0
	if person!=null and (person as Vector2).distance_to(at)<FLEE_RADIUS:hen.flee_until=time+0.9
	if time<float(hen.flee_until) and person!=null:
		# pageb eemale, kuid jääb oma hoovi lähedale
		var away:=(at-(person as Vector2)).normalized()
		var goal:=at+away*1.5
		if goal.distance_to(anchor)>3.5:goal=anchor+(goal-anchor).limit_length(3.5)
		hen.target=goal;speed=1.5
	elif time>=float(hen.next):
		hen.next=time+2.0+noise(int(time),int(hen.phase*100))*3.0
		var p:=anchor+Vector2.from_angle(noise(int(time*3.0),int(hen.phase*31))*TAU)*noise(int(time*5.0),7)*1.6
		hen.target=p if nav.is_open(p.x,p.y) else anchor
		speed=0.35
	var target: Vector2=hen.target
	if at.distance_to(target)>0.03:
		if speed==0.0:speed=0.35 if time>=float(hen.flee_until) else 1.5
		var next:=at.move_toward(target,speed*delta)
		if nav.is_open(next.x,next.y):at=next
		else:hen.target=at
		moving=true
		hen.heading=lerp_angle(float(hen.heading),atan2(target.x-at.x,target.y-at.y),minf(1.0,delta*10.0))
	hen.at=at
	var node: Node3D=hen.node
	var bob:=absf(sin(time*14.0+float(hen.phase)))*0.015 if moving else 0.0
	node.position=Vector3(at.x,ground(at)+bob,at.y);node.rotation.y=float(hen.heading)
	var fleeing:=time<float(hen.flee_until)
	var peck:=0.0 if moving else pow(maxf(0.0,sin(time*3.2+float(hen.phase))),6.0)
	(hen.neck as Node3D).rotation.x=peck*1.25+(0.25 if moving and not fleeing else 0.0)
	(hen.body as Node3D).rotation.x=peck*0.35
	for i in 2:
		var wing: Node3D=hen.wings[i]
		wing.rotation.z=(0.9+0.5*sin(time*30.0))*(1.0 if i==1 else -1.0) if fleeing else 0.0
		var leg: Node3D=hen.legs[i]
		leg.rotation.x=sin(time*16.0+i*PI)*0.6 if moving else 0.0

func step_dog(dog: Dictionary,time: float,delta: float,nav,people: Array,night: bool) -> void:
	var at: Vector2=dog.at;var bed: Vector2=dog.bed
	var person: Variant=nearest_person(at,people)
	var alert: bool=person!=null and (person as Vector2).distance_to(at)<DOG_ALERT
	var moving:=false
	if not night and not alert and time>=float(dog.next) and dog.mode=="rest":
		# käib hoovis nuuskimas ja tuleb tagasi
		var p:=bed+Vector2.from_angle(noise(int(time),3)*TAU)*(2.0+noise(int(time),5)*2.5)
		if nav.is_open(p.x,p.y):dog.target=p;dog.mode="roam"
		dog.next=time+45.0+noise(int(time),9)*40.0
	var target: Vector2=dog.target
	if dog.mode=="roam" and at.distance_to(target)<0.1:
		if target==bed:dog.mode="rest"
		else:dog.target=bed;target=bed
	if at.distance_to(target)>0.1 and not alert:
		var next:=at.move_toward(target,1.3*delta)
		if nav.is_open(next.x,next.y):at=next
		else:dog.target=bed
		moving=true
		dog.heading=lerp_angle(float(dog.heading),atan2(target.x-at.x,target.y-at.y),minf(1.0,delta*8.0))
	elif alert:
		dog.heading=lerp_angle(float(dog.heading),atan2((person as Vector2).x-at.x,(person as Vector2).y-at.y),minf(1.0,delta*5.0))
	dog.at=at
	var node: Node3D=dog.node
	var lying: bool=not moving and not alert
	node.position=Vector3(at.x,ground(at)-(0.16 if lying else 0.0),at.y)
	node.rotation.y=float(dog.heading)
	(node as Dog).pose(time,moving)
