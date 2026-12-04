extends RefCounted
## Orkide, goblinite ja trollide küla elu detailkaardil.
##
## Iga elanik teeb kellaaja järgi oma tööd: istub lõkke ääres, raiub puid, kannab koormat, sorib saaki,
## kraabib nahku, patrullib või magab. Graafikut jagavad taustasimulatsioon ja detailvaade. Häire, valve, rändamine,
## röövretk ja lahing on igapäevastest tegevustest ülimuslikud.
##
## Päev: 1 mänguminut = 1 tund (sama nagu village_life.gd). Trollid on öised: päeval magavad koopasuul,
## öösel söövad lõkke ääres ja lõhuvad kive. Goblinid on samuti pigem öised. Orkid töötavad päeval.

const Effects=preload("res://scripts/mythic_effects.gd")
const KINDS:=["orc","goblin","troll"]
const SPEED:={"orc":1.45,"goblin":1.75,"troll":1.15}

static func period(time: float) -> String:
	var hour:=fposmod(8.0+time/60.0,24.0)
	return "night" if hour>=21 or hour<6 else "morning" if hour<9 else "day" if hour<17 else "evening"

static func has_life(site: Dictionary) -> bool:
	return str(site.get("kind","")) in KINDS

## Küla kohad (lõke, istekohad, varud) laagri keskpunkti suhtes.
static func layout(site: Dictionary) -> Dictionary:
	var kind:=str(site.kind)
	if kind=="orc":
		var s:=1.35 if site.get("settled",false) and int(site.get("age",0))>0 else 1.0
		var tents: Array=[]
		for k in 4:
			var a:=k*TAU/4+.4;var tent:=Vector2(cos(a)*10*s,sin(a)*9*s)
			tents.append(tent+(-tent).normalized()*4.2)   # ukse ees, lõkke pool
		return {"fire":Vector2.ZERO,"seat":2.9,"wood":Vector2(cos(.4+PI*.25)*7.6*s,sin(.4+PI*.25)*6.9*s),
			"rack":Vector2(cos(.4+PI*1.25)*7.6*s,sin(.4+PI*1.25)*6.9*s),"beds":tents,"patrol":15.0*s,
			"lookout":Vector2(cos(.4+PI*.75)*13*s,sin(.4+PI*.75)*12*s)}
	if kind=="goblin":
		return {"fire":Vector2(0,5.5),"seat":1.9,"wood":Vector2(4.6,4.2),"rack":Vector2(-3.8,3.4),
			"beds":[Vector2(-1.1,-.6),Vector2(1.1,-.6),Vector2(0,-1.4),Vector2(-2.0,.4),Vector2(2.0,.4)],
			"patrol":10.0,"lookout":Vector2(6.5,10.5)}
	# troll
	return {"fire":Vector2(0,7.0),"seat":2.9,"wood":Vector2(-5.0,4.6),"rack":Vector2(4.2,3.6),
		"beds":[Vector2(-1.4,-.4),Vector2(1.4,-.4),Vector2(0,-1.2)],"patrol":12.0,"lookout":Vector2(0,13.0)}

## Each shift has a living watch keeper. Rotate the watch and skip absent members.
static func watch(site: Dictionary, time: float, away: int=-1) -> int:
	var members: Array=site.get("members",[])
	if members.size()<3:return -1
	var shift:=floori((480.0+time)/360.0)
	for offset in members.size():
		var i:=posmod(shift+offset,members.size())
		if i!=away and float(members[i].get("hp",0))>0:return i
	return -1

static func duty(site: Dictionary, member: int, time: float, sentry: int) -> String:
	var kind:=str(site.kind)
	if member==sentry:return "guard"
	var hour:=fposmod(480.0+time-member*5.0,1440.0)/60.0
	if kind=="orc":
		if hour<6.0 or hour>=21.0:return "sleep"
		if hour<8.0 or (hour>=12 and hour<13) or (hour>=18 and hour<19):return "eat"
		if hour>=17.0:return "sit"
		return ["chop","hides","carry","patrol"][posmod(member+floori(time/1440.),4)]
	if hour>=8 and hour<17:return "sleep"
	if hour>=17 and hour<19 or hour>=5 and hour<6:return "eat"
	if hour>=6 and hour<8 or hour>=19 and hour<21:return "sit"
	if kind=="troll":return ["smash","carry","patrol"][posmod(floori(time/180.)+member,3)]
	return ["loot","sneak","carry","patrol"][posmod(member+floori(time/180.),4)]

static func update_duties(site: Dictionary, time: float, raids: Array) -> void:
	if not has_life(site):return
	var away:=-1
	for raid: Dictionary in raids:
		if int(raid.site)==int(site.id):away=int(raid.get("member",0));break
	var guard:=watch(site,time,away)
	for i in site.members.size():
		var person: Dictionary=site.members[i]
		if float(person.hp)<=0:person.duty="dead"
		elif i==away:person.duty="raid"
		elif site.phase in ["alert","attack","migrate"]:person.duty=site.phase
		else:person.duty=duty(site,i,time,guard)

static func plan(site: Dictionary,member: int,time: float) -> Dictionary:
	var kind:=str(site.kind);var place:=layout(site)
	var act:=str(site.members[member].get("duty",""))
	if act not in ["guard","sit","eat","sleep","chop","smash","hides","loot","carry","patrol","sneak"]:
		act=duty(site,member,time,watch(site,time))
	var fire: Vector2=place.fire;var beds: Array=place.beds
	var goal:=fire;var face:=fire;var clip:="idle";var rate:=1.0
	match act:
		"sleep":
			goal=beds[member%beds.size()];face=goal+Vector2(0,1);clip="sleep";rate=.7
		"guard":
			goal=place.lookout;face=goal*1.4;clip="alert" if fposmod(time+member,9.0)<4.5 else "idle"
		"sit","eat":
			var a:=member*2.39+float(site.get("id",0))
			goal=fire+Vector2(cos(a),sin(a))*float(place.seat);face=fire
			clip="sit" if act=="sit" else "eat";rate=.8
		"chop","smash":
			var w: Vector2=place.wood
			goal=w+(fire-w).normalized()*1.3;face=w;clip="work";rate=.75
		"hides","loot":
			var r: Vector2=place.rack
			goal=r+(fire-r).normalized()*1.2+Vector2(.5*(member%2*2-1),0);face=r
			clip="loot" if act=="loot" else "forage";rate=.85
		"carry":
			# kannab koormat varude ja lõkke vahel
			var leg:=floori((time+member*11.0)/14.0)%2
			goal=(place.wood if leg==0 else fire+(place.wood-fire).normalized()*float(place.seat)*.7) as Vector2
			face=goal;clip="carry"
		"patrol","sneak":
			var ph:=(time+member*17.0)*.05
			goal=Vector2(cos(ph),sin(ph))*float(place.patrol)+fire*.5;face=goal+Vector2(-sin(ph),cos(ph))
			clip="prowl" if act=="sneak" or kind=="goblin" else "walk"
	return {"act":act,"goal":goal,"face":face,"clip":clip,"rate":rate}

## Külarekvisiit: istumispakud, puuvirn ja hakkpakk, nahaaluse / saagihunniku, kivihunnik ja kondid.
static func props(site: Dictionary,parent: Node3D) -> void:
	var kind:=str(site.kind);var place:=layout(site)
	var wood_mat:=mat(Color("c8b49a"),"bark");var dark:=mat(Color("8c7a66"),"bark");var stone:=mat(Color("b3ad9d"),"stone");var hide:=mat(Color("ffffff"),"hide");var bone:=mat(Color("e6dcc4"),"plaster")
	var fire: Vector2=place.fire
	if kind!="orc":
		# orkidel on lõke juba olemas (mythic_habitats.gd)
		var f:=Effects.fire(.75 if kind=="goblin" else 1.0);f.position=Vector3(fire.x,.35,fire.y)
		f.set_meta("ground_home",true);f.set_meta("ground_offset",.35);parent.add_child(f)
		for i in 8:
			var a:=i*TAU/8;add_mesh(parent,sphere(.24 if kind=="goblin" else .34),stone,Vector3(fire.x+cos(a)*1.1,.12,fire.y+sin(a)*1.1),Vector3(1,.7,1))
	# istumispakud lõkke ümber
	var seats:=5 if kind!="goblin" else 4
	for i in seats:
		var a:=i*TAU/seats+.3;var r:=float(place.seat)+.15
		add_mesh(parent,log_mesh(.28 if kind!="troll" else .42,1.3 if kind!="troll" else 1.9),wood_mat,Vector3(fire.x+cos(a)*r,.22 if kind!="troll" else .32,fire.y+sin(a)*r),Vector3.ONE,a+PI*.5)
	var w: Vector2=place.wood
	if kind=="troll":
		# kivihunnik, mida troll lõhub
		for i in 7:add_mesh(parent,sphere(.55+.12*(i%3)),stone,Vector3(w.x+sin(i*2.1)*1.1,.35+.25*(i%2),w.y+cos(i*1.7)*.9),Vector3(1,.8,1.1))
	else:
		# puuvirn ja hakkpakk
		for row in 3:
			for i in 4-row:
				add_mesh(parent,log_mesh(.16,1.7),wood_mat,Vector3(w.x,.16+row*.28,w.y+(i-(3-row)*.5)*.34),Vector3.ONE,0.0,true)
		add_mesh(parent,log_mesh(.34,.6),dark,Vector3(w.x+(fire-w).normalized().x*.8,.3,w.y+(fire-w).normalized().y*.8),Vector3.ONE,0.0,false)
	var r: Vector2=place.rack
	if kind=="goblin":
		# saagihunnik: kotid ja kastid
		for i in 6:add_mesh(parent,sphere(.32),hide,Vector3(r.x+sin(i*1.9)*.7,.25+(i/3)*.3,r.y+cos(i*2.3)*.5),Vector3(1,.8,1))
		for i in 2:add_mesh(parent,box(Vector3(.6,.45,.5)),wood_mat,Vector3(r.x+.9-i*1.6,.23,r.y-.6),Vector3.ONE,i*.6)
	elif kind=="troll":
		# kondihunnik
		for i in 9:add_mesh(parent,log_mesh(.07,.9),bone,Vector3(r.x+sin(i*2.7)*.7,.08+(i%3)*.06,r.y+cos(i*1.3)*.6),Vector3.ONE,i*.9,true)
		add_mesh(parent,sphere(.3),bone,Vector3(r.x,.25,r.y+.2),Vector3(1.1,.9,1.2))
	else:
		# nahkade kuivatusraam
		for x in [-1.0,1.0]:add_mesh(parent,log_mesh(.06,2.0),wood_mat,Vector3(r.x+x,1.0,r.y),Vector3.ONE,0.0,false,true)
		add_mesh(parent,log_mesh(.05,2.3),wood_mat,Vector3(r.x,1.95,r.y),Vector3.ONE,0.0,true)
		for i in 2:add_mesh(parent,box(Vector3(.8,1.1,.04)),hide,Vector3(r.x-.45+i*.9,1.35,r.y),Vector3.ONE)

static var _mats: Dictionary={}
static func mat(c: Color,family: String) -> StandardMaterial3D:
	var key:=family+c.to_html()
	if not _mats.has(key):
		var m:=StandardMaterial3D.new();m.albedo_color=c;m.roughness=1.0
		m.albedo_texture=preload("res://scripts/painted_building_materials.gd").texture(family,0)
		m.uv1_scale=Vector3(1.5,1.5,1.5);_mats[key]=m
	return _mats[key]

static func sphere(r: float) -> Mesh:
	var m:=SphereMesh.new();m.radius=r;m.height=r*2;m.radial_segments=8;m.rings=4;return m
static func box(size: Vector3) -> Mesh:
	var m:=BoxMesh.new();m.size=size;return m
static func log_mesh(r: float,length: float) -> Mesh:
	var m:=CylinderMesh.new();m.top_radius=r;m.bottom_radius=r*1.05;m.height=length;m.radial_segments=7;return m

static func add_mesh(parent: Node3D,mesh: Mesh,material: Material,at: Vector3,size:=Vector3.ONE,yaw:=0.0,lying:=true,upright:=false) -> void:
	var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=material;n.position=at;n.scale=size
	n.rotation.y=yaw
	if mesh is CylinderMesh and lying and not upright:n.rotation.z=PI*.5
	# mythic_world.gd paneb maapinnale (ground_home) ja lisab ground_offset kõrguse
	n.set_meta("village_prop",true);n.set_meta("ground_home",true);n.set_meta("ground_offset",at.y);parent.add_child(n)
