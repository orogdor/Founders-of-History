extends Node3D

const CivicGames=preload("res://scripts/civic_games.gd")
const CivicArt=preload("res://scripts/civic_art.gd")
const Bunting=preload("res://scripts/culture_bunting.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const Motion=preload("res://scripts/human_motion.gd")
const TailorMotion=preload("res://scripts/tailor_motion.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Equipment=preload("res://scripts/human_equipment.gd")
const MarkerModels=preload("res://scripts/world_marker_models.gd")
const HUMAN=preload("res://assets/people/human_far.glb")
const GUARD=preload("res://assets/people/spearman_v262.glb")
const Humans=preload("res://scripts/human_factory.gd")
const HOMES:=[Vector2(-15,-15),Vector2(14,-16),Vector2(0,16),Vector2(-17,13),Vector2(17,12),Vector2(-9,18),Vector2(19,-3),Vector2(-21,0),Vector2(9,-17),Vector2(5,19)]
const ACTIONS:={"fair":"talk","performance":"bench","fetch_water":"water","learn":"school","family":"talk","chat":"talk","work":"build","carry":"carry","sit":"sit","rest":"sit","eat":"eat","play":"play","celebrate":"play","guard":"guard","idle":"sit","hungry":"hungry","waiting":"sit"}
## What a resident does at the workplace. Trades whose work needs a bench or a loom are shown by the
## workshop's own craftsman (workshop_motion.gd); here such people help with carrying and mending.
const TRADES:={"lumber":"chop","forester":"plant","quarry":"mine","mine":"mine","coppermine":"mine","tinmine":"mine","coal":"mine","claypit":"dig",
	"farm":"farm","vegetable_garden":"farm","flax_farm":"farm","berries":"gather","pasture":"herd","study":"study","market":"trade","merchant_house":"trade",
	"watchtower":"guard","barracks":"train","mason":"dress_stone",
	"hunter":"hunt","fisher":"fishing","trading_post":"trade","library":"study","scriptorium":"study","well":"water","smith":"forge","bronze_foundry":"forge",
	"armor_workshop":"forge","master_workshop":"forge","infirmary":"study","trade_yard":"trade","inn":"talk",
	"chapel":"talk","keep":"guard","powdermill":"mill","guildhall":"talk","university":"study","academy":"study","school":"study","public_school":"study","high_school":"study",
	"laboratory":"study","polytechnic":"study","observatory":"study","printer":"study","monastery":"study",
	"steelworks":"forge","engineworks":"build","electronics_factory":"study","autofactory":"build","powerplant":"study",
	"refinery":"study","airfield":"study","railstation":"trade","oilwell":"build","nitrate":"mine",
	"coffee_farm":"farm","cocoa_farm":"farm","silk_farm":"gather","rubber_farm":"gather","spice_garden":"farm",
	"perfumery":"study","chocolatier":"trade","dairy":"trade","silk_weaver":"trade","windmill":"mill","watermill":"mill"}
## Tool (or the recruit's weapon) in the hand at the workplace, put away for the way home.
static func show_tool(figure: Node3D,kind: String,action: String,working: bool,era: int) -> void:
	var armed:=action in ["train","guard"]
	if action in ["study","talk"]:working=false
	if working and (str(figure.get_meta("job_kind",""))!=kind or int(figure.get_meta("jobVisualAge",-1))!=era) and Humans.is_real(figure):
		if int(figure.get_meta("jobVisualAge",-1))!=era and figure.has_meta("held_weapon"):
			var previous:Variant=figure.get_meta("held_weapon")
			if is_instance_valid(previous):Humans.detach(previous)
			figure.remove_meta("held_weapon")
		figure.set_meta("jobVisualAge",era)
		figure.set_meta("bareHands",false)
		if armed:
			figure.set_meta("job_kind",kind)
			if not figure.has_meta("held_weapon"):preload("res://scripts/world_marker_models.gd").hold_weapon(figure,["spear_flint","spear_bronze","spear_iron","spear_iron","halberd","musket","rifle"][clampi(era,0,6)],1,{})
		else:
			var tool_kind:=kind
			if era>=3 and Humans.tool_name(kind,era).is_empty():
				if action=="farm":tool_kind="farm"
				elif action=="build":tool_kind="builder"
				else:figure.set_meta("bareHands",true)
			elif era<3 and action=="build":tool_kind="builder"
			if not figure.get_meta("bareHands",false):Humans.equip_job(figure,tool_kind,era)
			figure.set_meta("job_kind",kind)
	for held in ["job_tool","held_weapon"]:
		if figure.has_meta(held) and is_instance_valid(figure.get_meta(held)):
			(figure.get_meta(held) as Node3D).visible=working and not figure.get_meta("bareHands",false) and (held=="held_weapon")==armed
const Residents = preload("res://scripts/settlement_residents.gd")
const Diplomacy = preload("res://scripts/diplomacy_rules.gd")
var site: Dictionary = {}
var tile_site:Dictionary={}
var tile_offset:=Vector2.ZERO
var host: Node
var heights: Array=[]
var visual_heights:=PackedVector4Array()
var site_id: String=""
var site_tile:=Vector2i.ZERO
var team: int=-1
var actors: Array=[]
var spacing := preload("res://scripts/person_spacing.gd").new()
var cursor:=0
var actor_limit:=12
var resident_dialog:AcceptDialog
var selected_resident:=-1
var dialog_refresh:=-1.
var refresh_at:=-1.
var last_population:=-1
var pennants: Dictionary={}
var pennant_check_at:=-1.0

func setup(owner: Node,id: String,tile: Vector2i,tile_heights: Array,owner_team: int,nearby:=false,visual:=PackedVector4Array()) -> void:
	host=owner;site_id=id;site_tile=tile;heights=tile_heights;visual_heights=visual;team=owner_team
	var city_site:=id.begins_with("city:")
	# JSON may restore a city number as a float. Navigation, residents'
	# appearance seeds and paid workshop orders all use the same integer ID.
	if city_site:site_id="city:%d"%int(id.trim_prefix("city:"))
	if "game" in host and host.game is Dictionary:
		var places: Array = host.game.get("cities", []) if city_site else host.game.get("landmarks", [])
		for candidate in places:
			var candidate_id: String="city:%d"%int(candidate.id) if city_site else "landmark:"+str(candidate.id)
			if candidate_id!=site_id:continue
			var local:Variant=Residents.District.existing(candidate,tile) if city_site else candidate if Vector2i(candidate.c,candidate.r)==tile else null
			if local is Dictionary:
				site=candidate;tile_site=local
				tile_offset=Vector2(tile-Vector2i(candidate.c,candidate.r))*Residents.TILE
				Residents.prepare(site,float(host.game.get("time",0)),int(host.game.ages[team]) if team>=0 and team<host.game.get("ages",[]).size() else 0)
				break
	if site.is_empty():return
	actor_limit=2 if nearby else 12
	refresh_people()

static var arrival_frame:=-1
## People who still have to be dressed, also while the game is paused.
var more_to_come:=false
func refresh_people() -> void:
	more_to_come=false
	var people: Array=site.residentLife.people
	var present:Array[int]=[]
	var guests:Dictionary=site.residentLife.get("cultureGuestsV1",{})
	var returning:Dictionary=site.residentLife.get("cultureReturnV1",{})
	if not guests.is_empty() or not returning.is_empty():
		# The spectator limit is unchanged. Show real event participants
		# in the existing slots before spending the budget on background actors.
		var storyteller:Dictionary=site.residentLife.get("cultureStorytellerV1",{})
		var lead:Dictionary={}
		if not storyteller.is_empty():lead[storyteller.id]=storyteller
		for group:Dictionary in [lead,guests,returning]:
			for id: String in group:
				var k:=int(group[id].get("index",-1))
				if k>=0 and k<people.size() and k not in present and str(int(people[k].id))==id and Terrain.contains_local(Vector2(people[k].x,people[k].z)-tile_offset):
					present.append(k)
					if present.size()>=actor_limit:break
			if present.size()>=actor_limit:break
		present.sort()
	# Keep the existing actor budget. Reserve a stable mix of actual
	# children and free neighbours even when the first twelve have jobs.
	var today:=float(host.game.time)
	if people.size()>actor_limit and actor_limit>=8 and site.residentLife.has("commons"):
		for k in people.size():
			if present.size()>=actor_limit-2:break
			var p:Dictionary=people[k]
			var child:=Residents.Families.child(p,today)
			var limit:=2 if child else 8
			var seat:=Residents.Leisure.priority(p,site.residentLife.commons,today,child)
			if seat>=limit or k in present:continue
			if Terrain.contains_local(Vector2(p.x,p.z)-tile_offset):present.append(k)
	for k in people.size():
		if present.size()>=actor_limit:break
		if k in present:continue
		var point:=Vector2(people[k].x,people[k].z)-tile_offset
		if Terrain.contains_local(point):present.append(k)
		if present.size()>=actor_limit:break
	var wanted:=present.size()
	last_population=people.size();refresh_at=float(host.game.time)+1.
	while actors.size()>wanted:
		var removed: Dictionary=actors.pop_back()
		removed.root.queue_free()
	var now:=float(host.game.time)
	var era:=int(host.game.ages[team]) if team>=0 and team<host.game.get("ages",[]).size() else 0
	var beside:bool=host.get("aside")!=null and host.aside.live()
	for i in wanted:
		var index:=present[i]
		var person: Dictionary=people[index]
		var young:=Residents.Families.child(person,now)
		var job:="" if young else str(person.get("jobKind",""))
		var means:="" if young and era<3 else str(person.get("means",""))
		if i<actors.size() and actors[i].resident==int(person.id) and actors[i].young==young:
			actors[i].index=index
			var figure: Node3D=actors[i].figure
			if int(figure.get_meta("human_era",-1))!=era or str(figure.get_meta("human_job",""))!=job or figure.get_meta("means","")!=means:
				figure.set_meta("means",means)
				Humans.dress(figure,era,job)
			continue
		# Dressing one figure takes as long as the rest of a frame. The others come in the
		# frames after it.
		if beside:
			if arrival_frame==Engine.get_process_frames():more_to_come=true;return
			arrival_frame=Engine.get_process_frames()
		var key:="%s:%d"%[site_id,int(person.id)]
		var root:=Node3D.new()
		var figure:=Humans.resident(Humans.pick_body(key,"",young),era,job,Humans.stable_hash(key),site)
		if means in ["Poor","Prosperous","Landed elite"]:
			figure.set_meta("means",means)
			Humans.dress(figure,era,job)
		figure.scale=Vector3.ONE*1.66*Humans.size_factor(figure)
		root.add_child(figure);add_child(root)
		var p:=Vector2(person.x,person.z)-tile_offset
		root.position=Vector3(p.x,Terrain.visual_rendered_height(heights,visual_heights,p.x,p.y),p.y)
		var motion:=Motion.new();motion.phase=fposmod(float(person.id)*2.39996,5.6)
		# A paused map can open without another simulation tick. Initialise the
		# rig at the saved time so newcomers never appear in their rest pose.
		motion.apply(figure,now,false,"")
		var actor:={"index":index,"slot":i,"root":root,"figure":figure,"young":young,"resident":int(person.id),"basket":null,"motion":motion,"position":p,"path":[],"pathKey":"","activity":"home"}
		if i==actors.size():actors.append(actor)
		else:
			actors[i].root.queue_free()
			actors[i]=actor

## Seltskond: jutustajad pööravad näo lähima vestluskaaslase poole, istujad ja sööjad lähedal
## istuvate keskpunkti poole (nagu lõkke ümber) ja vaatavad vaheldumisi seltskonna liikmeid.
## Eelmise kaadri asukohtade järgi; ainult välimus.
const TALKERS:=["chat","family","fair"]
const GATHERED:=["eat","rest","sit","idle","learn","hungry","waiting","celebrate"]
const SOCIAL_RADIUS:=4.0
## Nobody sits down in the middle of a street. The simulation keeps its goal at
## a door; the visible figure settles on the nearest open ground beside the way.
const SEATED:=["eat","rest","sit","hungry"]
var seats:Dictionary={}
var seats_cover:=0
func on_street(cover:Node,p:Vector2,margin:float)->bool:
	return cover.on_road(p,margin) or cover.on_local_trail(p,margin)

func beside_street(goal:Vector2,slot:int,nav:Variant=null)->Vector2:
	var cover:Node=get_parent().get("ground_cover")
	if not is_instance_valid(cover) or not cover.has_method("on_local_trail"):return goal
	if seats_cover!=cover.get_instance_id():
		seats_cover=cover.get_instance_id();seats.clear()
		cover.clearance_changed.connect(func(_where):seats.clear())
	var key:=[goal,slot%6,nav.revision if nav!=null else 0]
	if seats.has(key):return seats[key]
	# Judge the walkable cell that a figure really reaches, not the raw goal.
	var reach:=func(p:Vector2)->Vector2:
		if nav==null:return p
		var cell:Variant=nav.nearest({"x":p.x,"z":p.y})
		return Vector2(cell.x,cell.z) if cell!=null else Vector2.INF
	var found:=goal
	var actual:Vector2=reach.call(goal)
	if actual==Vector2.INF or on_street(cover,actual,.5):
		# Open ground first; a yard edge will do when the houses stand close.
		for strict:bool in [true,false]:
			for step in 70:
				var p:=goal+Vector2.from_angle((slot%6)*1.05+step*2.39996)*(1.4+step*.12)
				if not Terrain.contains_local(p):continue
				var cell:Vector2=reach.call(p)
				if cell==Vector2.INF or cell.distance_squared_to(p)>2.0 or on_street(cover,cell,.35):continue
				if strict and cover.blocked(cell,.45):continue
				found=cell;break
			if found!=goal:break
	seats[key]=found
	return found

func social_facing() -> Dictionary:
	var now:=float(host.game.time) if host!=null and "game" in host and host.game is Dictionary else 0.0
	var found: Array=[]
	for actor in actors:
		var act:=str(actor.get("activity",""))
		if not (act in TALKERS or act in GATHERED) or not actor.root.visible:continue
		found.append([int(actor.slot),Vector2(actor.root.position.x,actor.root.position.z),act in TALKERS])
	var out: Dictionary={}
	for a in found:
		var nearest:=SOCIAL_RADIUS*SOCIAL_RADIUS;var partner: Variant=null
		var sum:=Vector2.ZERO;var members: Array=[]
		for b in found:
			if a[0]==b[0]:continue
			var d: float=(a[1] as Vector2).distance_squared_to(b[1])
			if d>SOCIAL_RADIUS*SOCIAL_RADIUS:continue
			sum+=b[1];members.append(b[1])
			if b[2] and d<nearest:nearest=d;partner=b[1]
		if a[2] and partner!=null:out[a[0]]={"face":partner,"look":partner}
		elif not members.is_empty():
			# vaatab paar sekundit üht, siis teist seltskonna liiget (igaühel oma rütm)
			var pick:=int(floor(now/(3.0+float(a[0]%3))+float(a[0])*0.7))%members.size()
			out[a[0]]={"face":sum/members.size(),"look":members[pick]}
	return out

## Ajastu vahetus jõuab ka elanike riietesse (set_era muudab midagi ainult siis, kui ajastu muutus).
func sync_era() -> void:
	if team<0 or not ("game" in host) or not host.game is Dictionary or not host.game.has("ages") or team>=host.game.ages.size():return
	var era:=int(host.game.ages[team])
	for actor in actors:
		if Humans.is_real(actor.figure):Humans.set_era(actor.figure,era)

static func time_period(time: float) -> String:
	var hour:=fposmod(8.0+time/60.0,24.0)
	return "night" if hour>=21 or hour<6 else "morning" if hour<9 else "day" if hour<17 else "evening"

static func activity(id: String,index: int,time: float,threat:=false) -> String:
	if threat:return "panic"
	var period:=time_period(time)
	if index==0:return "guard" if period=="night" else "patrol"
	if period=="night":return "guard" if index==1 else "sleep"
	if index==3:return "eat" if period=="evening" else "rest" if floori((time+index*13)/17.0)%4==0 else "play"
	var hash:=floori(Discoveries.text_hash(id)*4294967296.0)
	var slot:=floori((time+index*8+hash%19)/34.0)
	if period=="evening":
		if index in [1,2]:return "chat"
		return ["sit","eat","chat","rest","visit"][(slot+index)%5]
	if period=="morning":
		if index in [1,2]:return "visit"
		return ["carry","stroll","eat","rest"][(slot+index)%4]
	if index in [1,2] and slot%3!=1:return "chat"
	return ["stroll","rest","carry","visit","work","eat","sit","chat"][(slot+index+hash%7)%8]

static func destination(id: String,index: int,action: String,time: float) -> Vector2:
	var seed:=floori(Discoveries.text_hash(id)*4294967296.0);var home: Vector2=HOMES[index%HOMES.size()]
	var phase: float=(time+index*7)/11.0
	match action:
		"sleep","home":return home
		"chat":return Vector2(26+(-0.9 if index%2 else 0.9),-5+(-0.8 if index%2 else 0.8))
		"sit","rest":return Vector2(-7+(index%3)*7,25)
		"eat":return Vector2(3+(index%4-1.5)*2.2,25)
		"carry":return Vector2(-31 if index%2 else 31,10+(index%3)*5)
		"work":return Vector2(-29+(index%3)*3,-11)
		"visit":return Vector2(-22 if index%2 else 22,-6+(index%4)*4)
		"play":return Vector2(-20+9*sin(phase),31+5*cos(phase*0.75))
		"patrol","guard":return Vector2(32*cos(phase*0.25),27*sin(phase*0.25))
		"panic":return Vector2(clampf(home.x*1.8,-49,49),clampf(home.y*1.8,-46,46))
		"celebrate":return Vector2((index-3)*2.7,24)
	return Vector2(28*cos(seed%11+phase*0.35),24*sin(seed%11+phase*0.35))

func inspect_at(camera:Camera3D,screen:Vector2)->bool:
	var best:=INF
	var picked:Dictionary={}
	for actor:Dictionary in actors:
		var figure:Node3D=actor.get("workFigure") if is_instance_valid(actor.get("workFigure")) else actor.root
		if not figure.is_visible_in_tree():continue
		var feet:=figure.global_position
		if camera.is_position_behind(feet):continue
		var top:=camera.unproject_position(feet+Vector3.UP*(1.15 if actor.young else 1.7))
		var bottom:=camera.unproject_position(feet)
		var delta:=screen.distance_to(Geometry2D.get_closest_point_to_segment(screen,top,bottom))
		if delta>clampf(top.distance_to(bottom)*.32,3.,10.):continue
		var score:=delta+camera.global_position.distance_to(feet)*.001
		if score<best:best=score;picked=actor
	if picked.is_empty():return false
	selected_resident=int(picked.resident)
	if not is_instance_valid(resident_dialog):
		resident_dialog=AcceptDialog.new()
		resident_dialog.get_ok_button().text="Close"
		host.style_game_dialog(resident_dialog)
		add_child(resident_dialog)
	update_resident_dialog()
	resident_dialog.popup_centered()
	return true


## The shared simulation moves a traveller every couple of seconds. On screen the way
## between two such points is walked evenly.
static func on_the_way(actor:Dictionary,reached:Vector2,time:float)->Vector2:
	var last:Vector2=actor.get("wayTo",reached)
	if not actor.has("wayTo") or time<float(actor.wayAt) or last.distance_squared_to(reached)>400.0:
		actor.wayFrom=reached;actor.wayTo=reached;actor.wayAt=time;actor.wayTakes=1.0
		return reached
	var shown:Vector2=(actor.wayFrom as Vector2).lerp(last,clampf((time-float(actor.wayAt))/float(actor.wayTakes),0.0,1.0))
	if last!=reached:
		actor.wayFrom=shown;actor.wayTo=reached
		actor.wayTakes=clampf((time-float(actor.wayAt))*1.08,.1,3.5);actor.wayAt=time
	return shown

func update_resident_dialog()->void:
	var life:Dictionary=site.residentLife
	var found:int=life.people.find_custom(func(person):return int(person.id)==selected_resident)
	if found<0:resident_dialog.hide();return
	var person:Dictionary=life.people[found]
	var home:=Residents.home_for(person,life)
	var job:=Residents.job_for(person,life)
	var kind:=str(person.get("jobKind",""))
	var occupations:={"builder":"Builder","gather_wood":"Wood gatherer","gather_berries":"Berry gatherer","gather_stone":"Stone gatherer","gather_clay":"Clay digger","child":"Child"}
	var work:=str(occupations.get(kind,Residents.Economy.DATA.data.buildings.get(kind,{}).get("name","No workplace")))
	var activities:={"sleep":"Sleeping","home":"At home","family":"At home with the family","walk":"On the way","work":"At work","eat":"Eating","fetch_water":"Fetching water","learn":"Learning","play":"Playing","chat":"Spending free time","hungry":"Waiting for food","waiting":"Waiting for a way through","panic":"Looking for shelter","idle":"Resting"}
	for action:String in Residents.Leisure.LABELS:activities[action]=tr(Residents.Leisure.LABELS[action])
	activities["fair"]=tr("Visiting the market fair")
	activities["performance"]=tr("Watching the play")
	var lines:=PackedStringArray([activities.get(person.activity,"At home"),"Home (%d, %d) m"%[roundi(home.x),roundi(home.y)],work])
	if person.has("means"):
		var rank:=Residents.Economy.Society.label(person.means,int(life.get("publicAge",0)))
		lines.append("%s · %s"%[tr(person.get("profession","Resident")),rank])
		var wallet:Dictionary=site.get("familyAccounts",{}).get(str(int(person.familyId)),{})
		if wallet.has("lastExtra"):
			var good:=preload("res://scripts/research_catalog.gd").good(wallet.lastExtra.good)
			lines.append(tr("Last family purchase · %s · %.2f gold")%[good,wallet.lastExtra.cost])
	if job.size()>=2:
		var metres:=home.distance_to(Vector2(job[0],job[1]))
		lines.append("From home to work as the crow flies %d m%s"%[roundi(metres)," · long way to work" if metres>=65. else ""])
	resident_dialog.title=Residents.Families.family_text(person,life.people,float(host.game.time)) if person.has("familyId") else "Resident %d"%(selected_resident+1)
	resident_dialog.dialog_text="\n".join(lines)
	dialog_refresh=float(host.game.time)+1.

func update_event_markers(time: float) -> void:
	# Two small mesh instances at most, on the tile with the real local doors.
	# There is no timer, placement obstruction or culture effect in the view.
	var detail:=get_parent()
	if not site_id.begins_with("city:") or actor_limit<3 or not detail.has_method("display_height"):return
	if time>=pennant_check_at-0.7 and time<pennant_check_at:return
	pennant_check_at=time+.6
	var events:=Residents.Attendance.venues(site,site.get("cultureV1",{}),time)
	for key: String in ["fair","performance"]:
		var event: Dictionary=events.get(key,{})
		var at:=Residents.Attendance.pos(event.door)-tile_offset if not event.is_empty() else Vector2.INF
		var normal:=Residents.Attendance.pos(event.front) if not event.is_empty() else Vector2.ZERO
		var stamp: Array=[at,normal]
		var current: Dictionary=pennants.get(key,{})
		# Rebuild only when a different venue is active, not on every tick.
		if current.get("stamp",[])==stamp:continue
		if is_instance_valid(current.get("node")):current.node.queue_free()
		pennants.erase(key)
		if event.is_empty() or not Terrain.contains_local(at):continue
		var node:=Bunting.draw(at,normal,key,detail.display_height,Terrain.contains_local)
		pennants[key]={"stamp":stamp,"node":node}
		if node!=null:
			node.name="MarketFairBunting" if key=="fair" else "TheaterPerformanceBunting"
			add_child(node)

func _process(delta: float) -> void:
	if is_instance_valid(resident_dialog) and resident_dialog.visible and float(host.game.time)>=dialog_refresh:update_resident_dialog()
	if more_to_come and host!=null and host.detail_mode and is_visible_in_tree():refresh_people()
	if not is_visible_in_tree() or host==null or site.is_empty() or host.paused or host.simulation_paused or host.menu_open or not host.detail_mode:return
	if float(host.game.time)>=refresh_at or site.residentLife.people.size()!=last_population:
		refresh_people()
	sync_era()
	var time:=float(host.game.time);var threat:=false
	update_event_markers(time)
	for army in host.game.get("armies",[]):
		if int(army.team)!=0 and int(army.team)!=team and int(army.c)==site_tile.x and int(army.r)==site_tile.y and float(army.get("hp",1))!=0:threat=true;break
	var nav: Variant=null
	if team==0 and host.city_created and host.player==site_tile and not host.settler_mode:nav=host.city_nav
	elif site_id.begins_with("city:"):
		var runtime: Dictionary=host.city_runtimes.get(site_id.trim_prefix("city:")+(":%d:%d"%[site_tile.x,site_tile.y] if tile_offset!=Vector2.ZERO else ""),{})
		nav=runtime.get("nav")
	var local_trails:Node=get_parent().get_node_or_null("DetailTrails")
	if local_trails!=null and local_trails.center==site_tile:
		var local_nav:Variant=local_trails.find_nav()
		if local_nav!=null:nav=local_nav
	var tracks := []
	if not site.is_empty() and not Diplomacy.peace(host.game):
		tracks = Residents.local_tracks(host.game,site,time-delta-0.25,time)
	var neighbors = get_parent().get("people_spacing")
	spacing.cells.clear()
	var social:=social_facing()
	for actor in actors:
		actor.erase("workFigure")
		var i:=int(actor.index)
		var person: Dictionary = {}
		var act: String
		var goal: Vector2
		var stage: Variant=null
		var plan:Dictionary={}
		if not site.is_empty():
			if i>=site.residentLife.people.size():
				actor.root.visible=false
				continue
			person=site.residentLife.people[i]
			plan=Residents.routine(person,site.residentLife,time)
			act="panic" if threat else str(plan.activity)
			if plan.has("civicCenter") and not threat:stage=Vector2(plan.face)-tile_offset
			elif act=="performance":stage=Vector2(plan.face)-tile_offset
			elif act=="work" and plan.has("venueCenter"):
				var spectators:Variant=Residents.Attendance.audience_focus(person,site.residentLife,time)
				if spectators!=null:stage=Vector2(spectators)-tile_offset
			goal=(Residents.home_for(person,site.residentLife) if threat else Vector2(plan.goal))-tile_offset
			# The physical farmhand, hunter or craftsperson is this resident
			# while on duty. Keep a single visible body and a single location.
			var worker_key:=str(person.get("workerKey",""))
			var tile:Array=person.get("workTile",[])
			var model:Node3D=null;var worker:Dictionary={}
			if act=="work" and person.has("builderIndex"):
				var builder_index:=int(person.builderIndex)
				var builders:Array=site.get("builderAgents",[])
				if builder_index<builders.size():
					var agent:Dictionary=builders[builder_index]
					if Vector2i(int(agent.get("c",site.c)),int(agent.get("r",site.r)))==site_tile:
						for j in get_parent().builder_people.size():
							var figure:Node3D=get_parent().builder_people[j]
							if figure.visible and Vector2(figure.position.x,figure.position.z).distance_to(Vector2(agent.x,agent.z))<2.:
								model=figure;worker=agent;break
			elif act=="work" and not worker_key.is_empty() and tile.size()==2 and Vector2i(tile[0],tile[1])==site_tile:
				model=get_parent().worker_models.get(worker_key)
				worker=tile_site.get("world",{}).get("workers",{}).get(worker_key,{})
			if is_instance_valid(model) and model.is_visible_in_tree() and not worker.is_empty():
				if actor.has("townProp") or actor.has("beaters"):CivicArt.show_action(actor,"",0,null)
				if actor.has("gameCounter"):CivicGames.interact(actor,"",0,null,null,time)
				actor.workFigure=model
				var at:=Vector2(worker.x,worker.z)
				Residents.travel(host.game,site,person,at+tile_offset,time,tracks,"work")
				person.detailAt=time;person.erase("route")
				actor.position=at;actor.pathKey="";actor.root.hide()
				continue
			actor.position=Vector2(person.x,person.z)-tile_offset
			if not Terrain.contains_local(goal):
				if actor.has("townProp") or actor.has("beaters"):CivicArt.show_action(actor,"",0,null)
				if actor.has("gameCounter"):CivicGames.interact(actor,"",0,null,null,time)
				# The shared simulation follows the route across district boundaries.
				# Local navigation must never clamp that trip to this tile's edge.
				var here:=on_the_way(actor,actor.position,time);var shown:Node3D=actor.root
				shown.visible=Terrain.contains_local(here)
				if shown.visible:
					var motion:HumanMotion=actor.motion
					var walked:=motion.distance_at(here)
					var ahead:Vector2=actor.wayTo-actor.wayFrom
					if ahead.length_squared()>.01:actor.figure.rotation.y=atan2(ahead.x,ahead.y)
					shown.position=Vector3(here.x,Terrain.visual_rendered_height(heights,visual_heights,here.x,here.y),here.y)
					motion.apply(actor.figure,time,person.activity=="walk","",1.,walked)
				actor.pathKey=""
				continue
		else:
			act=activity(site_id,i,time,threat)
			goal=destination(site_id,i,act,time)
		if act in SEATED and stage==null:goal=beside_street(goal,int(actor.slot),nav)
		var p: Vector2=actor.position;var key:=str(roundi(goal.x*2))+":"+str(roundi(goal.y*2))
		if nav!=null:
			if actor.get("navVersion",-1)!=nav.revision:
				actor.navVersion=nav.revision
				actor.pathKey=""
				actor.path=[]
			key+=":"+str(nav.revision)
		if actor.pathKey!=key and (nav==null or cursor==int(actor.slot)):
			actor.pathKey=key;var target:=goal
			if nav!=null:
				var nearest: Variant=nav.nearest({"x":goal.x,"z":goal.y})
				if nearest!=null:target=Vector2(nearest.x,nearest.z)
				var path: Variant=nav.route({"x":p.x,"z":p.y},{"x":target.x,"z":target.y})
				actor.path=path if path!=null else []
			else:actor.path=[{"x":target.x,"z":target.y}]
			actor.goal=target
		var path: Array=actor.path
		while path.size()>1 and p.distance_to(Vector2(path[0].x,path[0].z))<0.35:path.pop_front()
		var target: Vector2=Vector2(path[0].x,path[0].z) if not path.is_empty() else p
		var distance:=p.distance_to(target);var speed:=5.5 if act=="panic" else 3.0 if act=="play" else 1.8 if act=="patrol" else 2.1
		var dt:=delta if person.is_empty() else maxf(0.0,time-float(person.at))
		if distance>0.05:p=p.move_toward(target,minf(0.2,dt)*speed)
		if (act in ["fair","performance"] or plan.has("civicCenter")) and path.is_empty() and p.distance_squared_to(goal)>2.25:
			act="waiting";stage=null
		if not person.is_empty():
			var walking:=act!="waiting" and p.distance_squared_to(actor.get("goal",goal))>1.0 and act!="panic"
			Residents.travel(host.game,site,person,p+tile_offset,time,tracks,"walk" if walking else act)
			person.detailAt=time
			person.erase("route")
			p=Vector2(person.x,person.z)-tile_offset
			if person.activity=="panic":act="panic"
		actor.position=p;actor.activity=act
		var remaining:=p.distance_to(actor.get("goal",goal));var moving:=remaining>0.35 and not path.is_empty()
		var on_place:bool=plan.has("venueCenter") and not moving and p.distance_squared_to(goal)<1.0 and act==plan.activity
		var visiting:bool=plan.has("civicCenter") and not moving and actor.pathKey==key and not path.is_empty() and p.distance_squared_to(goal)<1.17 and act==plan.activity
		var root: Node3D=actor.root
		# Suund antakse inimesele endale (mitte juursõlmele), et HumanMotion saaks pööret sujuvalt teha.
		if distance>0.1:actor.figure.rotation.y=atan2(target.x-p.x,target.y-p.y)
		root.visible=not (act=="sleep" and remaining<0.8)
		if root.visible:
			var offset: Vector2=actor.get("standingOffset",Vector2.ZERO)
			var shown := spacing.claim(p,str(i),p+offset,nav,neighbors)
			if on_place or visiting:shown=goal
			actor.standingOffset=shown-p
			var y: float=get_parent().step_support(shown.x,shown.y,root.position.y)
			if on_place:
				var center:Vector2=plan.venueCenter-tile_offset
				var floor_y:float=plan.baseY if plan.has("baseY") else get_parent().step_support(center.x,center.y,root.position.y)
				y=floor_y+float(plan.rise)
			root.position=Vector3(shown.x,y,shown.y)
			root.visible=Terrain.contains_local(shown) and y>0.05
		if actor.basket!=null:actor.basket.visible=act=="carry"
		var motion: HumanMotion=actor.motion
		var metres:=motion.distance_at(p)
		motion.look_point=null
		if not moving and social.has(int(actor.slot)) and root.visible:
			var spot: Dictionary=social[int(actor.slot)]
			var toward: Vector2=spot.face-Vector2(root.position.x,root.position.z)
			if toward.length_squared()>0.04:actor.figure.rotation.y=atan2(toward.x,toward.y)
			# pilk: vestluskaaslane või vaheldumisi keegi seltskonnast (istujatel pea madalamal)
			var eye: Vector2=spot.look
			motion.look_point=to_global(Vector3(eye.x,root.position.y+(0.85 if act in GATHERED else 1.55),eye.y))
		if not moving and stage!=null and root.visible and remaining<=1.5 and (not plan.has("civicCenter") or visiting):
			var toward:Vector2=stage-Vector2(root.position.x,root.position.z)
			if toward.length_squared()>.04:actor.figure.rotation.y=atan2(toward.x,toward.y)
			if act in ["square_chat","performance","work"]:motion.look_point=to_global(Vector3(stage.x,root.position.y+1.65,stage.y))
		var action:=str(ACTIONS.get(act,""))
		if act=="work":
			action=str(TRADES.get(person.get("jobKind",""),"build"))
		if plan.has("venueCenter"):
			if not on_place:action=""
			elif act=="work":action="talk"
			elif plan.get("groundSeated",false):action="sit"
		if visiting:action={"square_chat":"talk","loading":"shopping","drink":"talk","eat":"talk","parade":"watch_scan"}.get(act,act)
		if visiting and CivicArt.STUDY_PROPS.has(act):action="shopping" if act=="rail_parcel" else "study"
		if moving:action="play" if plan.get("chasing",false) and act=="play" else ""
		var sewing:=false
		var workpiece: Dictionary={}
		if act=="work" and person.get("jobKind","")=="tailor" and site_id.begins_with("city:"):
			var runtime: Dictionary=host.city_runtimes.get(site_id.trim_prefix("city:"),{})
			var producer: Dictionary=runtime.get("workingTailor",{})
			workpiece=runtime.get("tailorWorkpiece",{})
			var building:=TailorMotion.active_building(producer,person,tile_site.economy.buildings,site_tile,act,moving,remaining,root.visible)
			sewing=not building.is_empty()
			action="sew" if sewing else ""
			if sewing:
				var work_direction:=Vector2(building.x-root.position.x,building.z-root.position.z)
				if work_direction.length_squared()>.04:actor.figure.rotation.y=atan2(work_direction.x,work_direction.y)
		var support:=Callable() if action in CivicArt.Gestures.SEATED else Callable(get_parent(),"step_support")
		var tooled:bool=act=="work" and not moving and not sewing and not plan.has("venueCenter") and not action.is_empty()
		if tooled or actor.figure.has_meta("job_kind"):show_tool(actor.figure,str(person.get("jobKind","")),action,tooled,int(actor.figure.get_meta("human_era",0)))
		motion.apply(actor.figure,time,moving,"panic" if act=="panic" else action,1.0,metres,support)
		if visiting or actor.has("townProp") or actor.has("gameCounter") or actor.has("beaters"):
			var age:=int(site.residentLife.get("publicAge",0))
			var use:=action if visiting else ""
			if visiting:actor.planCenter=plan.civicCenter-tile_offset
			CivicArt.show_action(actor,act if visiting and (act in ["drink","eat","loading"] or CivicArt.STUDY_PROPS.has(act)) else use,age,stage,time)
			var commons:Node3D=get_parent().commons
			CivicGames.interact(actor,use,age,stage,commons,time)
			if visiting and commons!=null:commons.sounds.follow(commons,actor,use,age,time)
		TailorMotion.show(actor.figure,sewing,time,workpiece)
	cursor=(cursor+1)%maxi(1,actors.size())
