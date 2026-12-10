extends RefCounted
## Seven original diorama meshes, batched by finish. +Z is the public approach.
## Early courts use the Story Circle plot; a separate Theater unlocks in the Iron Age.
const PAINT := "res://assets/painted/variants/"
const BASE_COLOURS := {
	"oak": "ae8458", "beam": "684a34",
	"raw": "b2a693", "ashlar": "d9c7a6",
	"clay": "c88a5f", "brick": "a56856",
	"reed": "d7b371", "roof": "b77156",
	"cloth": "a34130", "blue": "467c8d",
	"gold": "cd9a54", "dark": "36302d",
	"slate": "737d7e", "glass": "386271",
	"light": "ffe0a6", "soil": "8f8867",
	"concrete": "b4b1a2", "orange": "a65039", "ember":"cf6834"
}
# Colour, pore/groove size and reflection are different materials, not one
# general building finish. Keep their source tiles in the shared city palette.
const DEFAULT_DETAIL := {
	"oak": ["wood",3,1.56,.62,.86,"c09e79"],
	"beam": ["wood",2,1.30,.55,.88,"8a7760"],
	"raw": ["stone",3,1.14,.86,.92,"c5baaa"],
	"ashlar": ["plaster",2,1.81,.42,.88,"e0d5bd"],
	"clay": ["brick",3,1.68,.73,.92,"d0a28e"],
	"brick": ["period_millBrick",2,1.66,.86,.91,"daa793"],
	"reed": ["reed",3,1.48,.78,.91,"d6bd99"],
	"roof": ["period_romanTile",2,1.33,.81,.76,"d0a998"],
	"cloth": ["linen",1,.69,.32,.96,"aa4e44"],
	"blue": ["linen",3,.76,.32,.94,"56859e"],
	"gold": ["metal",3,.55,.26,.61,"dcab66"],
	"slate": ["period_slate",2,1.64,.77,.86,"c0c6c7"],
	"soil": ["period_aegeanGravel",1,1.23,.52,.96,"c6b499"],
	"concrete": ["period_boardConcrete",2,1.63,.65,.82,"c8c0af"],
	"woven_floor": ["weave",1,.83,.68,.96,"d0ac83"]
}
const DETAIL_BY_AGE := {
	0: {"raw":["stone",2,.93,.74,.92,"d8cdbc"]},
	1: {"clay":["period_cutClay",1,1.52,.68,.94,"d7ad95"],"beam":["period_norseTimber",2,1.52,.51,.89,"9a8066"]},
	2: {"raw":["period_aegeanStone",2,1.38,.67,.91,"c3b4a1"],"ashlar":["period_aegeanPlaster",2,1.55,.47,.86,"e8ddc6"],"soil":["period_aegeanGravel",3,1.16,.60,.95,"d7c9ae"]},
	3: {"roof":["period_norseShingle",2,1.40,.77,.88,"b78d72"],"oak":["period_norseTimber",3,1.62,.65,.87,"c3a17b"],"raw":["period_medievalMasonry",3,1.46,.82,.92,"d5c9b8"],"ashlar":["period_medievalLime",2,1.44,.50,.92,"ebe1c7"]},
	4: {"clay":["period_romanBrick",2,1.71,.72,.90,"ddb29c"],"ashlar":["plaster",1,1.72,.44,.82,"e8dac0"]},
	5: {"raw":["period_pavingSetts",3,1.65,.73,.88,"c3c0ae"],"blue":["period_maritimePaint",2,1.04,.49,.69,"8ac0d0"],"gold":["period_castIron",0,.66,.42,.64,"c6ac7d"]},
	6: {"slate":["period_membrane",2,2.13,.37,.83,"858d96"],"ashlar":["period_boardConcrete",3,1.92,.52,.85,"e3daca"]}
}
static var meshes: Dictionary = {}
static var map_meshes: Dictionary = {}
static var materials: Dictionary = {}
var batches: Dictionary = {}
var map_scale := false
var material_age := -1
static var stamp_material: StandardMaterial3D

static func visual_age(kind: String, age: int) -> int:
	# Historic circles survive in later cities in the Bronze court form.
	var period := clampi(age,0,6)
	return mini(period,1) if kind == "story_circle" else maxi(period,2)

static func create(kind: String, age: int) -> Node3D:
	var period := visual_age(kind,age)
	if not meshes.has(period):
		var maker := new()
		maker.material_age = period
		match period:
			0: maker.stone()
			1: maker.bronze()
			2: maker.iron()
			3: maker.medieval()
			4: maker.renaissance()
			5: maker.industrial()
			6: maker.modern()
		meshes[period] = maker.bake()
	var wrapper := Node3D.new()
	var model := MeshInstance3D.new()
	model.name = "PerformanceVenueAge%d" % period
	model.mesh = meshes[period]
	wrapper.add_child(model)
	return wrapper

## A floor stain instead of a floating slab. Preview and world-map silhouettes
## don't need it; in a placed detail view it follows precisely the same ground.
static func attach_court_ground(wrapper: Node3D, kind: String, age: int, sample_height: Callable) -> void:
	var period := visual_age(kind,age)
	if period not in [0,1,3]:
		return
	if stamp_material==null:
		stamp_material=StandardMaterial3D.new()
		stamp_material.albedo_color=Color("a99b80")
		stamp_material.albedo_texture=load(PAINT+"period_aegeanGravel_2.png")
		stamp_material.roughness=.97
		stamp_material.metallic_specular=.13
		stamp_material.vertex_color_use_as_albedo=true
		stamp_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		stamp_material.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
		stamp_material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	t.set_material(stamp_material)
	var radii := Vector2(3.76,3.10) if period==0 else (Vector2(3.17,2.50) if period==1 else Vector2(3.62,3.54))
	var offset := 0.0 if period==0 else (0.50 if period==1 else .99)
	var rings: Array[PackedVector3Array]=[]
	var colours: Array[PackedColorArray]=[]
	var pose := wrapper.transform
	var inverse := pose.affine_inverse()
	var bands := 6
	var segments := 32
	for band in range(bands+1):
		var ring := PackedVector3Array()
		var colors := PackedColorArray()
		var fraction := float(band)/float(bands)
		for i in segments:
			var a := TAU*float(i)/float(segments)
			var radius := fraction*(1.0+.043*sin(a*5.0)+.039*cos(a*3.0))
			var px := cos(a)*radii.x*radius
			var pz := sin(a)*radii.y*radius+offset
			var world := pose*Vector3(px,0.0,pz)
			world.y = float(sample_height.call(world.x,world.z))+.045
			ring.append(inverse*world)
			var mask:=1.0-smoothstep(.55,1.0,fraction)
			var tint:=.945+.055*cos(a*4.3+fraction*4.)
			colors.append(Color(tint,tint,tint,mask*(.81 if period==0 else .60)))
		rings.append(ring)
		colours.append(colors)
	for band in bands:
		for i in segments:
			var j := (i+1)%segments
			var indices: Array[Vector2i]=[Vector2i(band,i),Vector2i(band+1,i),Vector2i(band+1,j)]
			if band>0:
				indices.append_array([Vector2i(band,i),Vector2i(band+1,j),Vector2i(band,j)])
			for k in indices:
				var pos := rings[k.x][k.y]
				t.set_color(colours[k.x][k.y])
				t.set_normal(Vector3.UP)
				t.set_uv(Vector2(pos.x,pos.z)*.65)
				t.add_vertex(pos)
	t.index()
	var ground := MeshInstance3D.new()
	ground.name="CourtGroundFinish"
	ground.mesh=t.commit()
	ground.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wrapper.add_child(ground)

static func map_mesh(kind: String, age: int) -> ArrayMesh:
	var period := visual_age(kind,age)
	if not map_meshes.has(period):
		var maker := new()
		maker.map_scale = true
		maker.miniature(period)
		map_meshes[period] = maker.bake()
	return map_meshes[period]

static func finish(key: String, age := -1) -> StandardMaterial3D:
	var cache_key := "%s:%d" % [key,age]
	if not materials.has(cache_key):
		var base: String = BASE_COLOURS.get(key,"ffffff")
		var detail: Array = DETAIL_BY_AGE.get(age,{}).get(key,DEFAULT_DETAIL.get(key,[]))
		var material := StandardMaterial3D.new()
		material.resource_name = key
		material.albedo_color = Color(detail[5]) if not detail.is_empty() else Color(base)
		material.vertex_color_use_as_albedo = true
		material.roughness = .88
		if key!="map":material.metallic_specular = .28
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if not detail.is_empty():
			var base_path := PAINT + "%s_%d" % [detail[0],detail[1]]
			material.albedo_texture = load(base_path+".png")
			material.normal_texture = load(base_path+"_normal.png")
			material.normal_enabled = material.normal_texture != null
			material.normal_scale = float(detail[3])
			material.roughness = float(detail[4])
			material.texture_repeat = true
			material.uv1_scale = Vector3.ONE / float(detail[2])
			material.uv1_triplanar = true
			material.uv1_triplanar_sharpness = 5.0
		match key:
			"glass":
				material.albedo_color = Color("527681")
				material.roughness = .31
				material.metallic_specular = .48
				material.metallic = .10
			"gold":
				material.metallic = .38 if age<5 else .22
			"ember":
				material.emission_enabled=true
				material.emission=Color("f55322")
				material.emission_energy_multiplier=.59
			"light":
				material.emission_enabled = true
				material.emission = Color("ffc879")
				material.emission_energy_multiplier = .38
		materials[cache_key] = material
	return materials[cache_key]

func surface(key: String) -> SurfaceTool:
	if map_scale:
		key = "map"
	if not batches.has(key):
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		t.set_material(finish(key,material_age))
		batches[key] = t
	return batches[key]

func bake() -> ArrayMesh:
	var result := ArrayMesh.new()
	for t: SurfaceTool in batches.values():
		t.index()
		t.commit(result)
	return result

func face(key: String, points: Array[Vector3], outward: Vector3, value: float) -> void:
	var t := surface(key)
	var norm := (points[2]-points[0]).cross(points[1]-points[0]).normalized()
	if norm.is_zero_approx():
		return
	var reverse := norm.dot(outward)<0
	if reverse:
		norm = -norm
	for i in range(1,points.size()-1):
		var ids := [0,i+1,i] if reverse else [0,i,i+1]
		for k: int in ids:
			t.set_normal(norm)
			var tint := Color(value,value,value,1)
			if map_scale:
				tint *= Color(BASE_COLOURS[key])
			else:
				tint *= pigment(key,points[k],norm)
			t.set_color(tint)
			t.set_uv(Vector2(points[k].x,points[k].z))
			t.add_vertex(points[k])

func pigment(key: String, p: Vector3, norm: Vector3) -> Color:
	# Hand-painted hue bands are much larger than the normal map. They keep
	# adjacent tiling and panels from reading as a single stamped surface.
	var warm := sin(p.x*.93+p.z*.64+p.y*.41)
	var mottled := sin(p.z*1.29-p.x*.52+p.y*.84)
	if key=="glass":
		var sky := smoothstep(.44,3.98,p.y)
		return Color(.57+sky*.31,.74+sky*.25,.87+sky*.23)*(.92+warm*.095)
	if key=="dark" or key=="light":
		return Color.WHITE
	var value := .965+warm*.054+mottled*.038
	var vertical := 1.0-absf(norm.y)
	if key in ["ashlar","raw","clay","brick","concrete"]:
		value *= 1.0-vertical*(1.0-smoothstep(.15,1.28,p.y))*.12
	return Color(value+warm*.033,value,value-warm*.032)

func box(key: String, p: Vector3, dims: Vector3, yaw := 0.0, value := 1.0) -> void:
	var d := dims * .5
	var vv: Array[Vector3] = []
	for v: Vector3 in [Vector3(-d.x,-d.y,-d.z),Vector3(d.x,-d.y,-d.z),Vector3(d.x,-d.y,d.z),Vector3(-d.x,-d.y,d.z),
		Vector3(-d.x,d.y,-d.z),Vector3(d.x,d.y,-d.z),Vector3(d.x,d.y,d.z),Vector3(-d.x,d.y,d.z)]:
		vv.append(p+v.rotated(Vector3.UP,yaw))
	for ids: Array in [[0,1,2,3],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]]:
		var poly: Array[Vector3] = [vv[ids[0]],vv[ids[1]],vv[ids[2]],vv[ids[3]]]
		face(key,poly,poly[0].lerp(poly[2],.5)-p,value)

func bar(key: String, a: Vector3, b: Vector3, width: float, depth: float, value := 1.0) -> void:
	var axis := (b-a).normalized()
	var normal := Vector3.FORWARD if absf(axis.dot(Vector3.FORWARD))<.96 else Vector3.RIGHT
	var u := axis.cross(normal).normalized()*width*.5
	var v := axis.cross(u).normalized()*depth*.5
	var r: Array[Vector3] = [u+v,-u+v,-u-v,u-v]
	for i in 4:
		var j := (i+1)%4
		face(key,[a+r[i],b+r[i],b+r[j],a+r[j]],r[i]+r[j],value)
	face(key,[a+r[0],a+r[1],a+r[2],a+r[3]],-axis,value)
	face(key,[b+r[0],b+r[1],b+r[2],b+r[3]],axis,value)

func disk(key: String, p: Vector3, r: float, top: float, h: float, n := 12, z_scale := 1.0, taper := 1.0, wobble := .0) -> void:
	for i in n:
		var a := TAU*float(i)/n
		var b := TAU*float(i+1)/n
		var va := Vector3(cos(a),0,sin(a)*z_scale)*r*(1.+wobble*sin(a*5.+.39))
		var vb := Vector3(cos(b),0,sin(b)*z_scale)*r*(1.+wobble*sin(b*5.+.39))
		var x := p+va+Vector3.UP*(top-h)
		var y := p+vb+Vector3.UP*(top-h)
		var tx := p+va*taper+Vector3.UP*top
		var ty := p+vb*taper+Vector3.UP*top
		var tint := 1. + sin(float(i)*5.73)*.10
		if material_age==0 and key=="raw":
			var bx := p+va*.91+Vector3.UP*(top-h*.26)
			var by := p+vb*.91+Vector3.UP*(top-h*.26)
			face(key,[x,y,by,bx],va+vb,tint*.83)
			face(key,[bx,by,ty,tx],va+vb+Vector3.UP*r,tint)
		else:
			face(key,[x,y,ty,tx],va+vb,tint)
		face(key,[tx,ty,p+Vector3.UP*top],Vector3.UP,tint if map_scale else tint*1.04)
		face(key,[x,y,p+Vector3.UP*(top-h)],Vector3.DOWN,tint)

func arc(key: String, p: Vector3, r: float, width: float, low: float, high: float, a: float, b: float, n: int, squash := 1.0, lintel := false) -> void:
	for i in n:
		var u := lerpf(a,b,float(i)/n)
		var v := lerpf(a,b,float(i+1)/n)
		var d := (b-a)*.012/n
		var off := Vector3(cos(u+d),0,sin(u+d)*squash)
		var end := Vector3(cos(v-d),0,sin(v-d)*squash)
		var rad := r + .02*sin(i*7.1)
		var verts: Array[Vector3] = [
			p+off*(rad-width)+Vector3.UP*low,p+end*(rad-width)+Vector3.UP*low,
			p+end*rad+Vector3.UP*low,p+off*rad+Vector3.UP*low,
			p+off*(rad-width)+Vector3.UP*high,p+end*(rad-width)+Vector3.UP*high,
			p+end*rad+Vector3.UP*high,p+off*rad+Vector3.UP*high]
		var tint := .91 + .095*cos(float(i)*2.1+rad)
		var center := verts[0].lerp(verts[6],.5)
		for ids: Array in [[0,1,2,3],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]]:
			var poly: Array[Vector3] = [verts[ids[0]],verts[ids[1]],verts[ids[2]],verts[ids[3]]]
			face(key,poly,poly[0].lerp(poly[2],.5)-center,tint if not lintel else 1.04)

func banner(key: String, x: float, y: float, z: float, w: float, h: float, insignia := true) -> void:
	bar("beam",Vector3(x-w*.61,y,z),Vector3(x+w*.61,y,z),.055,.055)
	for side: float in [-1,1]:
		var a := Vector3(x-w*.5,y,z)
		var b := Vector3(x+w*.5,y,z)
		var c := Vector3(x+w*.47,y-h*.82,z+.06)
		var d := Vector3(x,y-h,z+.15)
		var e := Vector3(x-w*.47,y-h*.82,z+.06)
		face(key,[a,b,c,d,e],Vector3(0,0,side),1.0)
	if not map_scale:
		# Selvages read against the canopy shadow without brightening the whole flag.
		for side: float in [-1,1]:
			var a := Vector3(x+side*w*.43,y-.07,z+.008)
			var b := Vector3(x+side*w*.40,y-h*.79,z+.061)
			var c := Vector3(x,y-h*.942,z+.145)
			bar("gold",a,b,.019,.016,.86)
			bar("gold",b,c,.018,.016,.86)
	if insignia:
		var p := Vector3(x,y-h*.43,z+.075)
		face("gold",[p+Vector3(0,w*.21,0),p+Vector3(w*.18,0,0),p+Vector3(0,-w*.21,0),p+Vector3(-w*.18,0,0)],Vector3.BACK,1.08)

# Facade artwork uses the same opaque batches as bodies and trims. The
# shapes are readable before tiny brush and fabric details become visible.
func emblem(key: String, p: Vector3, w: float, h: float, tint: float) -> void:
	face(key,[p+Vector3(0,h*.50,0),p+Vector3(w*.50,h*.12,0),p+Vector3(w*.42,-h*.23,0),
		p+Vector3(0,-h*.50,0),p+Vector3(-w*.42,-h*.23,0),p+Vector3(-w*.50,h*.12,0)],Vector3.BACK,tint)

func rosette(key: String, p: Vector3, r: float, n: int, tint: float) -> void:
	for i in n:
		var u:=float(i)*TAU/n
		var point:=Vector3(cos(u),sin(u),0.)
		var left:=Vector3(cos(u-.22),sin(u-.22),0.)
		var right:=Vector3(cos(u+.22),sin(u+.22),0.)
		face(key,[p+point*r,p+left*r*.53,p+point*r*.33,p+right*r*.53],Vector3.BACK,tint-.10*sin(i*3.1))

func stage_mask(key: String, dark_key: String, p: Vector3, scale_value: float, tilt: float) -> void:
	var shape: Array[Vector3]=[]
	for v: Vector3 in [Vector3(-.44,.45,0),Vector3(-.10,.37,0),Vector3(.34,.48,0),Vector3(.39,.12,0),
		Vector3(.30,-.20,0),Vector3(.10,-.44,0),Vector3(-.11,-.39,0),Vector3(-.35,-.18,0)]:
		shape.append(p+v.rotated(Vector3.BACK,tilt)*scale_value)
	face(key,shape,Vector3.BACK,1.08)
	for side: float in [-1,1]:
		var eye:=p+Vector3(side*.174,.135,.015).rotated(Vector3.BACK,tilt)*scale_value
		emblem(dark_key,eye,scale_value*.21,scale_value*.11,.91)
	var mouth:=p+Vector3(0,-.17,.016).rotated(Vector3.BACK,tilt)*scale_value
	emblem(dark_key,mouth,scale_value*.25,scale_value*.13,.92)

func gable(key: String, p: Vector3, w: float, depth: float, rise: float, rows: int) -> void:
	for side: float in [-1,1]:
		var eave := p+Vector3(0,0,side*depth*.5)
		var ridge := p+Vector3.UP*rise
		for i in rows:
			var a := ridge.lerp(eave,float(i)/rows)
			var b := ridge.lerp(eave,float(i+1)/rows)
			var g := Vector3.RIGHT*w*.5
			face(key,[a-g,a+g,b+g,b-g],Vector3.UP,1.01-.095*i/maxf(1,rows-1))
			var lip := b-Vector3.UP*.047
			face(key,[b-g,b+g,lip+g,lip-g],Vector3(0,0,side),.76)
		bar("beam",eave-Vector3.RIGHT*w*.5,eave+Vector3.RIGHT*w*.5,.135,.17,.91)
	bar(key,p+Vector3(-w*.515,rise+.035,0),p+Vector3(w*.515,rise+.035,0),.18,.21,1.09)
	for x: float in [-w*.5,w*.5]:
		var center := p+Vector3(x,0,0)
		face("ashlar",[center+Vector3(0,0,-depth*.47),center+Vector3(0,rise*.92,0),center+Vector3(0,0,depth*.47)],Vector3(x,0,0),.88)
		for side: float in [-1,1]:
			bar("beam",center+Vector3(0,rise,0),center+Vector3(0,-.045,side*depth*.5),.13,.14)

func stairs(key: String, x: float, z: float, w: float, steps: int, rise: float, run: float) -> void:
	for i in steps:
		var h := rise*(i+1)
		box(key,Vector3(x,h*.5,z-(i+.5)*run),Vector3(w,h,run+.009),0,1.08-i*.035)

func stone() -> void:
	# The rear windbreak gives the storytelling court its silhouette, while
	# the open side facing the path still reads as an entrance.
	for i in 7:
		var a := PI+0.54+float(i)*.34
		var p := Vector3(cos(a)*2.95,0,sin(a)*2.63)
		var h := .50+.30*sin(i*2.7+.9)
		disk("raw",p,.38+.065*sin(i*1.6),h,h+.19,7,.90,.63,.17)
		if i%2==0:
			disk("slate",p*1.035,.25,.23,.47,7,.82,.71,.18)
	disk("woven_floor",Vector3(0,0,-.93),1.54,.21,.08,14,.62,1,.04)
	for i in 13:
		var a := .16+float(i)*.428
		if i in [3,4,9,10,11,12]:
			continue
		var p := Vector3(cos(a)*2.93,0,sin(a)*2.52)
		var h := .33+.10*sin(i*3.91)
		disk("raw",p,.38+.065*sin(i*2.7),h,h+.025,7,.82,.77,.13)
		if i in [1,6,11]:
			var q := p*.79
			box("oak",q+Vector3.UP*.23,Vector3(.80,.12,.29),-a-PI*.5,.99)
	for side: float in [-1,1]:
		var x := side*1.29
		bar("beam",Vector3(x,0,-1.69),Vector3(x*.92,2.4,-1.77),.15,.19)
		bar("oak",Vector3(x*1.21,.06,-2.14),Vector3(x*.92,2.01,-1.77),.11,.12)
		for n in 3:
			disk("reed",Vector3(x*.95,0,-1.76),.133,2.08+n*.062,.039,8)
		banner("cloth",x*.81,2.1,-1.6,.38,.84)
	bar("oak",Vector3(-1.39,2.31,-1.72),Vector3(1.37,2.42,-1.79),.13,.15)
	for x: float in [-1.22,1.22]:
		emblem("gold",Vector3(x,2.34,-1.637),.155,.145,.92)
	for i in 9:
		var a := i*TAU/9.
		var p := Vector3(cos(a)*.37,0,.62+sin(a)*.37)
		disk("raw",p,.142,.27,.15,6,.86,.75,.11)
	disk("dark",Vector3(0,0,.62),.276,.152,.025,10)
	for i in 9:
		var a:=i*2.39
		var rr:=.062+float(i)*.019
		var at:=Vector3(cos(a)*rr,0,.62+sin(a)*rr)
		disk("ember",at,.027+.014*sin(i*7.7),.244+.064*sin(i*2.3),.032,5,1.0,.62)
	for side: float in [-1,1]:
		var p := Vector3(side*.22,.19,.62)
		bar("beam",p+Vector3(-.12,0,-.17),p+Vector3(.1,.063,.17),.075,.087)
		disk("clay",Vector3(side*.14,0,.58),.09,.254,.067,7)
	for i in 5:
		var a := i*2.40
		var r := 2.37+.20*sin(i*4.6)
		disk("raw",Vector3(cos(a)*r,0,sin(a)*r),.13,.205,.135,6,.86,.75,.10)
	for side: float in [-1,1]:
		disk("clay",Vector3(side*1.88,0,-1.85),.21,.44,.32,9,1,.66)
		disk("clay",Vector3(side*1.88,0,-1.85),.17,.49,.06,9)
		disk("dark",Vector3(side*1.88,0,-1.85),.125,.493,.019,9)
	for i in 2:
		var x := -.9+i*.42
		bar("beam",Vector3(x,.13,1.42),Vector3(x+.18,.13,1.69),.04,.051,.87)

func bronze() -> void:
	box("clay",Vector3(0,.04,-1.42),Vector3(5.95,.58,2.58))
	box("ashlar",Vector3(0,.36,-1.42),Vector3(6.10,.14,2.67))
	for i in 15:
		box("oak",Vector3((i-7)*.38,.47,-1.26),Vector3(.368,.11,2.13),0,1.+.11*sin(i*3.73))
	stairs("raw",0,.67,1.05,3,.146,.19)
	box("clay",Vector3(0,1.04,-2.46),Vector3(5.6,1.63,.37))
	box("ashlar",Vector3(0,1.57,-2.25),Vector3(5.64,.13,.09))
	for side: float in [-1,1]:
		for i in 3:
			var x := side*(.61+float(i)*.78)
			box("raw",Vector3(x,.23,-.111),Vector3(.62,.085,.075),0,1.04-.036*i)
		disk("raw",Vector3(side*2.91,0,-2.11),.38,.83,.98,8,1,.91)
	for x: float in [-2.75,-1.52,1.52,2.75]:
		disk("raw",Vector3(x,0,-.48),.25,.57,.23,8,1,.85)
		bar("beam",Vector3(x,.54,-.48),Vector3(x,2.41,-.49),.177,.19)
		bar("oak",Vector3(x-.28,2.24,-.48),Vector3(x,1.9,-.48),.12,.13)
	for side: float in [-1,1]:
		banner("blue",side*1.82,2.17,-.37,.47,.86)
		for row in 2:
			var zz := 1.27+row*.79
			var yy := .24+row*.24
			box("clay",Vector3(side*1.72,yy*.5,zz),Vector3(2.08,yy,.65),-side*.16)
			box("raw",Vector3(side*1.72,yy+.065,zz),Vector3(2.12,.145,.70),-side*.16)
		for i in 3:
			var x := side*(.53+i*.15)
			disk("clay",Vector3(x,0,-2.03),.12,.83,.33,9,1,.72)
	gable("reed",Vector3(0,2.36,-1.48),6.37,2.83,.96,8)
	banner("cloth",0,2.17,-2.20,.85,1.38)
	bar("beam",Vector3(-2.87,2.297,-.323),Vector3(2.87,2.297,-.323),.113,.105,.94)
	for side: float in [-1,1]:
		for j in 4:
			var p := Vector3(side*(.33+j*.61),2.299,-.264)
			emblem("gold",p,.21,.084,.95+.028*j)
		for i in 5:
			var x := side*(.55+i*.43)
			var p := Vector3(x,1.58,-2.181)
			face("blue",[p+Vector3(0,.068,0),p+Vector3(.080,0,0),p+Vector3(0,-.068,0),p+Vector3(-.080,0,0)],Vector3.BACK,.93)
		for y: float in [.62,2.18]:
			box("gold",Vector3(side*2.75,y,-.374),Vector3(.18,.044,.035),0,.87)
	disk("gold",Vector3(0,0,-.95),.39,.57,.055,12,.87)
	for side: float in [-1,1]:
		var x:=side*2.48
		disk("clay",Vector3(x,0,-.81),.193,.71,.24,7,1.,.71,.031)
		disk("gold",Vector3(x,0,-.81),.128,.745,.045,7)
		disk("dark",Vector3(x,0,-.81),.079,.748,.019,7)

func iron() -> void:
	var p := Vector3(0,0,-2.07)
	disk("soil",p,2.53,.145,.43,24,.87)
	for i in 4:
		var rr := 3.02+i*.68
		var high := .32+i*.26
		for s: Vector2 in [Vector2(-.28,1.48),Vector2(1.66,3.42)]:
			arc("raw",p,rr,.70,-.34,high,s.x,s.y,9,1.32)
			arc("ashlar",p,rr+.028,.59,high-.03,high+.11,s.x,s.y,9,1.32,true)
	for s: Vector2 in [Vector2(-.30,1.45),Vector2(1.69,3.44)]:
		arc("raw",p,5.17,.29,-.34,1.53,s.x,s.y,12,1.32)
		arc("ashlar",p,5.20,.36,1.51,1.66,s.x,s.y,12,1.32,true)
	for i in 6:
		var a := .02+i*.265
		for side: float in [-1,1]:
			var q := p+Vector3(side*cos(a)*5.035,0,sin(a)*6.65)
			disk("ashlar",q,.17,1.62,1.53,7,1,.94)
	box("raw",Vector3(0,.12,-4.75),Vector3(8.9,.86,2.34))
	box("ashlar",Vector3(0,.57,-4.75),Vector3(8.75,.09,2.33))
	stairs("ashlar",0,-3.18,1.78,4,.146,.21)
	box("ashlar",Vector3(0,1.82,-5.62),Vector3(8.09,2.48,.46))
	for x: float in [-3.61,-2.18,2.18,3.61]:
		disk("raw",Vector3(x,0,-4.87),.34,.73,.16,10)
		disk("ashlar",Vector3(x,0,-4.87),.208,2.98,2.27,10,1,.82)
		box("ashlar",Vector3(x,2.98,-4.87),Vector3(.53,.19,.53))
	box("ashlar",Vector3(0,3.18,-5.06),Vector3(8.12,.33,1.93))
	box("roof",Vector3(0,3.34,-5.06),Vector3(8.28,.19,1.96))
	var portico: Array[Vector3] = [Vector3(-2.87,3.39,-4.06),Vector3(2.87,3.39,-4.06),Vector3(0,4.23,-4.06)]
	face("ashlar",portico,Vector3.BACK,1.)
	for side: float in [-1,1]:
		var a:=Vector3(side*2.95,3.42,-3.99)
		var b:=Vector3(0,4.32,-3.99)
		bar("ashlar",a,b,.14,.16)
		face("roof",[a,b,b-Vector3.BACK*2.05,a-Vector3.BACK*2.05],Vector3.UP,.97)
	for i in 21:
		var inlay := Vector3((i-10)*.345,3.105,-4.003)
		emblem("clay",inlay,.22,.102,.90+.054*sin(i*4.8))
	stage_mask("ashlar","clay",Vector3(-.30,3.724,-4.013),.34,-.13)
	stage_mask("ashlar","clay",Vector3(.30,3.724,-4.013),.34,.16)
	bar("ashlar",Vector3(-3.9,3.15,-4.06),Vector3(3.9,3.15,-4.06),.075,.07,1.10)
	bar("clay",Vector3(-2.70,3.42,-4.03),Vector3(2.70,3.42,-4.03),.058,.064,.94)
	for x: float in [-1.23,1.23]:
		banner("cloth",x,2.91,-5.33,.81,1.74)
		for i in 4:
			box("ashlar",Vector3(x+(i-1.5)*.24,2.73,-5.361),Vector3(.15,.06,.025),0,1.06)
	disk("soil",Vector3(0,0,-1.99),1.14,.186,.035,16)
	disk("raw",Vector3(0,0,-1.99),.65,.209,.029,12)
	disk("clay",Vector3(0,0,-1.99),.48,.218,.019,12)
	arc("ashlar",Vector3(0,0,-1.99),.88,.085,.185,.210,0.,TAU,14,.87)
	for i in 12:
		var a := i*TAU/12.0
		var d := Vector3(cos(a),0,sin(a))
		var t := d.cross(Vector3.UP)
		var c := Vector3(0,.222,-1.99)+d*.60
		face("clay",[c+d*.122,c+t*.049,c-d*.108,c-t*.049],Vector3.UP,.96+.10*cos(i*4.1))
	# Narrow coping returns catch the light without broadening the terraces.
	for i in 4:
		var z:=1.52+i*.68
		var y:=.23+i*.255
		for side: float in [-1,1]:
			box("ashlar",Vector3(side*.50,y,z),Vector3(.13,.092,.23),-side*.14,.96)

func medieval() -> void:
	box("raw",Vector3(0,.26,-3.86),Vector3(9.48,1.23,4.0))
	for step in 4:
		var x := -4.06+step*2.7
		box("beam",Vector3(x,.96,-3.54),Vector3(1.5,.20,3.51))
	box("oak",Vector3(0,1.04,-3.83),Vector3(9.16,.19,3.76))
	stairs("oak",0,-1.0,1.44,6,.187,.158)
	box("ashlar",Vector3(0,2.39,-5.24),Vector3(9.15,2.67,.67))
	for x: float in [-4.26,-2.28,2.28,4.26]:
		bar("beam",Vector3(x,.98,-2.19),Vector3(x,3.96,-2.19),.25,.24)
		bar("oak",Vector3(x,3.27,-2.19),Vector3(x-signf(x)*.63,3.88,-2.19),.16,.18)
		bar("beam",Vector3(x,1.12,-4.85),Vector3(x,4.02,-4.85),.25,.25)
		bar("beam",Vector3(x,2.0,-4.87),Vector3(x-signf(x)*.64,3.54,-4.87),.13,.13)
	bar("beam",Vector3(-4.65,3.8,-2.19),Vector3(4.65,3.8,-2.19),.24,.23)
	gable("roof",Vector3(0,3.91,-3.82),9.98,4.6,1.52,11)
	for side: float in [-1,1]:
		var x := side*3.93
		for i in 3:
			var zz := i*2.01-.18
			box("raw",Vector3(x,.26,zz),Vector3(1.31,.84,.51))
			bar("beam",Vector3(x+side*.64,.48,zz),Vector3(x+side*.64,2.54,zz),.19,.24)
			bar("oak",Vector3(x-side*.62,.58,zz),Vector3(x-side*.62,2.46,zz),.155,.17)
		for k in 2:
			var zz := k*2.01+.827
			box("oak",Vector3(x,.91,zz),Vector3(1.43,.17,1.97))
			box("ashlar",Vector3(x+side*.66,1.42,zz),Vector3(.12,.79,1.98))
			box("beam",Vector3(x+side*.66,1.82,zz),Vector3(.18,.16,2.01))
			for j in 3:
				box("oak",Vector3(x-side*.66,1.18,zz+(j-1)*.52),Vector3(.092,.42,.092))
			bar("beam",Vector3(x-side*.66,1.43,zz-.99),Vector3(x-side*.66,1.43,zz+.99),.105,.105)
			bar("beam",Vector3(x+side*.75,1.03,zz-.87),Vector3(x+side*.75,1.8,zz+.89),.092,.1)
		var low := x-side*.84
		var high := x+side*.88
		face("roof",[Vector3(low,2.42,-.34),Vector3(low,2.42,4.03),Vector3(high,2.98,4.03),Vector3(high,2.98,-.34)],Vector3.UP,.90)
		bar("oak",Vector3(low,2.42,-.35),Vector3(low,2.42,4.04),.13,.154)
		bar("beam",Vector3(high,2.98,-.35),Vector3(high,2.98,4.04),.12,.13)
		banner("cloth" if side<0 else "blue",side*2.97,3.64,-2.06,.64,1.67)
		banner("cloth",x,2.44,4.05,.48,.92)
		for step in 4:
			box("oak",Vector3(x,(step+1)*.102,4.63-step*.18),Vector3(.85,(step+1)*.205,.18))

	for i in 6:
		box("oak",Vector3((i-2.5)*.81,.42,3.58),Vector3(.79,.18,.38),0,1.+.09*sin(i*2.9))
	banner("blue",0,3.54,-4.85,1.36,2.12)
	for side: float in [-1,1]:
		# Curtain folds, openings and brass tie-backs stay in the stage recess.
		for fold in 6:
			var x:=side*(2.70+float(fold)*.21)
			var value:=1.04-.16*(fold%2)
			bar("cloth",Vector3(x,3.65,-4.53),Vector3(x+side*.30,1.25,-4.57+float(fold%2)*.07),.19,.13,value)
		bar("gold",Vector3(side*2.94,1.90,-4.382),Vector3(side*4.035,1.98,-4.382),.036,.039,.93)
		emblem("gold",Vector3(side*3.96,2.02,-4.36),.20,.31,1.01)
		for i in 3:
			var x:=side*(.56+.16*i)
			box("beam",Vector3(x,.82,-1.78),Vector3(.039,.10,.045),0,.87)
	for side: float in [-1,1]:
		for i in 3:
			var x := side*(.74+i*.62)
			box("raw",Vector3(x,.96,-1.96),Vector3(.24,.16,.12),0,.87+.07*i)
		box("gold",Vector3(side*2.28,3.05,-2.048),Vector3(.10,.19,.05),0,.80)

func arch_panel(x: float, z: float, bottom: float, width: float, height: float, trim: String, infill: String) -> void:
	var r := width*.5
	var y := bottom+height-r
	box(infill,Vector3(x,(bottom+y)*.5,z),Vector3(width,y-bottom,.08))
	for i in 12:
		var a := PI*i/12.0
		var b := PI*(i+1)/12.0
		var p := Vector3(x,y,z+.04)
		var u := Vector3(cos(a),sin(a),0)
		var v := Vector3(cos(b),sin(b),0)
		face(infill,[p,p+r*u,p+r*v],Vector3.BACK,1.)
		face(trim,[p+r*u,p+r*v,p+(r+.14)*v,p+(r+.14)*u],Vector3.BACK,.99+.064*sin(i*4.9))
	for side: float in [-1,1]:
		box(trim,Vector3(x+side*(r+.062),(bottom+y)*.5,z+.034),Vector3(.139,y-bottom,.10))

func hip(key: String, p: Vector3, w: float, depth: float, rise: float, rows: int) -> void:
	var before: Array[Vector3] = []
	for layer in range(rows+1):
		var k := float(layer)/rows
		var half_w := lerpf(w*.5,w*.22,k)
		var half_d := lerpf(depth*.5,depth*.065,k)
		var center := p+Vector3.UP*k*rise
		var curr: Array[Vector3] = [center+Vector3(-half_w,0,-half_d),center+Vector3(half_w,0,-half_d),
			center+Vector3(half_w,0,half_d),center+Vector3(-half_w,0,half_d)]
		if layer>0:
			for i in 4:
				var j := (i+1)%4
				face(key,[before[i],before[j],curr[j],curr[i]],Vector3.UP,.93+.12*k)
				var lip := Vector3.UP*.055
				face(key,[before[i],before[j],before[j]-lip,before[i]-lip],before[i]+before[j]-center*2.,.76)
		before = curr
	face(key,before,Vector3.UP,1.08)
	bar(key,p+Vector3(-w*.23,rise+.04,0),p+Vector3(w*.23,rise+.04,0),.18,.22,1.07)

func renaissance() -> void:
	box("raw",Vector3(0,.015,-.93),Vector3(10.24,.77,9.98))
	box("ashlar",Vector3(0,2.31,-1.23),Vector3(9.67,4.43,8.43))
	box("clay",Vector3(0,2.42,3.09),Vector3(8.65,3.71,.15))
	box("raw",Vector3(0,.40,3.35),Vector3(9.76,.37,.77))
	stairs("ashlar",0,4.82,4.71,4,.143,.27)
	hip("roof",Vector3(0,4.65,-1.21),10.57,9.37,1.87,12)
	box("ashlar",Vector3(0,4.49,-1.23),Vector3(10.36,.27,9.1))
	for yy: float in [.68,2.64,3.72]:
		box("ashlar",Vector3(0,yy,3.18),Vector3(9.74,.116,.28))
	for x: float in [-3.22,0,3.22]:
		arch_panel(x,3.26,.60,1.15 if x!=0 else 1.63,1.90 if x!=0 else 2.12,"ashlar","dark" if x==0 else "glass")
		arch_panel(x,3.285,2.91,.73,.78,"ashlar","glass")
	for x: float in [-4.31,-2.15,2.15,4.31]:
		box("raw",Vector3(x,.69,3.43),Vector3(.53,.19,.54))
		disk("ashlar",Vector3(x,0,3.40),.225,3.71,2.98,10,1,.83)
		box("ashlar",Vector3(x,3.73,3.43),Vector3(.53,.19,.53))
	for side: float in [-1,1]:
		var x := side*4.83
		for j in 4:
			var z := -4.3+j*1.83
			box("glass",Vector3(x,2.73,z),Vector3(.11,1.23,.72))
			box("ashlar",Vector3(x,2.04,z),Vector3(.24,.17,1.03))
			box("ashlar",Vector3(x,3.38,z),Vector3(.20,.15,1.04))
		banner("blue",side*2.1,3.52,3.57,.79,1.34)
		box("gold",Vector3(side*.72,1.66,3.37),Vector3(.053,1.65,.056))
	box("ashlar",Vector3(0,3.97,3.64),Vector3(5.65,.23,1.03))
	var g: Array[Vector3] = [Vector3(-2.87,4.08,4.13),Vector3(2.87,4.08,4.13),Vector3(0,5.21,4.13)]
	face("ashlar",g,Vector3.BACK,1.)
	for side: float in [-1,1]:
		bar("ashlar",Vector3(side*2.88,4.07,4.15),Vector3(0,5.22,4.15),.17,.14)
		face("roof",[Vector3(side*2.91,4.10,4.19),Vector3(0,5.27,4.19),Vector3(0,5.27,2.17),Vector3(side*2.91,4.10,2.17)],Vector3.UP,.95)
	emblem("gold",Vector3(0,4.47,4.153),.80,.59,.98)
	rosette("ashlar",Vector3(0,4.48,4.178),.24,10,1.04)
	box("ashlar",Vector3(0,2.70,3.33),Vector3(.19,.178,.13),0,1.08)
	for side: float in [-1,1]:
		var x:=side*.33
		box("oak",Vector3(x,1.38,3.322),Vector3(.597,1.43,.040),0,.63)
		for inset in 2:
			var y:=.97+inset*.55
			box("beam",Vector3(x,y,3.345),Vector3(.445,.39,.024),0,.83)
		box("gold",Vector3(side*.09,1.45,3.362),Vector3(.045,.15,.058),0,.94)
	for side: float in [-1,1]:
		for j in 3:
			var y := 1.0+j*.56
			box("ashlar",Vector3(side*4.68,y,3.212),Vector3(.31,.26,.10),0,1.04-.045*j)
		for x: float in [1.71,3.22]:
			box("dark",Vector3(side*x,1.55,3.326),Vector3(.039,1.12,.03))
			box("gold",Vector3(side*x,1.61,3.326),Vector3(.61,.041,.046),0,.83)

func industrial() -> void:
	box("raw",Vector3(0,.04,-.57),Vector3(10.2,.82,10.19))
	box("brick",Vector3(0,2.28,-1.34),Vector3(9.87,4.26,8.64))
	box("brick",Vector3(0,2.65,-4.64),Vector3(7.46,5.25,2.12))
	hip("slate",Vector3(0,4.41,-1.09),10.1,8.42,1.36,10)
	box("slate",Vector3(0,5.30,-4.74),Vector3(7.65,.23,2.25))
	box("ashlar",Vector3(0,4.48,3.05),Vector3(10.03,.22,.33))
	box("brick",Vector3(0,4.66,3.04),Vector3(9.92,.28,.29))
	box("ashlar",Vector3(0,4.84,3.07),Vector3(10.11,.115,.39))
	for side: float in [-1,1]:
		box("brick",Vector3(side*4.82,4.82,3.00),Vector3(.37,.63,.58))
		box("ashlar",Vector3(side*4.82,5.15,3.00),Vector3(.47,.11,.68))
	box("ashlar",Vector3(0,2.4,3.04),Vector3(9.98,.125,.23))
	stairs("raw",0,4.50,5.39,3,.149,.27)
	for x: float in [-3.8,-1.92,0,1.92,3.8]:
		arch_panel(x,3.08,2.64,.81,1.43,"raw","glass")
		box("ashlar",Vector3(x,2.61,3.18),Vector3(1.11,.13,.28))
		box("gold",Vector3(x,3.30,3.177),Vector3(.055,.81,.065))
		if absf(x)>2.0:
			arch_panel(x,3.11,.48,.83,1.61,"raw","glass")
	for x: float in [-1.45,0,1.45]:
		box("dark",Vector3(x,1.27,3.13),Vector3(.93,1.65,.115))
		box("blue",Vector3(x,1.47,3.196),Vector3(.69,1.01,.036))
		box("gold",Vector3(x+.26,1.23,3.222),Vector3(.065,.19,.048))
	for side: float in [-1,1]:
		for z: float in [-3.94,-2.27,-.55,1.18]:
			box("raw",Vector3(side*4.94,2.70,z),Vector3(.21,1.75,1.09))
			box("glass",Vector3(side*5.068,2.72,z),Vector3(.071,1.47,.84))
			box("gold",Vector3(side*5.11,2.72,z),Vector3(.068,.056,.87))
		bar("gold",Vector3(side*2.41,.4,4.17),Vector3(side*2.41,2.36,4.17),.095,.095)
		box("brick",Vector3(side*3.81,4.83,-3.52),Vector3(.58,1.31,.69))
		box("raw",Vector3(side*3.81,5.50,-3.52),Vector3(.74,.16,.87))
		box("light",Vector3(side*2.83,1.92,3.285),Vector3(.21,.32,.115))
		box("dark",Vector3(side*2.77,1.22,3.176),Vector3(.63,.91,.068))
		box("gold",Vector3(side*2.77,1.22,3.221),Vector3(.56,.82,.044))
		box("cloth",Vector3(side*2.77,1.22,3.252),Vector3(.46,.72,.034))
		for line in 3:
			box("light",Vector3(side*2.77,1.39-.14*line,3.28),Vector3(.35-.05*line,.036,.023))
	box("blue",Vector3(0,2.36,3.56),Vector3(5.39,.26,1.33))
	box("gold",Vector3(0,2.48,4.23),Vector3(5.52,.083,.15))
	box("dark",Vector3(0,2.34,4.247),Vector3(3.21,.205,.059))
	for i in 13:
		box("light",Vector3((i-6)*.38,2.31,4.257),Vector3(.073,.073,.065))
	for side: float in [-1,1]:
		var x:=side*2.03
		stage_mask("gold","dark",Vector3(x,2.366,4.302),.23,side*.17)
		rosette("gold",Vector3(side*4.49,4.19,3.154),.155,7,.94)
		for j in 4:
			var x2:=side*(2.89+j*.47)
			box("gold",Vector3(x2,3.911,3.043),Vector3(.11,.055,.069),0,.87)
	for side: float in [-1,1]:
		for i in 2:
			bar("gold",Vector3(side*(4.42-i*.42),2.52,3.205),Vector3(side*(2.5-i*.36),2.52,4.14),.045,.047,.90)
		for x: float in [1.92,3.8]:
			box("gold",Vector3(side*x,3.46,3.181),Vector3(.55,.043,.045),0,.91)

func modern() -> void:
	box("slate",Vector3(0,-.075,-.43),Vector3(10.26,.56,10.48))
	box("dark",Vector3(0,2.45,-1.73),Vector3(9.36,4.62,7.55))
	box("concrete",Vector3(1.14,3.08,-2.75),Vector3(6.67,5.83,5.76))
	box("slate",Vector3(1.14,6.01,-2.75),Vector3(6.79,.15,5.84))
	box("ashlar",Vector3(-1.27,3.10,-3.69),Vector3(2.48,5.29,3.39))
	box("concrete",Vector3(0,1.63,1.65),Vector3(9.87,3.05,3.81))
	for i in 9:
		var x := (i-4)*.966
		var z := 3.78-.054*absf(float(i)-4.)
		box("glass",Vector3(x,1.61,z),Vector3(.94,2.50,.28),0,.91+.11*sin(i*2.7))
		var front := z+.143
		var l := Vector3(x-.46,1.31,front)
		var r := Vector3(x+.46,1.57,front)
		face("glass",[l,r,r+Vector3.UP*.49,l+Vector3.UP*.49],Vector3.BACK,1.21+.052*cos(i))
		box("slate",Vector3(x,1.12,front),Vector3(.94,.046,.026),0,1.15)
		box("light",Vector3(x,2.51,z+.145),Vector3(.72,.055,.038))
		box("slate",Vector3(x-.483,1.61,z+.138),Vector3(.073,2.53,.14))
		var roof_y := 3.47+cos((i-4)*.26)*.23
		box("ashlar",Vector3(x,roof_y,z-.55),Vector3(.977,.19,2.42),0,.97+.06*sin(i))
		box("orange",Vector3(x,roof_y-.013,z+.665),Vector3(.978,.174,.144))
		box("slate",Vector3(x,roof_y+.088,z-.57),Vector3(.018,.021,2.34),0,.84)
		bar("slate",Vector3(x-.483,2.99,z),Vector3(x-.483,roof_y-.085,z+.01),.070,.11)
	for side: float in [-1,1]:
		for i in 10:
			var z := -4.92+i*.52
			box("ashlar",Vector3(side*4.71,2.71,z),Vector3(.32,3.25,.175),side*.27,.92+.09*sin(i*3.2))
		bar("slate",Vector3(side*4.10,.18,4.56),Vector3(side*4.10,3.32,4.56),.139,.139)
		box("light",Vector3(side*4.10,3.14,4.56),Vector3(.10,.43,.115))
	stairs("ashlar",0,4.57,5.05,2,.157,.29)
	box("orange",Vector3(-3.85,4.26,1.83),Vector3(1.67,2.13,.23))
	box("dark",Vector3(-3.85,4.28,1.958),Vector3(1.33,1.77,.07))
	for i in 3:
		box("light",Vector3(-3.85,4.17-i*.15,2.012),Vector3(1.0-i*.22,.052,.026))
	stage_mask("light","dark",Vector3(-4.10,4.65,2.008),.45,-.20)
	stage_mask("light","dark",Vector3(-3.60,4.56,2.008),.44,.20)
	# Seat joints on the actual right-hand wall of the offset auditorium.
	for j in 3:
		var y:=4.59+.40*j
		box("dark",Vector3(4.485,y,-2.76),Vector3(.024,.024,5.48),0,.94)
	for side: float in [-1,1]:
		for j in 3:
			var x:=side*(2.25+j*.46)
			box("dark",Vector3(x,.114,4.46),Vector3(.016,.023,.34),0,.95)
	for x: float in [-1.37,0,1.37]:
		box("glass",Vector3(x,1.24,4.005),Vector3(.98,1.93,.105))
		box("gold",Vector3(x+.28,1.22,4.071),Vector3(.061,.32,.085))
	for i in 10:
		var x := -1.32+i*.51
		box("ashlar",Vector3(x,5.09,1.73),Vector3(.158,1.68,.22),0,.91+.11*sin(i*3.13))


# Single draw surface for strategic towns; preserve the period silhouettes.
func miniature(period: int) -> void:
	match period:
		0:
			disk("soil",Vector3.ZERO,3.55,.14,.15,9,.88)
			arc("raw",Vector3.ZERO,3.32,.76,0,.49,.18,TAU-.35,8,.83)
			for side: float in [-1,1]:
				box("oak",Vector3(side*1.3,1.12,-1.62),Vector3(.22,2.24,.22))
				box("cloth",Vector3(side*.99,1.63,-1.6),Vector3(.46,.79,.11))
		1:
			box("clay",Vector3(0,.27,-1.31),Vector3(6.12,.54,2.56))
			for side: float in [-1,1]:
				box("beam",Vector3(side*2.71,1.45,-1.36),Vector3(.31,2.12,2.08))
				box("raw",Vector3(side*1.5,.20,1.72),Vector3(2.63,.40,1.42))
			gable("reed",Vector3(0,2.47,-1.44),6.37,2.83,.96,1)
		2:
			for i in 3:
				arc("raw",Vector3(0,0,-1.54),3.49+i*.73,.75,0,.31+i*.39,-.24,PI+.24,9,1.28)
			box("ashlar",Vector3(0,.41,-4.55),Vector3(8.61,.82,2.3))
			box("ashlar",Vector3(0,1.92,-5.49),Vector3(8.3,2.5,.72))
			box("roof",Vector3(0,3.22,-5.02),Vector3(8.52,.23,1.88))
		3:
			box("oak",Vector3(0,.62,-3.82),Vector3(9.42,1.12,3.95))
			for side: float in [-1,1]:
				box("beam",Vector3(side*4.05,2.11,-3.76),Vector3(.46,3.34,3.48))
				box("cloth",Vector3(side*2.98,2.86,-2.14),Vector3(.78,1.42,.16))
				box("oak",Vector3(side*4.22,.55,1.11),Vector3(.90,.71,5.62))
			gable("roof",Vector3(0,3.79,-3.77),10.02,4.52,1.54,1)
		4:
			box("ashlar",Vector3(0,2.29,-1.20),Vector3(9.94,4.58,8.52))
			hip("roof",Vector3(0,4.62,-1.21),10.57,9.37,1.87,1)
			box("ashlar",Vector3(0,3.86,3.24),Vector3(6.39,.31,1.52))
			for x: float in [-2.27,0,2.27]:
				box("dark",Vector3(x,1.64,3.14),Vector3(1.05,2.33,.15))
				box("blue",Vector3(x,3.17,3.14),Vector3(.76,.71,.17))
		5:
			box("brick",Vector3(0,2.16,-1.35),Vector3(9.87,4.32,8.65))
			box("brick",Vector3(0,2.72,-4.58),Vector3(7.46,5.45,2.22))
			hip("slate",Vector3(0,4.39,-1.09),10.1,8.42,1.36,1)
			box("blue",Vector3(0,2.35,3.51),Vector3(5.81,.36,1.41))
			for x: float in [-3.6,-1.8,0,1.8,3.6]:
				box("glass",Vector3(x,3.38,3.02),Vector3(.82,1.26,.17))
		6:
			box("slate",Vector3(.44,2.93,-1.93),Vector3(8.75,5.86,7.36))
			box("glass",Vector3(0,1.61,1.73),Vector3(9.86,3.22,4.17))
			box("ashlar",Vector3(0,3.29,2.21),Vector3(10.03,.22,4.77))
			box("clay",Vector3(0,3.29,4.57),Vector3(10.09,.24,.21))
			box("clay",Vector3(-3.71,4.16,1.80),Vector3(1.70,2.13,.37))
