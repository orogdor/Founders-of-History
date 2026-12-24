extends RefCounted
## Landing stages, quays, breakwaters, lights, cranes and the gear of a port, built from
## the same timber, stone and tiles as the houses.
## Local axes: +Z towards the land, -Z out to sea. y=0 lies .22 m above the calm sea.
const Mesh_=preload("res://scripts/heritage_mesh.gd")
const Scenery=preload("res://scripts/weathered_scenery.gd")
const CLOTH=preload("res://scripts/town_banner.gdshader")
const TOP:=.48           # everybody walks at this level, on a stage and on a quay
const SEA:=-.22
const FRONT:=-3.4        # water side of a quay, before its drawn line
const BACK:=3.4          # where the ramp to the beach begins
const RAMP:=4.4
const WOOD:=[Color("d8cdb8"),Color("c8bda8"),Color("dccdb0"),Color("cfc7b8")]
const STONE:=[Color("dcd5c6"),Color("cbc6bb"),Color("dfd3ba"),Color("c4beb1")]
const WET:=Color("75705a")
const IRON:=Color("4b4745")
const TARRED:=Color("5b5046")
static var stones:={}
var m:=Mesh_.new()
var r:=RandomNumberGenerator.new()
var age:=1
var wood:=Color.WHITE
var stone:=Color.WHITE
var boulders:=[]          # [variant, pose, stage]
var rocks_seen:=0.        # small stones vanish beyond this distance; 0 keeps them
# While something is being built its parts arrive in four stages (early_house_build.gd).
var stage:=-1
var parts:=[]
var bands:=PackedFloat32Array()   # heights that divide a tower rising course by course
var mesh_at:=PackedVector3Array()   # nets hung to dry
var mesh_uv:=PackedVector2Array()
static var netting:StandardMaterial3D

func _init(period:int,seed_:int)->void:
	age=clampi(period,0,6)
	r.seed=seed_
	wood=WOOD[posmod(seed_,WOOD.size())]
	stone=STONE[posmod(seed_/7,STONE.size())]
	m.grounded=false

func tint(tone:Color,spread:=.12)->Color:
	var made:=tone*r.randf_range(1.-spread,1.+spread*.4)
	made.a=1.
	return made

## Closes the parts of the present building stage and goes on with the next one.
func cut(next:int)->void:
	if stage<0:return
	parts.append([stage,m])
	m=fresh()
	stage=next

## The triangles of a mesh between two heights.
static func band(mesh:ArrayMesh,low:float,high:float)->ArrayMesh:
	var made:=ArrayMesh.new()
	for k in mesh.get_surface_count():
		var from:=mesh.surface_get_arrays(k)
		var points:PackedVector3Array=from[Mesh.ARRAY_VERTEX]
		var keep:=PackedInt32Array()
		for i in range(0,points.size(),3):
			var middle:=(points[i].y+points[i+1].y+points[i+2].y)/3.
			if middle>=low and middle<high:keep.append(i)
		if keep.is_empty():continue
		var to:=[];to.resize(Mesh.ARRAY_MAX)
		for slot:int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR]:
			if from[slot]==null:continue
			var step:=12 if slot==Mesh.ARRAY_TANGENT else 3
			var some=from[slot].slice(0,0)
			for i in keep:some.append_array(from[slot].slice(i/3*step,i/3*step+step))
			to[slot]=some
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,to)
		made.surface_set_material(made.get_surface_count()-1,mesh.surface_get_material(k))
	return made

## Hands the finished parts to `parent`. Nothing here takes ground from a building plot.
func install(parent:Node3D,label:="Harbor")->void:
	parts.append([stage,m])
	for part:Array in parts:
		var holder:=Node3D.new()
		part[1].install(holder,1.)
		for node:Node in holder.get_children():
			holder.remove_child(node)
			node.name=label+"_"+str(node.name).trim_prefix("Heritage_")+("" if part[0]<0 else str(part[0]))
			node.remove_meta("heritage")
			node.set_meta("wall_sculpt",0)
			if part[0]>=0 and not bands.is_empty() and node is MeshInstance3D:
				for k in bands.size()+1:
					var some:=band(node.mesh,-INF if k==0 else bands[k-1],INF if k==bands.size() else bands[k])
					if some.get_surface_count()==0:continue
					var course:MeshInstance3D=node.duplicate()
					course.name=node.name+"_"+str(k);course.mesh=some
					course.set_meta("early_stage",k)
					parent.add_child(course)
				node.free()
				continue
			if part[0]>=0:node.set_meta("early_stage",part[0])
			parent.add_child(node)
		holder.free()
	parts.clear()
	if not mesh_at.is_empty():
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in mesh_at.size():
			st.set_uv(mesh_uv[i]);st.add_vertex(mesh_at[i])
		st.generate_normals()
		var web:=MeshInstance3D.new()
		web.name=label+"_Nets";web.mesh=st.commit();web.material_override=net_material()
		web.visibility_range_end=110.
		if stage>=0:web.set_meta("early_stage",3)
		parent.add_child(web)
		mesh_at.clear();mesh_uv.clear()
	var groups:={}
	for entry:Array in boulders:
		var key:=Vector2i(entry[0],entry[2] if stage>=0 else 0)
		if not groups.has(key):groups[key]=[]
		groups[key].append(entry[1])
	for key:Vector2i in groups:
		var many:=MultiMesh.new()
		many.transform_format=MultiMesh.TRANSFORM_3D
		many.mesh=boulder(key.x)
		many.instance_count=groups[key].size()
		for i in many.instance_count:many.set_instance_transform(i,groups[key][i])
		var node:=MultiMeshInstance3D.new()
		node.name="%s_Boulders%d_%d"%[label,key.x,key.y]
		node.multimesh=many
		node.visibility_range_end=rocks_seen
		if stage>=0:node.set_meta("early_stage",key.y)
		parent.add_child(node)
	boulders.clear()

## Knotted twine: a diamond of thin lines, drawn once.
static func net_material()->StandardMaterial3D:
	if netting!=null:return netting
	var size:=96
	var image:=Image.create(size,size,true,Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var u:=fposmod(float(x+y)/size,1.);var v:=fposmod(float(x-y)/size,1.)
			var near:=minf(minf(u,1.-u),minf(v,1.-v))
			image.set_pixel(x,y,Color(.62,.57,.44,1.-smoothstep(.045,.10,near)))
	image.generate_mipmaps()
	netting=StandardMaterial3D.new()
	netting.albedo_texture=ImageTexture.create_from_image(image)
	netting.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	netting.cull_mode=BaseMaterial3D.CULL_DISABLED
	netting.roughness=.95
	return netting

static func boulder(variant:int)->Mesh:
	if stones.has(variant):return stones[variant]
	var source:=Scenery.mesh_for("shore_boulder",variant) as ArrayMesh
	var mesh:Mesh=preload("res://scripts/heritage_fittings.gd").lighter(source)
	if mesh is ArrayMesh:mesh.surface_set_material(0,source.surface_get_material(0))
	stones[variant]=mesh
	return mesh

# ------------------------------------------------------------------ timber parts
## A driven pile. Weed and slime reach as high as the water does.
func pile(at:Vector3,top:float,radius:=.13,deep:=3.2)->void:
	var lean:=Vector3(r.randf_range(-.025,.025),0,r.randf_range(-.025,.025))
	m.pole(at+Vector3(0,-deep,0),at+Vector3(0,SEA+.17,0),radius*1.07,radius*1.05,"timber",tint(WET),8,false)
	m.pole(at+Vector3(0,SEA+.16,0),at+lean+Vector3(0,top,0),radius*1.03,radius*.93,"timber",tint(wood),8)

func rope(at:Vector3,radius:float,turns:=3)->void:
	var tone:=Color("dcc99a")
	for i in turns:
		m.turned(at+Vector3.UP*(i*.044),[[radius,0.],[radius+.022,.006],[radius+.026,.022],[radius+.018,.038],[radius,.043]],"oldreed",tint(tone,.1),9)

func coil(at:Vector3)->void:
	for i in 3:
		var wide:=.27-.03*i
		m.turned(at+Vector3(r.randf_range(-.015,.015),i*.045,r.randf_range(-.015,.015)),[[wide+.05,.0],[wide+.045,.036],[wide,.052],[wide-.045,.040],[wide-.05,.0]],"oldreed",tint(Color("dcc99a"),.1),12)

## What a ship is tied to. Timber first, then stone, later iron.
func bitt(at:Vector3,tied:=true)->void:
	if age==2:
		m.turned(at,[[.17,-.05],[.155,.34],[.20,.37],[.20,.47],[.13,.54],[.0,.55]],"ashlar",stone,12)
		if tied:rope(at+Vector3.UP*.16,.158)
	elif age>=5:
		m.turned(at,[[.21,.0],[.21,.045],[.135,.08],[.12,.30],[.175,.35],[.205,.41],[.17,.48],[.0,.50]],"iron",IRON,14)
		if tied:rope(at+Vector3.UP*.12,.125)
	else:
		var top:=.66+r.randf_range(-.05,.05)
		m.pole(at-Vector3.UP*.1,at+Vector3.UP*(top-.05),.125,.115,"timber",tint(wood),9,false)
		m.pole(at+Vector3.UP*(top-.05),at+Vector3.UP*top,.115,.075,"timber",tint(wood).lightened(.1),9)
		if age>=4:m.turned(at+Vector3.UP*(top-.17),[[.12,0.],[.136,.0],[.136,.06],[.12,.06]],"iron",IRON,9)
		if tied:rope(at+Vector3.UP*.20,.122)

func ladder(at:Vector3,along:Vector3,out:Vector3,top:=TOP+.45,foot:=-1.5)->void:
	var metal:=age>=5
	for s:float in [-1.,1.]:
		if metal:m.pole(at+along*s*.20+out*.05+Vector3.UP*foot,at+along*s*.20+out*.05+Vector3.UP*(top-.25),.022,.022,"iron",IRON,6)
		else:m.beam(at+along*s*.21+out*.05+Vector3.UP*foot,at+along*s*.21+out*.05+Vector3.UP*top,along,.07,.09,"timber",tint(wood).darkened(.12))
	var y:=SEA-.15
	while y<TOP-.02:
		m.pole(at-along*.2+out*.05+Vector3.UP*y,at+along*.2+out*.05+Vector3.UP*y,.022,.022,"iron" if metal else "timber",IRON if metal else tint(wood),6)
		y+=.27

func boards(a:Vector3,b:Vector3,across:Vector3,wide:float,step:=.215)->void:
	var length:=a.distance_to(b)
	var axis:=a.direction_to(b)
	var n:=maxi(1,roundi(length/step))
	for i in n:
		var p:=a.lerp(b,(i+.5)/n)
		var o0:=wide*.5+r.randf_range(-.03,.07);var o1:=wide*.5+r.randf_range(-.03,.07)
		var lift:=Vector3.UP*(-.042+r.randf_range(-.007,.007))
		m.beam(p-across*o0+lift,p+across*o1+lift,axis,length/n-r.randf_range(.010,.022),.084,"paletimber",tint(wood,.20))

func logs(a:Vector3,b:Vector3,across:Vector3,wide:float)->void:
	var length:=a.distance_to(b)
	var n:=maxi(1,roundi(length/.19))
	for i in n:
		var p:=a.lerp(b,(i+.5)/n)
		var thick:=length/n*.5
		var turn:=r.randf_range(-.02,.02)
		m.pole(p-across*(wide*.5+r.randf_range(-.05,.14))+Vector3.UP*(-thick+turn),p+across*(wide*.5+r.randf_range(-.05,.14))+Vector3.UP*(-thick-turn),thick,thick*.93,"timber",tint(wood,.2),7)

# ------------------------------------------------------------------ cargo and gear
func crate(at:Vector3,size:float,turn:float)->void:
	var x:=Vector3(cos(turn),0,-sin(turn));var z:=Vector3(sin(turn),0,cos(turn))
	var tone:=tint(Color("d6bd8e"),.15)
	m.box(at+Vector3.UP*size*.41,Vector3(size,size*.80,size)*.96,"boards",tone,turn)
	for s:float in [-1.,1.]:
		for f:float in [-1.,1.]:
			m.beam(at+x*s*size*.45+z*f*size*.49,at+x*s*size*.45+z*f*size*.49+Vector3.UP*size*.82,x,size*.12,.03,"paletimber",tone.darkened(.16))
			m.beam(at-x*size*.49+z*f*size*.495+Vector3.UP*size*(.41+s*.34),at+x*size*.49+z*f*size*.495+Vector3.UP*size*(.41+s*.34),Vector3.UP,size*.11,.03,"paletimber",tone.darkened(.12))

func barrel(at:Vector3,size:=1.,lying:=false,turn:=0.)->void:
	var kept:=m.pose
	var frame:=Transform3D(Basis(Vector3.UP,turn),at)
	if lying:frame*=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(0,.24*size,-.34*size))
	m.pose=kept*frame*Transform3D(Basis.from_scale(Vector3.ONE*size),Vector3.ZERO)
	m.turned(Vector3.ZERO,[[.185,.0],[.225,.17],[.24,.34],[.225,.51],[.185,.68]],"timber",tint(Color("c39d6b"),.15),12)
	m.turned(Vector3.ZERO,[[.185,.66],[.0,.655]],"boards",Color("d8bf92"),12)
	m.turned(Vector3.ZERO,[[.0,.02],[.185,.02]],"boards",Color("a88f68"),12)
	for y:float in [.10,.20,.46,.57]:
		var wide:=.196+.045*(1.-absf(y-.34)/.34)
		m.turned(Vector3.UP*y,[[wide,0.],[wide+.012,.0],[wide+.012,.035],[wide,.035]],"iron" if age>=3 else "oldreed",IRON if age>=3 else Color("a98a58"),12)
	m.pose=kept

## Two-handled jar for wine and oil; stands in a rack or leans on its neighbour.
func amphora(at:Vector3,lean:=0.,turn:=0.)->void:
	var kept:=m.pose
	m.pose=kept*Transform3D(Basis(Vector3.UP,turn)*Basis(Vector3.RIGHT,lean),at)
	var clay:=tint(Color("d08c5e"),.14)
	m.turned(Vector3.ZERO,[[.0,.0],[.035,.03],[.05,.12],[.13,.30],[.175,.48],[.165,.62],[.09,.72],[.055,.76],[.05,.90],[.07,.93],[.065,.96],[.045,.955]],"paint",clay,12)
	for s:float in [-1.,1.]:
		m.pole(Vector3(s*.05,.90,0),Vector3(s*.14,.84,0),.017,.017,"paint",clay,6)
		m.pole(Vector3(s*.14,.84,0),Vector3(s*.135,.66,0),.017,.017,"paint",clay,6)
	m.pose=kept

func sack(at:Vector3,turn:float)->void:
	var kept:=m.pose
	m.pose=kept*Transform3D(Basis(Vector3.UP,turn).scaled(Vector3(1.,1.,.72)),at)
	m.turned(Vector3.ZERO,[[.0,.0],[.20,.02],[.25,.13],[.235,.30],[.19,.42],[.075,.49],[.06,.53],[.10,.58],[.0,.575]],"cloth",tint(Color("cdbb95"),.12),10)
	m.pose=kept

func basket(at:Vector3,fish:bool)->void:
	m.turned(at,[[.16,.0],[.20,.02],[.25,.26],[.265,.29],[.245,.29],[.225,.24]],"wattle",tint(Color("d9c08e"),.1),12)
	m.turned(at,[[.23,.235],[.0,.255]],"paint",Color("8d9a9c") if fish else Color("8a5a34"),10)
	if not fish:return
	for i in 7:
		var a:=i*2.4;var p:=at+Vector3(cos(a)*.10*sqrt(i/3.),.25,sin(a)*.10*sqrt(i/3.))
		m.pole(p,p+Vector3(cos(a+1.3)*.17,.025,sin(a+1.3)*.17),.032,.010,"paint",Color("b4c0c2").darkened(r.randf()*.25),6)

## A net hung to dry over a rail between two forked poles, with its floats.
func net(a:Vector3,b:Vector3,out:Vector3)->void:
	for p:Vector3 in [a,b]:m.pole(p-Vector3.UP*.2,p+Vector3.UP*1.85,.055,.045,"timber",tint(wood),7)
	m.pole(a.lerp(b,-.06)+Vector3.UP*1.72,a.lerp(b,1.06)+Vector3.UP*1.72,.038,.034,"timber",tint(wood),7)
	var n:=6;var last:=[]
	for i in n+1:
		var t:=float(i)/n
		var p:=a.lerp(b,.04+.92*t)
		var sag:=.10*sin(PI*t*3.)
		var row:=[p+Vector3.UP*(.52+sag)-out*.22,p+Vector3.UP*(1.2)-out*.08,p+Vector3.UP*1.77,p+Vector3.UP*1.15+out*.10,p+Vector3.UP*(.66-sag)+out*.26]
		if i>0:
			for k in 4:
				for c:Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
					mesh_at.append((row if c.x else last)[k+c.y])
					mesh_uv.append(Vector2((i-1+c.x)*.42,(k+c.y)*.62)*6.)
		m.turned(row[4]-Vector3.UP*.06,[[.0,.0],[.05,.03],[.05,.07],[.0,.10]],"timber",Color("d8b98a"),6)
		last=row

func stack(at:Vector3,along:Vector3,long:float)->void:
	var side:=along.cross(Vector3.UP)
	for row in 3:
		for i in 4-row:
			var p:=at+side*((i-(3-row)*.5)*.27)+Vector3.UP*(.13+row*.22)
			m.pole(p-along*(long*.5+r.randf_range(-.1,.1)),p+along*(long*.5+r.randf_range(-.1,.1)),.128,.118,"timber",tint(wood),8)

## A pile of goods that belongs to the period. `kind` picks the trade.
func goods(at:Vector3,along:Vector3,out:Vector3,kind:int)->void:
	match posmod(kind,6):
		0:
			crate(at,.72,r.randf_range(-.15,.15)+atan2(-along.z,along.x))
			crate(at+along*.80,.60,r.randf_range(-.3,.3))
			crate(at+Vector3.UP*.60,.52,r.randf_range(-.4,.4))
			if age>=3:barrel(at+along*1.45+out*.1)
		1:
			if age in [1,2]:
				m.beam(at-along*.75+Vector3.UP*.34+out*.18,at+along*.75+Vector3.UP*.34+out*.18,Vector3.UP,.07,.05,"timber",tint(wood))
				for i in 5:amphora(at+along*(i-2)*.33+out*r.randf_range(-.04,.04),.13+r.randf()*.05,atan2(-out.x,-out.z))
				for i in 3:amphora(at+along*(i-1)*.36-out*.38,.16,atan2(-out.x,-out.z))
			else:
				for i in 3:barrel(at+along*(i-1)*.52)
				barrel(at+along*.26+Vector3.UP*.69,.95,false)
		2:
			for i in 4:sack(at+along*(i-1.5)*.44+out*r.randf_range(-.06,.06),r.randf()*TAU)
			for i in 2:sack(at+along*(i-.5)*.5+Vector3.UP*.36,r.randf()*TAU)
		3:stack(at,along,2.5)
		4:
			for i in 3:basket(at+along*(i-1)*.62,true)
			coil(at+along*1.25)
		5:
			for i in 2:barrel(at+along*(i*.55-.3),1.,true,atan2(out.x,out.z))
			coil(at+along*1.1);basket(at-along*1.0,false)

func lamp(at:Vector3)->void:
	m.beam(at-Vector3.UP*.1,at+Vector3.UP*2.35,Vector3.RIGHT,.11,.11,"timber",tint(wood).darkened(.1))
	m.pole(at+Vector3.UP*2.25,at+Vector3(0,2.38,-.42),.02,.02,"iron",IRON,6)
	var c:=at+Vector3(0,2.02,-.42)
	m.pole(c+Vector3.UP*.30,c+Vector3.UP*.36,.012,.012,"iron",IRON,5)
	m.turned(c,[[.075,.0],[.075,.02],[.06,.03],[.09,.22],[.12,.24],[.03,.31],[.0,.31]],"iron",IRON,6)
	m.turned(c,[[.062,.035],[.086,.215]],"paint",Color("ffd98a"),6)

# ------------------------------------------------------------------ landing stage
## The stage on piles, `length` metres from the beach to its head.
func landing(length:=12.,wide:=3.3)->void:
	var half:=wide*.5
	var bays:=maxi(2,roundi(length/2.35))
	# The seaward head stays where ships look for it.
	var z0:=-6.;var z1:=length-6.
	var short:=length<11.
	for i in bays+1:
		var z:=lerpf(z0+.30,z1-.35,float(i)/bays)
		var post:=i==0 or i==bays or i%2==0
		for s:float in [-1.,1.]:
			pile(Vector3(s*(half-.20),0,z),TOP+(r.randf_range(.46,.62) if post else -.13),.135 if age>0 else .12)
			if post:rope(Vector3(s*(half-.20),TOP+.17,z),.137,3 if i>0 else 4)
	cut(1)
	for i in bays+1:
		var z:=lerpf(z0+.30,z1-.35,float(i)/bays)
		m.beam(Vector3(-half-.06,TOP-.31,z+.15),Vector3(half+.06,TOP-.31,z+.15),Vector3.BACK,.17,.19,"timber",tint(wood).darkened(.18))
	for s:float in [-1.,0.,1.]:m.beam(Vector3(s*(half-.55),TOP-.155,z0+.06),Vector3(s*(half-.55),TOP-.155,z1-.06),Vector3.RIGHT,.16,.13,"timber",tint(wood).darkened(.15))
	cut(2)
	if age==0:logs(Vector3(0,TOP,z0),Vector3(0,TOP,z1),Vector3.RIGHT,wide-.05)
	else:boards(Vector3(0,TOP,z0),Vector3(0,TOP,z1),Vector3.RIGHT,wide)
	if age>=1:
		# A low kerb keeps barrows and casks out of the water.
		for s:float in [-1.,1.]:
			var z:=z0+.55
			while z<z1-1.6:
				var long:=minf(r.randf_range(1.7,2.5),z1-1.-z)
				m.hewn(Vector3(s*(half-.07),TOP,z),Vector3(s*(half-.07),TOP,z+long),Vector3.UP,.12,.10,tint(wood),.0,true,int(z*7.))
				z+=long+.55
	if not short:ladder(Vector3(half,0,z0+2.0),Vector3.BACK,Vector3.RIGHT)
	for x:float in [-.9,.0,.9]:
		m.pole(Vector3(x,-1.4,z0-.10),Vector3(x,TOP+.12,z0-.10),.075,.07,"timber",tint(TARRED),7)
	cut(3)
	m.group="detail"
	coil(Vector3(-half+.45,TOP,z0+1.15))
	if age>=1 and not short:basket(Vector3(half-.42,TOP,z1-2.6),true)
	m.group="walls"

## Boards on short trestles, or a gravelled causeway, from the stage over the wet sand.
## `line` holds plan points from the stage inland; `ground` gives the height below y=0.
func approach(line:PackedVector2Array,ground:Callable)->void:
	if line.size()<2:return
	var total:=0.
	for i in line.size()-1:total+=line[i].distance_to(line[i+1])
	if total<.4:return
	var steps:=maxi(2,ceili(total/.9))
	var points:=[];var walked:=0.
	for i in line.size()-1:
		var long:=line[i].distance_to(line[i+1])
		var n:=maxi(1,roundi(long/.9))
		for k in n:
			var p:=line[i].lerp(line[i+1],float(k)/n)
			points.append([p,walked+long*k/n])
		walked+=long
	points.append([line[line.size()-1],total])
	var levels:=[]
	for entry:Array in points:
		var t:float=entry[1]/total
		var floor_:float=ground.call(entry[0])
		levels.append(maxf(floor_+.07,lerpf(TOP,floor_+.05,smoothstep(0.,1.,t))))
	for i in points.size()-1:
		var a:=Vector3(points[i][0].x,levels[i],points[i][0].y)
		var b:=Vector3(points[i+1][0].x,levels[i+1],points[i+1][0].y)
		var flat:=Vector3(b.x-a.x,0,b.z-a.z).normalized()
		var side:=flat.cross(Vector3.UP)
		if age==0:logs(a,b,side,1.7)
		else:boards(a,b,side,2.0)
		var low:float=ground.call(points[i][0])
		if levels[i]-low>.16:
			for s:float in [-1.,1.]:pile(a+side*s*.82-Vector3.UP*a.y,a.y-.07,.085,maxf(.6,.5-low))
			m.beam(a-side*.98-Vector3.UP*.15,a+side*.98-Vector3.UP*.15,flat,.12,.12,"timber",tint(wood).darkened(.15))

# ------------------------------------------------------------------ quay
## One stretch of quay between two points of the shore (plan metres from its middle).
## `na`,`nb` point inland and are stretched so that neighbours meet without a gap.
## `free` keeps the middle clear for porters.
func quay(a:Vector2,b:Vector2,na:Vector2,nb:Vector2,open_a:=true,open_b:=true,free:=false)->void:
	var long:=a.distance_to(b)
	var at:=func(t:float,d:float,y:float)->Vector3:
		var p:=(a+na*d).lerp(b+nb*d,t)
		return Vector3(p.x,y,p.y)
	var axis:Vector3=(at.call(1.,0.,0.)-at.call(0.,0.,0.)).normalized()
	var land:Vector3=(at.call(.5,1.,0.)-at.call(.5,0.,0.)).normalized()
	front(at,axis,land,long)
	cut(1)
	apron(at,axis,land,long,open_a,open_b)
	cut(2)
	for t:float in [.24,.76]:bitt(at.call(t,FRONT+.55,TOP),r.randf()<.6)
	if r.randf()<.55:ladder(at.call(r.randf_range(.42,.58),FRONT-.02,0.),axis,-land)
	cut(3)
	m.group="detail"
	if r.randf()<.6:coil(at.call(r.randf_range(.32,.68),FRONT+.8,TOP))
	if r.randf()<.72:goods(at.call(r.randf_range(.78,.86) if free else r.randf_range(.34,.60),BACK-.75,TOP),axis,-land,r.randi())
	if r.randf()<.40:goods(at.call(r.randf_range(.12,.22),BACK-1.0,TOP),axis,-land,r.randi())
	if age<=3 and not free and r.randf()<.26:net(at.call(.70,BACK-.5,TOP),at.call(.95,BACK-.5,TOP),land)
	if age>=3 and r.randf()<.5:lamp(at.call(.98,BACK-.2,TOP))
	m.group="walls"

## The face towards the water in the manner of the period.
func front(at:Callable,axis:Vector3,land:Vector3,long:float)->void:
	match age:
		0,1:log_front(at,axis,land,long)
		2:block_front(at,axis,land,long,.34,"ashlar",false)
		3:rubble_front(at,axis,land,long)
		4:brick_front(at,axis,land,long)
		5:block_front(at,axis,land,long,.42,"ashlar",true)
		_:concrete_front(at,axis,land,long)

## Oak posts with logs laid behind them hold the fill; the edge is decked.
func log_front(at:Callable,axis:Vector3,land:Vector3,long:float)->void:
	var n:=maxi(2,roundi(long/.92))
	for i in n:
		var t:=(i+.5)/n
		pile(at.call(t,FRONT+.05,0.),TOP+(.10 if i%3 else r.randf_range(.30,.46)),.135,2.6)
	for k in 4:
		var y:=TOP-.16-k*.235
		m.pole(at.call(0.,FRONT+.30,y),at.call(1.,FRONT+.30,y),.122,.115,"timber",tint(wood if y>SEA+.05 else WET),8,false)
	m.hewn(at.call(0.,FRONT+.30,TOP-.06),at.call(1.,FRONT+.30,TOP-.06),Vector3.UP,.22,.12,tint(wood),.02,true,int(long*9.))
	boards(at.call(0.,FRONT+1.12,TOP+.02),at.call(1.,FRONT+1.12,TOP+.02),land,1.62,.225)

## Squared blocks in courses under a heavy coping.
func block_front(at:Callable,_axis:Vector3,_land:Vector3,long:float,high:float,mat:String,iron:bool)->void:
	var y:=TOP-.24
	var row:=0
	while y>-1.35:
		var t:=0.;var first:=r.randf_range(.3,.8) if row%2 else 0.
		while t<.999:
			var wide:=((first if t==0. and first>0. else r.randf_range(.72,1.25)) if not iron else (.55 if t==0. and row%2 else 1.1))/long
			var e:=minf(1.,t+wide)
			if 1.-e<.25/long:e=1.
			var push:=r.randf_range(.0,.035)
			var tone:=tint(stone,.10) if y>SEA+.2 else tint(stone,.1).lerp(WET,.55)
			m.beam(at.call(t+.004,FRONT+.30-push,y-high*.5),at.call(e-.004,FRONT+.30-push,y-high*.5),Vector3.UP,high-.012,.60,mat,tone)
			t=e
		y-=high;row+=1
	coping(at,long,.98 if iron else r.randf_range(.9,1.1),.24,.82)

func coping(at:Callable,long:float,step:float,high:float,deep:float)->void:
	var n:=maxi(1,roundi(long/step))
	for i in n:
		m.beam(at.call((i+.006)/n,FRONT+deep*.5-.10,TOP-high*.5+.02),at.call((i+.994)/n,FRONT+deep*.5-.10,TOP-high*.5+.02+r.randf_range(-.006,.006)),Vector3.UP,high,deep,"ashlar",tint(stone,.08).lightened(.05))

## Rubble laid in lime, with oak fenders and a coping of long stones.
func rubble_front(at:Callable,axis:Vector3,_land:Vector3,long:float)->void:
	var n:=maxi(2,ceili(long/1.6))
	for i in n:
		var t0:=float(i)/n;var t1:=float(i+1)/n
		m.quad(at.call(t0,FRONT+.02,-1.5),at.call(t1,FRONT+.02,-1.5),at.call(t1,FRONT+.10,TOP-.16),at.call(t0,FRONT+.10,TOP-.16),"rubble",stone,Vector2(t0*long,0.))
	for i in 5:
		var t:=r.randf_range(.05,.95)
		m.place("stone_a" if i%2 else "stone_c",Mesh_.seat(at.call(t,FRONT+.04,r.randf_range(SEA,TOP-.3)),-_land,Vector3.UP,Vector3.ONE*r.randf_range(1.5,2.4),r.randf_range(-.3,.3)),tint(stone,.1))
	coping(at,long,1.25,.22,.78)
	var posts:=maxi(2,roundi(long/2.1))
	for i in posts:
		var p:Vector3=at.call((i+.5)/posts,FRONT-.10,0.)
		m.beam(p-Vector3.UP*1.4,p+Vector3.UP*(TOP+.06),axis,.20,.17,"timber",tint(wood).darkened(.2))

func brick_front(at:Callable,_axis:Vector3,_land:Vector3,long:float)->void:
	m.quad(at.call(0.,FRONT+.02,-1.5),at.call(1.,FRONT+.02,-1.5),at.call(1.,FRONT+.02,TOP-.2),at.call(0.,FRONT+.02,TOP-.2),"brick",Color(.96,.92,.88))
	for y:float in [SEA+.02]:m.beam(at.call(0.,FRONT+.02,y),at.call(1.,FRONT+.02,y),Vector3.UP,.16,.12,"ashlar",stone)
	coping(at,long,1.05,.24,.85)
	for i in 3:
		var p:Vector3=at.call((i+.5)/3.,FRONT-.07,0.)
		m.beam(p-Vector3.UP*1.3,p+Vector3.UP*(TOP-.05),_axis,.17,.13,"timber",tint(TARRED))

func concrete_front(at:Callable,axis:Vector3,_land:Vector3,long:float)->void:
	var grey:=Color("a9a7a0")
	var n:=maxi(2,roundi(long/.55))
	for i in n:
		# Steel piles interlock in and out.
		var d:=FRONT+(.02 if i%2 else .16)
		m.quad(at.call((i+.05)/n,d,-1.6),at.call((i+.95)/n,d,-1.6),at.call((i+.95)/n,d,TOP-.42),at.call((i+.05)/n,d,TOP-.42),"iron",Color("6e5546"))
		var e:=FRONT+(.16 if i%2 else .02)
		m.quad(at.call((i+.95)/n,d,-1.6),at.call((i+1.05)/n,e,-1.6),at.call((i+1.05)/n,e,TOP-.42),at.call((i+.95)/n,d,TOP-.42),"iron",Color("5f4a3e"))
	m.beam(at.call(0.,FRONT+.32,TOP-.20),at.call(1.,FRONT+.32,TOP-.20),Vector3.UP,.46,.84,"limewash",grey)
	m.beam(at.call(0.,FRONT+.30,TOP+.035),at.call(1.,FRONT+.30,TOP+.035),Vector3.UP,.02,.14,"paint",Color("d9b23a"))
	for t:float in [.18,.5,.82]:
		var c:Vector3=at.call(t,FRONT-.14,TOP-.42)
		for k in 14:
			var u:=TAU*k/14.;var v:=TAU*(k+1)/14.
			m.pole(c+(axis*cos(u)+Vector3.UP*sin(u))*.30,c+(axis*cos(v)+Vector3.UP*sin(v))*.30,.105,.105,"paint",Color("2b2a2a"),6,false)

## The working floor behind the edge and the ramp down to the beach.
func apron(at:Callable,axis:Vector3,_land:Vector3,long:float,open_a:bool,open_b:bool)->void:
	var mat:String=["claydeck","claydeck","ashlar","fieldstone","fieldstone","ashlar","limewash"][age]
	var tone:Color=[Color("c9b28a"),Color("cdb68e"),stone,Color("d2cabb"),Color("c9c2b6"),stone.darkened(.04),Color("b3b0a8")][age]
	var start:=FRONT+(1.95 if age<=1 else .70)
	var slabs:=age in [2,5]
	var nx:=maxi(2,roundi(long/(1.0 if slabs else 1.7)));var nz:=7 if slabs else 4
	for j in nz:
		var d0:=lerpf(start,BACK,float(j)/nz);var d1:=lerpf(start,BACK,float(j+1)/nz)
		var shift:=(.5/nx if j%2 and slabs else 0.)
		for i in range(-1 if shift>0. else 0,nx):
			var t0:=maxf(0.,float(i)/nx+shift);var t1:=minf(1.,float(i+1)/nx+shift)
			var lift:=r.randf_range(-.008,.008) if slabs else 0.
			m.quad(at.call(t0,d0,TOP+lift),at.call(t0,d1,TOP+lift),at.call(t1,d1,TOP+lift),at.call(t1,d0,TOP+lift),mat,tint(tone,.09 if slabs else .04),Vector2(d0*1.3+i*.7,t0*long))
	# The ramp: the same floor, worn by carts, dying away in the sand with an uneven foot.
	var ramp_tone:=tone.darkened(.05)
	var profile:=[[BACK,TOP],[BACK+RAMP*.33,TOP-.20],[BACK+RAMP*.68,TOP-.44],[BACK+RAMP,TOP-.74]]
	var earth:="fieldstone" if age>=2 else "claydeck"
	var rn:=maxi(3,ceili(long/.85))
	var rows:=[[BACK,TOP,0.],[BACK+RAMP*.33,TOP-.20,.010],[BACK+RAMP*.56,TOP-.35,.022],[BACK+RAMP*.76,TOP-.50,.055],[BACK+RAMP*.92,TOP-.67,.10],[BACK+RAMP*1.12,TOP-.98,.12]]
	var nodes:=[]
	for i in rn+1:
		var line:=[]
		for row:Array in rows:
			# The two ends stay put, so that neighbouring sections meet.
			var play:=0. if i==0 or i==rn else r.randf_range(-1.,1.)
			line.append(at.call(float(i)/rn,row[0]+play*row[2]*2.4,row[1]+play*row[2]))
		nodes.append(line)
	for i in rn:
		for k in rows.size()-1:
			m.quad(nodes[i][k],nodes[i][k+1],nodes[i+1][k+1],nodes[i+1][k],earth,tint(ramp_tone,.05),Vector2(rows[k][0]*1.15,float(i)/rn*long))
	var face:String=["timber","timber","ashlar","rubble","brick","ashlar","limewash"][age]
	var face_tone:Color=wood.darkened(.12) if age<=1 else Color("a9a7a0") if age==6 else Color(.96,.92,.88) if age==4 else stone
	for end in 2:
		if not (open_a if end==0 else open_b):continue
		var t:=float(end)
		var out:=-axis if end==0 else axis
		var row:=[[FRONT+.30,TOP-.01],[BACK,TOP-.01],[profile[1][0],profile[1][1]],[profile[2][0],profile[2][1]],[profile[3][0],profile[3][1]]]
		for k in row.size()-1:
			var p0:Vector3=at.call(t,row[k][0],-1.3);var p1:Vector3=at.call(t,row[k+1][0],-1.3)
			var q0:Vector3=at.call(t,row[k][0],row[k][1]);var q1:Vector3=at.call(t,row[k+1][0],row[k+1][1])
			if end==0:m.quad(p0,p1,q1,q0,face,face_tone,Vector2(row[k][0],0.))
			else:m.quad(p1,p0,q0,q1,face,face_tone,Vector2(-row[k+1][0],0.))
		if age<=1:
			for d:float in [FRONT+.6,-1.4,.9,3.1]:pile(at.call(t,d,0.)+out*.10,TOP+.06,.11,1.8)
		else:
			var from:Vector3=at.call(t,FRONT+.75,TOP-.09)+out*.05;var to:Vector3=at.call(t,BACK,TOP-.09)+out*.05
			m.beam(from,to,Vector3.UP,.22,.42,"ashlar" if age!=6 else "limewash",stone.lightened(.04) if age!=6 else Color("a9a7a0"))

# ------------------------------------------------------------------ breakwater
## A mound of boulders with a path on its crest. `head` closes the seaward end.
func mole(a:Vector2,b:Vector2,na:Vector2,nb:Vector2,foot:bool,head:bool)->void:
	var long:=a.distance_to(b)
	var at:=func(t:float,d:float,y:float)->Vector3:
		var p:=(a+na*d).lerp(b+nb*d,t)
		return Vector3(p.x,y,p.y)
	var crest:=TOP+.32
	var n:=maxi(2,ceili(long/2.))
	for i in n:
		var t0:=float(i)/n;var t1:=float(i+1)/n
		for s:float in [-1.,1.]:
			var p0:Vector3=at.call(t0,s*3.4,-1.7);var p1:Vector3=at.call(t1,s*3.4,-1.7)
			var q0:Vector3=at.call(t0,s*1.0,crest-.16);var q1:Vector3=at.call(t1,s*1.0,crest-.16)
			if s>0.:m.quad(p1,p0,q0,q1,"rubble",stone.darkened(.12),Vector2(t0*long,0.))
			else:m.quad(p0,p1,q1,q0,"rubble",stone.darkened(.12),Vector2(t0*long,0.))
	var axis:Vector3=(at.call(1.,0.,0.)-at.call(0.,0.,0.)).normalized()
	cut(2)
	if age>=2:
		var slabs:=maxi(2,roundi(long/1.15))
		for i in slabs:
			m.beam(at.call((i+.01)/slabs,.0,crest-.11+r.randf_range(-.012,.012)),at.call((i+.99)/slabs,.0,crest-.11),axis.cross(Vector3.UP),1.9+r.randf_range(-.12,.08),.24,"ashlar",tint(stone,.12))
	else:logs(at.call(0.,0.,crest),at.call(1.,0.,crest),axis.cross(Vector3.UP),1.8)
	var step:=1.55
	for s:float in [-1.,1.]:
		for row in 2:
			var count:=maxi(1,roundi(long/step))
			for i in count:
				var t:=(i+.5+r.randf_range(-.3,.3))/count
				var d:=s*(1.75+row*1.25+r.randf_range(-.2,.2));var y:=crest-.42-row*.62+r.randf_range(-.12,.1)
				boulders.append([1+r.randi()%2,Transform3D(Basis(Vector3.UP,r.randf()*TAU).rotated(axis,r.randf_range(-.35,.35)).scaled(Vector3.ONE*r.randf_range(.62,.98)),at.call(t,d,y)),i%3])
	if head:
		var c:Vector3=at.call(1.,0.,0.)
		for i in 9:
			var u:=TAU*i/9.
			boulders.append([1+i%2,Transform3D(Basis(Vector3.UP,r.randf()*TAU).scaled(Vector3.ONE*r.randf_range(.75,1.05)),c+Vector3(cos(u)*2.4,crest-.72+r.randf_range(-.1,.1),sin(u)*2.4)),i%3])
		m.turned(c,[[2.0,-1.2],[1.8,crest-.12],[1.75,crest+.02],[.0,crest+.02]],"ashlar" if age>=2 else "rubble",stone,16)
		cut(3)
		m.group="detail"
		var post:=c+Vector3.UP*crest
		m.pole(post,post+Vector3.UP*2.5,.085,.07,"timber",tint(wood),8)
		m.turned(post+Vector3.UP*2.45,[[.05,.0],[.17,.08],[.22,.26],[.24,.28],[.20,.28],[.0,.20]],"iron",IRON,10)
		m.turned(post+Vector3.UP*2.63,[[.16,.0],[.12,.16],[.0,.34]],"paint",Color("ffb45a"),8)
		m.group="walls"
	if foot:
		var from:Vector3=at.call(0.,0.,crest);var down:=-axis
		for i in 4:m.beam(from+down*(.28+i*.42)-Vector3.UP*(.16+i*.2)-axis.cross(Vector3.UP)*.95,from+down*(.28+i*.42)-Vector3.UP*(.16+i*.2)+axis.cross(Vector3.UP)*.95,down,.44,.24,"ashlar" if age>=2 else "timber",tint(stone if age>=2 else wood,.1))

# ------------------------------------------------------------------ light
## A light for the approaches. Returns the height of its flame.
func lighthouse()->float:
	match age:
		0,1,2:return stepped_light()
		3:return round_light()
		4:return octagon_light()
	return lantern_light()

## The light of a single jetty: a stout pier of masonry with a roofed fire.
func small_light()->float:
	var mat:String=["fieldstone","fieldstone","ashlar","rubble","brick","ashlar","limewash"][age]
	var tone:=stone if age!=4 else Color(.96,.92,.88)
	m.turned(Vector3(0,-1.6,0),[[1.0,.0],[.95,1.75],[.88,1.95]],"ashlar" if age>=2 else "fieldstone",stone.darkened(.08),16)
	m.turned(Vector3(0,.35,0),[[.80,.0],[.58,3.3],[.74,3.42],[.74,3.6],[.0,3.6]],mat,tone,16)
	door(Vector3(0,.42,.80),Vector3.BACK,.55,1.25)
	slit(Vector3(0,2.5,-.67),Vector3.FORWARD,.12,.5)
	for i in 4:
		var u:=TAU*(i+.5)/4.
		m.beam(Vector3(cos(u)*.58,3.95,sin(u)*.58),Vector3(cos(u)*.58,5.0,sin(u)*.58),Vector3(-sin(u),0,cos(u)),.09,.09,"timber" if age<5 else "iron",tint(wood) if age<5 else IRON)
	m.turned(Vector3.UP*4.98,[[.95,.0],[.55,.42],[.0,.86]],["oldreed","oldreed","romantile","shingle","claytile","slate","slate"][age],Color(.92,.9,.87),12)
	m.turned(Vector3.UP*4.97,[[.0,.0],[.95,.0]],"boards",wood.darkened(.35),12)
	m.turned(Vector3.UP*3.95,[[.16,.0],[.18,.12],[.34,.26],[.36,.34],[.28,.34],[.0,.24]],"iron",IRON,12)
	return 4.2

func plinth(wide:float,high:float)->void:
	m.box(Vector3(0,high*.5-.6,0),Vector3(wide,high+1.2,wide),"ashlar",stone.darkened(.06))

func slit(at:Vector3,out:Vector3,wide:=.16,high:=.7)->void:
	var side:=Vector3.UP.cross(out)
	m.beam(at-side*(wide*.5+.09)-Vector3.UP*high*.5,at-side*(wide*.5+.09)+Vector3.UP*high*.5,side,.14,.10,"ashlar",stone.lightened(.05))
	m.beam(at+side*(wide*.5+.09)-Vector3.UP*high*.5,at+side*(wide*.5+.09)+Vector3.UP*high*.5,side,.14,.10,"ashlar",stone.lightened(.05))
	m.beam(at-side*(wide*.5+.2)+Vector3.UP*(high*.5+.07),at+side*(wide*.5+.2)+Vector3.UP*(high*.5+.07),Vector3.UP,.14,.12,"ashlar",stone.lightened(.05))
	m.quad(at-side*wide*.5-Vector3.UP*high*.5+out*.015,at+side*wide*.5-Vector3.UP*high*.5+out*.015,at+side*wide*.5+Vector3.UP*high*.5+out*.015,at-side*wide*.5+Vector3.UP*high*.5+out*.015,"paint",Color("17140f"))

func door(at:Vector3,out:Vector3,wide:=.95,high:=1.95)->void:
	var side:=Vector3.UP.cross(out)
	for s:float in [-1.,1.]:m.beam(at+side*s*(wide*.5+.12),at+side*s*(wide*.5+.12)+Vector3.UP*high,side,.24,.16,"ashlar",stone.lightened(.05))
	m.beam(at-side*(wide*.5+.3)+Vector3.UP*(high+.12),at+side*(wide*.5+.3)+Vector3.UP*(high+.12),Vector3.UP,.24,.2,"ashlar",stone.lightened(.05))
	var n:=5
	for i in n:m.beam(at+side*((i+.5)/n-.5)*wide+out*.03+Vector3.UP*.02,at+side*((i+.5)/n-.5)*wide+out*.03+Vector3.UP*(high-.02),side,wide/n-.012,.05,"paletimber",tint(Color("a5805a"),.1))
	for y:float in [.4,1.5]:m.beam(at-side*wide*.5+out*.065+Vector3.UP*y,at+side*wide*.42+out*.065+Vector3.UP*y,Vector3.UP,.07,.015,"iron",IRON)
	m.box(at+out*.35-Vector3.UP*.09,Vector3(absf(side.x)*1.5+absf(out.x)*.6,.18,absf(side.z)*1.5+absf(out.z)*.6),"ashlar",stone)

func tier(wide:float,top_wide:float,y0:float,y1:float,mat:="ashlar")->void:
	for i in 4:
		var out:=Vector3(sin(i*PI*.5),0,cos(i*PI*.5));var side:=Vector3.UP.cross(out)
		var a:=out*wide*.5;var b:=out*top_wide*.5
		m.quad(a-side*wide*.5+Vector3.UP*y0,a+side*wide*.5+Vector3.UP*y0,b+side*top_wide*.5+Vector3.UP*y1,b-side*top_wide*.5+Vector3.UP*y1,mat,stone,Vector2(i*1.3,-y0))
	m.box(Vector3(0,y1+.10,0),Vector3(top_wide+.34,.24,top_wide+.34),"ashlar",stone.lightened(.05))

func stepped_light()->float:
	plinth(5.6,.42)
	tier(4.8,4.4,.42,4.9);tier(3.5,3.25,5.12,8.6)
	for i in 4:
		var out:=Vector3(sin(i*PI*.5),0,cos(i*PI*.5))
		slit(out*2.27+Vector3.UP*3.2,out);slit(out*1.70+Vector3.UP*7.1,out)
	door(Vector3(0,.42,2.40),Vector3.BACK)
	m.turned(Vector3(0,8.82,0),[[1.25,.0],[1.16,2.3],[1.42,2.38],[1.42,2.58],[1.1,2.6],[.0,2.6]],"ashlar",stone,20)
	for i in 8:
		var u:=TAU*(i+.5)/8.
		m.pole(Vector3(cos(u)*1.24,11.42,sin(u)*1.24),Vector3(cos(u)*1.24,12.0,sin(u)*1.24),.05,.05,"iron",IRON,6)
	m.turned(Vector3(0,11.42,0),[[.35,.0],[.42,.12],[.72,.42],[.76,.5],[.66,.5],[.0,.34]],"iron",IRON,14)
	return 11.9

func round_light()->float:
	m.turned(Vector3.ZERO,[[2.75,-1.],[2.7,.35],[2.42,.45],[2.25,2.6],[2.05,6.],[1.92,9.2],[2.0,9.3],[2.3,9.55],[2.3,9.75],[.0,9.75]],"rubble",stone,24)
	m.turned(Vector3.UP*9.75,[[2.3,.0],[2.3,.62],[2.05,.62],[2.05,.0]],"rubble",stone,24)
	for i in 6:
		var u:=TAU*i/6.
		m.box(Vector3(cos(u)*2.17,10.56,sin(u)*2.17),Vector3(.5,.42,.3),"ashlar",stone,-u+PI*.5)
	for i in 4:
		var u:=TAU*i/4.+.4;var out:=Vector3(cos(u),0,sin(u))
		slit(out*(2.18-i*.09)+Vector3.UP*(2.6+i*1.7),out)
	door(Vector3(0,.35,2.42),Vector3.BACK)
	for i in 6:
		var u:=TAU*(i+.5)/6.
		m.beam(Vector3(cos(u)*1.35,9.75,sin(u)*1.35),Vector3(cos(u)*1.35,12.0,sin(u)*1.35),Vector3(-sin(u),0,cos(u)),.14,.14,"timber",tint(wood))
	m.turned(Vector3.UP*11.95,[[1.85,.0],[1.2,.75],[.55,1.55],[.0,2.15]],"shingle",Color(.86,.83,.79),12)
	m.turned(Vector3.UP*11.93,[[.0,.0],[1.85,.0]],"boards",wood.darkened(.35),12)
	m.turned(Vector3.UP*9.75,[[.3,.0],[.3,.5],[.55,.75],[.62,.95],[.52,.95],[.0,.8]],"iron",IRON,12)
	return 10.75

func octagon_light()->float:
	m.turned(Vector3.ZERO,[[2.9,-1.],[2.85,.4],[2.6,.5]],"ashlar",stone,8)
	m.turned(Vector3.UP*.5,[[2.45,.0],[1.95,7.2]],"limewash",Color("efe8d8"),8)
	for y:float in [3.6,7.6]:m.turned(Vector3.UP*y,[[2.42-.5*(y-.5)/7.2,.0],[2.56-.5*(y-.5)/7.2,.06],[2.56-.5*(y-.5)/7.2,.22],[2.4-.5*(y-.5)/7.2,.28]],"brick",Color(.96,.9,.86),8)
	m.turned(Vector3.UP*7.7,[[1.95,.0],[2.4,.32],[2.4,.46],[.0,.46]],"ashlar",stone,8)
	rail(2.28,8.16,8)
	cage(1.25,8.16,1.9,8,Color("6f7a5a"))
	door(Vector3(0,.5,2.28),Vector3.BACK)
	for i in 3:
		var u:=TAU*(i+1)/8.*2.+PI/8.;var out:=Vector3(cos(u),0,sin(u))
		slit(out*(2.12-i*.13)+Vector3.UP*(2.4+i*1.7),out,.3,.6)
	return 8.95

func lantern_light()->float:
	var red:=Color("a93a2c")
	m.turned(Vector3.ZERO,[[2.7,-1.],[2.65,.35],[2.35,.45]],"ashlar",stone,24)
	for i in 5:
		var y:=.45+i*2.05
		var r0:=2.15-.15*i;var r1:=2.15-.15*(i+1)
		m.turned(Vector3.UP*y,[[r0,.0],[r1,2.05]],"limewash",red if i%2 else Color("f3efe6"),24)
	m.turned(Vector3.UP*10.7,[[1.4,.0],[1.95,.4],[1.95,.54],[.0,.54]],"ashlar",stone,24)
	rail(1.86,11.24,16)
	cage(1.05,11.24,1.9,12,Color("3c4a48"))
	door(Vector3(0,.45,2.16),Vector3.BACK)
	for i in 3:
		var u:=1.1+i*2.1;var out:=Vector3(cos(u),0,sin(u))
		slit(out*(1.96-i*.2)+Vector3.UP*(2.9+i*2.6),out,.34,.62)
	return 12.05

func rail(wide:float,y:float,sides:int)->void:
	for i in sides:
		var u:=TAU*(i+.5)/sides;var v:=TAU*(i+1.5)/sides
		var a:=Vector3(cos(u)*wide,y,sin(u)*wide);var b:=Vector3(cos(v)*wide,y,sin(v)*wide)
		m.pole(a,a+Vector3.UP*.95,.022,.022,"iron",IRON,5)
		for h:float in [.5,.93]:m.pole(a+Vector3.UP*h,b+Vector3.UP*h,.018,.018,"iron",IRON,5,false)

## Glazed room round the lamp, with a cowl of copper.
func cage(wide:float,y:float,high:float,sides:int,metal:Color)->void:
	m.turned(Vector3.UP*y,[[wide+.06,.0],[wide+.06,.42],[wide,.45]],"iron",metal,sides)
	m.turned(Vector3.UP*(y+.45),[[wide-.05,.0],[wide-.05,high-.6]],"paint",Color("ffe9ad"),sides)
	for i in sides:
		var u:=TAU*i/sides;var p:=Vector3(cos(u)*wide,y+.4,sin(u)*wide)
		m.pole(p,p+Vector3.UP*(high-.45),.03,.03,"iron",metal,5)
	m.turned(Vector3.UP*(y+high-.1),[[wide+.16,.0],[wide+.12,.10],[wide*.72,.48],[wide*.25,.78],[.10,.86],[.13,1.0],[.0,1.12]],"iron",Color("6f8f7c"),sides)

# ------------------------------------------------------------------ crane
## The still part stands on `root`; the turning part is returned with the point of its
## rope as metadata. Both share the pivot.
func crane(root:Node3D,light:=false)->Node3D:
	var turning:=Node3D.new()
	turning.name="Hoist"
	var tip:=Vector3(2.43,3.53,0.)
	match (1 if light and age<5 else age):
		0,1:
			for i in 3:
				var u:=TAU*i/3.+.4
				m.pole(Vector3(cos(u)*.85,-.05,sin(u)*.85),Vector3(cos(u)*.10,1.75,sin(u)*.10),.075,.06,"timber",tint(wood),7)
			rope(Vector3(0,1.55,0),.14,4)
			install(root,"CraneFoot")
			m=fresh()
			m.pole(Vector3(-1.5,2.0,0),Vector3(2.5,3.62,0),.085,.06,"timber",tint(wood),8)
			m.pole(Vector3(0,.2,0),Vector3(0,2.75,0),.10,.085,"timber",tint(wood),8)
			m.pole(Vector3(-1.45,2.02,0),Vector3(0,2.72,0),.02,.02,"oldreed",Color("dcc99a"),5)
			m.turned(Vector3(-1.45,1.25,0),[[.0,.0],[.28,.06],[.33,.32],[.22,.58],[.05,.66],[.05,.78]],"fieldstone",stone,10)
		2,3,4:
			var sill:=.05
			m.box(Vector3(0,sill+.08,0),Vector3(2.3,.16,2.3),"timber",wood.darkened(.12))
			m.turned(Vector3.UP*.2,[[.55,.0],[.5,.35],[.0,.36]],"timber",wood.darkened(.2),12)
			install(root,"CraneFoot")
			m=fresh()
			treadwheel_crane()
		_:
			m.turned(Vector3.ZERO,[[1.05,.0],[1.05,.25],[.7,.4],[.62,1.1],[.0,1.12]],"iron",Color("3e4a4c"),16)
			install(root,"CraneFoot")
			m=fresh()
			iron_crane()
	install(turning,"Crane")
	m=fresh()
	turning.set_meta("tip",tip)
	root.add_child(turning)
	return turning

func fresh()->Mesh_:
	var next:=Mesh_.new();next.grounded=false
	return next

## A timber house that turns with the wind-wheel inside it, where men walk.
func treadwheel_crane()->void:
	var roof:String={2:"romantile",3:"shingle",4:"claytile"}[age]
	for x:float in [-1.05,.55]:
		for z:float in [-.8,.8]:m.beam(Vector3(x,.55,z),Vector3(x,3.05,z),Vector3.RIGHT,.17,.17,"timber",tint(wood))
	for z:float in [-.8,.8]:
		m.beam(Vector3(-1.2,.62,z),Vector3(.75,.62,z),Vector3.UP,.18,.17,"timber",tint(wood))
		m.beam(Vector3(-1.2,3.0,z),Vector3(.75,3.0,z),Vector3.UP,.18,.17,"timber",tint(wood))
		m.beam(Vector3(-1.0,.75,z),Vector3(.5,2.9,z),Vector3.UP,.12,.10,"timber",tint(wood).darkened(.1))
		# The jib springs from the frame and is braced from below.
		m.beam(Vector3(.45,2.75,z*.42),Vector3(2.5,3.62,z*.12),Vector3.UP,.20,.15,"timber",tint(wood))
		m.beam(Vector3(.55,1.35,z*.5),Vector3(1.85,3.25,z*.22),Vector3.UP,.13,.11,"timber",tint(wood).darkened(.08))
	for x:float in [-1.05,.55]:
		m.beam(Vector3(x,3.0,-.95),Vector3(x,3.0,.95),Vector3.UP,.16,.16,"timber",tint(wood))
	# The back wall is boarded against the weather, the sides stay open to the wheel.
	for i in 8:m.beam(Vector3(-1.15,.7,-.72+i*.205),Vector3(-1.15,2.95,-.72+i*.205),Vector3.BACK,.19,.03,"paletimber",tint(wood,.16))
	var hub:=Vector3(-.25,1.72,0)
	m.pole(hub-Vector3(0,0,1.0),hub+Vector3(0,0,1.0),.085,.085,"timber",wood.darkened(.15),8)
	for z:float in [-.42,.42]:
		for i in 16:
			var u:=TAU*i/16.;var v:=TAU*(i+1)/16.
			var a:=hub+Vector3(cos(u)*.98,sin(u)*.98,z);var b:=hub+Vector3(cos(v)*.98,sin(v)*.98,z)
			m.beam(a,b,Vector3(cos((u+v)*.5),sin((u+v)*.5),0),.13,.07,"timber",tint(wood),false)
			if i%4==0:m.beam(hub+Vector3(0,0,z),a,Vector3(-sin(u),cos(u),0),.09,.06,"timber",tint(wood))
	for i in 28:
		var u:=TAU*i/28.
		m.beam(hub+Vector3(cos(u)*.95,sin(u)*.95,-.44),hub+Vector3(cos(u)*.95,sin(u)*.95,.44),Vector3(-sin(u),cos(u),0),.13,.025,"paletimber",tint(wood,.15))
	var ridge:=4.0;var eave:=3.02
	for s:float in [-1.,1.]:
		var a:=Vector3(-1.45,eave,s*1.18);var b:=Vector3(.95,eave,s*1.18);var c:=Vector3(.95,ridge,0);var d:=Vector3(-1.45,ridge,0)
		if s>0.:m.quad(a,b,c,d,roof)
		else:m.quad(b,a,d,c,roof)
		if s>0.:m.quad(b-Vector3.UP*.04,a-Vector3.UP*.04,d-Vector3.UP*.04,c-Vector3.UP*.04,"boards",wood.darkened(.35))
		else:m.quad(a-Vector3.UP*.04,b-Vector3.UP*.04,c-Vector3.UP*.04,d-Vector3.UP*.04,"boards",wood.darkened(.35))
	m.pole(Vector3(-1.5,ridge+.02,0),Vector3(1.0,ridge+.02,0),.06,.06,"timber" if age==3 else roof,Color(.95,.92,.9),7)
	for x:float in [-1.43,.93]:
		var side:=1. if x>0. else -1.
		var p:=[Vector3(x,eave,1.1),Vector3(x,eave,-1.1),Vector3(x,ridge-.06,0)]
		if side<0.:p.reverse()
		m.face(PackedVector3Array(p),PackedVector2Array([Vector2(0,0),Vector2(2.2,0),Vector2(1.1,-.95)]),"boards",tint(wood))
	m.turned(Vector3(2.43,3.45,-.06),[[.0,.0],[.14,.0],[.14,.12],[.0,.12]],"timber",wood.darkened(.25),10)
	m.pole(Vector3(.2,3.12,0),Vector3(2.43,3.62,0),.018,.018,"oldreed",Color("dcc99a"),5,false)

func iron_crane()->void:
	var paint_:=Color("5a4a3a") if age==5 else Color("c9962e")
	m.box(Vector3(-.35,1.72,0),Vector3(2.1,1.15,1.5),"boards" if age==5 else "limewash",Color("8a9a86") if age==5 else Color("d9b24a"))
	m.box(Vector3(-.35,2.35,0),Vector3(2.3,.12,1.7),"iron",IRON)
	if age==5:
		m.turned(Vector3(-1.05,1.15,0),[[.42,.0],[.42,1.35],[.16,1.6],[.14,2.55],[.19,2.6],[.0,2.6]],"iron",IRON,12)
	for z:float in [-.42,.42]:
		var a:=Vector3(.65,1.5,z);var b:=Vector3(2.48,3.6,z*.25)
		m.beam(a,b,Vector3.UP,.12,.07,"iron",paint_)
		m.beam(a+Vector3(-.25,.75,0),b+Vector3(0,.0,0),Vector3.UP,.08,.05,"iron",paint_)
		for i in 6:
			var t:=(i+.3)/6.;var u:=(i+.9)/6.
			m.pole(a.lerp(b,t),(a+Vector3(-.25,.75,0)).lerp(b,u),.02,.02,"iron",paint_,5)
	m.pole(Vector3(-.2,2.4,0),Vector3(2.43,3.62,0),.014,.014,"iron",IRON,5,false)
	m.turned(Vector3(2.43,3.47,-.05),[[.0,.0],[.15,.0],[.15,.1],[.0,.1]],"iron",IRON,12)

## The rope and what hangs from it; `Works.animate` lifts and lowers them.
func tackle(turning:Node3D)->void:
	var k=load("res://scripts/harbor_kit.gd").new(age,7)
	k.m.pole(Vector3(0,-.5,0),Vector3(0,.5,0),.018,.018,"oldreed",Color("dcc99a"),6,false)
	var line:=Node3D.new();line.name="Line"
	k.install(line,"Line")
	turning.add_child(line)
	k=load("res://scripts/harbor_kit.gd").new(age,11)
	k.m.turned(Vector3(0,-.12,0),[[.0,.0],[.07,.02],[.08,.10],[.05,.2],[.0,.22]],"timber" if age<5 else "iron",wood.darkened(.2) if age<5 else IRON,8)
	for s:float in [-1.,1.]:
		for f:float in [-1.,1.]:k.m.pole(Vector3(0,-.10,0),Vector3(s*.34,-.52,f*.28),.013,.013,"oldreed",Color("dcc99a"),5,false)
	k.crate(Vector3(0,-1.14,0),.74,0.)
	var sling:=Node3D.new();sling.name="Sling"
	k.install(sling,"Sling")
	turning.add_child(sling)

# ------------------------------------------------------------------ small houses on the quay
## Frame, boarded walls and a roof of the period. `open_side` leaves the front free.
func shed(centre:Vector3,wide:float,deep:float,eave:float,rise:float,open_front:bool,cover:="")->void:
	var roof:String=cover if cover!="" else ["oldreed","oldreed","romantile","shingle","claytile","slate","slate"][age]
	var x:=wide*.5;var z:=deep*.5
	var wall:String=["wattle","boards","limewash","boards","brick","brick","limewash"][age]
	var tone:Color=[Color("d8c49c"),wood,Color("e9dfc9"),wood,Color(.97,.93,.9),Color(.97,.92,.88),Color("cfcdc6")][age]
	for s:float in [-1.,1.]:
		for f:float in [-1.,1.]:m.beam(centre+Vector3(s*x,-.02,f*z),centre+Vector3(s*x,eave,f*z),Vector3.RIGHT,.17,.17,"timber",tint(wood).darkened(.1))
		m.beam(centre+Vector3(s*x,eave-.02,-z-.18),centre+Vector3(s*x,eave-.02,z+.18),Vector3.UP,.17,.16,"timber",tint(wood).darkened(.1))
	var panel:=func(p:Vector3,q:Vector3,high:float)->void:
		if wall=="boards":
			var n:=maxi(2,roundi(p.distance_to(q)/.21));var side:=p.direction_to(q)
			for i in n:
				var c:=p.lerp(q,(i+.5)/n)
				m.beam(c,c+Vector3.UP*high,side,p.distance_to(q)/n-.01,.05,"paletimber",tint(tone,.16))
		else:
			m.quad(p,q,q+Vector3.UP*high,p+Vector3.UP*high,wall,tone)
			m.quad(q,p,p+Vector3.UP*high,q+Vector3.UP*high,wall,tone.darkened(.12))
	panel.call(centre+Vector3(-x,0,z),centre+Vector3(x,0,z),eave)
	panel.call(centre+Vector3(-x,0,-z),centre+Vector3(-x,0,z),eave)
	panel.call(centre+Vector3(x,0,z),centre+Vector3(x,0,-z),eave)
	if not open_front:panel.call(centre+Vector3(x,0,-z),centre+Vector3(-x,0,-z),eave)
	gable(centre+Vector3.UP*eave,x+.34,z+.32,rise,roof)
	for f:float in [-1.,1.]:
		var p:=[centre+Vector3(-x,eave,f*z),centre+Vector3(x,eave,f*z),centre+Vector3(0,eave+rise*.86,f*z)]
		if f<0.:p.reverse()
		m.face(PackedVector3Array(p),PackedVector2Array([Vector2(0,0),Vector2(wide,0),Vector2(wide*.5,-rise*.86)]),"boards",tint(wood))
		p.reverse()
		m.face(PackedVector3Array(p),PackedVector2Array([Vector2(0,0),Vector2(wide,0),Vector2(wide*.5,-rise*.86)]),"boards",tint(wood).darkened(.2))

## Ridge along z; `x`,`z` are half sizes at the eaves.
func gable(at:Vector3,x:float,z:float,rise:float,mat:String)->void:
	var thick:=.13 if mat in ["oldreed","thatch"] else .055
	var low:=-.10
	var up:=Vector3.UP*thick
	for s:float in [-1.,1.]:
		var a:=at+Vector3(s*x,low,s*z);var b:=at+Vector3(s*x,low,-s*z);var c:=at+Vector3(0,rise,-s*z);var d:=at+Vector3(0,rise,s*z)
		m.quad(a+up,b+up,c+up,d+up,mat,tint(Color(.98,.97,.96),.05),Vector2(s*.7,0.))
		m.quad(b,a,d,c,"boards",wood.darkened(.35))
		m.quad(a,b,b+up,a+up,mat,Color(.82,.79,.76))
		for f:float in [-1.,1.]:
			var e:=at+Vector3(s*x,low,f*z);var g:=at+Vector3(0,rise,f*z)
			m.beam(e+Vector3(0,.02,f*.01),g+Vector3(0,.02,f*.01),Vector3.UP,.17,.05,"paletimber",tint(wood).darkened(.1))
	m.pole(at+Vector3(0,rise+thick*.6,-z-.02),at+Vector3(0,rise+thick*.6,z+.02),.075,.075,mat,Color(.94,.92,.9),7)
	for i in 3:
		var p:=lerpf(-z+.1,z-.1,i*.5)
		for s:float in [-1.,1.]:m.beam(at+Vector3(s*(x-.12),low+.02,p),at+Vector3(0,rise-.05,p),Vector3.BACK,.10,.10,"timber",wood.darkened(.3))

func awning(a:Vector3,b:Vector3,out:Vector3,colour:Color)->void:
	var n:=maxi(4,roundi(a.distance_to(b)/.34))
	for i in n:
		var p:=a.lerp(b,float(i)/n);var q:=a.lerp(b,float(i+1)/n)
		var tone:=colour if i%2==0 else Color("e9dcc0")
		var e0:=p+out*1.05-Vector3.UP*.42;var e1:=q+out*1.05-Vector3.UP*.42
		m.quad(e0,e1,q,p,"cloth",tone)
		m.quad(e0-Vector3.UP*.17,e1-Vector3.UP*.17,e1,e0,"cloth",tone.darkened(.08))
	for p:Vector3 in [a,b]:m.pole(p+out*1.03-Vector3.UP*.44,p-Vector3.UP*.95,.022,.022,"timber",wood,5)

func flag(parent:Node3D,at:Vector3,high:float,colour:Color)->void:
	m.pole(at,at+Vector3.UP*high,.05,.032,"timber",tint(wood),8)
	m.turned(at+Vector3.UP*high,[[.0,.0],[.06,.05],[.0,.14]],"iron",IRON,8)
	var node:=MultiMeshInstance3D.new()
	node.name="HarborFlag"
	var many:=MultiMesh.new()
	many.transform_format=MultiMesh.TRANSFORM_3D;many.use_colors=true
	many.mesh=preload("res://scripts/rampart_dressing.gd").shape("flag");many.instance_count=1
	many.set_instance_transform(0,Transform3D(Basis.from_scale(Vector3(1.25,.72,1.)),at+Vector3.UP*(high-.06)))
	many.set_instance_color(0,colour.srgb_to_linear() if RenderingServer.get_current_rendering_method()!="gl_compatibility" else colour)
	node.multimesh=many;node.extra_cull_margin=2.
	parent.add_child(node)
