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
const SURFACES:={
	"stone":preload("res://assets/painted/stone.webp"),
	"plaster":preload("res://assets/painted/plaster.webp"),
	"tile":preload("res://assets/painted/tile.webp"),
	"reeds":preload("res://assets/painted/reed.webp"),
	"brick":preload("res://assets/painted/brick.webp"),
}
static var meshes:Dictionary={}
var groups:Dictionary={}

# Batch colors as instance data. A dressed quay with dozens of hues reuses
# one mesh per material, including between piers and construction phases.
static func surface(color:String)->String:
	match color:
		OAK,TIMBER,ROPE:return "timber"
		"c5ae89":return "plaster"
		"964f36":return "brick"
		"ce7549","ed9760":return "tile"
		"bd9559","ad814d":return "reeds"
		"847264","b2a08a","c3ad89","b19870","777268","928373","ad997a","665e56","85796b","aba18a","a19078","c3b39c","aea189","927e6b","b4a893","66584c","9b846a","ba9f7d","cbb58e":return "stone"
	return "paint"

static func shared_mesh(key:String)->Mesh:
	if meshes.has(key):return meshes[key]
	var mesh:PrimitiveMesh
	if key=="jar":
		var wheel:=CylinderMesh.new()
		wheel.radial_segments=10
		wheel.rings=0
		wheel.height=1.
		wheel.top_radius=.5
		wheel.bottom_radius=.5
		mesh=wheel
	else:mesh=BoxMesh.new()
	var finish_material:=StandardMaterial3D.new()
	if key=="timber":
		finish_material=Models.material(Color.WHITE,"period_navalPlank",1).duplicate()
	elif SURFACES.has(key):
		finish_material.albedo_texture=SURFACES[key]
		finish_material.uv1_triplanar=true
		finish_material.uv1_scale=Vector3.ONE*(.36 if key in ["tile","brick"] else .24)
	# Merchant and ship materials are shared. Do not edit them in place.
	finish_material.vertex_color_use_as_albedo=true
	finish_material.roughness=.88
	mesh.material=finish_material
	meshes[key]=mesh
	return mesh

func piece(kind:String,color:String,tr:Transform3D)->void:
	if not groups.has(kind):groups[kind]=[]
	groups[kind].append([tr,Color(color)])

func plank(color:String,x:float,y:float,z:float,w:float,h:float,d:float,tilt:=0.,pitch:=0.)->void:
	var rot:=Basis(Vector3.BACK,tilt)*Basis(Vector3.RIGHT,pitch)
	piece(surface(color),color,Transform3D(rot*Basis.from_scale(Vector3(w,h,d)),Vector3(x,y,z)))

func pottery(x:float,y:float,z:float,era:int,fish:bool)->void:
	var ancient:=era in [1,2] and not fish
	var paint:="b96337" if ancient else TIMBER
	for j in 6:
		var width:float=[.24,.46,.59,.63,.54,.27][j] if ancient else [.52,.56,.63,.63,.56,.52][j]
		var color:=paint if j not in [1,4] else "7e3b24" if ancient else INK
		piece("jar",color,Transform3D(Basis.from_scale(Vector3(width,.145,width)),Vector3(x,y+.07+j*.14,z)))
	if ancient:
		for s in [-1,1]:
			plank("c57647",x+s*.21,y+.79,z,.069,.29,.085,-s*.5)
			plank("c57647",x+s*.175,y+.91,z,.16,.059,.085)
		piece("jar",ROPE,Transform3D(Basis.from_scale(Vector3(.34,.11,.34)),Vector3(x,y+.92,z)))
	piece("jar","42291a" if ancient else OAK,Transform3D(Basis.from_scale(Vector3(.225 if ancient else .47,.024,.225 if ancient else .47)),Vector3(x,y+(.98 if ancient else .85),z)))

func finish(parent:Node3D)->void:
	for key:String in groups:
		var inst:=MultiMeshInstance3D.new()
		var shapes:=MultiMesh.new()
		shapes.transform_format=MultiMesh.TRANSFORM_3D
		shapes.use_colors=true
		shapes.mesh=shared_mesh(key)
		shapes.instance_count=groups[key].size()
		for i in shapes.instance_count:
			shapes.set_instance_transform(i,groups[key][i][0])
			shapes.set_instance_color(i,groups[key][i][1])
		inst.multimesh=shapes
		inst.visibility_range_end=105. if key=="jar" else 155.
		parent.add_child(inst)
	groups.clear()

const Gear=preload("res://scripts/port_gear.gd")

## A light crane on the jetty. "Line" and "Sling" are moved by animate().
func winch(root:Node3D,age:=1,seed_:=3)->void:
	var stand:=Node3D.new()
	stand.name="CraneStand"
	stand.position=Vector3(1.18,0,-3.47)
	root.add_child(stand)
	var kit:=Gear.Kit.new(age,seed_)
	var crane:=kit.crane(stand,true)
	kit.tackle(crane)
	# The turning part hangs directly under the root, where the animation looks for it.
	stand.remove_child(crane)
	crane.position=stand.position
	root.add_child(crane)

static func animate(root:Node3D,t:float,working:bool)->void:
	var crane:=root.get_node_or_null("Hoist") as Node3D
	if crane==null:return
	var phase:=fposmod(t,12.)/12. if working else 0.
	var lift:=smoothstep(.0,.21,phase)-smoothstep(.38,.58,phase)
	var swing:=1.53*(smoothstep(.18,.42,phase)-smoothstep(.67,.96,phase))
	# On a quay the ship lies in front of the crane, at a jetty beside it.
	crane.rotation.y=PI*.5-swing if root.get_meta("waterfront","")=="harborcrane" else -.12+swing
	var line:Node3D=crane.get_node("Line")
	var sling:Node3D=crane.get_node("Sling")
	sling.visible=working and phase<.61
	var drop:=2.35-1.42*lift if sling.visible else .85
	line.scale.y=drop
	line.position=Vector3(2.43,3.52-drop*.5,0)
	sling.position=Vector3(2.43,3.52-drop,0)

func build(post:Node3D,origin:Vector3,yaw:float,dock:Dictionary,age:int)->void:
	var fittings:Dictionary=dock.get("fittings",{})
	var seed_:=int(absf(origin.x*13.+origin.z*29.))%9973
	var team:=int(dock.get("team",0))
	Gear.new(age,seed_,team).booth(post)
	var pier:=Node3D.new()
	pier.name="Quayside"
	post.add_child(pier)
	pier.position=Basis(Vector3.UP,-yaw)*(origin-post.position)
	var base:=Node3D.new()
	base.name="Works"
	base.position.y=-Pier.DECK_HEIGHT
	pier.add_child(base)
	var gear:=Gear.new(age,seed_+1,team)
	if fittings.has("quay") and not dock.get("onQuay",false):gear.casing()
	if fittings.has("slip"):gear.repair_shed()
	gear.district(base,dock)
	gear.kit.install(base,"Works")
	if fittings.has("hoist"):winch(pier,age,seed_)
	if fittings.has("beacon"):beacon(pier,age,seed_)

## A small light on the outer corner opposite the crane.
func beacon(pier:Node3D,age:=2,seed_:=3)->void:
	var tower:=Node3D.new()
	tower.name="Beacon"
	tower.position=Vector3(-1.95,-Pier.DECK_HEIGHT,-5.2)
	pier.add_child(tower)
	var kit:=Gear.Kit.new(age,seed_)
	var high:=kit.small_light()
	kit.install(tower,"Beacon")
	tower.add_child(Gear.Models.flame(high,age))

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
	return hash([b.get("marked",false),b.get("basin",false),b.get("approach",{}).get("drift",null),b.get("specialty",""),b.get("cargoYard",false),b.get("moleSide",0),b.get("portJob",{}).get("task",""),b.get("portJob",{}).get("side",0),phase(b),b.get("wear",0)>.4,b.get("silt",0)>.55,b.get("scour",0)>.4])

# Connect neighboring pier entrances along the bank. Sample only when
# buildings change. A beach cut or steep bank breaks the paved frontage.
func promenade(view:Node3D,parent:Node3D,a:Vector2,b:Vector2,era:int)->void:
	Gear.new(era,int(absf(a.x*7.+b.y*11.))).frontage(view,parent,a,b)

# Goods are checked next to the landing, before carts enter the gate.
func weigh_table(parent:Node3D,origin:Vector3,yaw:float,age:int)->void:
	var stall:=Node3D.new()
	stall.name="QuayScales"
	stall.position=origin
	stall.rotation.y=yaw
	parent.add_child(stall)
	Gear.new(age,int(absf(origin.x*5.+origin.z*3.))).scales(stall)
