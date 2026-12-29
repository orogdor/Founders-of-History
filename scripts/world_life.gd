extends Node3D
## Signs of life on the campaign map: grazing herds, fish shoals with gulls, whales,
## flocks on the move, smoke over mines and slow cloud shadows. Presentation only.
## Herds stand where the tile has game and shoals where it has fish; nothing here is
## counted, hunted or saved.

const Grid:=preload("res://scripts/campaign_grid.gd")
const Terrain:=preload("res://scripts/world_terrain.gd")
const Art:=preload("res://scripts/resource_art.gd")
const HERDS:={"forest":["moose","boar","bear"],"taiga":["moose","wolf","reindeer"],"tundra":["reindeer"],"snow":["polar_bear"],"steppe":["horse","bison","antelope"],"grassland":["horse","bison"],"desert":["camel"],"mesa":["antelope"],"jungle":["elephant","tiger"],"lush_river":["bison","elephant"]}
const COATS:={"horse":"8d6b48","bison":"6b5039","camel":"c4a271","reindeer":"9b8c7a","moose":"6f5b47","elephant":"918c87","boar":"655749","bear":"5f4a39","polar_bear":"e6e3d8","wolf":"8c8b88","tiger":"c78b48","antelope":"b78a59"}
const LONERS:=["bear","tiger","polar_bear","wolf","moose"]
const LAST_ZOOM:=34.0
const SMOKE_ZOOM:=60.0
var host: Node
const Activity=preload("res://scripts/atlas_activity.gd")
var activity:=Activity.new()
var stamp:=""
var clock:=0.0
var layers: Dictionary={}
var animals: Array=[]
var shoals: Array=[]
var whales: Array=[]
var fires: Array=[]
var rows: Array=[]
var columns:=Vector2i.ZERO
var smoke: MultiMeshInstance3D
var flock:=[]
var shadows: MeshInstance3D
static var meshes: Dictionary={}

static func random(c: int,r: int,seed: int,salt: int) -> float:
	return float(hash(Vector4i(c,r,seed,salt))&0xffff)/65536.0

func _process(delta: float) -> void:
	if host==null or host.game.is_empty() or host.world_mesh_samples==null:return
	visible=not host.detail_mode and host.battle_view==null
	if not visible:return
	clock+=delta
	if clock>.5 or activity.last_vision!=int(host.game.get("visionRevision",0)):
		clock=0.0
		var old:=activity.plumes.duplicate()
		activity.sample(self)
		survey()
		if old!=activity.plumes:puff()
	look()
	var now:float=host.elapsed
	animate(now)
	cover(now)

func known(c: int,r: int) -> bool:
	return host.reveal_all or host.game.explored[0].has("%d:%d"%[c,r])

func spot(at: Vector2,lift:=0.0) -> Vector3:
	return Vector3((at.x-Grid.WORLD_CENTER_X)*.04,maxf(Terrain.OCEAN_Y,Terrain.mesh_elevation(host.world_mesh_samples,at.x,at.y))+lift,(at.y-Grid.WORLD_CENTER_Z)*.04)

## Choose what lives near the camera. The choice depends only on the map.
func survey() -> void:
	var c:=floori(host.camera_target.x/host.CELL_SIZE+Grid.COLS/2.0);var r:=floori(host.camera_target.z/host.CELL_SIZE+Grid.ROWS/2.0)
	var reach:=clampi(ceili(host.zoom*.62)+2,6,24)
	var next:="%d:%d:%d:%s:%d"%[c/3,r/3,reach/3,host.game.get("visionRevision",0),int(host.game.seed)]
	if next==stamp:return
	stamp=next;rows.clear()
	animals.clear();shoals.clear();whales.clear();fires.clear()
	if host.zoom>SMOKE_ZOOM+8.0:return
	var nature:Node=host.world_vegetation;nature.ensure_towns();nature.grounds.refresh()
	for tile:Vector2i in nature.grounds.towns:
		if maxi(absi(tile.x-c),absi(tile.y-r))>reach+2 or not known(tile.x,tile.y):continue
		for place:Dictionary in nature.grounds.for_tile(tile.x,tile.y):
			if place.worked:fires.append(place.at+Vector2(sin(place.yaw),cos(place.yaw))*place.radius*(.52 if place.hill else .60))
	puff()
	columns=Vector2i(maxi(0,c-reach),mini(Grid.COLS,c+reach+1))
	for z in range(maxi(0,r-reach),mini(Grid.ROWS,r+reach+1)):rows.append(z)
	rows.sort_custom(func(a,b):return absi(a-r)<absi(b-r))

## A jump across the map meets many tiles for the first time, so rows are looked over
## within a small part of each frame, nearest first.
func look(budget:=1500) -> void:
	var from:=Time.get_ticks_usec()
	while not rows.is_empty() and Time.get_ticks_usec()-from<budget:row(rows.pop_front())

func row(z: int) -> void:
	var seed:=int(host.game.seed);var nature:Node=host.world_vegetation
	for x in range(columns.x,columns.y):
		if not known(x,z):continue
		var cell:Dictionary=host.grid[z*Grid.COLS+x];var roll:=random(x,z,seed,41)
		if not cell.land:
			if x<3 or z<3 or x>Grid.COLS-4 or z>Grid.ROWS-4:continue
			if cell.get("deposits",{}).get("fish",false) and roll>.80 and shoals.size()<14:shoals.append({"at":Grid.center(x,z)+Vector2(random(x,z,seed,42)-.5,random(x,z,seed,43)-.5)*24.0,"phase":roll*97.0})
			elif roll<.022 and float(cell.h)<-7.0 and whales.size()<4:whales.append({"at":Grid.center(x,z),"phase":roll*4100.0,"turn":random(x,z,seed,44)*TAU})
			continue
		if roll<.90 or cell.get("mountain",false) or cell.get("river",false) or animals.size()>150:continue
		host.city_cell_data({"c":x,"r":z})
		if not cell.get("deposits",{}).get("game",false) or nature.grounds.towns.has(Vector2i(x,z)) or not nature.grounds.over(Vector2i(x,z)).is_empty():continue
		var kinds:Array=HERDS.get(str(host.visual_biome(z*Grid.COLS+x)).trim_prefix("coastal_"),[])
		if kinds.is_empty():continue
		var kind:String=kinds[floori(random(x,z,seed,45)*kinds.size())]
		var middle:=Grid.center(x,z)+Vector2(random(x,z,seed,46)-.5,random(x,z,seed,47)-.5)*16.0
		for i in (1+int(roll>.96) if kind in LONERS else 4+floori(random(x,z,seed,48)*5.0)):
			var home:=middle+Vector2.from_angle(i*2.4+roll*40.0)*(2.4*sqrt(float(i))+1.0)
			if nature.near_town(home) or nature.route_mask.near(home) or nature.near_river(home,x,z,2.0):continue
			animals.append({"kind":kind,"home":home,"phase":roll*61.0+i*1.7,"size":lerpf(.82,1.10,random(x*7+i,z,seed,49))*(.62 if i==3 else 1.0)})

## Thin smoke over the yards of working mines and plantations.
func puff() -> void:
	if smoke==null:
		smoke=MultiMeshInstance3D.new();smoke.name="WorkSmoke";var multi:=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D
		var kit:=SurfaceTool.new();kit.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 7:
			for corner:Vector2 in [Vector2(0,0),Vector2(0,1),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(1,0)]:
				kit.set_uv(corner);kit.set_uv2(Vector2(j/7.0,0));kit.add_vertex(Vector3(corner.x-.5,corner.y-.5,0))
		multi.mesh=kit.commit();smoke.multimesh=multi;smoke.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke.custom_aabb=AABB(Vector3(-400,-5,-400),Vector3(800,60,800))
		var paint:=ShaderMaterial.new();paint.shader=preload("res://scripts/work_smoke.gdshader");smoke.material_override=paint;add_child(smoke)
	var points:=fires+activity.plumes
	if smoke.multimesh.instance_count!=points.size():smoke.multimesh.instance_count=points.size()
	smoke.visible=not points.is_empty()
	for i in points.size():smoke.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,spot(points[i],.05)))

static func mesh(name: String) -> Mesh:
	if meshes.has(name):return meshes[name]
	var made:Mesh
	if name in Activity.TYPES:
		made=Activity.mesh(name)
	elif name=="whale" or name=="gull" or name=="fish" or name=="spout":
		var kit:=Art.Kit.new()
		if name=="whale":
			kit.blob(Vector3(0,.0,0),Vector3(2.6,.72,.80),Color("6f8b9c"),Art.CLOTH,0,5,9,1,.04)
			kit.blob(Vector3(.4,-.20,0),Vector3(2.1,.55,.72),Color("c9d2d2"),Art.CLOTH,0,4,8,2,.03)
			kit.pole(Vector3(-2.2,.05,0),Vector3(-3.5,.42,0),.34,.10,Color("6f8b9c"),7,Art.CLOTH)
			for side:float in [-1.0,1.0]:
				kit.leaf(Vector3(-3.35,.40,0),Vector3(-4.3,.62,side*1.15),Vector3(-3.75,.50,side*.15),Color("5d7a8c"),0)
				kit.leaf(Vector3(.9,-.05,side*.6),Vector3(.1,-.15,side*1.7),Vector3(.35,-.05,side*.6),Color("5d7a8c"),0)
			kit.leaf(Vector3(-.9,.62,0),Vector3(-1.5,1.05,0),Vector3(-1.5,.55,0),Color("5d7a8c"),0)
		elif name=="gull":
			kit.blob(Vector3.ZERO,Vector3(.42,.13,.14),Color("f4f4ee"),Art.CLOTH,0,3,6,0,0)
			for side:float in [-1.0,1.0]:kit.leaf(Vector3(.18,.04,side*.08),Vector3(-.05,.14,side*1.15),Vector3(-.20,.04,side*.08),Color("dfe5e6"),0)
		elif name=="fish":
			kit.blob(Vector3.ZERO,Vector3(.52,.20,.12),Color("8fb3c0"),Art.CLOTH,0,3,6,0,0)
			for side:float in [-1.0,1.0]:kit.leaf(Vector3(-.42,0,0),Vector3(-.80,side*.24,0),Vector3(-.70,0,0),Color("6f95a6"),0)
		else:
			for i in 7:kit.leaf(Vector3.ZERO,Vector3(cos(i*.9)*.28,1.5+.3*(i%3),sin(i*.9)*.28),Vector3(cos(i*.9+.5)*.34,1.3,sin(i*.9+.5)*.34),Color("eef6f8"),0)
		made=kit.finish(Art.material(false,true))
	else:
		# The baked coats are nearly black under the open light of this map.
		var arrays:Array=load("res://assets/living_atlas/"+name+".res").surface_get_arrays(0);var tone:=Color(COATS[name]).srgb_to_linear()
		var inks:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
		for i in inks.size():
			var ink:=inks[i];var light:=clampf(.95+ink.get_luminance()*3.0,.95,1.9)
			inks[i]=Color(tone.r*light,tone.g*light,tone.b*light).lerp(ink,.18)
		arrays[Mesh.ARRAY_COLOR]=inks;arrays[Mesh.ARRAY_TANGENT]=null
		var painted:=ArrayMesh.new();painted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);made=painted
		var coat:=StandardMaterial3D.new();coat.vertex_color_use_as_albedo=true;coat.roughness=.92
		made.surface_set_material(0,coat)
	meshes[name]=made
	return made

func layer(name: String,count: int) -> MultiMesh:
	if not layers.has(name):
		var node:=MultiMeshInstance3D.new();var multi:=MultiMesh.new()
		multi.transform_format=MultiMesh.TRANSFORM_3D;multi.mesh=mesh(name);node.multimesh=multi
		node.custom_aabb=AABB(Vector3(-400,-5,-400),Vector3(800,60,800));add_child(node);layers[name]=node
	var held:MultiMesh=layers[name].multimesh
	if held.instance_count<count:held.instance_count=maxi(count,held.instance_count*2)
	held.visible_instance_count=count
	return held

func animate(now: float) -> void:
	var far:bool=host.zoom>LAST_ZOOM
	var grow:float=clampf(host.zoom/16.0,.75,1.9)
	var lists:={}
	if not far:
		for beast:Dictionary in animals:
			if not lists.has(beast.kind):lists[beast.kind]=[]
			# Graze, then walk a few steps; the herd drifts round its pasture.
			var t:float=now*.045+beast.phase;var stride:=floorf(t)+smoothstep(.55,1.0,t-floorf(t))
			var at:Vector2=beast.home+Vector2(sin(stride*1.9+beast.phase),cos(stride*1.3+beast.phase*.7))*2.1
			var turn:float=stride*2.3+beast.phase;var moving:=smoothstep(.55,.62,t-floorf(t))*(1.0-smoothstep(.93,1.0,t-floorf(t)))
			var size:float=.185*beast.size*grow*(1.35 if beast.kind=="elephant" else 1.0)
			var frame:=Basis(Vector3.UP,turn)*Basis(Vector3.BACK,.05*sin(now*7.0+beast.phase*3.0)*moving-.04*(1.0-moving))
			lists[beast.kind].append(Transform3D(frame.scaled(Vector3.ONE*size),spot(at,.004+.006*absf(sin(now*7.0+beast.phase))*moving)))
		var gulls:=[];var fish:=[];var backs:=[];var spouts:=[]
		for shoal:Dictionary in shoals:
			for i in 4:
				var t:float=now*(.42+.05*i)+shoal.phase+i*1.9;var ring:=3.2+i*1.1
				var at:Vector2=shoal.at+Vector2(cos(t),sin(t))*ring
				gulls.append(Transform3D((Basis(Vector3.UP,-t-PI*.5)*Basis(Vector3.RIGHT,.32)).scaled(Vector3(1,1.0+1.6*sin(now*6.5+i*2.0),1)*.075*grow),spot(at,.20+.05*sin(t*1.7+i))))
			for i in 3:
				var t:=fposmod(now*.36+shoal.phase+i*.37,1.0)
				if t>.45:continue
				var u:=t/.45;var heading:float=shoal.phase+i*2.1+floorf(now*.36+shoal.phase+i*.37)
				var at:Vector2=shoal.at+Vector2.from_angle(heading*2.0)*2.6+Vector2.from_angle(heading)*(u-.5)*2.4
				fish.append(Transform3D((Basis(Vector3.UP,-heading)*Basis(Vector3.BACK,lerpf(.95,-.95,u))).scaled(Vector3.ONE*.085*grow),spot(at,.16*4.0*u*(1.0-u)*.75-.01)))
		for whale:Dictionary in whales:
			# One slow breath in forty seconds: rise, blow, dive.
			var t:=fposmod(now/40.0+whale.phase,1.0)
			var up:=smoothstep(.10,.20,t)*(1.0-smoothstep(.52,.64,t))
			if up<=.01:continue
			var heading:float=whale.turn+floorf(now/40.0+whale.phase)*1.1
			var at:Vector2=whale.at+Vector2.from_angle(heading)*(t-.35)*26.0
			var place:=spot(at,lerpf(-.13,.012,up)*grow)
			backs.append(Transform3D((Basis(Vector3.UP,-heading)*Basis(Vector3.BACK,.10*sin(t*22.0)-.35*smoothstep(.46,.62,t))).scaled(Vector3.ONE*.115*grow),place))
			var blow:=smoothstep(.22,.26,t)*(1.0-smoothstep(.30,.36,t))
			if blow>.02:spouts.append(Transform3D(Basis.from_scale(Vector3(1,blow,1)*.17*grow),place+Vector3(cos(heading),0,sin(heading))*.13*grow+Vector3.UP*.07*grow))
		lists.gull=gulls;lists.fish=fish;lists.whale=backs;lists.spout=spouts
	activity.draw(self,lists,now,grow)
	migrate(now,lists,grow)
	if smoke!=null:
		smoke.visible=smoke.multimesh.instance_count>0 and host.zoom<SMOKE_ZOOM
		smoke.material_override.set_shader_parameter("clock",now);smoke.material_override.set_shader_parameter("daylight",clampf(1.0-absf(host.daylight_hour()-13.0)/9.0,.0,1.0));smoke.material_override.set_shader_parameter("size",grow)
	for name:String in layers:
		if not lists.has(name) or lists[name].is_empty():layers[name].hide()
	for name:String in lists:
		if lists[name].is_empty():continue
		var multi:=layer(name,lists[name].size());layers[name].show()
		for i in lists[name].size():multi.set_instance_transform(i,lists[name][i])

## Two wedges of birds cross the view, high over the land.
func migrate(now: float,lists: Dictionary,grow: float) -> void:
	var hour:float=host.daylight_hour()
	if hour<6.0 or hour>20.0 or host.zoom>70.0:return
	var birds:=[];var span:float=maxf(18.0,host.zoom*1.5)
	for wedge in 2:
		var leg:=now*.011*(1.0+wedge*.35)+wedge*.47;var turn:=2.4*random(floori(leg),wedge,int(host.game.seed),50)-1.2+wedge*PI
		var along:=(fposmod(leg,1.0)-.5)*2.4*span;var heading:=Vector3(cos(turn),0,sin(turn));var side:=Vector3(-heading.z,0,heading.x)
		var middle:Vector3=Vector3(host.camera_target.x,0,host.camera_target.z)+heading*along+side*span*(random(floori(leg),wedge,int(host.game.seed),51)-.5)*.8
		for i in 11:
			var row:=(i+1)/2;var hand:=-1.0 if i%2 else 1.0
			var at:Vector3=middle-heading*row*.20*grow+side*hand*row*.15*grow+Vector3.UP*(host.zoom*.06+1.3+.03*sin(now*2.0+i))
			birds.append(Transform3D(Basis(Vector3.UP,-turn).scaled(Vector3(1,1.0+2.2*sin(now*7.0+i*.8),1)*.085*grow),at))
	lists.gull=lists.get("gull",[])+birds

func cover(now: float) -> void:
	if shadows==null:
		shadows=MeshInstance3D.new();shadows.name="CloudShadows";var plane:=PlaneMesh.new();plane.size=Vector2.ONE;shadows.mesh=plane
		var paint:=ShaderMaterial.new();paint.shader=preload("res://scripts/world_cloud_shadow.gdshader");paint.render_priority=6;shadows.material_override=paint
		shadows.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;shadows.extra_cull_margin=50.0;add_child(shadows)
	var wide:float=host.zoom*5.0+20.0
	shadows.scale=Vector3(wide,1,wide);shadows.position=Vector3(host.camera_target.x,0.0,host.camera_target.z)
	var hour:float=host.daylight_hour()
	var light:float=smoothstep(5.5,8.0,hour)*(1.0-smoothstep(18.0,20.5,hour))*(1.0-smoothstep(90.0,150.0,host.zoom))
	shadows.visible=light>.01
	shadows.material_override.set_shader_parameter("strength",light)
	shadows.material_override.set_shader_parameter("drift",now)
