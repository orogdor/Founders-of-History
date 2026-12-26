extends RefCounted
## Great works of a town: a ring of standing stones, a fountain and a triumphal arch.
## They cost mostly gold, each town raises one of each, and every work has a use.
const Aside=preload("res://scripts/aside.gd")
const Kit=preload("res://scripts/harbor_kit.gd")
const TYPES:=["standing_stones","great_fountain","triumphal_arch"]
const HAPPINESS:={"standing_stones":3.,"great_fountain":3.,"triumphal_arch":4.}
const WATER=preload("res://scripts/fountain_water.gdshader")
## Half extents of the ground each work covers.
const GROUND:={"standing_stones":Vector2(5.4,5.4),"great_fountain":Vector2(4.4,4.4),"triumphal_arch":Vector2(5.2,2.6)}
static var paints:={}

static func standing(b:Dictionary)->bool:
	return b.get("ready",false) and not b.get("disabled",false) and float(b.get("hp",0))>0.

static func happiness(city:Dictionary)->float:
	var sum:=0.
	var seen:={}
	for b:Dictionary in city.get("economy",{}).get("buildings",[]):
		if b.get("type","") in TYPES and standing(b) and not seen.has(b.type):seen[b.type]=true;sum+=float(HAPPINESS[b.type])
	return sum

static func note(kind:String)->String:
	match kind:
		"standing_stones":return TranslationServer.translate("Residents gather here on feast days. Happiness +3.")
		"great_fountain":return TranslationServer.translate("Serves 70 residents with water. Happiness +3.")
		"triumphal_arch":return TranslationServer.translate("Soldiers serve for 20% less pay. Happiness +4.")
	return ""

## True when a point of the work's own ground is solid. Stones, basin and piers block the
## way, the ring and the archway stay open.
static func solid(kind:String,p:Vector2)->bool:
	match kind:
		"standing_stones":
			for i in 10:
				var u:=TAU*i/10.
				if p.distance_to(Vector2(cos(u),sin(u))*4.25)<.62:return true
			return absf(p.x)<.95 and absf(p.y)<.55
		"great_fountain":return p.length()<3.25
		"triumphal_arch":return absf(p.y)<1.75 and absf(p.x)>1.55 and absf(p.x)<4.5
	return false

static func create(kind:String,age:int,seed_:int,ready:=true)->Node3D:
	var root:=Node3D.new()
	root.set_meta("great_work",kind)
	var kit:=Kit.new(maxi(age,1),seed_)
	if not ready:
		root.set_meta("early_court",true)
		kit.stage=0
		kit.bands=PackedFloat32Array({"standing_stones":[.3,1.2,2.4],"great_fountain":[.35,1.05,2.2],"triumphal_arch":[1.,3.8,6.2]}[kind])
	kit.stone=[Color("ded6c4"),Color("d3cbbb"),Color("e2d8c2")][posmod(seed_,3)]
	match kind:
		"standing_stones":stones(kit,root)
		"great_fountain":fountain(kit)
		"triumphal_arch":arch(kit,root)
	kit.install(root,"Work")
	if ready and kind=="great_fountain":pour(root)
	return root

# ------------------------------------------------------------------ standing stones
## A split block of the quarries (1.51 × .87 × .97 m), set on end or laid across.
static func block(rock:RefCounted,index:int,at:Vector3,axes:Basis,size:Vector3)->void:
	var fit:=Vector3(size.x/1.51,size.y/.87,size.z/.97)
	rock.add("blocks",index,Transform3D(axes*Basis.from_scale(fit),at),0.)

static func stones(kit:Kit,root:Node3D)->void:
	var tones:=[Color("cfc9bd"),Color("bfbab0"),Color("d8d0bf"),Color("b7b4ac")]
	var rock:=preload("res://scripts/rock_kit.gd").new()
	var r:=kit.r
	# A paved floor with a low kerb around the ring.
	kit.m.turned(Vector3.ZERO,[[5.15,-.6],[5.15,.06],[5.0,.11],[.0,.12]],"stoneslab",Color("b5ab98"),40)
	for i in 40:
		var u:=TAU*(i+.5)/40.
		kit.m.box(Vector3(cos(u)*5.12,.08,sin(u)*5.12),Vector3(.62,.26,.34),"fieldstone",kit.tint(tones[i%4]),-u+PI*.5)
	for i in 10:
		var u:=TAU*i/10.
		var pair:=i%5 in [0,1]
		var high:=3.1 if pair else r.randf_range(2.05,2.9)
		var turn:=Basis(Vector3.UP,-u+PI*.5+r.randf_range(-.08,.08))*Basis(Vector3(1,0,0),r.randf_range(-.05,.05))
		# The long side of the block points up.
		var axes:=turn*Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT)
		block(rock,i,Vector3(cos(u)*4.25,(high-.65)*.5,sin(u)*4.25),axes,Vector3(high+.65,.68,1.18 if pair else r.randf_range(.95,1.3)))
	# Two of the pairs carry a lintel.
	for i:int in [0,5]:
		var a:=TAU*i/10.;var b:=TAU*(i+1)/10.
		var p:=Vector3(cos(a),0,sin(a))*4.25;var q:=Vector3(cos(b),0,sin(b))*4.25
		var along:=(q-p).normalized()
		block(rock,i+1,(p+q)*.5+Vector3.UP*3.28,Basis(along,Vector3.UP,along.cross(Vector3.UP)),Vector3(p.distance_to(q)+1.15,.52,.86))
	# The altar slab on two supports, with offerings.
	for s:float in [-1.,1.]:block(rock,1,Vector3(s*.6,.3,0),Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP),Vector3(.86,.42,.8))
	block(rock,2,Vector3(0,.76,0),Basis.IDENTITY,Vector3(2.0,.3,1.1))
	rock.install(root,"stone","Stones")
	kit.amphora(Vector3(-.62,.89,.1),0.,.4)
	kit.m.turned(Vector3(.35,.89,-.05),[[.10,.0],[.26,.09],[.28,.13],[.22,.12],[.0,.07]],"iron",Color("9a7446"),16)

# ------------------------------------------------------------------ fountain
static func fountain(kit:Kit)->void:
	var stone:=kit.stone
	var m:=kit.m
	m.turned(Vector3.ZERO,[[4.25,-.8],[4.25,.14],[4.2,.18],[3.72,.18],[3.72,.34],[3.66,.38],[2.9,.38]],"ashlar",stone.darkened(.07),8,PI/8.)
	# The lower basin: moulded foot, panelled wall, broad rim to sit on.
	m.turned(Vector3.ZERO,[[3.16,.36],[3.16,.50],[3.02,.58],[2.94,.62],[2.94,1.02],[3.02,1.08],[3.2,1.12],[3.22,1.24],[3.14,1.28],[2.72,1.28],[2.70,1.2],[2.70,.55],[.0,.50]],"ashlar",stone,8,PI/8.)
	for i in 8:
		var u:=TAU*i/8.+PI/4.*0.
		var out:=Vector3(cos(u),0,-sin(u));var side:=Vector3(-out.z,0,out.x)
		var face_:=out*2.94*cos(PI/8.)
		# A carved frame on each face, with a boss in the middle.
		for s:float in [-1.,1.]:m.beam(face_+side*s*.86+Vector3.UP*.66,face_+side*s*.86+Vector3.UP*.99,side,.09,.07,"ashlar",stone.lightened(.05))
		for y:float in [.68,.97]:m.beam(face_-side*.9+Vector3.UP*y,face_+side*.9+Vector3.UP*y,Vector3.UP,.07,.07,"ashlar",stone.lightened(.05))
		m.box(face_+out*.02+Vector3.UP*.825,Vector3(.2,.2,.2),"ashlar",stone.lightened(.08),-u+PI/4.)
		# Corner posts of the wall.
		var v:=u+PI/8.
		var post:=Vector3(cos(v),0,-sin(v))*2.98
		m.turned(post+Vector3.UP*.36,[[.24,.0],[.24,.14],[.17,.2],[.17,.7],[.24,.78],[.24,.93],[.19,.97],[.0,1.0]],"ashlar",stone.lightened(.03),10)
	# Shaft, middle bowl, upper bowl and finial.
	m.turned(Vector3.UP*.45,[[.95,.0],[.95,.18],[.8,.26],[.62,.36],[.5,.62],[.44,1.0],[.5,1.3],[.6,1.42],[.6,1.5]],"ashlar",stone,20)
	m.turned(Vector3.UP*1.95,[[.45,.0],[.9,.10],[1.42,.32],[1.62,.52],[1.66,.62],[1.58,.64],[1.46,.52],[.9,.34],[.0,.28]],"ashlar",stone.lightened(.03),28)
	for i in 14:
		var u:=TAU*i/14.
		m.beam(Vector3(cos(u)*.62,2.02,sin(u)*.62),Vector3(cos(u)*1.5,2.38,sin(u)*1.5),Vector3(-sin(u),0,cos(u)),.12,.05,"ashlar",stone.darkened(.05))
	m.turned(Vector3.UP*2.2,[[.34,.0],[.34,.14],[.24,.24],[.2,.62],[.26,.86],[.32,.92]],"ashlar",stone,16)
	m.turned(Vector3.UP*3.1,[[.24,.0],[.5,.08],[.78,.24],[.82,.32],[.74,.33],[.44,.2],[.0,.17]],"ashlar",stone.lightened(.04),22)
	m.turned(Vector3.UP*3.25,[[.16,.0],[.2,.1],[.12,.22],[.17,.4],[.26,.56],[.22,.72],[.09,.86],[.0,.98]],"ashlar",stone.lightened(.06),14)

static func water(kind:int)->ShaderMaterial:
	if paints.has(kind):return paints[kind]
	var paint:=ShaderMaterial.new()
	paint.shader=WATER
	paint.set_shader_parameter("falling",float(kind))
	paints[kind]=paint
	return paint

## The still water of the three basins and the threads that fall between them.
static func pour(root:Node3D)->void:
	for level:Array in [[2.71,1.14,40],[1.48,2.52,28],[.72,3.41,20]]:
		var disc:=CylinderMesh.new()
		disc.top_radius=level[0];disc.bottom_radius=level[0];disc.height=.01;disc.radial_segments=level[2];disc.rings=0
		disc.cap_bottom=false
		var pool:=MeshInstance3D.new();pool.name="Pool";pool.mesh=disc;pool.material_override=water(0)
		pool.position.y=level[1];pool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_equal_approx(level[0],2.71):pool.scale=Vector3(.985,1.,.985)
		root.add_child(pool)
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring:Array in [[.80,3.42,2.54,14,.42],[1.62,2.56,1.15,20,.62]]:
		for i in int(ring[3]):
			var u:=TAU*(i+.5)/int(ring[3])
			var out:=Vector3(cos(u),0,sin(u));var side:=Vector3(-out.z,0,out.x)*(.075 if ring[3]==14 else .10)
			var before:=Vector3.ZERO
			for k in 8:
				var t:=float(k)/7.
				var p:=out*(float(ring[0])+float(ring[4])*sqrt(t)*.55)+Vector3.UP*lerpf(ring[1],ring[2],t*t)
				if k>0:
					var v0:=(k-1)/7.
					for corner:Array in [[before-side,Vector2(0,v0)],[before+side,Vector2(1,v0)],[p+side,Vector2(1,t)],[before-side,Vector2(0,v0)],[p+side,Vector2(1,t)],[p-side,Vector2(0,t)]]:
						st.set_normal(out);st.set_uv(corner[1]+Vector2(0,i*.37));st.set_color(Color(1,1,1,1.-t*.35));st.add_vertex(corner[0])
				before=p
	var falls:=MeshInstance3D.new();falls.name="Falls";falls.mesh=st.commit();falls.material_override=water(1)
	falls.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	falls.visibility_range_end=160.
	root.add_child(falls)

# ------------------------------------------------------------------ triumphal arch
static func arch(kit:Kit,root:Node3D)->void:
	var m:=kit.m
	var stone:=kit.stone
	var light:=stone.lightened(.05)
	var half:=4.35;var deep:=1.5;var gate:=1.72;var spring:=3.75
	m.box(Vector3(0,-.32,0),Vector3(10.2,1.0,4.9),"ashlar",stone.darkened(.1))
	for s:float in [-1.,1.]:
		var mid:=s*(half+gate)*.5
		var wide:=half-gate
		# Pedestal, pier and the impost from which the arch springs.
		m.box(Vector3(mid,.62,0),Vector3(wide+.34,.98,deep*2.+.5),"ashlar",stone.darkened(.04))
		m.box(Vector3(mid,1.17,0),Vector3(wide+.5,.16,deep*2.+.66),"ashlar",light,0.,true)
		m.box(Vector3(mid,3.44,0),Vector3(wide,4.44,deep*2.),"ashlar",stone)
		m.box(Vector3(s*(gate+.12),spring-.02,0),Vector3(.42,.22,deep*2.+.12),"ashlar",light,0.,true)
		for z:float in [-1.,1.]:
			# Half-free columns with base, entasis and a leafed capital.
			for x:float in [gate+.42,half-.42]:
				var at:=Vector3(s*x,1.25,z*(deep+.24))
				m.box(at+Vector3.UP*.07,Vector3(.66,.14,.66),"ashlar",light)
				m.turned(at+Vector3.UP*.14,[[.31,.0],[.33,.06],[.28,.12],[.30,.18],[.255,.24],[.25,1.4],[.215,3.05],[.25,3.1]],"ashlar",light,18)
				for i in 10:
					var u:=TAU*i/10.
					m.beam(at+Vector3(cos(u)*.21,3.24,sin(u)*.21),at+Vector3(cos(u)*.35,3.62,sin(u)*.35),Vector3(-sin(u),0,cos(u)),.11,.05,"ashlar",stone.lightened(.1))
				m.box(at+Vector3.UP*3.72,Vector3(.68,.13,.68),"ashlar",light,0.,true)
			# A framed relief between the columns: shields over crossed spears.
			var out:=Vector3(0,0,z);var side:=Vector3.UP.cross(out)
			var face_:=Vector3(mid,3.15,z*deep)
			for e:float in [-1.,1.]:m.beam(face_+side*e*.56-Vector3.UP*1.0,face_+side*e*.56+Vector3.UP*1.0,side,.10,.09,"ashlar",light)
			for e:float in [-1.,1.]:m.beam(face_-side*.61+Vector3.UP*e*1.0,face_+side*.61+Vector3.UP*e*1.0,Vector3.UP,.10,.09,"ashlar",light)
			for e:float in [-1.,1.]:m.beam(face_+Vector3(e*.34,-.85,0)+out*.03,face_+Vector3(-e*.34,.85,0)+out*.03,side,.06,.05,"ashlar",light)
			m.pole(face_+out*.02,face_+out*.13,.34,.29,"ashlar",light,18)
			m.pole(face_+out*.12,face_+out*.2,.10,.05,"ashlar",light,10)
	# The vault: wedge stones on both faces and a coffered soffit.
	var n:=15
	for i in n:
		var a:=PI*i/n;var b:=PI*(i+1)/n
		var pa:=Vector3(cos(a),sin(a),0);var pb:=Vector3(cos(b),sin(b),0)
		var c:=Vector3.UP*spring
		m.quad(c+pa*gate-Vector3.BACK*deep,c+pa*gate+Vector3.BACK*deep,c+pb*gate+Vector3.BACK*deep,c+pb*gate-Vector3.BACK*deep,"ashlar",stone.darkened(.14))
		for z:float in [-1.,1.]:
			var w:=c+(pa+pb).normalized()*(gate+.24)+Vector3.BACK*z*(deep+.05)
			var tone:=kit.tint(light,.06)
			var o:=Vector3.BACK*z*.07
			var q:=[c+pa*(gate+.02)+Vector3.BACK*z*deep+o,c+pb*(gate+.02)+Vector3.BACK*z*deep+o,c+pb*(gate+.5)+Vector3.BACK*z*deep+o,c+pa*(gate+.5)+Vector3.BACK*z*deep+o]
			if z>0.:q.reverse()
			m.quad(q[0],q[1],q[2],q[3],"ashlar",tone)
	# Spandrels fill the wall above the opening up to the frieze.
	var top:=5.62
	for i in n:
		var a:=PI*i/n;var b:=PI*(i+1)/n
		var x0:=cos(a)*gate;var x1:=cos(b)*gate
		var y0:=spring+sin(a)*gate;var y1:=spring+sin(b)*gate
		for z:float in [-1.,1.]:
			var q:=[Vector3(x1,y1,z*deep),Vector3(x0,y0,z*deep),Vector3(x0,top,z*deep),Vector3(x1,top,z*deep)]
			if z>0.:q.reverse()
			m.quad(q[0],q[1],q[2],q[3],"ashlar",stone,Vector2(x1,-y1))
	for z:float in [-1.,1.]:
		# Keystone and two bronze wreaths.
		m.box(Vector3(0,spring+gate+.24,z*(deep+.12)),Vector3(.42,.72,.24),"ashlar",stone.lightened(.1))
		for s:float in [-1.,1.]:
			for i in 14:
				var u:=TAU*i/14.;var v:=TAU*(i+1)/14.
				var at:=Vector3(s*1.52,top-.42,z*(deep+.07))
				m.pole(at+Vector3(cos(u),sin(u),0)*.26,at+Vector3(cos(v),sin(v),0)*.26,.05,.05,"iron",Color("8a6b3a"),6,false)
	# Frieze with a row of studs, cornice, attic and its crown.
	m.box(Vector3(0,top+.1,0),Vector3(half*2.+.2,.2,deep*2.+.2),"ashlar",light,0.,true)
	m.box(Vector3(0,top+.42,0),Vector3(half*2.+.04,.72,deep*2.+.04),"ashlar",stone)
	for i in 25:
		for z:float in [-1.,1.]:m.box(Vector3(-half+.17+i*(half*2.-.34)/24.,top+.72,z*(deep+.18)),Vector3(.17,.15,.22),"ashlar",light,0.,true)
	m.box(Vector3(0,top+.88,0),Vector3(half*2.+.86,.18,deep*2.+.86),"ashlar",light,0.,true)
	m.box(Vector3(0,top+1.02,0),Vector3(half*2.+.6,.12,deep*2.+.6),"ashlar",stone,0.,true)
	m.box(Vector3(0,top+1.72,0),Vector3(half*2.-.1,1.3,deep*2.-.16),"ashlar",stone)
	for z:float in [-1.,1.]:
		m.box(Vector3(0,top+1.72,z*(deep-.04)),Vector3(4.5,.92,.1),"ashlar",light)
		# Carved lines stand for the inscription.
		for line in 3:
			for i in 13:
				var long:=.16+.12*absf(sin(i*2.7+line*1.9))
				m.box(Vector3(-1.95+i*.325,top+1.98-line*.26,z*(deep+.02)),Vector3(long,.11,.03),"ashlar",stone.darkened(.34))
		for s:float in [-1.,1.]:
			for x:float in [gate+.42,half-.42]:m.box(Vector3(s*x,top+1.72,z*(deep-.02)),Vector3(.42,1.3,.18),"ashlar",light)
	m.box(Vector3(0,top+2.44,0),Vector3(half*2.+.3,.16,deep*2.+.24),"ashlar",light,0.,true)
	m.box(Vector3(0,top+2.62,0),Vector3(3.4,.22,2.0),"ashlar",stone)
	# Trophies on the roof: a helmeted post with shields and spears, and banners at the ends.
	var foot:=Vector3(0,top+2.72,0)
	m.pole(foot,foot+Vector3.UP*1.7,.11,.08,"timber",kit.wood,10)
	m.pole(foot+Vector3(-.75,1.28,0),foot+Vector3(.75,1.28,0),.07,.07,"timber",kit.wood,8)
	m.turned(foot+Vector3.UP*1.66,[[.20,.0],[.23,.1],[.2,.24],[.1,.36],[.0,.4]],"iron",Color("a07c40"),14)
	m.turned(foot+Vector3.UP*.62,[[.16,.0],[.33,.2],[.36,.5],[.25,.72],[.1,.78]],"iron",Color("8f6d38"),14)
	for s:float in [-1.,1.]:
		for z:float in [-1.,1.]:m.pole(foot+Vector3(s*.72,.62,z*.12),foot+Vector3(s*.72,.62,z*.19),.36,.32,"iron",Color("9c7a42"),16)
		m.pole(foot+Vector3(s*.95,.0,0),foot+Vector3(s*.5,2.2,0),.03,.02,"timber",kit.wood,6)
		kit.flag(root,Vector3(s*(half-.5),top+2.5,0),2.1,Color("8f2b26"))

# ------------------------------------------------------------------ campaign map
static var map_meshes:={}
static func map_mesh(kind:String)->ArrayMesh:
	if map_meshes.has(kind):return map_meshes[kind]
	var Port:=preload("res://scripts/waterfront_models.gd")
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone:=Color("cfc6b2")
	match kind:
		"standing_stones":
			Port.drum(st,5.1,5.1,-.4,.14,Color("a99f88"))
			for i in 10:
				var u:=TAU*i/10.
				Port.slab(st,Vector3(cos(u)*4.25,1.45,sin(u)*4.25),Vector3(1.,2.9,.9),stone.darkened(.06*(i%3)))
		"great_fountain":
			Port.drum(st,4.2,4.2,-.4,.3,stone.darkened(.1));Port.drum(st,3.2,3.2,.3,1.2,stone)
			Port.drum(st,2.7,2.7,1.2,1.24,Color("5f94a6"));Port.drum(st,.5,.5,1.2,2.0,stone);Port.drum(st,.9,1.6,2.0,2.55,stone);Port.drum(st,.3,.7,2.55,3.7,stone.lightened(.08))
		"triumphal_arch":
			for s:float in [-1.,1.]:Port.slab(st,Vector3(s*3.03,2.8,0),Vector3(2.7,5.6,3.2),stone)
			Port.slab(st,Vector3(0,6.6,0),Vector3(9.2,2.6,3.4),stone.lightened(.05));Port.slab(st,Vector3(0,8.0,0),Vector3(9.4,.3,3.6),stone)
	st.generate_normals()
	var paint:=StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true;paint.vertex_color_is_srgb=true;paint.roughness=.95
	st.set_material(paint)
	map_meshes[kind]=st.commit()
	return map_meshes[kind]
