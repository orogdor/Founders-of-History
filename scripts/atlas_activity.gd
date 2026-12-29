extends RefCounted
## Only the campaign can start a fire or send a caravan. These are small
## meshes for already visible actors and effects on the strategic map.
const Art=preload("res://scripts/resource_art.gd")
const Sight=preload("res://scripts/campaign_state.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const TYPES:=["canvas_camp","camp_light","road_dust","ship_wake","refugee_pack","road_loss"]
var signs:=[]
var plumes:=[]
var last_vision:=-1

static func mesh(kind:String)->Mesh:
	var k:=Art.Kit.new()
	match kind:
		"canvas_camp":
			for s:float in [-1.,1.]:
				var cloth:=Color("d4ae75") if s<0. else Color("f6dcaa")
				k.quad(Vector3(0,1.3,-1),Vector3(s,0,-1),Vector3(s,0,1),Vector3(0,1.3,1),cloth,Art.CLOTH)
				k.tri(Vector3(0,1.3,1),Vector3(s,0,1),Vector3(.34*s,0,1),cloth,Art.CLOTH)
			k.tri(Vector3(0,1.3,-1),Vector3(1,0,-1),Vector3(-1,0,-1),Color("aa774c"),Art.CLOTH)
			k.pole(Vector3(0,1.3,-1.25),Vector3(0,1.3,1.25),.06,.06,Color("68482d"))
		"camp_light":
			for i in 4:
				var p:=Vector3(cos(i*1.57),0,sin(i*1.57))*.26
				k.pole(p,Vector3(.1,.8+i*.18,.1),.26,.012,Color("f45114") if i%2 else Color("ffbe37"))
		"road_dust":
			k.blob(Vector3.ZERO,Vector3(.33,.19,.25),Color("c9ac76"),Art.CLOTH,0,3,6,0,0.)
		"ship_wake":
			for s:float in [-1.,1.]:
				k.leaf(Vector3(.38*s,0,.5),Vector3(s*1.3,0,-1.7),Vector3(.93*s,0,-1.44),Color("dcf3ef"),0.)
		"refugee_pack":
			k.pole(Vector3(0,0,0),Vector3(0,.84,0),.18,.29,Color("813e2f"))
			k.blob(Vector3(0,1.04,0),Vector3(.24,.25,.24),Color("e2be94"),Art.CLOTH,0,3,7,0,0.)
			k.blob(Vector3(0,.58,-.32),Vector3(.33,.3,.28),Color("b98850"),Art.CLOTH,0,3,6,0,0.)
		"road_loss":
			k.box(Vector3(0,.26,0),Vector3(.92,.56,.63),Color("764622"))
			for s:float in [-1.,1.]:k.pole(Vector3(-.47*s,.1,0),Vector3(s*.47,1.5,0),.075,.07,Color("d8b27d"))
	return k.finish(Art.material(false,true))

static func seen(state:Dictionary,record:Dictionary,reveal:bool)->bool:
	return record.has("c") and record.has("r") and (reveal or int(record.get("team",-1))==0 or Sight.visible_now(state,0,record))

func mark(view:Node,record:Dictionary,kind:String,offset:Vector2,scale:float,smoking:=false)->void:
	if signs.size()>=52 or not record.has("c") or not record.has("r"):return
	var at:=Grid.center(int(record.c),int(record.r))+offset
	var pos:Vector3=view.spot(at,.038)
	if pos.distance_squared_to(view.host.camera_target)>pow(view.host.zoom*1.25+3.,2):return
	if not seen(view.host.game,record,view.host.reveal_all):return
	if smoking and plumes.size()<28:plumes.append(at)
	if not kind.is_empty():signs.append([kind,pos,scale])

func sample(view:Node)->void:
	signs.clear()
	plumes.clear()
	var g:Dictionary=view.host.game
	last_vision=int(g.get("visionRevision",0))
	if view.host.zoom>60.:return
	var soldiers:={}
	for soldier:Dictionary in g.get("units",[]):
		if float(soldier.get("hp",0))<=0. or preload("res://scripts/army_experience.gd").is_garrisoned(soldier):continue
		soldiers[Vector2i(soldier.team,soldier.get("armyId",0))]=true
	for unit:Dictionary in g.get("armies",[]):
		if unit.get("embarked")!=null or not unit.get("path",[]).is_empty() or unit.get("hiddenInBandV274",false):continue
		if not soldiers.has(Vector2i(unit.team,unit.get("id",0))):continue
		mark(view,unit,"canvas_camp",Vector2(-10,6),.14)
		mark(view,unit,"camp_light",Vector2(-5,11),.095,true)
	for town:Dictionary in g.get("cities",[]):
		if town.get("besieged",false):mark(view,town,"camp_light",Vector2(7,-9),.21,true)
		var pulse:Dictionary=town.get("townDays",{})
		if pulse.get("kind","")=="ore" and int(pulse.get("age",0))>=1:mark(view,town,"",Vector2(-6,-6),0.,true)
		var loss:Dictionary=town.get("lastAmbush",{})
		if float(g.time)-float(loss.get("time",-1000.))<155.:mark(view,loss,"road_loss",Vector2(4,4),.15)
		var fire:Dictionary=town.get("brushFire",{})
		if float(g.time)<float(fire.get("until",0)):
			for x in [-12,-9,-6]:mark(view,fire,"camp_light",Vector2(x,-7),.24,true)
		for site:Dictionary in town.get("districts",{}).values():
			if float(site.get("raidedUntil",0.))>float(g.time):mark(view,site,"camp_light",Vector2(-6,4),.17,true)

func draw(view:Node,lists:Dictionary,now:float,scale:float)->void:
	if view.host.zoom>60.:return
	for entry:Array in signs:
		var s:=Vector3.ONE*float(entry[2])*scale
		if entry[0]=="camp_light":s.y*=1.+sin(now*6.+entry[1].x)*.26
		if not lists.has(entry[0]):lists[entry[0]]=[]
		lists[entry[0]].append(Transform3D(Basis.from_scale(s),entry[1]))
	if view.host.zoom>34.:return
	# Follow the exact marker pose (including curving sea channels). No
	# second route calculation, no trails on hidden or stationary markers.
	var left:=34
	for icon:Node3D in view.host.merchant_markers.values():
		if left<=0:break
		if not is_instance_valid(icon) or not icon.is_visible_in_tree() or not icon.get_meta("travelling",false):continue
		var p:Vector3=icon.position
		if p.distance_squared_to(view.host.camera_target)>pow(view.host.zoom+3.,2):continue
		var mode:=str(icon.get_meta("mode",""))
		if mode not in ["sea","road"]:continue
		left-=1
		var sea:=mode=="sea"
		var kind:="ship_wake" if sea else "road_dust"
		if not lists.has(kind):lists[kind]=[]
		var offset:=fposmod(now*1.35+p.x,.9)
		var basis:=icon.transform.basis.orthonormalized()
		var pos:=p+basis*Vector3(0.,.024 if sea else .06+offset*.08,-.32-offset*.26)
		lists[kind].append(Transform3D(basis.scaled(Vector3.ONE*scale*(.29 if sea else .19*(1.-offset))),pos))
		if icon.get_meta("refugees",false) and not sea:
			if not lists.has("refugee_pack"):lists.refugee_pack=[]
			lists.refugee_pack.append(Transform3D(basis.scaled(Vector3.ONE*.2),p+basis*Vector3(-.22,.025+.018*sin(now*6.),-.32)))
