extends RefCounted
## What a garrison leaves along a wall: an earth bank and stakes in front of a palisade,
## the colours of the owner on towers and gates, shields, spear racks, throwing stones,
## firewood under the walk, ivy and fallen stones at old masonry. Appearance only.
const Mesh_=preload("res://scripts/heritage_mesh.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const Walls=preload("res://scripts/wall_draw.gd")
const Humans=preload("res://scripts/human_factory.gd")
const Blend=preload("res://scripts/house_ground_blend.gd")
const CLOTH=preload("res://scripts/town_banner.gdshader")
const CELL:=44.
const BANK_HIGH:=.56
const BANK_WIDE:=1.75
static var shapes:={}
static var cloths:={}
static var faces:={}
var view:Node3D
var age:=0
var foot                    # house_ground_blend.gd, plants and bare earth
var cells:={}               # Vector2i -> Mesh_
var turf_at:=PackedVector3Array()
var turf_tint:=PackedColorArray()
var flags:=PackedFloat32Array()
var hangings:=PackedFloat32Array()
var shields:=PackedFloat32Array()
var r:=RandomNumberGenerator.new()

func _init(view_:Node3D,age_:int,foot_)->void:
	view=view_;age=age_;foot=foot_

func shell(at:Vector2)->Mesh_:
	var key:=Vector2i((at/CELL).floor())
	if not cells.has(key):
		var m:=Mesh_.new()
		m.grounded=false
		cells[key]=m
	return cells[key]

func ground(p:Vector2)->float:
	return float(view.display_height(p.x,p.y))

func dye(team:int)->Color:
	return Humans.team_color(maxi(0,team)).darkened(.10)

func add(model:Node3D,b:Dictionary,buildings:Array)->void:
	if not b.get("ready",false) or b.get("disabled",false) or b.type not in Profile.TYPES or not Profile.uses_model(b):return
	r.seed=hash([roundi(float(b.x)*3.),roundi(float(b.z)*3.),str(b.type)])
	var here:=Vector2(b.x,b.z)
	var m:=shell(here)
	m.pose=Transform3D(Basis(Vector3.UP,Profile.angle(b)),model.position)
	m.group="marks"
	var era:=Profile.era(b,age)
	var deck:=Profile.floor_height(b,age)
	if b.type in Profile.GATES:gate(m,b,era,deck,model)
	elif b.type in Profile.TOWERS:tower(m,b,era,deck,model)
	else:
		for span:Vector2 in Walls.visible_spans(b,buildings):
			if span.y-span.x>1.2:curtain(m,b,era,deck,span,buildings)
	m.pose=Transform3D.IDENTITY

## Outer plane of the posts of a palisade, metres before its centre line.
static func front(b:Dictionary)->float:
	return .75 if Profile.small_timber(b) else 1.02

func spot(b:Dictionary,x:float,z:float)->Vector2:
	return Profile.world_point(Vector2(x,z),b)

## Ground that belongs to nobody: no way, plot, water or building.
func vacant(p:Vector2)->bool:
	var cover:Node=view.ground_cover
	return absf(p.x)<111. and absf(p.y)<96. and is_instance_valid(cover) and cover.grass_left(p)>.6 and ground(p)>.75

func curtain(m:Mesh_,b:Dictionary,era:int,deck:float,span:Vector2,buildings:Array)->void:
	var wood:bool=b.type=="palisade"
	var low:bool=Profile.small_timber(b)
	var long:=span.y-span.x
	var timber:=Color("b8a183")
	if wood and era<5:
		bank(b,span,buildings)
		# Sharpened stakes in the bank, in groups that leave the ways free.
		if not low and r.randf()<.55:
			var from:=span.x+long*r.randf_range(.05,.35)
			for i in int(minf(7.,long*.6/.5)):
				var x:=from+i*.52
				var p:=spot(b,x,-front(b)-1.2)
				if x>span.y-.5 or not vacant(p) or not vacant(spot(b,x,-front(b)-2.1)):continue
				var lean:=r.randf_range(-.16,.16)
				m.pole(Vector3(x,.1,-front(b)-.55),Vector3(x+lean,1.12+r.randf()*.22,-front(b)-1.65),.066,.008,"timber",timber*r.randf_range(.78,1.05),7)
	elif not wood:
		# Stones that the frost has pushed out lie at the foot on both sides.
		for i in int(long*1.5):
			var side:=-1. if r.randf()<.6 else 1.
			var x:=r.randf_range(span.x+.2,span.y-.2);var z:=side*(Profile.depth(b)+.08+.55*pow(r.randf(),2.))
			var p:=spot(b,x,z)
			var size:=lerpf(.35,1.5,pow(r.randf(),2.4))
			m.place("foot",Transform3D(Basis(Vector3.UP,r.randf()*TAU).scaled(Vector3.ONE*size),Vector3(x,ground(p)-m.pose.origin.y+.03*size,z)),Color(.88,.86,.80)*r.randf_range(.78,1.08))
		if era<=4 and r.randf()<.36:ivy(m,span,-Profile.depth(b)-.09,minf(deck*.9,4.2),220)
		if era<=4 and r.randf()<.20:ivy(m,span,Profile.depth(b)+.09,minf(deck*.6,2.6),120)
	if low or era>=5:return
	# The walk: stones to throw by the breastwork, now and then a rack.
	var edge:=-.36
	if r.randf()<.45:stones(m,Vector3(r.randf_range(span.x+.8,span.y-.8),deck+.02,edge))
	if long>5. and r.randf()<.26:rack(m,Vector3((span.x+span.y)*.5+r.randf_range(-1.,1.),ground(spot(b,0,1.6))-m.pose.origin.y,1.55),era)
	if wood and deck>2. and r.randf()<.42 and not b.get("wallStair",false):firewood(m,Vector3(r.randf_range(span.x+1.2,span.y-1.2),ground(spot(b,0,.55))-m.pose.origin.y,.55))
	if wood and long>5. and r.randf()<.22:
		for i in 3:shield(m,Vector3((span.x+span.y)*.5+(i-1)*1.02,deck-.30,-front(b)-.03),dye(int(b.get("team",0))),i)
	if not wood and long>5. and deck>3. and r.randf()<.22:hang(m,Vector3((span.x+span.y)*.5,deck+.02,-1.44 if era==3 else -1.18),Vector2(.95,minf(2.7,deck-.9)),dye(int(b.get("team",0))))

## How far the piers stand out before the centre line, read from the drawn gate once.
static func pier_face(model:Node3D,b:Dictionary,era:int,wide:float,high:float)->float:
	var key:="%s|%d|%d"%[b.type,era,roundi(wide*20.)]
	if faces.has(key):return faces[key]
	var out:=0.
	var turn:=Transform3D(Basis(Vector3.UP,Profile.angle(b)),model.global_position if model.is_inside_tree() else model.position)
	for piece:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if piece.mesh==null or not piece.is_inside_tree():continue
		var to:=turn.affine_inverse()*piece.global_transform
		for i in piece.mesh.get_surface_count():
			var at:PackedVector3Array=piece.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for v in at:
				var p:=to*v
				if p.y>-.3 and p.y<high and absf(p.x)>1.7*wide and absf(p.x)<3.5*wide:out=minf(out,p.z)
	if out>-.5 or out<-3.4:out=-1.86
	faces[key]=out
	return out

func gate(m:Mesh_,b:Dictionary,era:int,deck:float,model:Node3D)->void:
	var wide:=Profile.span(b)/7.
	var tone:=dye(int(b.get("team",0)))
	var high:=minf(deck+.45,4.2)
	var face:=-1.08 if b.type=="woodgate" else pier_face(model,b,era,wide,high)
	for side:float in [-1.,1.]:
		hang(m,Vector3(side*2.62*wide,high,face-.05),Vector2(.80,minf(2.3,high-1.1)),tone)
	if b.type=="woodgate" and era<4:
		for i in 3:shield(m,Vector3((i-1)*.98,deck+.36,-1.08),tone,i)
	if era<5:
		rack(m,Vector3(2.75*wide,ground(spot(b,2.75*wide,1.75))-m.pose.origin.y,1.65),era)
		stones(m,Vector3(-2.7*wide,ground(spot(b,-2.7*wide,1.8))-m.pose.origin.y+.02,1.8))
	for side:float in [-1.,1.]:foot.threshold(spot(b,0.,side*.6),(spot(b,0.,side*2.)-spot(b,0.,side)).normalized(),2.1*wide,5.4)

func tower(m:Mesh_,b:Dictionary,era:int,deck:float,model:Node3D)->void:
	var small:=Profile.small_tower(b)
	var tone:=dye(int(b.get("team",0)))
	var top:=deck+(2.4 if small else 3.0)
	for node:Node in model.find_children("*","MeshInstance3D",true,false):
		var piece:=node as MeshInstance3D
		if piece.mesh==null or not piece.is_visible_in_tree() and not piece.visible:continue
		var box:=piece.transform*piece.get_aabb()
		if piece.get_parent()==model:top=maxf(top,minf(box.end.y,deck+7.))
	# The town flies its colours where the watch can be seen from the road.
	var mast:=1.9 if small else 2.7
	var at:=Vector3(0,top-.35,0)
	m.pole(at,at+Vector3.UP*mast,.055,.035,"timber",Color("a58d6c"),8)
	m.turned(at+Vector3.UP*mast,[[.0,0.],[.07,.05],[.07,.10],[.0,.17]],"iron" if era>=2 else "timber",Color("8a7a55"),8)
	flag(m,at+Vector3.UP*(mast-.06),Vector2(1.5,.82) if small else Vector2(2.2,1.15),tone)
	var side:=Profile.tower_radius(b)
	if not small and b.type=="stonetower" and era<5:hang(m,Vector3(0,deck-.35,-side*.86 if era==3 else -side*.87),Vector2(1.15,minf(3.2,deck-1.4)),tone)
	if b.type=="stonetower" and era<=4 and r.randf()<.4:
		var saved:=m.pose
		ivy(m,Vector2(-side*.55,side*.55),-side*.90,3.2,170)
		m.pose=saved
	if not small and era<5:
		# Kept clear of the door on the town side.
		var x:=side+.55
		firewood(m,Vector3(x,ground(spot(b,x,.2))-m.pose.origin.y,.2),PI*.5)

# ------------------------------------------------------------------- pieces
func bank_height(away:float)->float:
	return BANK_HIGH*(1.-smoothstep(.30,BANK_WIDE,away))

## A low bank against the foot of the posts. It runs on where the next section stands and
## dies away beside a gate or an open end.
func bank(b:Dictionary,span:Vector2,buildings:Array)->void:
	var ends:=Walls.end_points(b)
	var on:=[false,false]
	for other:Dictionary in buildings:
		if is_same(other,b) or other.type not in Profile.WALLS or not other.get("ready",false) or float(other.get("hp",0))<=0.:continue
		if absf(float(other.x)-float(b.x))+absf(float(other.z)-float(b.z))>24.:continue
		for i in 2:
			if Walls.end_points(other).any(func(p):return p.distance_to(ends[i])<1.3):on[i]=true
	var long:=span.y-span.x
	var steps:=maxi(2,ceili(long/.55))
	var out:=(spot(b,0,-1.)-spot(b,0,0)).normalized()
	var rows:=[.10,.40,.75,1.10,BANK_WIDE]
	var last:=[]
	for i in steps+1:
		var x:=lerpf(span.x-(.35 if on[0] else 0.),span.y+(.35 if on[1] else 0.),float(i)/steps)
		var stand:=1.
		if not on[0]:stand*=smoothstep(0.,1.7,x-span.x)
		if not on[1]:stand*=smoothstep(0.,1.7,span.y-x)
		var row:=[]
		for away:float in rows:
			var p:=spot(b,x,-front(b)+.12-away)
			var lump:=.05*sin(p.x*2.3+p.y*1.1)+.04*sin(p.x*.9-p.y*2.9)
			var h:=maxf(0.,bank_height(away)*stand+lump*stand*(1.-away/BANK_WIDE))
			var alpha:=1. if away<.8 else .82 if away<1.2 else 0.
			row.append([Vector3(p.x,ground(p)+.03+h,p.y),alpha*(.25+.75*stand)])
		if not last.is_empty():
			for k in rows.size()-1:
				for q:Array in [last[k],row[k],row[k+1],last[k],row[k+1],last[k+1]]:
						turf_at.append(q[0])
						turf_tint.append(Color(.8,.8,.8,q[1]))
		last=row
	foot.rise=func(p:Vector2)->float:
		var local:=Profile.local_point(p,b)
		var stand:=1.
		if not on[0]:stand*=smoothstep(0.,1.7,local.x-span.x)
		if not on[1]:stand*=smoothstep(0.,1.7,span.y-local.x)
		return bank_height(maxf(0.,-local.y-front(b)+.12))*stand
	for strip:float in [front(b)+.10,front(b)+.72]:
		foot.plant(spot(b,span.x+.2,-strip),spot(b,span.y-.2,-strip),out,.95,[],false)
	foot.rise=Callable()

func ivy(m:Mesh_,span:Vector2,z:float,reach:float,count:int)->void:
	var out:=Vector3(0,0,signf(z))
	var at:=r.randf_range(span.x+.8,span.y-.8)
	var lean:=r.randf_range(-.4,.4)
	for i in count:
		var h:=pow(r.randf(),1.3)*reach
		var x:=at+(r.randf()+r.randf()-1.)*(.45+h*.55)+sin(h*1.9)*.3+lean*h
		if x<span.x+.1 or x>span.y-.1:continue
		m.place("ivy_a" if i%2==0 else "ivy_b",Mesh_.seat(Vector3(x,h+.05,z),out,Vector3.UP,Vector3.ONE*r.randf_range(.9,1.9),(r.randf()-.5)*2.4),[Color("4c6a2c"),Color("5d7a34"),Color("3f5a28"),Color("708540"),Color("7d6a34")][r.randi()%5])

func stones(m:Mesh_,at:Vector3)->void:
	for i in 11:
		var layer:=0 if i<6 else 1 if i<10 else 2
		var a:=i*2.4;var far:=[.26,.14,.0][layer] as float
		m.place(["stone_a","stone_b","stone_c"][i%3],Transform3D(Basis(Vector3.RIGHT,-PI*.5).rotated(Vector3.UP,a*1.7).scaled(Vector3.ONE*1.15),at+Vector3(cos(a)*far,.05+layer*.10,sin(a)*far*.75)),Color(.88,.86,.82)*r.randf_range(.8,1.1))

func rack(m:Mesh_,at:Vector3,era:int)->void:
	var wood:=Color("9c8468")
	for s:float in [-.62,.62]:m.pole(at+Vector3(s,0,0),at+Vector3(s,1.12,0),.045,.04,"timber",wood,7)
	m.pole(at+Vector3(-.74,.96,0),at+Vector3(.74,.96,0),.034,.034,"timber",wood.lightened(.08),6)
	for i in 5:
		var x:=-.46+i*.23
		var lean:=r.randf_range(-.03,.03)
		var foot_:=at+Vector3(x,.02,.24);var tip:=at+Vector3(x+lean,2.05+r.randf()*.12,-.14)
		m.pole(foot_,tip,.016,.013,"paletimber",Color("d9c49c"),5)
		var up:=(tip-foot_).normalized()
		m.pole(tip-up*.02,tip+up*.24,.030,.002,"iron" if era>=1 else "rubble",Color("a9793f") if era==1 else Color("6d6b68") if era>=2 else Color("8b8880"),4)

func firewood(m:Mesh_,at:Vector3,turn:=0.)->void:
	var k:=0
	for row in 3:
		for i in 5-row:
			k+=1
			var off:=Vector3(0,.09+row*.155,(i-(4-row)*.5)*.178)
			var half:=Vector3(.78+r.randf_range(-.06,.06),0,0)
			m.pole(at+(off-half).rotated(Vector3.UP,turn),at+(off+half).rotated(Vector3.UP,turn),.088,.08,"timber",Color("a8927a")*r.randf_range(.78,1.08),8)

static func row_of(pose:Transform3D,color:Color)->PackedFloat32Array:
	var b:=pose.basis;var o:=pose.origin
	return PackedFloat32Array([b.x.x,b.y.x,b.z.x,o.x,b.x.y,b.y.y,b.z.y,o.y,b.x.z,b.y.z,b.z.z,o.z,color.r,color.g,color.b,1.])

func shield(m:Mesh_,at:Vector3,color:Color,i:int)->void:
	# Turned to the enemy, slightly crooked on its peg.
	var pose:=m.pose*Transform3D(Basis(Vector3.UP,PI)*Basis(Vector3.BACK,r.randf_range(-.2,.2)),at)
	shields.append_array(row_of(pose,color if i%2==0 else Color("d9c9a4")))

func hang(m:Mesh_,at:Vector3,size:Vector2,color:Color)->void:
	m.pole(at+Vector3(-size.x*.58,0,-.02),at+Vector3(size.x*.58,0,-.02),.028,.028,"timber",Color("8d7658"),6)
	hangings.append_array(row_of(m.pose*Transform3D(Basis(Vector3.UP,PI)*Basis.from_scale(Vector3(size.x,size.y,1.)),at+Vector3(0,-.01,-.05)),color.srgb_to_linear() if RenderingServer.get_current_rendering_method()!="gl_compatibility" else color))

func flag(m:Mesh_,at:Vector3,size:Vector2,color:Color)->void:
	# The shader turns a flag into the wind of the world.
	flags.append_array(row_of(Transform3D(Basis.from_scale(Vector3(size.x,size.y,1.)),m.pose*at),color.srgb_to_linear() if RenderingServer.get_current_rendering_method()!="gl_compatibility" else color))

## Sods over thrown-up earth.
static func turf()->ShaderMaterial:
	if not cloths.has("turf"):
		var mat:=Blend.soil().duplicate() as ShaderMaterial
		mat.set_shader_parameter("bed_layer",0.)
		mat.set_shader_parameter("soil",Color("7b8a42"))
		mat.set_shader_parameter("turf_tone",.40)
		cloths.turf=mat
	return cloths.turf

func install(parent:Node3D)->void:
	if not turf_at.is_empty():
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in turf_at.size():
			st.set_uv(Vector2(turf_at[i].x,turf_at[i].z)*.47);st.set_color(turf_tint[i]);st.set_smooth_group(0);st.add_vertex(turf_at[i])
		st.index();st.generate_normals()
		var bank_:=MeshInstance3D.new()
		bank_.name="RampartBank";bank_.mesh=st.commit();bank_.material_override=turf()
		bank_.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(bank_)
	for key:Vector2i in cells:
		var holder:=Node3D.new()
		holder.name="RampartGear_%d_%d"%[key.x,key.y]
		cells[key].install(holder,1.)
		parent.add_child(holder)
	for entry:Array in [["flag",flags,160.],["hanging",hangings,130.],["shield",shields,90.]]:
		var data:PackedFloat32Array=entry[1]
		if data.is_empty():continue
		var many:=MultiMesh.new()
		many.transform_format=MultiMesh.TRANSFORM_3D;many.use_colors=true
		many.mesh=shape(entry[0]);many.instance_count=data.size()/16;many.buffer=data
		var node:=MultiMeshInstance3D.new()
		node.name="Rampart_"+str(entry[0])
		node.multimesh=many
		if entry[0]!="shield":node.extra_cull_margin=2.
		parent.add_child(node)

static func shape(kind:String)->ArrayMesh:
	if shapes.has(kind):return shapes[kind]
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind=="shield":
		# A dished board disc with a rim of hide and a boss.
		var rings:=[[.0,.115,Color("8c8577")],[.085,.10,Color("8c8577")],[.10,.055,Color.WHITE],[.22,.045,Color(.93,.93,.93)],[.33,.025,Color.WHITE],[.345,.03,Color("6d5239")],[.375,.0,Color("6d5239")]]
		for i in rings.size()-1:
			for k in 20:
				var a:=TAU*k/20.;var c:=TAU*(k+1)/20.
				var p:=[]
				for q:Array in [[rings[i],a],[rings[i],c],[rings[i+1],c],[rings[i+1],a]]:p.append([Vector3(cos(q[1])*q[0][0],sin(q[1])*q[0][0],q[0][1]),q[0][2]])
				for t:int in [0,2,1,0,3,2]:
					var tone:Color=p[t][1]
					if i in [2,3]:tone=tone*(.90+.14*float(int(floor((p[t][0].x+.4)/.11))%2))
					st.set_color(tone);st.set_uv(Vector2(p[t][0].x,p[t][0].y));st.set_smooth_group(0);st.add_vertex(p[t][0])
		st.generate_normals()
		var mat:=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true;mat.vertex_color_is_srgb=true;mat.roughness=.78;mat.metallic_specular=.25
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		st.set_material(mat)
	else:
		var flying:=kind=="flag"
		var nx:=10 if flying else 5;var ny:=4 if flying else 9
		for y in ny:
			for x in nx:
				for c:Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
					var uv:=(Vector2(x,y)+c)/Vector2(nx,ny)
					var taper:=1.-.42*uv.x if flying else 1.
					st.set_uv(uv);st.set_normal(Vector3.BACK)
					st.add_vertex(Vector3(uv.x if flying else uv.x-.5,-.5+(.5-uv.y)*taper if flying else -uv.y,0.))
		var cloth:=ShaderMaterial.new();cloth.shader=CLOTH
		cloth.set_shader_parameter("flying",flying)
		cloth.set_shader_parameter("weave",preload("res://assets/heritage/cloth_surface.webp"))
		st.set_material(cloth)
	shapes[kind]=st.commit()
	return shapes[kind]
