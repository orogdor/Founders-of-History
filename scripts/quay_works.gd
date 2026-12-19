extends RefCounted
## Pier coordinates: the beach is +Z. Leave the centre lane clear for porters.
const Models=preload("res://scripts/period_ship_visuals.gd")
const Pier=preload("res://scripts/shore_dock.gd")
const OAK:="764327"
const TIMBER:="b87a44"
const ROPE:="e4b575"
const COPPER:="98452d"
const INK:="273b40"
const CANVAS:="e5ca91"
const BLUE:="245565"
var groups:Dictionary={}

func plank(color:String,x:float,y:float,z:float,w:float,h:float,d:float,tilt:=0.,pitch:=0.)->void:
	if not groups.has(color):groups[color]=[]
	var rot:=Basis(Vector3.BACK,tilt)*Basis(Vector3.RIGHT,pitch)
	groups[color].append(Transform3D(rot*Basis.from_scale(Vector3(w,h,d)),Vector3(x,y,z)))

func finish(parent:Node3D)->void:
	for color:String in groups:
		var inst:=MultiMeshInstance3D.new()
		var shapes:=MultiMesh.new()
		shapes.transform_format=MultiMesh.TRANSFORM_3D
		var mesh:=BoxMesh.new()
		mesh.material=Models.material(Color(color),"period_navalPlank" if color in [OAK,TIMBER,ROPE] else "",1)
		shapes.mesh=mesh
		shapes.instance_count=groups[color].size()
		for i in shapes.instance_count:shapes.set_instance_transform(i,groups[color][i])
		inst.multimesh=shapes
		inst.visibility_range_end=155.
		parent.add_child(inst)
	groups.clear()

func winch(root:Node3D)->void:
	var crane:=Node3D.new()
	crane.name="Hoist"
	crane.position=Vector3(1.28,0,-3.47)
	root.add_child(crane)
	plank(OAK,0,.18,0,.63,.36,.78)
	plank(TIMBER,0,1.92,0,.25,3.8,.26)
	plank(OAK,1.12,3.14,0,2.85,.19,.26,.26)
	plank(TIMBER,.74,2.24,0,2.54,.15,.17,.89)
	for y in [.48,1.72,2.86,3.66]:plank(INK,0,y,0,.29,.12,.31)
	for z in [-.29,.29]:
		for i in 6:plank(OAK,-.02,1.13,z,.96,.066,.08,PI*i/6.)
		for i in 12:
			var a:=TAU*i/12.
			plank(TIMBER,.48*cos(a),1.13+.48*sin(a),z,.105,.27,.11,a)
	plank(ROPE,0,1.13,0,.34,.34,.51)
	plank(ROPE,1.23,3.73,0,2.54,.045,.045,-.065)
	plank(INK,2.43,3.53,0,.21,.23,.26)
	finish(crane)
	var line:=Models.block(crane,Vector3.ZERO,Vector3(.048,1.,.048),Models.material(Color(ROPE)))
	line.name="Line"
	var load_node:=Node3D.new()
	load_node.name="Sling"
	crane.add_child(load_node)
	plank(INK,0,0,0,.13,.23,.13)
	for s in [-1,1]:
		plank(ROPE,.2*s,-.30,0,.041,.72,.041,s*.62)
		plank(OAK,0,-.8,.28*s,.87,.61,.09)
		plank(TIMBER,.35*s,-.8,0,.12,.69,.74)
		plank(TIMBER,0,-.8,.34*s,.83,.09,.08,.56)
	plank(TIMBER,0,-.8,0,.73,.6,.54)
	finish(load_node)

static func animate(root:Node3D,t:float,working:bool)->void:
	var crane:=root.get_node_or_null("Hoist") as Node3D
	if crane==null:return
	var phase:=fposmod(t,12.)/12. if working else 0.
	var lift:=smoothstep(.0,.21,phase)-smoothstep(.38,.58,phase)
	crane.rotation.y=-.12+1.53*(smoothstep(.18,.42,phase)-smoothstep(.67,.96,phase))
	var line:MeshInstance3D=crane.get_node("Line")
	var sling:Node3D=crane.get_node("Sling")
	sling.visible=working and phase<.61
	var drop:=2.35-1.42*lift if sling.visible else .85
	line.scale.y=drop
	line.position=Vector3(2.43,3.52-drop*.5,0)
	sling.position=Vector3(2.43,3.52-drop,0)

func shelter()->void:
	# Open slip with trestles, replacement planks and a hauled-up keel.
	var x:=-2.56
	for i in 12:plank(TIMBER if i%3 else OAK,x,-.1,-.4+i*.311,2.15,.2,.3)
	for sign_x in [-1,1]:
		for z in [-.28,2.91]:
			plank(OAK,x+.91*sign_x,-.63,z,.18,6.1,.18)
			plank(ROPE,x+.91*sign_x,1.99,z,.24,.14,.23)
		for j in 5:
			plank(COPPER if j%2 else "ac5933",x+sign_x*(.15+.257*j),2.95-j*.14,1.31,.353,.128,3.96,-sign_x*.50)
		plank(OAK,x+.92*sign_x,2.29,1.32,.19,.2,3.85)
		for z in [.18,1.35,2.46]:
			plank(TIMBER,x+.26*sign_x,.76,z,.15,1.05,.13,-sign_x*.59)
	for z in [.24,2.44]:plank(OAK,x,.19,z,1.68,.37,.21)
	plank(OAK,x,.46,1.34,.19,.24,3.65)
	plank(TIMBER,x,3.07,1.32,.16,.17,4.1)
	for j in 4:plank(TIMBER,x-.71,.10+j*.115,1.41,.33,.10,2.88)

func build(post:Node3D,origin:Vector3,yaw:float,dock:Dictionary,age:int)->void:
	var kit:Dictionary=dock.get("fittings",{})
	# Shutters, awning, ledger and a striped signal mast.
	for s in [-1,1]:
		for i in 5:
			plank(TIMBER,s*1.41,.49+i*.28,0,.12,.25,1.96)
			plank(OAK,s*(.18+i*.373),3.22-i*.18,0,.12,.125,3.05,-s*.45)
		plank(TIMBER,s*1.48,2.5,-1.08,.16,.15,1.34,0,.37)
	for j in 8:plank(BLUE if j%2 else CANVAS,-1.44+.411*j,2.37,-1.47,.412,.093,1.06,0,-.32)
	plank(OAK,0,3.29,0,.19,.14,3.1)
	plank(CANVAS,.48,1.28,-.85,.46,.08,.27)
	plank(OAK,1.53,2.33,.81,.11,4.55,.11)
	plank(BLUE,1.97,4.18,.81,.87,.54,.055)
	plank(CANVAS,1.98,4.18,.81,.19,.55,.067)
	finish(post)
	var pier:=Node3D.new()
	pier.name="Quayside"
	post.add_child(pier)
	pier.position=Basis(Vector3.UP,-yaw)*(origin-post.position)
	for side in [-1,1]:
		var x:float=side*1.46
		if kit.has("quay"):
			for i in 12:
				plank(["85796b","aba18a","a19078"][i%3],x,-1.24,i-5.5,.4,2.48,.975)
				plank("c3b39c",x,.055,i-5.5,.48,.12,.985)
		for z in [-5.5,-1.91,2.1,5.51]:
			plank(INK if age>=2 else OAK,x,.245,z,.223,.48,.224)
			plank(TIMBER,x,.48,z,.32,.105,.29)
			for j in 3:plank(ROPE,x,.24+.053*j,z,.265,.042,.277)
	if kit.has("slip"):shelter()
	district(dock,age)
	finish(pier)
	if kit.has("hoist"):winch(pier)
	if kit.has("beacon"):beacon(pier)

func beacon(pier:Node3D)->void:
	# Tapered blockwork on the outer corner opposite the cargo hoist.
	var tower:=Node3D.new()
	tower.name="Beacon"
	tower.position=Vector3(-1.83,0,-5.11)
	pier.add_child(tower)
	plank("66584c",0,-1.46,0,1.66,3.04,1.68)
	for row in 11:
		var w:=1.52-row*.055
		for i in 2:
			var stone:String=["9b846a","ba9f7d","cbb58e"][(row+i)%3]
			if row%2:plank(stone,0,.24+.326*row,(i-.5)*w*.50,w,.313,w*.492)
			else:plank(stone,(i-.5)*w*.50,.24+.326*row,0,w*.492,.313,w)
	plank(INK,0,2.38,-.604,.19,.56,.052)
	plank(OAK,0,.74,.739,.57,1.26,.092)
	plank("c9ac85",0,3.77,0,1.54,.22,1.54)
	plank(INK,0,3.98,0,1.14,.28,1.14)
	for x in [-.63,.63]:
		for z in [-.63,.63]:plank(OAK,x,4.59,z,.114,1.42,.114)
	for i in 5:plank(COPPER,0,5.3+.14*i,0,1.99-.37*i,.16,1.99-.37*i)
	plank(ROPE,0,6.11,0,.126,.42,.126)
	finish(tower)
	var flame:=StandardMaterial3D.new()
	flame.albedo_color=Color("ffb849")
	flame.emission_enabled=true
	flame.emission=Color("ff6a17")
	flame.emission_energy_multiplier=2.7
	var fire:=Node3D.new()
	fire.name="Fire"
	tower.add_child(fire)
	fire.position.y=4.11
	for i in 3:
		var shape:=CylinderMesh.new()
		shape.radial_segments=6
		shape.rings=0
		shape.top_radius=.017
		shape.bottom_radius=.23
		shape.height=.84 if i==1 else .59
		var tongue:=Models.part(fire,shape,flame,Vector3((i-1)*.21,shape.height*.5,0))
		tongue.rotation.z=(1-i)*.21

# Yard furniture follows the two editable boat items. It never spawns a
# fleet unit and remains separate from the active order on the launch slip.
func boat_shop(parent:Node3D,at:Vector3,age:int,frame_only:bool,variant:int)->void:
	var shop:=Node3D.new()
	shop.name="ShipwrightBench" if frame_only else "ShipwrightHoist"
	shop.position=at
	shop.rotation.y=PI*.5
	if age==1:shop.scale=Vector3.ONE*.85
	parent.add_child(shop)
	for z in [-1.12,0.,1.12]:
		plank(OAK,0,.13,z,1.53,.22,.21)
		for s in [-1,1]:plank(TIMBER,s*.49,.36,z,.14,.63,.17,-s*.44)
	if frame_only:
		plank(TIMBER,0,.28,0,.14,.15,3.35)
		for i in 7:
			var width:float=.54-.026*(i-3)**2
			for s in [-1,1]:
				plank(OAK,s*width*.5,.53,(i-3)*.455,.095,.64,.117,-s*atan2(width,.43))
		# Two-colour sailcloth over the joiner's bench, open on both sides.
		for s in [-1,1]:
			for z in [-1.47,1.47]:
				plank(OAK,s*.82,1.,z,.118,2.1,.12)
				plank(ROPE,s*.82,1.89,z,.15,.13,.16)
			plank(TIMBER,s*.82,2.,0,.14,.11,3.47)
			for i in 9:
				var stripe:=BLUE if age==2 else COPPER
				plank(stripe if i in [1,7] else CANVAS,s*.50,2.16,(i-4)*.382,1.085,.06,.381,-s*.34)
		plank(OAK,0,2.35,0,.12,.1,3.53)
	else:
		var hull:=Node3D.new()
		shop.add_child(hull)
		hull.position.y=.43
		hull.scale=Vector3.ONE*.15
		Models.hull(hull,25.,4.1,2.7,age,variant)
		for z in [-.96,0.,.96]:plank(TIMBER,0,.86,z,1.13,.09,.24)
		for s in [-1,1]:
			plank(OAK,s*.89,1.49,0,.18,3.,.20)
			for z in [-1,1]:
				plank(TIMBER,s*.89,1.,z*.48,.12,2.12,.13,0,-z*.47)
				plank(ROPE,s*.19,1.62,z*.41,.05,1.98,.05,0,-z*.43)
			for j in 3:plank(ROPE,s*.89,2.55+j*.085,0,.21,.057,.23)
		plank(TIMBER,0,2.86,0,2.37,.19,.22)
		plank(INK,0,2.65,0,.31,.34,.24)
		plank(ROPE,0,2.65,0,.34,.10,.28)
		plank(OAK,-.89,3.17,0,.09,1.37,.09)
		plank(BLUE if age==2 else COPPER,-.89,3.53,.39,.066,.46,.74)
		plank(CANVAS,-.89,3.53,.57,.078,.47,.12)
	finish(shop)

# Keep the gangway and the seaward loading lane open. The construction
# model changes only at phase boundaries, never on every simulation step.
const Growth=preload("res://scripts/harbor_growth.gd")
static func phase(dock:Dictionary)->int:
	if not dock.has("portJob"):return 0
	var j:Dictionary=dock.portJob
	return 1+mini(2,int(3.*float(j.done)/Growth.DURATION[j.task]))

static func district_key(b:Dictionary)->int:
	return hash([b.get("specialty",""),b.get("cargoYard",false),b.get("moleSide",0),b.get("portJob",{}).get("task",""),b.get("portJob",{}).get("side",0),phase(b),b.get("wear",0)>.4,b.get("silt",0)>.55,b.get("scour",0)>.4])

func district(b:Dictionary,era:int)->void:
	var job:Dictionary=b.get("portJob",{})
	var task:String=job.get("task","")
	if b.get("cargoYard",false) or task=="yard":
		warehouse(era,phase(b) if task=="yard" else 4)
	if b.has("moleSide") or task=="mole":
		rubble_mole(int(b.get("moleSide",job.get("side",1))),phase(b) if task=="mole" else 4,era)
	if b.get("specialty","")=="fish":
		for edge in [-8.65,-4.]:
			plank(OAK,edge,1.,-.78,.13,2.,.13)
		plank(ROPE,-6.32,1.88,-.78,4.87,.1,.1)
		for i in 12:
			var x:=-8.35+i*.37
			plank(ROPE,x,1.69,-.78,.036,.43,.04)
			plank("82999b" if i%2 else "bac8ba",x,1.36,-.78,.16,.51,.14,.12)
			plank("536869",x,1.08,-.78,.24,.14,.12)
	elif b.get("specialty","")=="navy":
		for s in [-1,1]:
			var x:float=-6.1+2.32*s
			plank(OAK,x,2.4,.85,.14,4.8,.14)
			plank("8c2930",x,3.54,.72,.69,1.42,.09)
			plank("dca857",x,3.54,.65,.14,1.42,.06)
			plank("dca857",x,3.54,.65,.69,.15,.06)
	if b.get("silt",0)>.55:
		for i in 7:plank("ad9868",4.+.72*i,-.78,-3.3+sin(i),1.6,.24+.11*cos(i),2.3)
	if b.get("scour",0)>.4 or b.get("wear",0)>.4:
		for i in 4:plank("56422e",1.56,-.39,i-3.,.17,1.88,.19,.24*sin(i*2.))
	if task in ["dredge","repair"]:
		for i in 6:plank(TIMBER,3.8,-.4,-3.5+i*.48,2.,.26,.46)
		for s in [-1,1]:plank(OAK,3.8+s*.58,.64,-2.2,.15,2.4,.15,s*.45)
		plank(ROPE,3.8,.78,-2.2,.06,1.87,.06)
		plank(INK,3.8,-.05,-2.2,.67,.47,.68)

func warehouse(era:int,stage:int)->void:
	var stone:=era>=2 and era!=3
	var brick:="964f36" if era==5 else "c5ae89"
	var x:=-6.1
	for u in [-2.,0.,2.]:
		for z in [-.5,2.5,5.5]:
			plank("847264" if stone else OAK,x+u,-1.77,z,.41,3.72,.41)
	if stage<2:return
	for i in 17:
		plank(TIMBER if not stone else "b2a08a",x,-.12,-.72+i*.41,5.7,.26,.4)
	for i in 4:plank(OAK,-2.45,-.1,3.88+.4*i,1.65,.21,.38)
	for s in [-1,1]:
		for z in [1.32,3.38,5.44]:
			plank(OAK,x+2.18*s,1.46,z,.19,2.92,.22)
			plank(TIMBER,x+1.14*s,3.33,z,2.69,.2,.17,-s*.48)
		plank(OAK,x+2.18*s,2.78,3.36,.27,.25,4.76)
	if stage<3:return
	if era==6:
		for i in 3:
			for j in 2:
				plank([BLUE,COPPER,INK][(i+j)%3],x-1.6+i*1.6,.72+1.48*j,3.1,1.51,1.4,4.)
				for k in 5:plank(ROPE,x-2.22+i*1.6+.31*k,.72+1.48*j,1.08,.04,1.4,.04)
		return
	var wall:=brick if stone else OAK
	plank(wall,x,1.36,5.51,4.39,2.72,.21)
	for s in [-1,1]:
		if era>=2:plank(wall,x+s*2.13,1.32,3.43,.17,2.64,4.01)
		for i in 3:
			plank(TIMBER,x+s*2.25,1.4,1.35+i*2.,.14,2.87,.2)
			plank(OAK,x+s*1.68,1.22,1.31+i*2.,.95,2.44,.15)
		for j in 5:plank(TIMBER,x+s*(1.34+.16*j),1.27,1.21,.12,2.5,.1)
		for i in 14:
			var roof:=COPPER if stone else "99713f"
			plank(roof if i%4 else ("b96a48" if stone else TIMBER),x+s*1.29,3.39,.79+i*.39,3.,.17,.384,-s*.48)
		for z in [.63,5.89]:plank(OAK,x+s*1.29,3.36,z,3.14,.24,.14,-s*.48)
	plank(OAK,x,4.1,3.24,.21,.21,5.64)
	if stage<4:return
	if era>=4:
		for i in 9:plank(BLUE if i%2 else CANVAS,x-1.76+i*.44,2.24,.49,.428,.08,1.75,0,-.24)
	if era==5:
		for i in 7:plank(brick,x-1.42,3.55+.45*i,4.31,.84-i*.04,.44,.84-i*.04)
		plank(INK,x-1.42,6.52,4.31,.76,.22,.76)
	for i in 5:
		var bx:=x-1.86+i%3*.91
		var by:=.41+floori(i/3.)*.8
		plank(TIMBER,bx,by,.19,.83,.76,.82)
		for s in [-1,1]:plank(OAK,bx+s*.32,by,.19,.08,.8,.86)
		plank(ROPE,bx,by,-.235,.98,.08,.06,.65)

func rubble_mole(side:int,stage:int,era:int)->void:
	var length:=mini(22,stage*6)
	for i in range(-5,length):
		var x:=side*(15.5-.64*maxf(0,i-16))
		var z:=-float(i)
		for j in 3:
			var color:String=["777268","928373","ad997a","665e56"][(i*3+j)%4]
			plank(color,x+j-1.,-1.91+.14*sin(i+j),z,1.16,4.25+.4*(j%2),1.16,.14*sin(j*3+i),.13*cos(i))
		if era>=2:plank("c3ad89",x,.56,z,1.84,.25,.98)
		if i%4==0:plank(OAK,x,.95,z,.17,1.2,.17)
	if stage<4:return
	var end:=12.3*side
	for i in 5:plank("b19870",end,.84+.4*i,-21.,2.-.16*i,.4,2.-.16*i)
	plank(OAK,end,3.23,-21.,.12,2.,.12)
	plank(BLUE,end+.52,3.84,-21.,1.,.51,.07)
	plank(CANVAS,end+.65,3.84,-21.,.16,.53,.09)

# Connect neighboring pier entrances along the bank. Sample only when
# buildings change. A beach cut or steep bank breaks the paved frontage.
func promenade(view:Node3D,parent:Node3D,a:Vector2,b:Vector2,era:int)->void:
	var span:=b-a
	var steps:=ceili(span.length()/.62)
	if steps<2:return
	var levels:PackedFloat32Array=[]
	for i in steps+1:
		var p:=a.lerp(b,float(i)/steps)
		var y:=float(view.display_height(p.x,p.y))
		if y<=0. or (i>0 and absf(y-levels[i-1])>.21):return
		levels.append(y)
	var path:=Node3D.new()
	parent.add_child(path)
	path.position=Vector3(a.x,0.,a.y)
	path.rotation.y=atan2(span.x,span.y)
	var spacing:=span.length()/steps
	for i in steps:
		var y:float=(levels[i]+levels[i+1])*.5
		var z:float=(i+.5)*spacing
		if era in [1,3]:
			plank(TIMBER if i%4 else OAK,0,y-.06,z,2.4,.22,spacing-.014)
		else:
			for j in 3:
				var color:String=["aea189","927e6b","b4a893"][(i*5+j*7)%3]
				plank(color,(j-1)*.84,y-.08,z,.83,.26,spacing-.008)
		if i%6==2 and i>6 and i<steps-6:
			plank(OAK,1.21,y+.27,z,.2,.77,.2)
			plank(ROPE,1.21,y+.52,z,.25,.08,.25)
	finish(path)
