extends Node3D
## Kaardi elu detailvaates (ainult välimus; simulatsiooni ega salvestust ei mõjuta).
##
## - Liblikad lendlevad päeval kevadel ja suvel kuival maal kaamera ümber.
## - Jaaniussid helendavad suveöödel madalal rohu kohal.
## - Linnuparv (kuldnokad, talvel varesed) keerleb päeval maastiku kohal ja paisub ning tõmbub kokku.
## - Kalad hüppavad sügavamas vees, veepinnale jääb laiuv ring (talvel külmas kliimas mitte).
##
## Kõik olendid on kaamera ümber (umbes 25 m raadiuses), nii et kulu on ühesugune igas vaates.
## Liblikad, jaaniussid ja linnud on MultiMeshid: lennuteed ja tiivalöögid arvutab varjutaja
## (scripts/ambient_life.gdshader), protsessor seab ainult ankrud ja kella. Vihmaga ja külmas
## kliimas putukaid ei ole. Kell seisab, kui mäng on peatatud.

const SHADER:=preload("res://scripts/ambient_life.gdshader")
const Terrain:=preload("res://scripts/detail_terrain.gd")
const BUTTERFLIES:=18
const FIREFLIES:=48
const BIRDS:=26
const RADIUS:=22.0
const COLD:=["snow","snow_mountain","tundra","taiga"]
const NO_INSECTS:=["snow","snow_mountain","tundra","sea","desert","mesa"]

var view: Node3D            # detail_view (display_height, heights, visual_heights)
var clock:=0.0
var butterflies: MultiMeshInstance3D
var fireflies: MultiMeshInstance3D
var birds: MultiMeshInstance3D
var anchored_at:=Vector3(INF,0,INF)
var rng:=RandomNumberGenerator.new()
var flock_angle:=0.0
var fish: Array=[]          # [{fish, ring, at, dir, age}]
var next_fish:=2.0
var fish_mesh: Mesh
var fish_material: StandardMaterial3D
var ring_material: StandardMaterial3D
var fish_ring_mesh: TorusMesh
var state: Dictionary={}    # viimase sammu otsused (proovide jaoks)

func _ready() -> void:
	rng.seed=90127
	butterflies=swarm(butterfly_mesh(),BUTTERFLIES,0)
	fireflies=swarm(firefly_mesh(),FIREFLIES,1)
	birds=swarm(bird_mesh(),BIRDS,2)
	for i in BIRDS:
		var slot:=Vector3(rng.randf_range(-1,1),rng.randf_range(-0.3,0.3),rng.randf_range(-1,1)).normalized()*rng.randf_range(1.0,7.5)
		birds.multimesh.set_instance_transform(i,Transform3D(Basis(),Vector3(slot.x,slot.y*0.5,slot.z)))
		birds.multimesh.set_instance_custom_data(i,Color(rng.randf(),0,0,0))
	fish_mesh=fish_shape()
	fish_material=StandardMaterial3D.new();fish_material.vertex_color_use_as_albedo=true;fish_material.metallic=0.5;fish_material.roughness=0.35
	fish_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	ring_material=StandardMaterial3D.new();ring_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;ring_material.albedo_color=Color(1,1,1,0.5)

## Kala: voolujooneline keha (Z-telg, nina +Z) ja sabauim; seljapool tumedam (tipuvärv).
static func fish_shape() -> ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:=[[0.21,0.0],[0.15,0.035],[0.05,0.055],[-0.07,0.045],[-0.15,0.022],[-0.19,0.0]]
	var sides:=8
	for i in rings.size()-1:
		for k in sides:
			var quad: Array=[]
			for corner in [[i,k],[i+1,k],[i+1,k+1],[i,k+1]]:
				var ring: Array=rings[corner[0]];var a:=TAU*float(corner[1])/sides
				quad.append(Vector3(cos(a)*float(ring[1])*0.8,sin(a)*float(ring[1]),float(ring[0])))
			for c in [0,1,2,0,2,3]:
				var p: Vector3=quad[c]
				st.set_color(Color(0.25,0.32,0.34) if p.y>0.01 else Color(0.82,0.85,0.86));st.set_normal(Vector3(p.x,p.y,0).normalized() if Vector2(p.x,p.y).length()>0.001 else Vector3.BACK);st.add_vertex(p)
	for p: Vector3 in [Vector3(0,0,-0.17),Vector3(0,0.07,-0.27),Vector3(0,-0.07,-0.27)]:
		st.set_color(Color(0.3,0.36,0.38));st.set_normal(Vector3.RIGHT);st.add_vertex(p)
	return st.commit()

func swarm(mesh: Mesh,count: int,kind: int) -> MultiMeshInstance3D:
	var node:=MultiMeshInstance3D.new()
	var multi:=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D;multi.use_custom_data=true
	multi.mesh=mesh;multi.instance_count=count;multi.visible_instance_count=0
	node.multimesh=multi
	var material:=ShaderMaterial.new();material.shader=SHADER;material.set_shader_parameter("kind",kind)
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# varjutaja viib olendid ankrust eemale (lind parve juurde): ära lõika neid vaatest välja
	node.custom_aabb=AABB(Vector3(-400,-50,-400),Vector3(800,200,800))
	add_child(node)
	return node

## Liblikas: kaks tiiba keha (Z-telg) kõrval, UV.x -1..1 üle tiibade (tiibade siruulatus 0,4 m).
static func butterfly_mesh() -> ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0,1.0]:
		# veidi suurem kui päriselt, et detailvaate kauguselt paistaks
		var quad:=[Vector3(0,0,-0.11),Vector3(0.2*side,0,-0.11),Vector3(0.2*side,0,0.11),Vector3(0,0,0.11)]
		for corner in [0,1,2,0,2,3]:
			var p: Vector3=quad[corner]
			st.set_uv(Vector2(p.x/0.2,(p.z+0.11)/0.22));st.set_normal(Vector3.UP);st.add_vertex(p)
	return st.commit()

static func firefly_mesh() -> ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad:=[Vector2(-0.5,-0.5),Vector2(0.5,-0.5),Vector2(0.5,0.5),Vector2(-0.5,0.5)]
	for corner in [0,1,2,0,2,3]:
		var p: Vector2=quad[corner]
		st.set_uv(p+Vector2(0.5,0.5));st.set_normal(Vector3.BACK);st.add_vertex(Vector3(p.x,p.y,0))
	return st.commit()

## Lind: kitsas keha ja kaks kolmnurktiiba (tiivaotsad x = ±0.32).
static func bird_mesh() -> ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris:=[
		[Vector3(0,0,0.16),Vector3(-0.03,0,0),Vector3(0,0,-0.12)],[Vector3(0,0,0.16),Vector3(0,0,-0.12),Vector3(0.03,0,0)],
		[Vector3(-0.02,0,0.05),Vector3(-0.32,0,-0.06),Vector3(-0.02,0,-0.05)],[Vector3(0.02,0,0.05),Vector3(0.02,0,-0.05),Vector3(0.32,0,-0.06)],
		[Vector3(0,0,-0.10),Vector3(-0.06,0,-0.2),Vector3(0.06,0,-0.2)]]
	for tri in tris:
		for p: Vector3 in tri:
			st.set_normal(Vector3.UP);st.set_uv(Vector2(p.x,p.z));st.add_vertex(p)
	return st.commit()

func dry(x: float,z: float) -> bool:
	return Terrain.contains_local(Vector2(x,z)) and Terrain.dry_ground(view.heights,view.visual_heights,x,z)

func deep_water(x: float,z: float) -> bool:
	return Terrain.contains_local(Vector2(x,z)) and not Terrain.dry_ground(view.heights,view.visual_heights,x,z) and view.display_height(x,z)<-0.45

## Ankrud kuivale maale kaamera ümber (uuesti, kui kaamera on liikunud kaugemale).
func anchor(center: Vector3) -> void:
	anchored_at=center
	for pair in [[butterflies,BUTTERFLIES,1.0],[fireflies,FIREFLIES,1.4]]:
		var node: MultiMeshInstance3D=pair[0]
		var placed:=0
		var spots:=PackedVector3Array()   # ankrud ka protsessori poolel (proovid; MultiMesh ei pruugi neid tagasi anda)
		var tries:=int(pair[1])*8
		for attempt in tries:
			if placed>=int(pair[1]):break
			# kui kaamera all on vesi, otsitakse kuiva maad kaugemalt (kuni 2x raadius)
			var a:=rng.randf()*TAU;var r:=sqrt(rng.randf())*RADIUS*(1.0+float(attempt)/float(tries))
			var x:=center.x+cos(a)*r;var z:=center.z+sin(a)*r
			if not dry(x,z):continue
			var spot:=Vector3(x,view.display_height(x,z),z);spots.append(spot)
			node.multimesh.set_instance_transform(placed,Transform3D(Basis(),spot))
			node.multimesh.set_instance_custom_data(placed,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf_range(0.6,1.8)*float(pair[2])))
			placed+=1
		node.set_meta("placed",placed);node.set_meta("anchors",spots)

## hour: 0..24, season: 0 kevad, 1 suvi, 2 sügis, 3 talv; wet: sademete tugevus 0..1.
func step(dt: float,hour: float,season: int,wet: float,biome: String,temperature: float,center: Vector3) -> void:
	if view==null:return
	clock+=dt
	var cold: bool=biome in COLD or temperature<0.24
	var insects: bool=not biome in NO_INSECTS and not cold and wet<0.2
	var day: bool=hour>=8.0 and hour<19.5
	var night_glow:=clampf(1.0-absf(fposmod(hour+12.0,24.0)-12.0)/3.2,0.0,1.0)   # 0 päeval, 1 südaööl
	var show_butterflies: bool=insects and day and season in [0,1]
	var show_fireflies: bool=insects and season==1 and night_glow>0.05
	var show_birds: bool=hour>=6.0 and hour<20.5 and wet<0.5 and biome!="sea"
	var show_fish: bool=not (cold and season==3)
	state={"butterflies":show_butterflies,"fireflies":show_fireflies,"birds":show_birds,"fish":show_fish}
	if center.distance_to(anchored_at)>12.0:anchor(center)
	step_swarm(butterflies,int(butterflies.get_meta("placed",0)) if show_butterflies else 0)
	step_swarm(fireflies,int(fireflies.get_meta("placed",0)) if show_fireflies else 0)
	step_swarm(birds,BIRDS if show_birds else 0)
	if fireflies.multimesh.visible_instance_count>0:
		(fireflies.material_override as ShaderMaterial).set_shader_parameter("glow",night_glow)
	if show_birds:fly_flock(dt,center,season)
	update_fish(dt,center,show_fish)

# Hidden instances do not use their uniforms. Send the current time on
# the first visible frame so a swarm will never resume at a stale phase.
func step_swarm(node:MultiMeshInstance3D,count:int)->void:
	if node.multimesh.visible_instance_count!=count:node.multimesh.visible_instance_count=count
	if count>0:(node.material_override as ShaderMaterial).set_shader_parameter("clock",clock)

## Parv tiirleb kaamera ümber 20-34 m kaugusel, 10-16 m kõrgusel maast; talvel tumedad varesed.
func fly_flock(dt: float,center: Vector3,season: int) -> void:
	flock_angle+=dt*0.16
	var radius:=27.0+7.0*sin(clock*0.07)
	var at:=Vector3(center.x+cos(flock_angle)*radius,0,center.z+sin(flock_angle*1.3)*radius*0.7)
	var ground:=maxf(0.0,view.display_height(at.x,at.z)) if Terrain.contains_local(Vector2(at.x,at.z)) else 0.0
	at.y=ground+13.0+3.0*sin(clock*0.23)
	var ahead:=Vector2(-sin(flock_angle)*radius,cos(flock_angle*1.3)*1.3*radius*0.7)
	var material:=birds.material_override as ShaderMaterial
	material.set_shader_parameter("flock_center",at)
	material.set_shader_parameter("flock_heading",atan2(ahead.x,ahead.y))
	material.set_shader_parameter("flock_spread",1.0+0.45*sin(clock*0.31))

## Kala hüppab iga 4-9 s mõnes sügavas veekohas kaamera lähedal; hüppe ja maandumise kohal laiub ring.
func update_fish(dt: float,center: Vector3,allowed: bool) -> void:
	next_fish-=dt
	if allowed and next_fish<=0.0:
		next_fish=rng.randf_range(4.0,9.0)
		for attempt in 14:
			var a:=rng.randf()*TAU;var r:=rng.randf_range(3.0,RADIUS*1.3)
			var x:=center.x+cos(a)*r;var z:=center.z+sin(a)*r
			if deep_water(x,z):
				spawn_fish(Vector3(x,0.02,z),Vector2.from_angle(rng.randf()*TAU));break
	for i in range(fish.size()-1,-1,-1):
		var jump: Dictionary=fish[i]
		jump.age=float(jump.age)+dt
		var age: float=jump.age
		var body: MeshInstance3D=jump.fish
		var dir: Vector2=jump.dir;var at: Vector3=jump.at
		var f:=clampf(age/0.9,0.0,1.0)
		body.visible=age<0.9
		body.position=at+Vector3(dir.x,0,dir.y)*lerpf(-0.6,0.6,f)+Vector3.UP*sin(f*PI)*0.7
		body.rotation=Vector3(-cos(f*PI)*1.1,atan2(dir.x,dir.y),0)   # nina üles hüpates, alla sukeldudes
		for ring: MeshInstance3D in [jump.ring,jump.ring2]:
			var start:=0.0 if ring==jump.ring else 0.9
			var r:=clampf((age-start)/1.6,0.0,1.0)
			ring.visible=age>=start and r<1.0
			ring.scale=Vector3.ONE*(0.6+r*3.2)
			(ring.material_override as StandardMaterial3D).albedo_color.a=0.55*(1.0-r)
		if age>2.6:
			for node: Node in [body,jump.ring,jump.ring2]:node.queue_free()
			fish.remove_at(i)

func spawn_fish(at: Vector3,dir: Vector2) -> void:
	var body:=MeshInstance3D.new();body.mesh=fish_mesh;body.material_override=fish_material;add_child(body)
	body.scale=Vector3(1,1,1)
	if fish_ring_mesh==null:
		fish_ring_mesh=TorusMesh.new()
		fish_ring_mesh.inner_radius=0.16;fish_ring_mesh.outer_radius=0.2;fish_ring_mesh.rings=24;fish_ring_mesh.ring_segments=4
	var rings: Array=[]
	for k in 2:
		var ring:=MeshInstance3D.new()
		ring.mesh=fish_ring_mesh;ring.material_override=ring_material.duplicate();ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position=at+Vector3(dir.x,0,dir.y)*(-0.6 if k==0 else 0.6);add_child(ring);ring.visible=false;rings.append(ring)
	fish.append({"fish":body,"ring":rings[0],"ring2":rings[1],"at":at,"dir":dir,"age":0.0})
