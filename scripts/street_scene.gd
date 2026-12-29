extends Node3D
## A small, disposable layer on the focused tile. No stock, movement or
## production is simulated here. All locations are in the tile's local axes.
const Kit=preload("res://scripts/harbor_kit.gd")
const Door=preload("res://scripts/local_navigation.gd")
const Days=preload("res://scripts/town_days.gd")
const TINT:={"fish":"217e91","arts":"953954","trade":"c76b2c","study":"304f84","ore":"a04c37","farm":"88953b","arms":"912e22","hearth":"ae8256"}
const SOUNDS:={"railstation":"train","autofactory":"motor","airfield":"motor","dock":"surf","fisher":"gulls","market":"crowd","trading_post":"wheels","smith":"forge","bronze_foundry":"forge","inn":"inn","taberna":"inn","hall":"fire","stable":"hooves","orchard":"birds","lumber":"birds","farm":"birds","pasture":"hooves","barracks":"drill","shipyard":"hammer"}
var host:Node
var key:=0
var check_at:=-1.
var sites:Array=[]
var sources:Array=[]
var flock:Array=[]
var lamps:Array=[]
var gull_mesh:ArrayMesh
var roof_points:Array=[]
var phase:=0.
var age:=0
var navigator:Variant
var root:Node3D
var cursor:=0
var sound:=preload("res://scripts/street_sounds.gd").new()
var alert:=false

func active()->bool:
	return is_instance_valid(host) and host.detail_mode and host.detail_root==get_parent() and host.battle_view==null and not host.detail_loading_initial and is_visible_in_tree()

func refresh(city:Dictionary,era:int,nav=null)->void:
	if nav!=null and not is_same(navigator,nav):
		navigator=nav
		check_at=-1.
	var clock:=float(host.game.time)
	if clock>=check_at-1.5 and clock<check_at and age==era:return
	check_at=clock+1.5
	var buildings:Array=city.economy.buildings
	var pulse:Dictionary=city.get("townDays",{})
	if pulse.is_empty():pulse=Days.profile(city,era,clock)
	var and_now:=[city.c,city.r,era,buildings.size(),navigator!=null,pulse.kind,pulse.wealth,pulse.alarm,city.get("townPolicy",""),float(host.current_weather.get("cover",0.))>.22,float(host.current_weather.get("amount",0.))>.16]
	var selected:Array=[]
	var ambient:Array=[]
	var roofs:Array=[]
	var taken:={}
	for b:Dictionary in buildings:
		if not Days.usable(b):continue
		var t:String=b.type
		var kind:String=Days.KIND.get(t,"")
		if SOUNDS.has(t) and ambient.size()<36:
			if t not in ["smith","bronze_foundry","shipyard"] or float(b.get("assigned",0))>0.:
				ambient.append([SOUNDS[t],Vector2(b.x,b.z)])
		if t=="house" and roofs.size()<28:
			var material:=str(b.get("houseDesignV354",{}).get("roofMat","")).to_lower()
			roofs.append(["rain_soft" if material in ["reed","thatch","sod","turf","bark","earth"] or (material.is_empty() and era<2) else "rain_hard",Vector2(b.x,b.z)])
		if t!="hall" and t!="dock" and t!="house" and t not in ["market","trading_post","fisher"] and kind!=pulse.kind:continue
		if t=="house" and (and_now[-1] or and_now[-2] or pulse.alarm):continue
		if int(taken.get(t,0))>=(3 if t=="dock" else 2 if t=="house" else 1):continue
		taken[t]=int(taken.get(t,0))+1
		var landed:=t=="dock" and b.has("lastLandedAt") and clock-float(b.lastLandedAt)<180.
		and_now.append([t,b.x,b.z,b.get("baseY",0),b.get("shoreAngle",0),b.get("buildingRotationV228",0),b.get("harborOffice",false),landed])
		selected.append([b,kind if kind!="" else pulse.kind,int(pulse.wealth),landed or city.get("townPolicy","")=="fair"])
	sources=ambient
	roof_points=roofs
	alert=bool(city.get("besieged",false)) or clock-float(city.get("lastAmbush",{}).get("time",-500.))<90.
	if alert:sources.push_front(["drill",Vector2.ZERO])
	if city.has("brushFire"):sources.push_front(["fire",Vector2(-12,-7)])
	var next:=hash(and_now)
	if key==next and is_instance_valid(root):return
	key=next
	age=clampi(era,0,6)
	if is_instance_valid(root):
		root.hide()
		root.queue_free()
	root=Node3D.new()
	root.name="StreetDetails"
	add_child(root)
	flock.clear()
	lamps.clear()
	sites=selected
	cursor=0

func _process(delta:float)->void:
	if not active():
		sound.stop()
		if is_instance_valid(root):root.hide()
		return
	if not is_instance_valid(root):return
	root.show()
	sound.tick(self,host,delta)
	if cursor<mini(10,sites.size()):
		# Build at most one frontage per frame, even on a large port.
		decorate(sites[cursor])
		cursor+=1
	if not host.paused and not host.simulation_paused and not host.menu_open:phase+=delta
	var night:bool=host.daylight_hour()<6. or host.daylight_hour()>=19.
	for lamp:Node3D in lamps:lamp.visible=night
	for i in flock.size():
		var pair:Array=flock[i]
		var bird:Node3D=pair[0]
		var a:=phase*(.42+.04*i)+i*2.7
		var radius:=4.+i%3
		bird.position=pair[1]+Vector3(cos(a)*radius,3.8+.6*i+sin(a*2.1)*.52,sin(a)*radius*.65)
		bird.rotation=Vector3(0.,-a,.18*sin(a))
		var flap:=.08+sin(phase*8.+i)*(.34 if sin(a*1.6)>.25 else .055)
		bird.get_child(0).rotation.z=flap
		bird.get_child(1).rotation.z=-flap

# Check the actual walk mask at both ends of a prop. An offset door may
# face a courtyard, an adjacent building or a slope. Try the opposite side
# and skip a dressing when it would obstruct access or float above ground.
func clear_strip(view:Node,point:Vector2,n:Vector2)->bool:
	if absf(point.x)>108. or absf(point.y)>94.:return false
	var base:=float(view.display_height(point.x,point.y))
	if base<.12:return false
	for side:float in [-1.,0.,1.]:
		for offset:float in [-.25,.48]:
			var foot:=point+n.orthogonal()*side+n*offset
			if navigator!=null and not navigator.standing_space(foot):return false
			if absf(view.display_height(foot.x,foot.y)-base)>.22:return false
	return true

func decorate(row:Array)->void:
	var b:Dictionary=row[0]
	if not Days.usable(b):return
	var kind:String=row[1]
	var wealth:int=row[2]
	var busy:bool=row[3]
	var point:=Vector2(b.x,b.z)
	var view:=get_parent()
	var yaw:=float(b.get("shoreAngle",0.))
	var base:=float(b.get("baseY",.22))+.48
	if b.type!="dock":
		var door:=Door.door(b)
		var d:=Vector2(door.x,door.z)
		var n:=(d-point).normalized()
		if n.length_squared()<.9:return
		yaw=atan2(n.x,n.y)
		var found:=false
		for back:float in [.85,1.65,2.4]:
			for side:float in [2.4,-2.4,3.8,-3.8]:
				point=d+n*back+n.orthogonal()*side
				if clear_strip(view,point,n):
					found=true
					break
			if found:break
		if not found:return
		base=view.display_height(point.x,point.y)
	var spot:=Node3D.new()
	spot.name="Street_"+b.type
	spot.position=Vector3(point.x,base,point.y)
	spot.rotation.y=yaw
	root.add_child(spot)
	var kit:=Kit.new(age,hash(point))
	var dye:=Color(TINT[kind])
	match b.type:
		"dock":
			# The middle 1.65 m stays clear for real porters and the land ramp.
			if not b.get("harborOffice",false):
				kit.net(Vector3(-1.43,0,-3.6),Vector3(-1.43,0,-1.34),Vector3.RIGHT)
				kit.basket(Vector3(-1.16,0,-.7),true)
				kit.coil(Vector3(1.16,0,-2.36))
				if age>=1:kit.amphora(Vector3(1.14,0,-1.66))
				if age>=3:kit.barrel(Vector3(-1.19,0,.1))
				if busy:kit.crate(Vector3(1.17,0,-3.48),.55,.09)
				if wealth==2:kit.sack(Vector3(1.16,0,-.8),.12)
			if flock.is_empty():
				for i in 3+wealth+(1 if busy else 0):gull(spot)
			if b.get("harborOffice",false):return
		"house":
			washing(kit,dye,wealth)
		"market","trading_post":
			stall(kit,dye,wealth,busy)
		"fisher":
			kit.net(Vector3(-1,0,0),Vector3(1,0,0),Vector3.BACK)
			kit.basket(Vector3(.68,0,.55),true)
			kit.coil(Vector3(-.72,0,.41))
		_:
			signpost(kit,kind,dye,wealth,spot)
	kit.install(spot,"Neighbourhood")
	for mesh:Node in spot.get_children():
		if mesh is GeometryInstance3D:mesh.visibility_range_end=108.

func washing(k:RefCounted,dye:Color,wealth:int)->void:
	for x:float in [-1.12,1.12]:k.m.pole(Vector3(x,-.25,0),Vector3(x,1.86,0),.047,.031)
	for i in 5:
		var x:=-1.05+i*.42
		var y:=1.73-.11*sin(i*PI/4.)
		k.m.pole(Vector3(x-.21,y+.012,0),Vector3(x+.23,y+.012,0),.012,.012,"oldreed")
		var low:=y-.58-.07*(i%3)
		var fabric:=dye if i==1 or (i==3 and wealth==2) else Color("f5e4bd")
		k.m.quad(Vector3(x-.17,y,0),Vector3(x-.16,low,.12),Vector3(x+.18,low+.04,.07),Vector3(x+.16,y,0),"cloth",fabric)
	k.basket(Vector3(.68,0,.28),false)

func stall(k:RefCounted,dye:Color,wealth:int,busy:bool)->void:
	for x:float in [-1.,1.]:
		k.m.pole(Vector3(x,-.26,0),Vector3(x,2.1,0),.061,.042)
		k.m.beam(Vector3(x,2.05,-.33),Vector3(x,1.84,.85),Vector3.RIGHT,.07,.07)
	for i in 7:
		var a:=-1.1+i*.315
		var fabric:=Color("e9daa9") if i%2 else dye
		k.m.quad(Vector3(a,2.09,-.33),Vector3(a,1.86,.87),Vector3(a+.317,1.86,.87),Vector3(a+.317,2.09,-.33),"cloth",fabric)
		k.m.quad(Vector3(a,1.86,.87),Vector3(a,1.68,.88),Vector3(a+.317,1.68,.88),Vector3(a+.317,1.86,.87),"cloth",fabric)
	k.m.box(Vector3(0,.72,.28),Vector3(1.98,.1,.76),"boards")
	for x:float in [-.81,.81]:k.m.box(Vector3(x,.33,.28),Vector3(.09,.72,.64),"timber")
	k.basket(Vector3(-.51,.77,.24),false)
	if age<3:k.amphora(Vector3(.4,.77,.23))
	else:k.crate(Vector3(.49,.77,.28),.48,.09)
	if wealth==2 or busy:k.sack(Vector3(.33,0,.57),.22)

# A small badge drawn on the town's standard. Strokes follow the sloping
# cloth instead of using a label or a floating world icon.
const MARKS:={
	"fish":[[-4,0,1,2],[1,2,4,0],[4,0,1,-2],[1,-2,-4,0],[-2,0,-4,2],[-2,0,-4,-2], [1,1,1,-1]],
	"farm":[[0,-4,0,4],[-3,3,0,1],[3,3,0,1],[-3,1,0,-1],[3,1,0,-1],[-3,-1,0,-3],[3,-1,0,-3]],
	"arms":[[0,-4,0,4],[-3,-1,3,-1],[-1,2,0,4],[1,2,0,4],[0,-3,0,-4]],
	"trade":[[0,-4,0,4],[-3,2,3,2],[-3,2,-4,-1],[-3,2,-2,-1],[-4,-1,-2,-1],[3,2,4,-1],[3,2,2,-1],[4,-1,2,-1],[-2,-4,2,-4]],
	"ore":[[-3,-4,2,3],[-1,4,3,2],[3,2,4,0],[-2,4,-1,4]],
	"study":[[0,-3,0,2],[-4,3,0,2],[4,3,0,2],[-4,3,-4,-2],[4,3,4,-2],[-4,-2,0,-3],[4,-2,0,-3]],
	"arts":[[-3,4,-2,-2],[-2,-2,0,-4],[0,-4,2,-2],[2,-2,3,4],[-3,3,3,3],[-1,3,-1,-2],[1,3,1,-2]],
	"hearth":[[-3,-3,-2,1],[-2,1,0,4],[0,4,1,0],[1,0,3,2],[3,2,3,-3],[3,-3,-3,-3]]}

func signpost(k:RefCounted,kind:String,dye:Color,wealth:int,parent:Node3D)->void:
	var high:=2.04+age*.13
	k.m.pole(Vector3(0,-.29,0),Vector3.UP*high,.094,.069,"iron" if age>=5 else "timber")
	k.m.beam(Vector3(-.69,high-.12,0),Vector3(.69,high-.12,0),Vector3.UP,.085,.075)
	var edge:=high-.12
	var cloth:="hide" if age==0 else "cloth"
	for i in 5:
		var x:=-.58+i*.232
		var drop:=.62+.13*mini(i,4-i)
		k.m.quad(Vector3(x,edge,.077),Vector3(x,edge-drop,.14),Vector3(x+.234,edge-drop,.14),Vector3(x+.234,edge,.077),cloth,Color("eed49d") if i%4==0 else dye)
	for line:Array in MARKS[kind]:
		var a:=Vector3(line[0]*.061,edge-.36+line[1]*.059,.124-line[1]*.004)
		var b:=Vector3(line[2]*.061,edge-.36+line[3]*.059,.124-line[3]*.004)
		k.m.pole(a,b,.018,.018,"paint",Color("ffde86"),5)
	match kind:
		"ore":
			for i in 4:k.m.box(Vector3(.44+(i%2)*.28,.09+(i/2)*.18,.24),Vector3(.26,.17,.48),"iron",Color("8a7264"),i*.05)
		"arms":
			for i in 3:
				var p:=Vector3(-.76+i*.24,0,.2)
				k.m.pole(p,p+Vector3.UP*1.86,.025,.024)
				k.m.pole(p+Vector3.UP*1.86,p+Vector3.UP*2.13,.061,.003,"iron")
		"fish":k.basket(Vector3(.52,0,.11),true)
		"farm":k.sack(Vector3(.46,0,.23),.24)
		"trade":
			if age<3:k.amphora(Vector3(.44,0,.19))
			else:k.barrel(Vector3(.49,0,.23))
		"study","arts":
			k.m.box(Vector3(.54,.65,0),Vector3(.78,.89,.06),"boards")
			k.m.box(Vector3(.54,.69,.038),Vector3(.59,.62,.025),"paint",Color("ffedc8"))
			for j in 4:k.m.box(Vector3(.54,.85-j*.09,.057),Vector3(.38 if j<3 else .21,.023,.014),"paint",dye)
		_:k.basket(Vector3(.52,0,.18),false)
	if wealth>0 and age>=1:
		var flame:=MeshInstance3D.new()
		var sphere:=SphereMesh.new()
		sphere.radius=.087
		sphere.height=.18 if age>=6 else .27
		var mat:=StandardMaterial3D.new()
		mat.emission_enabled=true
		mat.emission=Color("ffca6c") if age<6 else Color("ffedca")
		mat.emission_energy_multiplier=3.
		sphere.material=mat
		flame.mesh=sphere
		flame.position=Vector3(0,high+.11,0)
		flame.visible=false
		parent.add_child(flame)
		lamps.append(flame)
		k.m.pole(Vector3.UP*(high-.09),Vector3.UP*(high+.03),.06,.12,"iron")

func gull(parent:Node3D)->void:
	if gull_mesh==null:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var feathers:=[Vector3(0,.01,-.14),Vector3(.38,.17,-.1),Vector3(0,0,.19),Vector3(.38,.17,-.1),Vector3(.32,.13,.13),Vector3(0,0,.19),Vector3(.38,.17,-.1),Vector3(.76,.11,.21),Vector3(.32,.13,.13)]
		for v in feathers.size():
			st.set_color(Color("42444c") if v==7 else Color("fff7de"))
			st.add_vertex(feathers[v])
		st.generate_normals()
		var mat:=StandardMaterial3D.new()
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo=true
		st.set_material(mat)
		gull_mesh=st.commit()
	var bird:=Node3D.new()
	parent.add_child(bird)
	for side:float in [1.,-1.]:
		var wing:=MeshInstance3D.new()
		wing.mesh=gull_mesh
		wing.scale.x=side
		wing.visibility_range_end=120.
		bird.add_child(wing)
	flock.append([bird,Vector3(0,0,-7.)])
