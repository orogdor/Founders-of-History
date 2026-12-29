extends RefCounted
## Detail-only props. A real arrived worker's production state starts the
## motion; nothing here allocates labor, moves an agent, or creates goods.
const ROLES := {
	"saw":"saw", "master_workshop":"saw", "cartwright":"saw",
	"mason":"dress_stone", "weaver":"weave", "silk_weaver":"weave", "pottery_kiln":"pottery"
}
const DISTANCE_SQUARED := 104.0 * 104.0
const STAGE_LIMIT := 16
const REACH := .76
const FINISHES := {
	"oak": "785336", "endgrain": "b38a58", "leather": "654336", "steel": "9d9c8b",
	"stone": "9b917c", "fresh": "cbc0a2", "terracotta": "ad674b",
	"flint": "77746a", "bronze": "ad8150",
	"slip": "db9a68", "linen": "c0ad85", "warp": "d7c498", "blue": "426f78"
}
const PAINT := {
	"oak":"wood","endgrain":"wood","leather":"hide","stone":"stone","fresh":"stone",
	"terracotta":"earth","slip":"earth","linen":"weave","blue":"linen"
}
static var shared_meshes: Dictionary={}
static var finishes: Dictionary={}
var batches: Dictionary={}

static func valid_worker(worker: Dictionary, building: Dictionary) -> bool:
	var kind := str(worker.get("kind",""))
	return ROLES.has(kind) and kind==str(building.get("type","")) and building.get("ready",false) and not building.get("virtual",false) and not building.get("disabled",false) and float(building.get("hp",0))>0.0 and float(building.get("assigned",0))>0.0

static func in_production(worker: Dictionary, building: Dictionary) -> bool:
	return valid_worker(worker,building) and worker.get("visible",true) and worker.get("working",false) and not worker.get("moving",false) and not worker.get("offDuty",false) and float(worker.get("carried",0))<=0.0 and float(building.get("efficiency",0))>0.0

static func finish(key: String) -> Material:
	if not finishes.has(key):
		var material := StandardMaterial3D.new()
		material.resource_name=key
		material.albedo_color=Color(FINISHES[key])
		material.roughness=.51 if key in ["steel","bronze"] else .92
		material.metallic=.32 if key in ["steel","bronze"] else .0
		if PAINT.has(key):
			var path:="res://assets/painted/variants/%s_0.png"%PAINT[key]
			if ResourceLoader.exists(path):
				material.albedo_texture=load(path)
				material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				material.uv1_triplanar=true
				material.uv1_scale=Vector3.ONE*.95
				# Small props are already drawn against other weathered
				# game objects. Don't multiply the baked texture to black.
				material.albedo_color=material.albedo_color.lerp(Color.WHITE,.28)
		finishes[key]=material
	return finishes[key]

func append_shape(key: String, mesh: PrimitiveMesh, at: Vector3, turn:=Vector3.ZERO) -> void:
	if not batches.has(key):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(finish(key))
		batches[key]=surface
	var surface: SurfaceTool=batches[key]
	surface.append_from(mesh,0,Transform3D(Basis.from_euler(turn),at))

func box(key: String, at: Vector3, dimensions: Vector3, tilt:=0.0) -> void:
	var shape := BoxMesh.new()
	shape.size=dimensions
	append_shape(key,shape,at,Vector3(0,0,tilt))

func round_piece(key: String, at: Vector3, bottom: float, top: float, height: float, segments:=9) -> void:
	var shape := CylinderMesh.new()
	shape.radial_segments=segments
	shape.rings=1
	shape.bottom_radius=bottom
	shape.top_radius=top
	shape.height=height
	append_shape(key,shape,at)

func bake() -> ArrayMesh:
	var result := ArrayMesh.new()
	for tool: SurfaceTool in batches.values():
		tool.index()
		tool.commit(result)
	return result

func table(width: float, depth: float, height: float) -> void:
	for x: float in [-1,1]:
		for z: float in [-1,1]:
			box("oak",Vector3(x*(width*.5-.09),height*.47,z*(depth*.5-.075)),Vector3(.11,height*.94,.11),x*.04)
	box("oak",Vector3(0,height+.015,0),Vector3(width,.103,depth))
	box("endgrain",Vector3(0,height+.075,.012),Vector3(width*.98,.037,depth*.96))

func fixed(role: String) -> void:
	match role:
		"saw":
			table(1.05,.64,.65)
			for i in 2:
				var x:= -.082+.34*float(i)
				box("endgrain",Vector3(x,.779,0),Vector3(.29,.145,.50),i*.018)
			box("leather",Vector3(.085,.806,0),Vector3(.034,.012,.51))
			box("oak",Vector3(-.2,.793,-.22),Vector3(.34,.085,.065))
		"dress_stone":
			table(.79,.58,.57)
			box("stone",Vector3(.03,.744,0),Vector3(.54,.18,.38),-.02)
			box("fresh",Vector3(.03,.839,-.033),Vector3(.48,.04,.30),-.02)
			box("steel",Vector3(.106,.876,-.035),Vector3(.125,.035,.041),-.32)
			for i in 3:
				box("fresh",Vector3(-.32+.076*i,.681,.18-.057*i),Vector3(.063,.036,.048),i*.43)
		"weave":
			table(1.11,.56,.63)
			for x: float in [-.47,.47]:
				box("oak",Vector3(x,.825,.015),Vector3(.087,.25,.52))
			for z: float in [-.205,.239]:
				box("endgrain",Vector3(0,.962,z),Vector3(1.051,.105,.097))
			box("blue",Vector3(0,.935,.052),Vector3(.805,.029,.333))
			for i in 12:
				var x: float=(i-5.5)*.064
				box("warp",Vector3(x,.959,.007),Vector3(.013,.015,.42))
			for z: float in [-.103,.079,.153]:
				box("linen",Vector3(0,.961,z),Vector3(.80,.013,.018))
		"pottery":
			round_piece("oak",Vector3(0,.28,0),.36,.27,.54)
			round_piece("endgrain",Vector3(0,.586,0),.27,.28,.09)
			round_piece("terracotta",Vector3(-.29,.108,.33),.13,.14,.19)
			round_piece("slip",Vector3(-.29,.21,.33),.14,.115,.025)
			round_piece("terracotta",Vector3(.31,.08,.28),.105,.14,.14)

func moving(role: String) -> void:
	match role:
		"saw":
			# Narrow blade along the working stroke, with a large recognisable frame.
			box("steel",Vector3(0,.02,0),Vector3(.036,.105,.68))
			box("oak",Vector3(0,.34,0),Vector3(.048,.051,.77))
			for z: float in [-.35,.35]:
				box("oak",Vector3(0,.18,z),Vector3(.061,.34,.063),.08)
			box("leather",Vector3(0,.24,-.348),Vector3(.081,.16,.079))
		"dress_stone":
			for i in 3:
				box("fresh",Vector3((i-1)*.063,.015*(i%2),-.02*i),Vector3(.037,.045,.045),.28*i)
		"weave":
			box("oak",Vector3(0,.024,0),Vector3(.24,.065,.09))
			box("linen",Vector3(0,.047,0),Vector3(.118,.05,.077))
		"pottery":
			round_piece("oak",Vector3(0,.044,0),.32,.34,.08,12)
			round_piece("terracotta",Vector3(0,.138,0),.12,.154,.11)
			round_piece("terracotta",Vector3(0,.247,0),.156,.128,.116)
			round_piece("slip",Vector3(0,.321,0),.131,.15,.035)
			round_piece("leather",Vector3(0,.341,0),.11,.109,.009)
			# The wheel's wedge and a streak of slip make rotation visible.
			box("endgrain",Vector3(.232,.091,.012),Vector3(.127,.014,.078))
			box("slip",Vector3(.127,.25,.022),Vector3(.024,.068,.071),-.16)

static func mesh_for(role: String, tool: bool) -> ArrayMesh:
	var key:=role+("_tool" if tool else "_stand")
	if not shared_meshes.has(key):
		var art:=new()
		if tool:art.moving(role)
		else:art.fixed(role)
		shared_meshes[key]=art.bake()
	return shared_meshes[key]

static func create(role: String) -> Node3D:
	var root := Node3D.new()
	root.name="Workshop_"+role
	root.set_meta("role",role)
	var base := MeshInstance3D.new()
	base.name="Bench"
	base.mesh=mesh_for(role,false)
	root.add_child(base)
	var tool := MeshInstance3D.new()
	tool.name="Moving"
	tool.mesh=mesh_for(role,true)
	tool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(tool)
	pose(root,0.,0.,false)
	return root

static func set_period(stage: Node3D, age: int) -> void:
	var period:=clampi(age,0,2)
	if int(stage.get_meta("workshop_period",-1))==period:
		return
	stage.set_meta("workshop_period",period)
	var metal: String=["flint","bronze","steel"][period]
	for child: MeshInstance3D in stage.get_children():
		for i in child.mesh.get_surface_count():
			if child.mesh.surface_get_material(i).resource_name=="steel":
				child.set_surface_override_material(i,finish(metal))

static func pose(stage: Node3D, time: float, phase: float, active: bool) -> void:
	var role: String=stage.get_meta("role")
	var tool := stage.get_node("Moving") as Node3D
	var wave:=sin(phase*TAU)
	match role:
		"saw":
			tool.position=Vector3(.085,.866,(.21*wave if active else .0))
			tool.rotation.x=.06*wave if active else -.34
		"dress_stone":
			var strike:=clampf((phase-.60)/.18,0.,1.)
			tool.visible=active and phase>=.60 and phase<.78
			tool.position=Vector3(.06+strike*.26,.85+sin(strike*PI)*.21,-.08)
			tool.rotation.y=phase*TAU*1.6
		"weave":
			var pass_through:=smoothstep(.0,.30,phase)-smoothstep(.58,.88,phase)
			tool.position=Vector3(-.372+.744*pass_through if active else -.372,.968,.022)
		"pottery":
			tool.position.y=.625
			if active:
				# Use absolute simulation time, never wall time. A paused or
				# off-screen frame cannot silently advance per-frame state.
				tool.rotation.y=fposmod(time*(2.5 if int(stage.get_meta("workshop_period",0))==0 else 5.2),TAU)

static func phase_of(actor: Node3D, role: String, time: float) -> Vector2:
	var player: AnimationPlayer=actor.get_meta("human_player") if actor.has_meta("human_player") else null
	if is_instance_valid(player) and player.has_animation("activity_"+role):
		if String(player.current_animation)!="activity_"+role:
			return Vector2.ZERO
		return Vector2(player.current_animation_position/maxf(.001,player.current_animation_length),1.0)
	var seed:=int(actor.get_meta("human_seed",0))
	var period: float = {"saw":1.1,"dress_stone":1.5,"weave":2.4,"pottery":2.4,"sew":2.2}.get(role,2.)
	return Vector2(fposmod(time/period+float(posmod(seed,137))/137.0,1.0),1.0)

static func building_for(key: String, buildings: Array) -> Dictionary:
	if not key.begins_with("job:") or not key.trim_prefix("job:").is_valid_int():
		return {}
	var index:=int(key.trim_prefix("job:"))
	return buildings[index] if index>=0 and index<buildings.size() else {}

static func near_camera(owner: Node3D, at: Vector3) -> bool:
	if not owner.is_inside_tree():
		return false
	var camera:=owner.get_viewport().get_camera_3d()
	if camera==null:
		return true
	var point:=owner.to_global(at+Vector3.UP*.60)
	return camera.global_position.distance_squared_to(point)<DISTANCE_SQUARED and camera.is_position_in_frustum(point)

static func clear_stale(owner: Node3D, stages: Dictionary, workers: Dictionary, buildings: Array) -> void:
	for key: String in stages.keys():
		var stage: Node3D=stages[key]
		var worker: Dictionary=workers.get(key,{})
		# Building indices are reused after demolition. The same "job:4"
		# may now belong to a loom instead of the former potter's wheel.
		if not is_instance_valid(stage) or not valid_worker(worker,building_for(key,buildings)) or stage.get_meta("role","")!=ROLES[worker.kind]:
			if is_instance_valid(stage):
				stage.hide()
				stage.queue_free()
			stages.erase(key)
			continue
		stage.visible=near_camera(owner,stage.position)
		if stage.visible and (worker.get("offDuty",false) or not worker.get("visible",true)) and bool(stage.get_meta("working",false)):
			pose(stage,0.,0.,false)
			stage.set_meta("working",false)

static func choose_site(standing: Vector3, heading: float, nav: Variant, height_at: Callable) -> Variant:
	var origin:=Vector2(standing.x,standing.z)
	var front:=Vector2(sin(heading),cos(heading))
	var side:=Vector2(front.y,-front.x)
	for reach: float in [REACH,.53,.42]:
		var at:=origin+front*reach
		if nav!=null and not nav.is_open(at.x,at.y):
			continue
		var y:=float(height_at.call(at.x,at.y))
		var left:=at-side*.44
		var right:=at+side*.44
		if maxf(absf(float(height_at.call(left.x,left.y))-y),absf(float(height_at.call(right.x,right.y))-y))>.31:
			continue
		return Vector3(at.x,y,at.y)
	return null

static func room_for_stage(owner: Node3D, stages: Dictionary) -> bool:
	if stages.size()<STAGE_LIMIT:
		return true
	# A large town should not keep its first sixteen stations forever.
	# Reuse the visible budget after the camera leaves an older workshop.
	for key: String in stages.keys():
		var old: Node3D=stages[key]
		if is_instance_valid(old) and near_camera(owner,old.position):
			continue
		if is_instance_valid(old):
			old.hide()
			old.queue_free()
		stages.erase(key)
		return true
	return false

static func update(owner: Node3D, stages: Dictionary, actor: Node3D, key: String, worker: Dictionary, buildings: Array, time: float, nav: Variant, height_at: Callable, walking:=false) -> bool:
	if not ROLES.has(str(worker.get("kind",""))):
		return false
	var role: String=ROLES[worker.kind]
	var building:=building_for(key,buildings)
	var active:=not walking and in_production(worker,building)
	var stage: Node3D=stages.get(key)
	var standing:=Vector3(float(worker.x),actor.position.y,float(worker.z))
	if active and (not is_instance_valid(stage) or (stage.get_meta("worker_position") as Vector3).distance_squared_to(standing)>.36):
		var spot: Variant=choose_site(standing,float(worker.get("heading",0)),nav,height_at) if near_camera(owner,standing) else null
		if spot!=null and (is_instance_valid(stage) or room_for_stage(owner,stages)):
			if not is_instance_valid(stage):
				stage=create(role)
				owner.add_child(stage)
				stages[key]=stage
			stage.position=spot
			stage.rotation.y=float(worker.get("heading",0))
			stage.set_meta("worker_position",standing)
		else:active=false
	if not is_instance_valid(stage) or not near_camera(owner,stage.position):
		return false
	set_period(stage,int(actor.get_meta("human_era",0)))
	var phase:=phase_of(actor,role,time) if active else Vector2.ZERO
	pose(stage,time,phase.x,phase.y>0.0)
	stage.set_meta("working",phase.y>0.0)
	# Potters already use bare hands. Hide the generic stone tool only for
	# crafts whose moving prop is the actual tool at this station.
	return active and role in ["saw","weave"]
