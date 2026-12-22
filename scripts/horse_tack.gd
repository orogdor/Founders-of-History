extends RefCounted
## Harness, saddles, blankets and barding for the horse of assets/beasts. Straps are laid on the horse's own
## skin (its near mesh is measured once), so they lie close whatever shape the horse gets.
const Builder=preload("res://scripts/heritage_mesh.gd")
const LEATHER:=Color(.36,.23,.14)
const TRUNK:=["pelvis","loin","chest","f_scapula_l","f_scapula_r","f_upper_l","f_upper_r","h_thigh_l","h_thigh_r"]
const BRONZE:=Color(.74,.53,.26)
const IRON:=Color(.42,.43,.44)
const BOOK:={   # what each rider's horse wears
	"bronze_cavalry":{"blanket":[-.34,.30,.62],"saddle":"pad","metal":BRONZE},
	"cavalry":{"blanket":[-.36,.30,.55],"saddle":"horned","metal":BRONZE},
	"knight":{"blanket":[-.30,.26,.40],"saddle":"war","metal":IRON,"caparison":true,"chanfron":true},
	"heavy_cavalry":{"blanket":[-.30,.26,.40],"saddle":"war","metal":IRON,"caparison":true,"chanfron":true,"plates":true},
	"cuirassier":{"blanket":[-.52,.24,.66],"saddle":"dress","metal":BRONZE,"holsters":true},
	"dragoon":{"blanket":[-.46,.24,.58],"saddle":"dress","metal":BRONZE,"roll":true,"holsters":true},
}
static var skin_cache: Dictionary={}
static var made: Dictionary={}

static func machines() -> GDScript:return load("res://scripts/war_machines.gd")

# ------------------------------------------------------------------ measuring
static func measure(horse: Node3D) -> Dictionary:
	var skeleton: Skeleton3D=horse.get_node("Skeleton3D");var mesh: ArrayMesh=(skeleton.get_node("Near") as MeshInstance3D).mesh
	if skin_cache.has(mesh):return skin_cache[mesh]
	var a:=mesh.surface_get_arrays(0);var v: PackedVector3Array=a[Mesh.ARRAY_VERTEX];var uv: PackedVector2Array=a[Mesh.ARRAY_TEX_UV];var b: PackedInt32Array=a[Mesh.ARRAY_BONES];var w: PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var top:=PackedInt32Array();top.resize(v.size())
	for i in v.size():
		var best:=0
		for k in 4:
			if w[i*4+k]>w[i*4+best]:best=k
		top[i]=b[i*4+best] if uv[i].x<.5 else -1
	var out:={"a":a,"v":v,"n":a[Mesh.ARRAY_NORMAL],"top":top,"index":a[Mesh.ARRAY_INDEX],"skeleton":skeleton,"names":{}}
	for i in skeleton.get_bone_count():out.names[skeleton.get_bone_name(i)]=i
	out.erase("skeleton");skin_cache[mesh]=out;return out

static func ids(body: Dictionary,names: Array) -> Dictionary:
	var out:={}
	for n in names:
		if body.names.has(n):out[body.names[n]]=true
	return out

## The outline of the skin where a plane cuts it: points around `at`, first one straight up.
static func outline(body: Dictionary,names: Array,at: Vector3,axis: Vector3,lift:=.008,count:=32) -> PackedVector3Array:
	axis=axis.normalized();var side:=axis.cross(Vector3.UP if absf(axis.y)<.9 else Vector3.BACK).normalized();var up:=side.cross(axis).normalized()
	var use:=ids(body,names);var far:=PackedFloat32Array();far.resize(count)
	var v: PackedVector3Array=body.v;var top: PackedInt32Array=body.top
	for i in v.size():
		if not use.has(top[i]):continue
		var d:=v[i]-at
		if absf(d.dot(axis))>.030:continue
		var p:=Vector2(d.dot(up),d.dot(side));var k:=posmod(roundi(p.angle()/TAU*count),count);far[k]=maxf(far[k],p.length())
	for pass_ in 6:
		for k in count:
			if far[k]<=0.:
				var l:=far[posmod(k-1,count)];var r:=far[(k+1)%count];far[k]=(l+r)*.5 if l>0. and r>0. else maxf(l,r)
	var even:=far.duplicate()
	for k in count:even[k]=maxf(far[k],(far[posmod(k-1,count)]+far[(k+1)%count]+far[k]*2.)*.25)
	var out:=PackedVector3Array()
	for k in count:
		var a:=TAU*k/count;out.append(at+(up*cos(a)+side*sin(a))*(even[k]+lift))
	return out

static func strap(m: Builder,ring: PackedVector3Array,axis: Vector3,width: float,mat: String,color: Color,from:=0,to:=-1) -> void:
	axis=axis.normalized();var n:=ring.size();if to<0:to=n
	var mid:=Vector3.ZERO;for p in ring:mid+=p/n
	var h:=axis*width*.5
	for i in range(from,to):
		var p:=ring[posmod(i,n)];var q:=ring[posmod(i+1,n)];var o:=((p+q)*.5-mid).normalized()
		if (q-p).cross(h).dot(o)>0.:m.quad(p-h,q-h,q+h,p+h,mat,color)
		else:m.quad(q-h,p-h,p+h,q+h,mat,color)
		var t:=o*.007;   # the edges, so that a strap has a thickness
		m.quad(p+h,q+h,q+h-t,p+h-t,mat,color.darkened(.2));m.quad(q+h,p+h,p+h-t,q+h-t,mat,color.darkened(.2))

## A cloth over the back between two places along the horse; `drop` 0..1 is how far down the flanks it hangs.
static func blanket(m: Builder,body: Dictionary,z0: float,z1: float,drop: float,color: Color,edge: Color,lift:=.018) -> void:
	var steps:=10;var count:=40;var half:=roundi(count*.5*drop);var rings: Array=[]
	for i in steps+1:rings.append(outline(body,TRUNK,Vector3(0,1.10,lerpf(z0,z1,float(i)/steps)),Vector3.BACK,lift,count))
	for turn in 3:   # cloth lies smooth over muscle and elbow
		var old:=rings.duplicate()
		for i in range(1,steps):
			var row: PackedVector3Array=(old[i] as PackedVector3Array).duplicate()
			for k in count:
				var p: Vector3=(old[i-1][k]+old[i+1][k]+old[i][posmod(k-1,count)]+old[i][(k+1)%count])*.25;row[k]=Vector3(p.x,maxf(p.y,row[k].y) if k<5 or k>count-5 else p.y,row[k].z)
			rings[i]=row
	for i in steps:
		for k in range(-half,half):
			var a: Vector3=rings[i][posmod(k,count)];var b: Vector3=rings[i+1][posmod(k,count)];var c: Vector3=rings[i+1][posmod(k+1,count)];var d: Vector3=rings[i][posmod(k+1,count)]
			var trim:=i==0 or i==steps-1 or k==-half or k==half-1;var o:=((a+c)*.5-Vector3(0,1.10,(a.z+c.z)*.5))
			if (b-a).cross(d-a).dot(o)>0.:m.quad(a,b,c,d,"cloth",edge if trim else color)
			else:m.quad(d,c,b,a,"cloth",edge if trim else color)

static func hang(horse: Node3D,bone: String,m: Builder) -> void:
	var skeleton: Skeleton3D=horse.get_node("Skeleton3D");var i:=skeleton.find_bone(bone);var hook:=BoneAttachment3D.new();hook.name="Tack_"+bone
	skeleton.add_child(hook);hook.bone_name=bone;hook.bone_idx=i
	var held:=Node3D.new();held.name="Pieces";hook.add_child(held);held.position=-skeleton.get_bone_global_rest(i).origin
	m.install(held,1.);settle(held)

static func settle(held: Node3D) -> void:
	for node in held.get_children():
		if node is MeshInstance3D:
			for s in node.mesh.get_surface_count():node.mesh.surface_set_material(s,machines().moving(node.mesh.surface_get_material(s)))
			node.visibility_range_end=70.

# ------------------------------------------------------------------ pieces
static func bridle(horse: Node3D,body: Dictionary,color: Color,metal: Color,plume:=Color(0,0,0,0)) -> void:
	var sk: Skeleton3D=horse.get_node("Skeleton3D");var head:=sk.get_bone_global_rest(sk.find_bone("head")).origin
	var nose:=Vector3.ZERO;var far:=-INF
	for i in body.v.size():
		if body.top[i]==body.names.head and body.v[i].z-body.v[i].y>far:far=body.v[i].z-body.v[i].y;nose=body.v[i]
	nose.x=0.;var axis:=(nose-head).normalized();var long:=head.distance_to(nose);var names:=["head","jaw"];var m:=Builder.new()
	var brow:=outline(body,names,head+axis*long*.22,axis,.006,28);var band:=outline(body,names,head+axis*long*.62,axis,.006,28);var bit:=outline(body,names,head+axis*long*.76,axis,.006,28)
	strap(m,brow,axis,.026,"hide",color);strap(m,band,axis,.026,"hide",color)
	for s: float in [7,21]:   # cheek straps with a boss at the bit
		var a: Vector3=brow[s];var b: Vector3=band[s];var c: Vector3=bit[s];var o:=Vector3(signf(a.x),0,0);var u:=axis.cross(o).normalized()*.011
		for pair in [[a,b],[b,c]]:
			var p: Vector3=pair[0]+o*.004;var q: Vector3=pair[1]+o*.004
			if (q-p).cross(u).dot(o)>0.:m.quad(p-u,q-u,q+u,p+u,"hide",color)
			else:m.quad(q-u,p-u,p+u,q+u,"hide",color)
		m.pole(c-o*.004,c+o*.016,.030,.026,"iron",metal,12);m.pole(a,a+o*.012,.020,.014,"iron",metal,10)
	m.pole(bit[7],bit[21],.007,.007,"iron",metal.darkened(.1),6)
	if plume.a>0.:
		var top: Vector3=brow[0]
		for i in 7:
			var t:=i/7.;m.pole(top+Vector3(0,.02+t*.20,-.02-.10*t*t),top+Vector3(0,.02+(t+.143)*.20,-.02-.10*(t+.143)*(t+.143)),.012+.030*sin(PI*t),.012+.030*sin(PI*minf(1.,t+.143)),"cloth",plume.darkened(.06*(i%2)),8,false)
	hang(horse,"head",m)

static func girth(m: Builder,body: Dictionary,z: float,color: Color,width:=.055) -> void:
	strap(m,outline(body,TRUNK,Vector3(0,1.10,z),Vector3.BACK,.022,36),Vector3.BACK,width,"hide",color)

## Breast collar: along both shoulders and over the chest; crupper: over the rump under the tail.
static func breast(m: Builder,body: Dictionary,z: float,color: Color,metal: Color,team: Color) -> void:
	var chest:=outline(body,TRUNK+["neck1"],Vector3(0,1.16,.12),Vector3.UP,.016,40)   # a level cut round the horse
	strap(m,chest,Vector3.UP,.050,"hide",color,-13+20,13+21) if chest[20].z>chest[0].z else strap(m,chest,Vector3.UP,.050,"hide",color,-13,13)
	var front:=chest[20] if chest[20].z>chest[0].z else chest[0]
	m.pole(front,front+Vector3(0,0,.022),.045,.030,"iron",metal,14)
	for i in [-7,-4,4,7]:
		var p: Vector3=chest[posmod((20 if chest[20].z>chest[0].z else 0)+i,40)];m.quad(p+Vector3(-.018,-.15,.012),p+Vector3(.018,-.15,.012),p+Vector3(.018,-.01,.006),p+Vector3(-.018,-.01,.006),"cloth",team);m.quad(p+Vector3(.018,-.15,.012),p+Vector3(-.018,-.15,.012),p+Vector3(-.018,-.01,.006),p+Vector3(.018,-.01,.006),"cloth",team.darkened(.1))

static func harness(horse: Node3D,team: Color) -> void:   # a chariot horse under the yoke
	var body:=measure(horse);var m:=Builder.new()
	var neck:=outline(body,TRUNK+["neck1"],Vector3(0,1.25,.44),Vector3(0,.55,1.),.018,36);strap(m,neck,Vector3(0,.55,1.),.085,"hide",team);strap(m,neck,Vector3(0,.55,1.),.10,"hide",LEATHER,-3,3)
	girth(m,body,.30,LEATHER.darkened(.1),.06);var top:=Vector3(0,1.50,.42)
	m.pole(top+Vector3(-.10,-.05,0),top+Vector3(0,.06,0),.028,.026,"timber",Color(.7,.55,.38),8);m.pole(top+Vector3(.10,-.05,0),top+Vector3(0,.06,0),.028,.026,"timber",Color(.7,.55,.38),8);m.pole(top+Vector3(0,.05,0),top+Vector3(0,.12,0),.035,.020,"iron",BRONZE,10)
	hang(horse,"chest",m);bridle(horse,body,LEATHER,BRONZE,team)

static func seat(m: Builder,body: Dictionary,style: String,at: float,metal: Color,team: Color) -> void:
	var ridge:=outline(body,TRUNK,Vector3(0,1.10,at),Vector3.BACK,.0,36)[0].y+.022;var wood:=LEATHER.darkened(.05)
	var len_:=.23 if style!="war" else .25;var rows: Array=[]
	# a moulded seat: rows across from front to back
	var rise:=func(t: float) -> float:   # t -1 back … 1 front
		match style:
			"war":return .045+.02*t*t
			"horned":return .040+.045*t*t
			"dress":return .040+.07*maxf(0.,absf(t)-.35)
		return .030
	for i in 11:
		var t:=-1.+i*.2;var z:=at+t*len_;var ring:=outline(body,TRUNK,Vector3(0,1.10,z),Vector3.BACK,.024,36);var row: Array=[]
		for k in range(-6,7):
			var p: Vector3=ring[posmod(k,36)];var mid:=1.-absf(k)/6.;row.append(p+Vector3(0,(rise.call(t)+.012)*mid*mid*(1. if absf(t)<.95 else .4),0))
		rows.append(row)
	for i in 10:
		for k in 12:
			var a: Vector3=rows[i][k];var b: Vector3=rows[i+1][k];var c: Vector3=rows[i+1][k+1];var d: Vector3=rows[i][k+1];var up:=(a+c)*.5-Vector3(0,1.05,(a.z+c.z)*.5)
			if (b-a).cross(d-a).dot(up)>0.:m.quad(a,b,c,d,"hide",wood)
			else:m.quad(d,c,b,a,"hide",wood)
	if style=="horned":
		for s: float in [-1.,1.]:
			for z in [at+.17,at-.17]:m.pole(Vector3(s*.13,ridge+.03,z),Vector3(s*.17,ridge+.15,z+signf(z-at)*.03),.045,.022,"hide",wood.lightened(.08),9)
	elif style=="war":   # high bow in front, cantle round the hips behind
		for z in [at+.24,at-.25]:
			var high:=.20 if z>at else .24
			for k in 8:
				var a:=PI*(k/8.-.5);var b:=PI*((k+1)/8.-.5);var y:=func(q: float) -> Vector3:return Vector3(sin(q)*.215,ridge-.05+high*cos(q)*cos(q)+.03,z-(.06*(1.-cos(q))*signf(z-at)))
				m.beam(y.call(a),y.call(b),Vector3.BACK,.045,.035,"timber",team if k%2==0 else team.lightened(.18));m.quad(y.call(a)-Vector3.UP*.12,y.call(b)-Vector3.UP*.12,y.call(b),y.call(a),"hide",wood);m.quad(y.call(b)-Vector3.UP*.12,y.call(a)-Vector3.UP*.12,y.call(a),y.call(b),"hide",wood)
	elif style=="dress":
		m.pole(Vector3(0,ridge+.05,at+.20),Vector3(0,ridge+.15,at+.23),.04,.026,"hide",wood,9);m.pole(Vector3(0,ridge+.15,at+.23),Vector3(0,ridge+.165,at+.235),.030,.024,"iron",metal,9)
	if style!="pad" and style!="horned":   # stirrups
		var ring:=outline(body,TRUNK,Vector3(0,1.10,at+.10),Vector3.BACK,.03,36)
		for s: float in [-1.,1.]:
			var p: Vector3=ring[posmod(int(-s*8),36)];if signf(p.x)!=s:p=ring[posmod(int(s*8),36)]
			var foot:=Vector3(s*(absf(p.x)+.05),.90,at+.10);m.beam(p,foot+Vector3(0,.12,0),Vector3.BACK,.028,.006,"hide",LEATHER)
			for q: float in [-.06,.06]:m.pole(foot+Vector3(0,.13,0),foot+Vector3(q,.01,0),.008,.008,"iron",metal,6)
			m.pole(foot+Vector3(-.065,.0,0),foot+Vector3(.065,.0,0),.013,.013,"iron",metal,7)

static func dress(horse: Node3D,kind: String,team: Color) -> void:
	var book: Dictionary=BOOK.get(kind,BOOK.cavalry);var body:=measure(horse);var at:=.16;var metal: Color=book.metal;var m:=Builder.new()
	var cloth: Array=book.blanket;var trim:=Color(.80,.72,.52) if kind in ["cuirassier","dragoon"] else team.darkened(.45)
	if book.get("caparison",false):bard(horse,body,team,book.get("plates",false))
	else:
		blanket(m,body,at+float(cloth[0]),at+float(cloth[1]),float(cloth[2]),team,trim);breast(m,body,at,LEATHER,metal,team)
	girth(m,body,at+.10,LEATHER,.06);seat(m,body,str(book.saddle),at,metal,team)
	if book.get("holsters",false):
		for s: float in [-1.,1.]:m.pole(Vector3(s*.19,1.56,at+.26),Vector3(s*.30,1.22,at+.36),.060,.036,"hide",LEATHER.darkened(.1),10);m.pole(Vector3(s*.19,1.56,at+.26),Vector3(s*.17,1.61,at+.245),.062,.050,"iron",metal,10)
	if book.get("roll",false):m.pole(Vector3(-.33,1.55,at-.33),Vector3(.33,1.55,at-.33),.085,.085,"cloth",Color(.45,.46,.44),14);for x: float in [-.2,.2]:m.pole(Vector3(x-.015,1.55,at-.33),Vector3(x+.015,1.55,at-.33),.092,.092,"hide",LEATHER,12,false)
	hang(horse,"chest",m)
	bridle(horse,body,LEATHER.darkened(.1),metal,team if book.get("chanfron",false) or kind=="cuirassier" else Color(0,0,0,0))
	if book.get("chanfron",false):plate_head(horse,body,metal)

## Copies a part of the horse's own skin, lifts it and gives it to the same bones: it bends with the horse.
static func cover(horse: Node3D,body: Dictionary,name: String,choose: Callable,paint: Callable,lift: float,skirt: float,mat: String) -> void:
	var a: Array=body.a;var v: PackedVector3Array=body.v;var n: PackedVector3Array=body.n;var index: PackedInt32Array=body.index;var bones: PackedInt32Array=a[Mesh.ARRAY_BONES];var weights: PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var V:=PackedVector3Array();var N:=PackedVector3Array();var C:=PackedColorArray();var U:=PackedVector2Array();var T:=PackedFloat32Array();var B:=PackedInt32Array();var W:=PackedFloat32Array();var F:=PackedInt32Array();var map:={};var edge:={};var spot:={}
	var density:=preload("res://scripts/heritage_materials.gd").density(mat)
	var put:=func(i: int,down: float) -> int:
		var p:=v[i]+n[i]*lift
		if down>0.:p+=Vector3(n[i].x*.06+.012*sin(p.z*30.),0,n[i].z*.05);p.y=down+.012*sin(p.z*17.)
		V.append(p);N.append(n[i] if down<=0. else Vector3(n[i].x,.0,n[i].z).normalized());C.append(paint.call(v[i],n[i],down));U.append(Vector2(p.z+p.x*.3,p.y)*density);T.append_array([0,0,1,1])
		for k in 4:B.append(bones[i*4+k]);W.append(weights[i*4+k])
		return V.size()-1
	var key:=func(i: int) -> Vector3i:return Vector3i((v[i]*2000.).round())
	for t in range(0,index.size(),3):
		var ok:=true
		for k in 3:
			if body.top[index[t+k]]<0 or not choose.call(v[index[t+k]],n[index[t+k]],body.top[index[t+k]]):ok=false;break
		if not ok:continue
		for k in 3:
			var i:=index[t+k]
			if not map.has(i):map[i]=put.call(i,0.)
			F.append(map[i]);var p: Vector3i=key.call(i);var q: Vector3i=key.call(index[t+(k+1)%3]);spot[p]=i
			if edge.has([q,p]):edge.erase([q,p])
			else:edge[[p,q]]=[i,index[t+(k+1)%3]]
	if skirt>0.:
		for e in edge:
			var i: int=edge[e][0];var j: int=edge[e][1]
			if v[i].y>1.02 or v[j].y>1.02:continue
			var p: int=put.call(i,0.);var q: int=put.call(j,0.);var r: int=put.call(j,skirt);var s: int=put.call(i,skirt)
			for x in [p,s,r,p,r,q]:F.append(x)
			var m0:=F.size()
			for x in [p,r,s,p,q,r]:F.append(x)
	if F.is_empty():return
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=V;arrays[Mesh.ARRAY_NORMAL]=N;arrays[Mesh.ARRAY_COLOR]=C;arrays[Mesh.ARRAY_TEX_UV]=U;arrays[Mesh.ARRAY_TANGENT]=T;arrays[Mesh.ARRAY_BONES]=B;arrays[Mesh.ARRAY_WEIGHTS]=W;arrays[Mesh.ARRAY_INDEX]=F
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);mesh.surface_set_material(0,machines().moving(preload("res://scripts/heritage_materials.gd").surface(mat)))
	made[name]=mesh

static func wear(horse: Node3D,name: String) -> void:
	if not made.has(name):return
	var skeleton: Skeleton3D=horse.get_node("Skeleton3D");var node:=MeshInstance3D.new();node.name=name.get_slice(":",0);node.mesh=made[name];node.skin=(skeleton.get_node("Near") as MeshInstance3D).skin;skeleton.add_child(node);node.skeleton=NodePath("..");node.visibility_range_end=90.

static func bard(horse: Node3D,body: Dictionary,team: Color,plates: bool) -> void:
	var name:="Caparison:%s"%team.to_html()
	if not made.has(name):
		var use:=ids(body,TRUNK+["neck1","neck2"]);var second:=Color(.88,.83,.70)
		cover(horse,body,name,func(p: Vector3,_n: Vector3,b: int) -> bool:return use.has(b) and p.y>.86,
			func(p: Vector3,_n: Vector3,down: float) -> Color:return (team if (p.z>.02)!=(p.x>0.) else second).darkened(.12 if down>0. else 0.),.026,.60,"cloth")
	wear(horse,name)
	if plates:
		if not made.has("Peytral"):
			var use:=ids(body,TRUNK+["neck1","neck2"])
			cover(horse,body,"Peytral",func(p: Vector3,_n: Vector3,b: int) -> bool:return use.has(b) and p.y>.92 and (p.z>.46 or p.z<-.62),func(p: Vector3,_n: Vector3,_d: float) -> Color:return IRON.lightened(.10*float(int(floor((p.y+p.z*.5)*11.))%2)),.040,0.,"iron")
		wear(horse,"Peytral")

static func plate_head(horse: Node3D,body: Dictionary,metal: Color) -> void:
	if not made.has("Chanfron"):
		var use:=ids(body,["head"]);var sk: Skeleton3D=horse.get_node("Skeleton3D");var head:=sk.get_bone_global_rest(sk.find_bone("head")).origin
		cover(horse,body,"Chanfron",func(p: Vector3,n: Vector3,b: int) -> bool:return use.has(b) and n.y+n.z*.55>.10 and p.y<head.y+.06,func(p: Vector3,_n: Vector3,_d: float) -> Color:return metal.lightened(.12) if absf(p.x)<.012 else metal,.012,0.,"iron")
	wear(horse,"Chanfron")
