extends Node3D
## Static furniture is batched per district and model on construction or
## age changes. Only flames, public lights and water use the frame clock.
const C=preload("res://scripts/civic_catalog.gd")
const Art=preload("res://scripts/civic_art.gd")
const Sounds=preload("res://scripts/civic_sounds.gd")
const Games=preload("res://scripts/civic_games.gd")
const Ground=preload("res://scripts/civic_ground.gd")
const SceneLight=preload("res://scripts/scene_light.gd")
const MAX_LIGHTS:=4
var city:Dictionary
var host:Node
var view:Node3D
var age:=-1
var revision:=-1
var next_change:=INF
var work_root:Node3D
var ground:Ground
var batches:Dictionary={}
var games:=Games.new()
var sounds:=Sounds.new()
var emitters:Array[Dictionary]=[]
var light_pool:Array[OmniLight3D]=[]
var fountains:Array[Dictionary]=[]
var goods:Node3D
var board:Node3D
var seal:Node3D
var board_check:=-INF
var sample:=-INF
var last_dark:=false
var terrain:Callable

func setup(owner_host:Node,ctx:Dictionary,local_view:Node3D)->void:
	host=owner_host
	city=ctx
	view=local_view
	terrain=view.display_height
	sync(float(host.game.time),int(host.game.ages[int(ctx.team)]),host.daylight_hour())

func _process(_delta:float)->void:
	if host==null or city.is_empty():return
	if not is_visible_in_tree() or host.paused or host.simulation_paused or host.menu_open:
		if not sounds.pool.is_empty():sounds.silence()
		if not is_visible_in_tree():return
	sync(float(host.game.time),int(host.game.ages[int(city.team)]),host.daylight_hour())

func sync(now:float,era:int,hour:float)->void:
	if age!=era or revision!=int(city.world.get("publicRevision",0)) or now>=next_change:
		rebuild(now,era)
	var night:=Art.dark(hour)
	if now==sample and night==last_dark:return
	sample=now
	last_dark=night
	if not emitters.is_empty():illuminate(now,night)
	if not fountains.is_empty():water(now)
	if goods!=null:goods.visible=C.market_hours(now)
	games.tick(now)
	if seal!=null and now>=board_check and host!=null:
		board_check=now+2.
		seal.visible=host.game.get("heroQuestsV1",{}).get("quests",[]).any(func(q):return q.status=="posted" and int(q.city)==int(city.id))

func floor_at(point:Vector2,y:float)->float:
	return ground.floor_at(point,y) if ground!=null else y

func batch(key:String,where:Vector3,yaw:=0.,basis:Variant=null)->void:
	if not batches.has(key):batches[key]=[]
	batches[key].append(Transform3D(Basis(Vector3.UP,yaw) if basis==null else basis,where))

func finish_batches()->void:
	for key:String in batches:
		var list:Array=batches[key]
		var draw:=MultiMeshInstance3D.new()
		draw.name=key.capitalize()+"Group"
		var mesh:=MultiMesh.new()
		mesh.transform_format=MultiMesh.TRANSFORM_3D
		mesh.mesh=Art.mesh(key,age)
		mesh.instance_count=list.size()
		for i in list.size():mesh.set_instance_transform(i,list[i])
		draw.multimesh=mesh
		draw.material_override=Art.pigment()
		if key=="lamp":SceneLight.post(draw)
		work_root.add_child(draw)
	batches.clear()

func rebuild(now:float,era:int)->void:
	if work_root!=null:
		work_root.visible=false
		work_root.queue_free()
	work_root=Node3D.new()
	add_child(work_root)
	next_change=INF
	age=clampi(era,0,6)
	revision=int(city.world.get("publicRevision",0))
	light_pool.clear()
	emitters.clear()
	fountains.clear()
	games=Games.new()
	board=null
	goods=null
	seal=null
	board_check=-INF
	sample=-INF
	if C.entries(city).is_empty():
		ground=null
		update_cover([])
		return
	ground=Ground.new(terrain,age)
	var segments:=[]
	for p:Dictionary in C.entries(city):
		if p.kind not in C.KINDS:continue
		if p.kind in C.LINES:
			var end:=Vector2(p.length*.5,0.)
			segments.append([C.at(p,-end),C.at(p,end),C.half(p).y+.15])
			if p.kind=="road":ground.street(p)
			else:fence(p)
			continue
		var point:=C.center(p)
		var finished:=C.ready(p,now)
		var y:=ground.foundation(p,finished)
		segments.append([point,point,6.54 if p.kind=="square" else C.half(p).length()])
		var position:=Vector3(point.x,y,point.y)
		if not finished:
			next_change=minf(next_change,p.readyAt)
			staging(p,y)
			continue
		if p.kind=="lamp":post(position,C.angle(p))
		elif p.kind=="play" and age in [3,4,5]:
			batch("lane",position,C.angle(p))
			games.lane(work_root,p,y,age)
		else:batch(p.kind,position,C.angle(p))
		if p.kind=="square":square(p,y)
	update_cover(segments)
	finish_batches()
	ground.draw(work_root)
	for i in mini(emitters.size(),MAX_LIGHTS):light_pool.append(Art.lamp(work_root,Vector3.ZERO,6.6))

func update_cover(segments:Array)->void:
	if view!=null and view.ground_cover!=null:view.ground_cover.set_public_paths(segments)

func fence(p:Dictionary)->void:
	var count:=maxi(1,roundi(p.length/2.))
	var span:=float(p.length)/count
	var at:=C.at(p,Vector2(-p.length*.5,0.))
	var prev:=ground.ground_point(at,0.)
	for i in count:
		var end:=ground.ground_point(C.at(p,Vector2((i+1)*span-p.length*.5,0.)),0.)
		var basis:=Basis(Vector3.UP,C.angle(p))
		basis.x=(end-prev)*.502
		batch(p.kind,(end+prev)*.5,0.,basis)
		prev=end

func staging(p:Dictionary,y:float)->void:
	# Stakes and stacked supplies persist while a square is being built.
	for k in 6:
		var a:=k*TAU/6.
		var q:=C.at(p,Vector2.RIGHT.rotated(-a)*3.94)
		batch("timber",Vector3(q.x,y,q.y),C.angle(p)+a+PI/2.)
	for i in 3:
		batch("stone",Vector3(p.x,y,p.z+(i-1)*.53),0.,Basis.from_scale(Vector3(1.,.52,1.)))

func post(at:Vector3,yaw:float)->void:
	batch("lamp",at,yaw)
	var light:Vector3=at+Vector3.UP*C.LIGHT_HEIGHT[age]
	var glow:=Art.source(work_root,light,age<2,1.,age==6)
	emitters.append({"node":glow,"at":light,"hearth":false})

func square(p:Dictionary,y:float)->void:
	var center:=Vector3(p.x,y,p.z)
	for i in C.BENCH_COUNT:
		var q:=C.at(p,C.seat_offset(i))
		batch("seat",Vector3(q.x,y,q.y),atan2(p.x-q.x,p.z-q.y))
	for local:Vector2 in C.POSTS:
		var q:=C.at(p,local)
		post(Vector3(q.x,y,q.y),C.angle(p))
	var stall:=C.at(p,C.STAND)
	var base:=Vector3(stall.x,y,stall.y)
	if age==0:
		# A low stack of split logs occupies the future counter site.
		for i in 3:
			var facing:=Basis(Vector3.UP,C.angle(p))
			var log_pos:=base+facing*Vector3(0.,.236 if i==2 else 0.,.159 if i==1 else -.159 if i==0 else 0.)
			batch("seat",log_pos,0.,facing*Basis.from_scale(Vector3(.784,.57,.57)))
		var flame:=Art.source(work_root,center+Vector3.UP*.39,true,2.38)
		emitters.append({"node":flame,"at":center+Vector3.UP*1.14,"hearth":true})
	else:
		batch("stand",base,C.angle(p))
		goods=Art.instance(work_root,"goods",age,base,C.angle(p))
		var q:=C.at(p,C.BOARD)
		board=Art.instance(work_root,"board",age,Vector3(q.x,y,q.y),C.angle(p))
		seal=Art.source(board,Vector3(0.,2.52,0.),false,.72)
		seal.visible=false
	if age in [2,4,6]:fountain(center)

func fountain(center:Vector3)->void:
	# A small set of moving highlights traces each parabolic water jet.
	var drops:=MultiMeshInstance3D.new()
	var multi:=MultiMesh.new()
	var bead:=SphereMesh.new()
	bead.radius=.037
	bead.height=.122
	bead.radial_segments=6
	bead.rings=3
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.mesh=bead
	multi.instance_count=40
	drops.multimesh=multi
	drops.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.material_override=Art.luminous(Color("70b7c9"))
	drops.position=center
	work_root.add_child(drops)
	fountains.append({"node":drops,"mesh":multi})

func water(now:float)->void:
	var camera:=get_viewport().get_camera_3d()
	for source:Dictionary in fountains:
		if camera!=null and source.node.global_position.distance_squared_to(camera.global_position)>3600.:
			source.node.visible=false
			continue
		source.node.visible=true
		for i in 40:
			var a:=(i/10)*PI/2.+.57
			var t:=fposmod((i%10)*.1+now*(.91 if age==4 else 1.21),1.)
			var start:=Vector3(.51,2.21,0.) if age==4 else Vector3(.35,.91,0.) if age==2 else Vector3(.81,.53,0.)
			var end:=Vector3(.982 if age<6 else .431,.53,0.)
			var lift:=1.51 if age==6 else .39
			var q:=(start.lerp(end,t)+Vector3.UP*(4.*t*(1.-t)*lift)).rotated(Vector3.UP,a)
			var tangent:=(end-start+Vector3.UP*(4.*(1.-2.*t)*lift)).rotated(Vector3.UP,a)
			var basis:=Basis(Quaternion(Vector3.UP,tangent.normalized()))
			source.mesh.set_instance_transform(i,Transform3D(basis,q))

func illuminate(now:float,night:bool)->void:
	var camera:=get_viewport().get_camera_3d()
	var eye:=to_local(camera.global_position) if camera!=null else Vector3.ZERO
	var chosen:=[]
	for e:Dictionary in emitters:
		var enabled:bool=night or e.hearth
		e.node.visible=enabled
		if not enabled:continue
		e.distance=eye.distance_squared_to(e.at)
		if e.distance>=1600.:continue
		Art.flame(e.node,now,e.at.x)
		if e.hearth:
			if e.distance<625. and host!=null and not (host.paused or host.simulation_paused or host.menu_open):
				sounds.hearth(self,to_global(e.at),now)
			e.distance=0.
		var pos:=0
		while pos<chosen.size() and chosen[pos].distance<=e.distance:pos+=1
		if pos<MAX_LIGHTS:
			chosen.insert(pos,e)
			if chosen.size()>MAX_LIGHTS:chosen.pop_back()
	for i in light_pool.size():
		var lamp:=light_pool[i]
		lamp.visible=i<chosen.size()
		if lamp.visible:
			var e:Dictionary=chosen[i]
			lamp.position=e.at
			lamp.light_color=Color("ff9853") if e.hearth else Color("deeefe") if age==6 else Color("ffc279")
			lamp.omni_range=7.8 if e.hearth else 6.6
			lamp.light_energy=(2.65 if night else .71)+sin(now*8.)*.26 if e.hearth else 1.27

func hit_board(camera:Camera3D,screen:Vector2)->bool:
	if not is_instance_valid(board) or not board.is_visible_in_tree() or int(city.team)!=0:return false
	var ray:=board.global_transform.affine_inverse()
	var from:=ray*camera.project_ray_origin(screen)
	var aim:=ray.basis*camera.project_ray_normal(screen)
	return AABB(Vector3(-1.26,-.1,-.53),Vector3(2.52,2.77,1.06)).intersects_ray(from,aim)!=null
