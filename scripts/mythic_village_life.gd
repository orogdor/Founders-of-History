extends RefCounted
## Orkide, goblinite ja trollide küla elu detailkaardil.
##
## Iga elanik teeb kellaaja järgi oma tööd: istub lõkke ääres (trummeldab, teritab tera, naerab, tantsib),
## sööb (küpsetab vardas, närib kondit, joob sarvest), raiub puid, kannab koormat, sorib ja loeb saaki,
## kraabib nahku, sepistab või nokitseb vidinaga, hoolitseb pühas salus, harjutab puunuku vastu,
## seab püüniseid, veeretab kivirahne, ammutab vett, patrullib, vahib kaugusse või magab. Graafikut jagavad taustasimulatsioon ja detailvaade. Häire, valve, rändamine,
## röövretk ja lahing on igapäevastest tegevustest ülimuslikud.
##
## Päev: 1 mänguminut = 1 tund (sama nagu village_life.gd). Trollid on öised: päeval magavad koopasuul,
## öösel söövad lõkke ääres ja lõhuvad kive. Goblinid on samuti pigem öised. Orkid töötavad päeval.

const Tribes=preload("res://scripts/mythic_tribes.gd")
const Plan=preload("res://scripts/mythic_village_plan.gd")
const Effects=preload("res://scripts/mythic_effects.gd")
const KINDS:=["orc","goblin","troll"]
const SPEED:={"orc":1.45,"goblin":1.75,"troll":1.15}
## Igapäevased tööd (valvur, käsitööline ja veekandja määratakse eraldi).
## Orkid hoiavad ka loodust: istutavad ja hoolitsevad pühas salus. Goblinid seavad laagri ümber püüniseid.
## Trollid veeretavad kivirahne. „trap“ on mythic_rules.gd röövretke liikmete loetelus nagu teised välitööd.
const ORC_DAY:=["chop","hides","carry","patrol","tend","train","gather"]
const GOBLIN_NIGHT:=["loot","sneak","carry","patrol","trap","salvage"]
const TROLL_NIGHT:=["smash","carry","patrol","boulder","track"]
const ACTS:=["guard","sit","eat","sleep","chop","smash","hides","loot","carry","patrol","sneak","craft","fetch","tend","train","trap","boulder","gather","salvage","track","offering"]
## Sama tegevuse eri vormid (klipid), vahelduvad umbes 45 mänguminuti kaupa ja on igal elanikul eri ajal.
const VARIANTS:={
	"orc":{"eat":["eat_bowl","roast","gnaw","drink"],"sit":["sit_rest","drum","sharpen","laugh"],"craft":["hammer","hammer","hone"],"guard":["lookout","alert","idle"]},
	"goblin":{"eat":["eat_bowl","gnaw","drink"],"sit":["sit_rest","laugh","show_find","dance"],"loot":["rummage","count","rummage"],"craft":["tinker"],"guard":["lookout","alert"]},
	"troll":{"eat":["gnaw","eat_bowl","gnaw","drink"],"sit":["sit_rest","stretch","laugh"],"guard":["alert","lookout","idle"]},
}
static func variant(kind: String,act: String,member: int,time: float,fallback: String) -> String:
	var list: Array=VARIANTS.get(kind,{}).get(act,[])
	if list.is_empty():return fallback
	return str(list[posmod(floori((time+member*17.0)/45.0)+member,list.size())])

static func period(time: float) -> String:
	var hour:=fposmod(8.0+time/60.0,24.0)
	return "night" if hour>=21 or hour<6 else "morning" if hour<9 else "day" if hour<17 else "evening"

static func has_life(site: Dictionary) -> bool:
	return str(site.get("kind","")) in KINDS

## Küla kohad (lõke, istekohad, varud) laagri keskpunkti suhtes.
static func layout(site: Dictionary) -> Dictionary:
	var kind:=str(site.kind)
	if kind in Plan.KINDS:return Plan.layout(site)
	# troll
	return {"fire":Vector2(0,7.0),"seat":2.9,"wood":Vector2(-5.0,4.6),"rack":Vector2(4.2,3.6),
		"beds":[Vector2(0,1.2),Vector2(1.4,.8),Vector2(-1.4,.8)],"patrol":12.0,"lookout":Vector2(0,13.0)}

## Each shift has a living watch keeper. Rotate the watch and skip absent members.
static func watch(site: Dictionary, time: float, away: int=-1) -> int:
	var members: Array=site.get("members",[])
	if members.size()<3:return -1
	var shift:=floori((480.0+time)/360.0)
	for offset in members.size():
		var i:=posmod(shift+offset,members.size())
		if i!=away and float(members[i].get("hp",0))>0:return i
	return -1

# Choose the first living, present member after the watch. An absent
# workshop keeper should not silently cost the whole settlement its shift.
static func worker(site: Dictionary,sentry: int,away: int) -> int:
	var members:Array=site.members
	for k in members.size():
		var i:=posmod(sentry+1+k,members.size())
		if i!=sentry and i!=away and float(members[i].get("hp",0.))>0.:return i
	return -1

# Number only field workers. The usual goblin camp has ONE field worker
# and a troll lives alone. Each needs a full rotation during waking hours.
static func duty(site: Dictionary,member: int,time: float,sentry: int,away: int=-1,artisan: int=-2) -> String:
	var kind:=str(site.kind)
	if member==sentry:return "guard"
	if kind=="troll" and float(site.get("pacifiedUntil",0.))>time and float(site.get("giftCooldown",0.))>time+135.:
		return "offering"
	var hour:=fposmod(480.0+time-member*5.0,1440.0)/60.0
	if kind=="orc":
		if hour<6.0 or hour>=21.0:return "sleep"
		if hour<8.0 or (hour>=12 and hour<13) or (hour>=18 and hour<19):return "eat"
		if hour>=17.0:return "sit"
	else:
		if hour>=8 and hour<17:return "sleep"
		if hour>=17 and hour<19 or hour>=5 and hour<6:return "eat"
		if hour>=6 and hour<8 or hour>=19 and hour<21:return "sit"
	var day:=floori((time-780.)/1440.)
	var night:=fposmod(time-780.,1440.)
	var offset:=int(site.get("id",0))
	if kind=="troll":
		return TROLL_NIGHT[posmod(offset+day+floori(night/96.)+member,TROLL_NIGHT.size())]
	if artisan==-2:artisan=worker(site,sentry,away)
	if member==artisan:
		if kind=="orc":return "craft" if hour<15. else "fetch"
		return "fetch" if fposmod(time,90.)<24. else "craft"
	var slot:=0
	for i in member:
		if i!=sentry and i!=artisan and i!=away and float(site.members[i].hp)>0.:slot+=1
	if kind=="orc":
		# A second collection window straight after lunch gives a field
		# worker up to four hours for a distant shore. The artisan keeps
		# working until the ordinary afternoon water shift.
		if slot==0 and hour>=13. and hour<14. and not site.get("waterSource",{}).is_empty():return "fetch"
		var block:=floori(fposmod(time,1440.)/120.)
		return ORC_DAY[posmod(offset+floori(time/1440.)+3*block+slot,ORC_DAY.size())]
	return GOBLIN_NIGHT[posmod(offset+day+floori(night/80.)+slot,GOBLIN_NIGHT.size())]

static func update_duties(site: Dictionary, time: float, raids: Array) -> void:
	if not has_life(site):return
	var away:=-1
	for raid: Dictionary in raids:
		if int(raid.site)==int(site.id):away=int(raid.get("member",0));break
	var guard:=watch(site,time,away)
	var artisan:=-1 if site.kind=="troll" else worker(site,guard,away)
	for i in site.members.size():
		var person: Dictionary=site.members[i]
		if float(person.hp)<=0:person.duty="dead"
		elif i==away:person.duty="raid"
		elif site.phase in ["alert","attack","migrate"]:person.duty=site.phase
		else:person.duty=duty(site,i,time,guard,away,artisan)

static func plan(site: Dictionary,member: int,time: float,places: Dictionary={}) -> Dictionary:
	var kind:=str(site.kind);var place:=layout(site) if places.is_empty() else places
	var act:=str(site.members[member].get("duty",""))
	if act not in ACTS:
		act=duty(site,member,time,watch(site,time))
	var fire: Vector2=place.fire;var beds: Array=place.beds
	var goal:=fire;var face:=fire;var clip:="idle";var rate:=1.0
	match act:
		"sleep":
			goal=beds[member%beds.size()];face=goal+Vector2(0,1);clip="slumber" if kind=="troll" else "sleep";rate=.7
		"guard":
			goal=place.lookout;face=goal*1.4;clip=variant(kind,act,member,time,"alert")
			# Only sound the sentry horn in response to real forest pressure.
			if kind=="orc" and fposmod(time+member*7.,28.)<4.:
				for value:Variant in site.get("naturePressure",{}).values():
					if float(value)>=Tribes.nature_limit(site):clip="signal";break
			elif kind=="goblin" and fposmod(time+member*9.,19.)<4.:clip="listen"
		"gather":
			var grove:Vector2=place.get("grove",fire)
			goal=grove+(fire-grove).normalized()*2.9
			face=grove;clip="harvest"
		"salvage":
			goal=place.rack+(place.rack-fire).normalized().orthogonal()*1.7
			face=place.rack;clip="inspect" if fposmod(time,9.)<4. else "rummage"
		"track":
			var bearing:=float(site.id)*1.78+floori(time/32.)*.55
			goal=fire+Vector2.from_angle(bearing)*7.
			face=goal+Vector2.from_angle(bearing);clip="sniff"
		"offering":
			goal=fire+Vector2(0,float(place.seat))
			face=fire;clip="feast"
		"sit","eat":
			var a:=member*TAU/(4. if kind=="goblin" else 5.)+.3
			goal=fire+Vector2(cos(a),sin(a))*float(place.seat);face=fire
			clip=variant(kind,act,member,time,act);rate=.8
			if clip=="show_find" and site.get("loot",{}).is_empty():clip="sit_rest"
			if clip=="dance":
				# Dance next to the log, not balanced on its rim.
				goal+=Vector2(-sin(a),cos(a))*1.28
				rate=1.0
		"chop","smash":
			var w: Vector2=place.wood
			goal=w+(fire-w).normalized()*(2.62 if kind=="troll" else 2.26);face=w;clip="smash" if kind=="troll" else "chop";rate=.85
		"hides","loot":
			var r: Vector2=place.rack
			goal=r+(fire-r).normalized()*1.2+Vector2(.5*(member%2*2-1),0);face=r
			clip=variant(kind,"loot",member,time,"loot") if act=="loot" else "scrape";rate=.85
			if act=="hides":
				# Face the chosen hide square on, within reach of the working edge.
				var outward:=r.direction_to(fire)
				face=r+outward.orthogonal()*(.45 if member%2 else -.45)
				goal=face+outward*.82
			if act=="loot":
				if site.get("loot",{}).is_empty():clip="rummage"
				elif fposmod(time+member,10.)<3.:clip="pilfer"
		"craft":
			var station:Vector2=place.get("craft",fire)
			var towards:Vector2=fire.direction_to(station)
			goal=station-towards*(1.46 if kind=="orc" else .89)
			face=station;clip=variant(kind,act,member,time,"hammer");rate=.9
			if kind=="goblin":
				var skills:Array=site.get("crafts",[])
				if not skills.is_empty():
					var skill:String=skills[posmod(floori(time/20.),skills.size())]
					clip="inspect" if fposmod(time,20.)<5. else "hammer" if skill=="metalwork" else "saw" if skill=="carpentry" else "hone"
		"fetch":
			var point: Vector2=place.get("water",fire)
			var at_water:=floori((time+member*11.0)/18.)%2==0
			goal=point if at_water else fire+(point-fire).normalized()*float(place.seat)
			face=point if at_water else fire;clip="scoop" if at_water else "pour";rate=.8
		"carry":
			# kannab koormat varude ja lõkke vahel; kohale jõudes paneb maha / tõstab uue
			var leg:=floori((time+member*11.0)/14.0)%2
			goal=(place.wood if leg==0 else fire+(place.wood-fire).normalized()*float(place.seat)*.7) as Vector2
			face=goal;clip="lift"
		"tend":
			# püha salu: istutab ja hoolitseb noorte puude eest
			var grove: Vector2=place.get("grove",fire)
			var a:=member*1.7+floori(time/60.0)*.9
			goal=grove+Vector2(cos(a),sin(a))*1.2;face=grove;clip="pick";rate=.9
		"train":
			var dummy: Vector2=place.get("dummy",fire)
			var a:=member*2.1
			goal=dummy+Vector2(cos(a),sin(a))*1.25;face=dummy;clip="parry" if fposmod(time+member*3.,9.)<2.8 else "spar"
		"trap":
			# püünis laagri serval: kaevab augu ja seab silmuse
			var stake:=posmod(member+floori(time/40.),6)
			var a:=stake*TAU/6.+float(site.get("id",0))*.7
			face=Vector2.from_angle(a)*float(place.patrol)*.85+fire*.3
			goal=face-Vector2.from_angle(a)*.55
			clip="dig" if fposmod(time,12.)<5. else "wind";rate=.9
		"boulder":
			var w: Vector2=place.wood
			var side:=(w-fire).normalized().orthogonal()*(1.0 if member%2==0 else -1.0)
			goal=w+side*3.5;face=w;clip="push";rate=.8
		"patrol","sneak":
			var ph:=(time+member*17.0)*.05
			goal=Vector2(cos(ph),sin(ph))*float(place.patrol)+fire*.5;face=goal+Vector2(-sin(ph),cos(ph))
			clip="prowl" if act=="sneak" or kind=="goblin" else "walk"
	# Watch and rounds are walked in arms; at work, meals and rest they stand by the wall.
	var armed:=act in ["guard","patrol","sneak","track"] and clip!="signal"
	return {"act":act,"goal":goal,"face":face,"clip":clip,"rate":rate,"armed":armed}

## Külarekvisiit: istumispakud, puuvirn ja hakkpakk, nahaaluse / saagihunniku, kivihunnik ja kondid.
static func props(site: Dictionary,parent: Node3D,places: Dictionary={}) -> void:
	var kind:=str(site.kind);var place:=layout(site) if places.is_empty() else places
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
	var radius:=.127 if kind=="goblin" else .42 if kind=="troll" else .28
	var seat_height:=.11 if kind=="goblin" else .32 if kind=="troll" else .22
	var length:=.87 if kind=="goblin" else 1.9 if kind=="troll" else 1.3
	for i in seats:
		var a:=i*TAU/seats+.3;var r:=float(place.seat)+(.105 if kind=="goblin" else .15)
		add_mesh(parent,log_mesh(radius,length),wood_mat,Vector3(fire.x+cos(a)*r,seat_height,fire.y+sin(a)*r),Vector3.ONE,PI*.5-a)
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
	if kind=="orc":
		# püha salu: noored puud kivide ringis; harjutusnukk (post, põikpuu, õlgedest keha)
		var grove: Vector2=place.grove;var leaf:=mat(Color("7fae55"),"plaster")
		if place.has("grove_saplings"):
			var trees=preload("res://scripts/painted_tree_models.gd")
			var species:String=place.grove_species
			for i in place.grove_saplings.size():
				var loc:Vector2=place.grove_saplings[i]
				var sapling:=MeshInstance3D.new();sapling.name="TendedSapling%d"%i
				sapling.mesh=trees.mesh_for(species,(i+int(site.id))%5,"mid")
				var m:float=([2.35,3.8,2.95,6.3,4.7,5.6][i%6])/float(trees.HEIGHTS[species])
				sapling.scale=Vector3.ONE*m;sapling.rotation.y=i*2.39
				sapling.position=Vector3(loc.x,0,loc.y);sapling.set_meta("ground_home",true)
				parent.add_child(sapling)
		else:
			for i in 5:
				var a:=i*TAU/5.0+.4;var at:=grove+Vector2(cos(a),sin(a))*1.2
				add_mesh(parent,log_mesh(.05,.9),dark,Vector3(at.x,.45,at.y),Vector3.ONE,0.0,false,true)
				var crown:=CylinderMesh.new();crown.top_radius=0.0;crown.bottom_radius=.38;crown.height=.9;crown.radial_segments=7
				add_mesh(parent,crown,leaf,Vector3(at.x,1.05,at.y),Vector3.ONE,0.0,false,true)
		for i in 9:
			var a:=i*TAU/9.0;add_mesh(parent,sphere(.16),stone,Vector3(grove.x+cos(a)*2.1,.08,grove.y+sin(a)*2.1),Vector3(1,.6,1))
		var d: Vector2=place.dummy;var straw:=mat(Color("c9b27a"),"plaster")
		add_mesh(parent,log_mesh(.09,2.0),wood_mat,Vector3(d.x,1.0,d.y),Vector3.ONE,0.0,false,true)
		add_mesh(parent,log_mesh(.06,1.2),wood_mat,Vector3(d.x,1.55,d.y),Vector3.ONE,0.0,true)
		add_mesh(parent,sphere(.34),straw,Vector3(d.x,1.2,d.y),Vector3(1,1.4,.8))
		add_mesh(parent,sphere(.2),straw,Vector3(d.x,1.85,d.y))
	if kind=="goblin":
		# püüniste vaiad laagri serval
		for i in 6:
			var a:=i*TAU/6.0+float(site.get("id",0))*.7
			var at:=Vector2(cos(a),sin(a))*float(place.patrol)*.85+fire*.3
			for j in 3:add_mesh(parent,log_mesh(.03,.6),dark,Vector3(at.x+(j-1)*.25,.25,at.y+.15*(j%2)),Vector3.ONE,0.0,false,true)
	var r: Vector2=place.rack
	if kind=="goblin":
		# saagihunnik: kotid ja kastid
		# Tied sacks at goblin scale leave the front edge clear for sorting.
		var canvas:=mat(Color("a58f6a"),"weave")
		for i in 5:
			var at:=Vector3(r.x+sin(i*2.46)*.59,.18,r.y+cos(i*2.46)*.38)
			add_mesh(parent,sphere(.21),canvas if i%2==0 else hide,at,Vector3(1.,.98,.85))
			add_mesh(parent,log_mesh(.064,.094),dark,at+Vector3.UP*.197,Vector3.ONE,0.,false,true)
			add_mesh(parent,sphere(.095),canvas,at+Vector3.UP*.26,Vector3(1.,.56,1.))
		for i in 2:add_mesh(parent,box(Vector3(.6,.45,.5)),wood_mat,Vector3(r.x+.9-i*1.6,.23,r.y-.6),Vector3.ONE,i*.6)
	elif kind=="troll":
		# kondihunnik
		for i in 9:add_mesh(parent,log_mesh(.07,.9),bone,Vector3(r.x+sin(i*2.7)*.7,.08+(i%3)*.06,r.y+cos(i*1.3)*.6),Vector3.ONE,i*.9,true)
		add_mesh(parent,sphere(.3),bone,Vector3(r.x,.25,r.y+.2),Vector3(1.1,.9,1.2))
	else:
		# The hides and the two work positions share the same local axes.
		var outward:=r.direction_to(fire)
		var right:=outward.orthogonal()
		var yaw:=atan2(outward.x,outward.y)
		for sign_:float in [-1.,1.]:
			var post:Vector2=r+right*sign_
			var pelt:Vector2=r+right*.45*sign_
			add_mesh(parent,log_mesh(.06,2.),wood_mat,Vector3(post.x,1.,post.y),Vector3.ONE,0.,false,true)
			add_mesh(parent,box(Vector3(.8,1.1,.04)),hide,Vector3(pelt.x,1.35,pelt.y),Vector3.ONE,yaw)
		add_mesh(parent,log_mesh(.05,2.3),wood_mat,Vector3(r.x,1.95,r.y),Vector3.ONE,yaw)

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
