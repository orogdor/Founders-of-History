extends RefCounted

const Kit=preload("res://scripts/faceted_mesh.gd")
const Atlas=preload("res://scripts/living_atlas.gd")
const KINDS:=["caldera","serac","oasis","bog","coral","rim","paintings","barrow","circle","grove","adit","ruin","wreck","spring","elder","spire","battle","dig"]
const STONE:=Color("847765")
const WOOD:=Color("674329")
const GRASS:=Color("788142")
const ASH:=Color("473c3d")
const BRASS:=Color("c08940")


static func point(i:int,n:int,radius:=1.,height:=0.)->Vector3:
	var t:=TAU*i/n
	return Vector3(cos(t)*radius,height,sin(t)*radius)

static func mesh(kind:String,detail:bool)->ArrayMesh:
	var k:=Kit.new(detail)
	var rng:=RandomNumberGenerator.new()
	rng.seed=kind.hash()
	match kind:
		"caldera":
			var count:=34 if detail else 14
			var lower:=k.ring(Vector3.DOWN*.58,Vector3.RIGHT*.69,Vector3.BACK*.66,count)
			for level in 4:
				var radius:float=[.47,.31,.16,.12][level]
				var height:float=[.1,.39,.82,.59][level]
				var upper:=k.ring(Vector3.UP*height,Vector3.RIGHT*radius,Vector3.BACK*radius*.91,count)
				for i in upper.size():
					upper[i].y+=sin(i*7.31)*.053
					upper[i].x+=cos(i*6.92)*.031
					upper[i]+=point(i,count,rng.randf_range(-.053,.055)*(1. if level<2 else .26))
				k.band(lower,upper,[STONE,Color("69514b"),ASH,Color("813d27")][level])
				lower=upper
			k.oval(Vector3.UP*.634,Vector3(.142,.044,.14),Color("f8871f"))
			for j in (46 if detail else 14):
				var r:=rng.randf_range(.27,.56)
				var p:=point(j,37,r,.86-r*1.84)
				var size:=rng.randf_range(.046,.124)
				k.oval(p,Vector3(size,size*1.7,size*.72),STONE.darkened(rng.randf_range(.16,.53)),sin(j)*.41)
			for i in 12:
				var p:=point(i,12,.14,.76)
				k.beam(p,point(i,12,.2,.6),.028,.002,ASH,5)
		"serac","spire":
			for i in 11:
				var p:=point(i,11,rng.randf_range(.11,.38))
				var h:=rng.randf_range(.21,.72)
				var top:=p*.79+Vector3.UP*h+Vector3.RIGHT*.065
				var ice:=kind=="serac"
				k.beam(p+Vector3.DOWN*.56,top,.31,.136,Color("80bacd") if ice else STONE.darkened(.16),5)
				k.beam(top,top+Vector3.UP*.066,.137,.085,Color("e2f6f7") if ice else STONE,5)
		"oasis","bog","spring":
			k.oval(Vector3.DOWN*.16,Vector3(.57,.231,.46),STONE if kind=="spring" else GRASS)
			if detail:
				for j in 59:
					var v:=point(j,59,rng.randf_range(.41,.534),.009)
					v.z*=.79
					var d:=rng.randf_range(.016,.054)
					k.oval(v,Vector3(d*1.39,d*.86,d),STONE.lightened(rng.randf_range(0.,.42)))
					if j%3==0:
						for leaf in 5:
							k.beam(v,v+point(leaf,5,.018,rng.randf_range(.046,.104)),.008,.0003,GRASS,3)
			k.oval(Vector3.UP*.05,Vector3(.415,.04,.32),Color("478580") if kind!="spring" else Color("4cbfc2"))
			for i in 17:
				var p:=point(i,17,.42,.045);p.z*=.78
				if kind=="spring" or i%4==0:
					k.oval(p,Vector3(.065,.065,.052),STONE.lightened(rng.randf_range(0.,.3)))
				elif kind=="bog":
					for j in 3:
						var top:=p+Vector3(.03*j,.18+rng.randf_range(-.05,.05),-.02*j)
						k.beam(p,top,.009,.006,GRASS,4)
						k.beam(top,top+Vector3.UP*.043,.012,.009,WOOD,4)
				elif i in [3,10,12]:
					var crown:=p+Vector3(.1,.55+.09*sin(i),.03)
					k.beam(p,crown,.027,.014,WOOD)
					if detail:
						for t in 12:
							var base:=p.lerp(crown,t/12.)
							k.beam(base,base+Vector3.UP*.019,.022,.028,WOOD.lightened(.13),7)
					for j in (15 if detail else 8):
						var tip:=point(j,9,.25+.039*sin(j),0.)
						var bend:=.16+.11*sin(j*4.)
						var last:=crown
						for section in 5:
							var u:=(section+1)*.2
							var pos:=crown+tip*u+Vector3.UP*(bend*u*2.-u*u*.414)
							var tint:=Color("709139").darkened((j%3)*.10)
							k.beam(last,pos,.009+.019*sin((u-.2)*PI),.003+.024*sin(u*PI),tint,4)
							if detail and section>0:
								for side in [-1,1]:
									var end:Vector3=last+tip*.18+tip.cross(Vector3.UP)*side*.16+Vector3.DOWN*.05
									k.beam(last,end,.012,.001,tint,3)
							last=pos
		"coral":
			for i in 11:
				var p:=point(i,11,.33,-.065)
				var tint:=Color("cc7654") if i%2 else Color("e4b575")
				k.oval(p,Vector3(.14,.11,.11),Color("598880"))
				for j in 4:
					var v:=point(j,4,.065,.16+rng.randf_range(-.04,.04))
					k.beam(p,p+v,.027,.014,tint,5)
					k.beam(p+v*.63,p+v+Vector3(.032,.015,.029),.016,.008,tint.lightened(.19),4)
		"rim","dig":
			k.oval(Vector3.DOWN*.09,Vector3(.52,.115,.41),Color("695441"))
			for i in 22:
				var p:=point(i,22,.45);p.z*=.74
				var h:=rng.randf_range(.035,.14)
				k.oval(p,Vector3(.09,h,.1),STONE)
				if i%4==1:k.beam(p,p+Vector3(.06,h,.03),.029,.026,BRASS,4)
		"paintings","adit":
			for j in 13:
				var p:=point(j,13,.4,.12)
				p.z=p.z*.51-.12
				k.oval(p,Vector3(.22,rng.randf_range(.27,.52),.193),STONE.darkened(.031*(j%6)),sin(j)*.4)
			k.oval(Vector3(0,.14,-.095),Vector3(.57,.48,.38),STONE)
			k.oval(Vector3(0,.095,.17),Vector3(.23,.27,.15),Color("231e1a"))
			for side in [-1,1]:
				var base:=Vector3(.22*side,-.11,.29)
				k.beam(base,base+Vector3(0,.47,0),.046,.042,WOOD if kind=="adit" else STONE)
			k.beam(Vector3(-.32,.37,.29),Vector3(.32,.37,.29),.059,.063,WOOD if kind=="adit" else STONE)
			if kind=="paintings":
				for i in 3:
					var p:=Vector3(.33,.1+i*.086,.222)
					k.oval(p,Vector3(.095,.06,.085),STONE.lightened(.22))
					k.oval(p+Vector3(0,0,.082),Vector3(.045,.018,.009),Color("903d25"))
					for side in [-1,1]:
						var v:=p+Vector3(side*.025,0,.082)
						k.beam(v,v+Vector3(.009,-.038,0),.005,.004,Color("903d25"),4)
					k.beam(p+Vector3(.03,0,.082),p+Vector3(.06,.029,.082),.009,.007,Color("903d25"),4)
					k.oval(p+Vector3(.064,.029,.082),Vector3(.014,.007,.006),Color("903d25"))
		"barrow","circle","ruin":
			if kind=="barrow":k.oval(Vector3.ZERO,Vector3(.54,.42,.5),GRASS)
			for i in 12:
				if i in [2,3]:continue
				var p:=point(i,12,.415,-.12)
				var h:=.28 if kind=="barrow" else rng.randf_range(.39,.62)
				k.beam(p,p+Vector3.UP*h,.078,.061,STONE,5)
				if kind=="ruin" and i%3==0:
					k.beam(p+Vector3.UP*h,point(i+1,12,.415,h-.12),.076,.071,STONE,4)
			if kind=="barrow":
				k.oval(Vector3(0,.055,.425),Vector3(.12,.144,.082),Color("2d2726"))
			else:k.oval(Vector3.ZERO,Vector3(.18,.14,.13),STONE.darkened(.2))
		"elder","grove":
			for i in (4 if kind=="grove" else 1):
				var root:=point(i,4,.26 if kind=="grove" else 0.,-.13)
				var trunk:=root+Vector3(.025,.68,0)
				k.beam(root,trunk,.11,.052,WOOD)
				for j in 7:
					var limb:=trunk+point(j,7,.21,.08+sin(j)*.099)
					k.beam(trunk-Vector3.UP*.21,limb,.039,.018,WOOD)
					k.oval(limb,Vector3(.212,.197,.184),Color("597337").lightened(.072*(j%3)))
					k.beam(root+Vector3.UP*.32,root+point(j,7,.25,.07),.054,.02,WOOD)
		"wreck":
			for i in 9:
				var x:=(i-4)*.115
				var w:=.21-.48*x*x
				for sign_x in [-1,1]:
					var p:=Vector3(x,-.06,0)
					k.beam(p,p+Vector3(0,.21,sign_x*w),.026,.018,WOOD,4)
					if i>0 and (i%4 or sign_x==1):
						k.beam(Vector3(x,.14,w*sign_x),Vector3(x-.115,.14,(.21-.48*(x-.115)*(x-.115))*sign_x),.033,.036,WOOD,5)
			k.beam(Vector3.ZERO,Vector3(.21,.67,.095),.027,.017,WOOD)
		"battle":
			k.beam(Vector3(-.31,-.1,-.28),Vector3(.28,.11,.26),.023,.013,WOOD)
			k.beam(Vector3(.29,.084,.28),Vector3(.39,.12,.4),.041,.001,STONE)
			k.oval(Vector3(.13,.01,-.11),Vector3(.19,.049,.19),Color("883e2f"))
			k.oval(Vector3(.13,.055,-.11),Vector3(.056,.026,.056),BRASS)
	var result:=k.bake()
	if detail or kind in ["serac","caldera"]:
		var paint:=ShaderMaterial.new()
		paint.shader=preload("res://scripts/atlas_pigment.gdshader")
		paint.set_shader_parameter("grain_map",preload("res://assets/painted/nature/limestone.png"))
		paint.set_shader_parameter("vent",kind=="caldera")
		paint.set_shader_parameter("glacier",kind=="serac")
		paint.set_shader_parameter("wetland",kind in ["oasis","bog","spring"])
		result.surface_set_material(0,paint)
	return result

# One draw per visible vent. Simulation time drives the smoke even if the
# camera changes map scale in the middle of an eruption.
static var plume_mesh:ArrayMesh

static func plume(parent:Node3D,frame:Transform3D,cell:Dictionary)->void:
	if plume_mesh==null:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 9:
			for corner:Vector2 in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.RIGHT]:
				st.set_uv(corner);st.set_uv2(Vector2(j/9.,0))
				st.add_vertex(Vector3(corner.x*2.-1.,corner.y*2.-1.,0.))
		plume_mesh=st.commit()
		plume_mesh.custom_aabb=AABB(Vector3(-2,-.25,-2),Vector3(4,4.5,4))
	var node:=MeshInstance3D.new()
	node.name="Vent"
	node.mesh=plume_mesh
	node.transform=frame
	var paint:=ShaderMaterial.new()
	paint.shader=preload("res://scripts/volcanic_plume.gdshader")
	paint.set_shader_parameter("phase_seconds",Atlas.vent_offset(cell))
	node.material_override=paint
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
