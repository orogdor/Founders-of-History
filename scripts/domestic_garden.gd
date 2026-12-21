extends RefCounted
## Reusable, low-polygon planting groups. These are detail meshes, never
## paid amenities, harvestable crops or additional obstacles on the navigation map.
const Craft=preload("res://scripts/domestic_craft.gd")
const Furniture=preload("res://scripts/domestic_furniture.gd")
const BARK:=Color("614128")
const SOIL:=Color("5e402a")
const STONE:=Color("9e9271")
const LEAVES:=[Color("50692f"),Color("77923d"),Color("8da543"),Color("5c8136")]
const FLOWERS:=[Color("f7ce52"),Color("dc6c37"),Color("b880b9"),Color("ffe5b5")]
static var cache:={}
static var foliage:ShaderMaterial

static func outdoor_material()->ShaderMaterial:
	if foliage==null:
		foliage=ShaderMaterial.new()
		foliage.shader=preload("res://scripts/garden_weather.gdshader")
	return foliage

static func mesh_for(kind:String)->MeshInstance3D:
	if kind in ["vine","linen"]:
		var fitting:=Furniture.create("arbor" if kind=="vine" else "dryingFrame")
		fitting.name="Planting_"+kind
		return fitting
	if not cache.has(kind):
		var kit:=Craft.new()
		match kind:
			"apple","olive","plum":tree(kit,kind)
			"urn","jars":planters(kit,kind)
			"border","kitchen","beans":bed(kit,kind)
			_:return null
		# Keep the indoor furniture material dry. Only the outdoor planting
		# meshes share this finish, without adding passes or per-tree nodes.
		var mesh:=kit.finish()
		mesh.surface_set_material(0,outdoor_material())
		cache[kind]=mesh
	var result:=MeshInstance3D.new()
	result.name="Planting_"+kind
	result.mesh=cache[kind]
	return result

static func flowers(kit:Craft,p:Vector3,i:int)->void:
	var top:=p+Vector3.UP*(.33+.035*(i%4))
	kit.stick(p,top,.019,LEAVES[0])
	var c:Color=FLOWERS[i%4]
	for j in 5:
		var theta:=TAU*j/5.
		var a:=Vector3(cos(theta),0,sin(theta))
		var b:=a.cross(Vector3.UP)
		kit.tri(top,top+a*.103+b*.044+Vector3.UP*.036,top+a*.103-b*.044+Vector3.UP*.036,c)
	kit.board(top+Vector3.UP*.018,Vector3(.048,.038,.048),Color("f8bd41"))

static func pot(kit:Craft,at:Vector3,s:float,glaze:Color)->void:
	var rings:=[]
	for v in [[0.,0.],[.12,.02],[.2,.23],[.21,.38],[.19,.43],[.115,.51],[.115,.56],[.137,.57],[.134,.61],[.095,.606],[.086,.51],[0.,.49]]:
		rings.append([v[0]*s,v[1]*s])
	kit.turned(at,rings,[Color("49291f"),Color("c5894a"),glaze,Color("efdbad"),glaze,Color("ad4925"),Color("c5894a"),Color("d4a557"),Color("49291f"),Color("49291f"),Color("49291f")])
	for sign_:float in [-1.,1.]:
		var hand:=at+Vector3(.234*sign_,.486,0)*s
		kit.stick(at+Vector3(.108*sign_,.55,0)*s,hand,.038*s,glaze)
		kit.stick(hand,at+Vector3(.198*sign_,.365,0)*s,.038*s,glaze)

static func planters(kit:Craft,kind:String)->void:
	var n:=2 if kind=="jars" else 1
	for i in n:
		var size:=.8 if i else 1.
		var p:=Vector3(.45*i,0,.37*i)
		pot(kit,p,1.3*size,Color("3c7976") if i else Color("ad5936"))
		var stem:=p+Vector3.UP*.757*size
		kit.spray(stem,.48*size,.44*size,15+i,true)
		for j in 4:
			var root:=stem+Vector3(cos(1.7*j),0,sin(1.7*j))*.14*size+Vector3.UP*.08*size
			flowers(kit,root,i+2*j)

# A darker interior with short outer shoots and folded leaf pairs. Keep
# the foliage in the tree's cached mesh and within its existing clearance.
static func crown(kit:Craft,center:Vector3,r:float,h:float,base:Color,seed_value:int,olive:bool)->void:
	var bottom:=center-Vector3.UP*h*.66
	var top:=center+Vector3.UP*h+Vector3(.15,0,-.08)
	var ring:=PackedVector3Array()
	var middle:=PackedVector3Array()
	for i in 7:
		var phi:=i*TAU/7.+seed_value*.77
		var d:=r*(.70+.13*sin(i*37.+seed_value))
		ring.append(center+Vector3(cos(phi)*d,-.06+.07*sin(i*3.),sin(phi)*d))
		middle.append(center+Vector3(cos(phi+.31)*d*.76,h*(.42+.19*cos(i*5.)),sin(phi+.31)*d*.76))
	for i in 7:
		var j:=(i+1)%7
		var tint:=base.lightened(.024*((i+seed_value)%4))
		kit.tri(bottom,ring[j],ring[i],tint.darkened(.21))
		kit.tri(ring[i],ring[j],middle[i],tint.darkened(.062))
		kit.tri(middle[i],ring[j],middle[j],tint)
		kit.tri(middle[i],middle[j],top,tint.lightened(.09))
		for layer in 2:
			var shoot:Vector3=ring[i] if layer==0 else middle[i]
			var axis:=(shoot-center).normalized()
			var tangent:=axis.cross(Vector3.UP).normalized()
			for side:float in [-1.,1.]:
				var start:=shoot.lerp(center,.10)
				var length:=r*(.30+.055*sin(i*4.+side+seed_value))
				var tip:=shoot+(axis+tangent*side*.78)*length
				tip.y+=length*(.20*layer+.49*sin(seed_value+side+i*1.7))
				var wing:=(tip-start).cross(Vector3.UP).normalized()*r*(.064 if olive else .123)
				var fold:=start.lerp(tip,.49)-Vector3.UP*.036
				var colour:=tint.lerp(LEAVES[(i+seed_value+layer)%4],.24).lightened(.05*layer)
				kit.tri(start,tip,fold+wing,colour)
				kit.tri(start,fold-wing,tip,colour.darkened(.16))

static func tree(kit:Craft,kind:String)->void:
	var olive:=kind=="olive"
	var plum:=kind=="plum"
	var trunk:=Vector3(-.16,.85,.05)
	var spire:=Vector3(.03,1.75,0)
	kit.stick(Vector3(0,-.1,0),trunk,.182,BARK)
	kit.stick(trunk,spire,.119,BARK.lightened(.08))
	for i in 6:
		var t:=2.39996*i
		var dir:=Vector3(cos(t),0,sin(t))
		var elbow:=trunk+dir*.38+Vector3.UP*(.38+i*.085)
		var end:=elbow+dir*.26+Vector3.UP*(.27+i*.015)
		kit.stick(trunk.lerp(spire,i*.09),elbow,.092,BARK)
		kit.stick(elbow,end,.057,BARK.lightened(.11))
		var hue:Color=LEAVES[i%4]
		if olive:hue=hue.lerp(Color("819671"),.68)
		if plum:hue=hue.lerp(Color("335e46"),.62)
		crown(kit,end,.64 if olive else .56,.52 if olive else .71,hue,i,olive)
		if not olive:
			for j in 3:
				var p:=end+dir*.375+dir.cross(Vector3.UP)*(.16*(j-1))+Vector3.UP*(.135*((i+j)%3)-.1)
				kit.stick(end+dir*.21+Vector3.UP*.12,p,.015,BARK)
				kit.turned(p,[[0,-.068],[.073,0],[.044,.064],[0,.069]],[Color("542d54") if plum else Color("d24924")],5)
	crown(kit,spire+Vector3.UP*.47,.67,.52 if olive else .8,Color("889959") if olive else LEAVES[1],7,olive)
	for i in 5:
		var root:=Vector3(.32*cos(i*1.25),.025,.35*sin(i*1.25))
		kit.spray(root,.22,.21,i)

static func bed(kit:Craft,kind:String)->void:
	var flowers_only:=kind=="border"
	var length:=2.15 if flowers_only else 2.85
	var width:=.58 if flowers_only else 1.18
	var half:=length*.5
	kit.board(Vector3(0,.026,0),Vector3(length,.127,width),SOIL)
	for side in [-1,1]:
		var z:float=side*width*.49
		for i in 8:
			var x:float=-half+(i+.5)*length/8.
			var h:float=.15+.03*sin(i*2.7+side)
			kit.board(Vector3(x,.047,z),Vector3(length/8.-.012,h,.117),STONE.darkened(.06*(i%3)))
		kit.board(Vector3(side*half,.045,0),Vector3(.095,.167,width),STONE)
	for i in 6:
		var x:float=-half+(i+.5)*length/6.
		var p:=Vector3(x,.091,0)
		if flowers_only:
			kit.spray(p,.26,.27,i,true)
			flowers(kit,p,i%3)
			flowers(kit,p+Vector3(.09,.04,-.05),i%3)
		else:
			kit.spray(p+Vector3.BACK*.25,.39,.27,i,true)
			kit.spray(p-Vector3.BACK*.25,.31,.26,6-i)
	if kind!="beans":return
	for i in 4:
		var x:=float(i)*.78-1.17
		var ridge:=Vector3(x,1.56,0)
		for sign_ in [-1,1]:
			var foot:=Vector3(x,.08,.42*sign_)
			kit.stick(foot,ridge,.043,BARK)
			for j in 3:
				var plant:=foot.lerp(ridge,.24+.26*j)
				kit.spray(plant,.26,.215,i+j)
	kit.stick(Vector3(-1.35,1.56,0),Vector3(1.35,1.56,0),.052,BARK)
