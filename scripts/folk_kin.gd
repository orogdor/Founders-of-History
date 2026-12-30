extends RefCounted
## The families of the camps: wives, old ones and children of the orcs and goblins, the cub of a troll.
##
## They are there to be seen: no strength, no stores, no raids, nothing in a save. Who lives here follows from the camp
## alone (its people, age and number), what they do from the hour of the day. When the alarm sounds they run indoors.
const Folk=preload("res://scripts/folk.gd")
const Catalog=preload("res://scripts/mythic_catalog.gd")
const Village=preload("res://scripts/mythic_village_life.gd")
const Manners=preload("res://scripts/folk_manners.gd")
const VillagerMotion=preload("res://scripts/mythic_villager_motion.gd")
const WorkPose=preload("res://scripts/mythic_work_pose.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
## Farther away nobody could tell them from the grass.
const FAR:=165.
const CHILD:={"orc":.56,"goblin":.64,"troll":.44}
const HEAD:={"orc":1.30,"goblin":1.16,"troll":1.34}
const HOUSEHOLD:={
	"orc":[["woman","cook"],["girl","child"],["boy","child"],["elder|old","elder"],["wife","hand"]],
	"goblin":[["woman","cook"],["boy","child"],["girl","child"],["elder","elder"],["boy","child"]],
	"troll":[["hand","cub"]]}
const PLAY:={
	"orc":["chase","story","duel","help","chase","story","watch","duel"],
	"goblin":["thieve","chase","story","sneak","thieve","duel","story","chase"],
	"troll":["fire","stomp","rummage","follow","throw","fire","sniff","follow"]}
const TURN:=38.

# A defeated garrison is not the population. Civilian figures keep living in
# the remaining dwellings without reviving the site or adding combat strength.
static func has_homes(site:Dictionary)->bool:
	if site.get("kind")!="goblin":return false
	var hp:Dictionary=site.get("buildingHp",{})
	for plot in ["plot:4","plot:5","plot:6","plot:0"]:
		if float(hp.get(plot,1.))>0.:return true
	return false

static func shelter(site:Dictionary,place:Dictionary,i:int)->Vector2:
	var beds:Array=place.beds
	for offset in beds.size():
		var bed:=posmod(i+1+offset,beds.size())
		if float(site.get("buildingHp",{}).get("plot:%d"%(4+bed),1.))>0.:return beds[bed]
	return place.get("hall",place.fire)

static func people(site: Dictionary) -> Array:
	var kind:=str(site.get("kind",""));var out: Array=[]
	if not HOUSEHOLD.has(kind) or not Folk.has(kind):return out
	var rows: Array=HOUSEHOLD[kind]
	for i in (rows.size()-1 if kind=="orc" and not bool(site.get("settled",false)) else rows.size()):
		var seed_:=int(site.id)*11+i*3+2;var looks:=str(rows[i][0]).split("|");var role:=str(rows[i][1])
		out.append({"look":looks[Folk.roll(seed_,"kin",looks.size())],"role":role,"seed":seed_,"child":role in ["child","cub"]})
	return out

static func make(world: Node,site: Dictionary,i: int,period:=-1) -> Node3D:
	var who: Dictionary=people(site)[i];var kind:=str(site.kind)
	var model: Node3D=world.instantiate_creature(kind,posmod(int(who.seed),5),false,{"rank":who.look,"age":period if period>=0 else int(site.age),"seed":int(who.seed)})
	if model==null:return null
	var size:=1.
	if who.child:
		size=float(CHILD[kind])*(1.+.10*(float(Folk.roll(int(who.seed),"tall",21))/20.-.5));model.scale*=size
		# A child: small, and its head large for its body.
		var skeleton:=model.find_child("Skeleton3D",true,false) as Skeleton3D;var head:=skeleton.find_bone("Head")
		if head>=0:skeleton.set_bone_pose_scale(head,Vector3.ONE*float(HEAD[kind]))
		model.set_meta("tools",{"spar":"toysword","parry":"toysword","brace":"toysword","cheer":"toysword"})
	elif who.role=="elder":model.set_meta("tools",{"staff":"cane","lean_staff":"cane"})
	model.set_meta("kin_size",size);model.set_meta("kin",{"site":site,"i":i,"who":who});model.name="Kin%d"%i;return model

static func hour(now: float,i: int) -> float:return fposmod(480.+now-i*4.,1440.)/60.
static func asleep(kind: String,h: float,child: bool) -> bool:
	return h<6.1 or h>=(20.3 if child else 21.) if kind=="orc" else h>=8. and h<17.
static func together(kind: String,h: float) -> bool:
	return h<8. or h>=12. and h<13. or h>=17. if kind=="orc" else h>=17. and h<21. or h>=5. and h<8.
## Free ground between the logs round the fire.
static func gap(place: Dictionary,kind: String,k: int,reach:=.64) -> Vector2:
	var n:=5 if kind=="orc" else 4;return place.fire+Vector2.from_angle(.3+TAU/n*(k+.5))*float(place.seat)*reach
static func log_seat(place: Dictionary,kind: String,k: int) -> Vector2:
	var n:=5 if kind=="orc" else 4;return place.fire+Vector2.from_angle(.3+TAU/n*k)*float(place.seat)

## The old one takes a log that nobody of the camp sits on.
static func elder_log(place: Dictionary,kind: String,spots: Dictionary) -> int:
	for k: int in [3,1,4,0,2] if kind=="orc" else [3,1,0,2]:
		var at:=log_seat(place,kind,k);var free:=true
		for m: Variant in spots:
			if (spots[m] as Vector2).distance_squared_to(at)<.9:free=false;break
		if free:return k
	return -1
## The open side of the kettle.
static func pot_side(place: Dictionary,pot: Vector2) -> Vector2:
	var side:=pot.direction_to(place.fire).orthogonal();var room:=[INF,INF]
	for p: Dictionary in place.plots:
		for k in 2:room[k]=minf(room[k],p.at.distance_to(pot+side*(1.6 if k==0 else -1.6)))
	return side if room[0]>=room[1] else -side

## What one of the family does now, seen from the middle of the camp. Follows from the hour alone.
static func plan(site: Dictionary,i: int,who: Dictionary,now: float,place: Dictionary,spots: Dictionary={}) -> Dictionary:
	var kind:=str(site.kind);var fire: Vector2=place.fire;var beds: Array=place.beds;var home:=shelter(site,place,i)
	var life:={"act":"rest","goal":home,"face":fire,"clip":"idle","rate":1.,"speed":.86,"stride":"walk","loaded":false}
	if site.phase in ["alert","attack"] or float(site.get("heroAlarmUntil",0.))>now:
		life.act="sleep";life.clip="listen" if kind=="troll" else "idle";life.speed=2.5;life.stride="run";life.alarm=true
		if kind=="troll":life.goal=beds[0]
		return life
	# An unguarded household keeps an adult outside even during the day.
	# This is a civilian lookout, never a new combatant.
	if kind=="goblin" and site.phase=="defeated" and who.role=="elder":
		life.goal=gap(place,kind,i)
		life.face=place.lookout
		life.clip="listen"
		return life
	var h:=hour(now,i)
	if asleep(kind,h,who.child):life.act="sleep";life.clip="slumber";life.rate=.8;life.face=home+Vector2(0,1);return life
	if who.role=="cub":return cub(site,life,now,place,spots)
	var id:=int(site.id);var beat:=floori((now+id*5.)/50.);var at:=fposmod(now+id*5.,50.);var pot:=Village.kettle(place);var beside:=pot_side(place,pot)
	if together(kind,h):
		var meal:=h<8. or h>=12. and h<13. or h>=18. and h<19. if kind=="orc" else h>=17. and h<19. or h<6.
		if who.role=="cook" and meal and fposmod(now,96.)<54.:
			life.act="cook";life.goal=pot+beside*(.86 if kind=="orc" else .58);life.face=pot;life.clip="stir";return life
		if who.child and not meal and posmod(beat+id,3)==0:return child(site,life,i,who,now,place,spots,"chase")
		var k: int=[4,1,2,0,3][i%5]
		life.act="fireside";life.goal=gap(place,kind,k,.62 if who.child else .70);life.face=fire;life.clip="warm";life.rate=.9
		var tune:=Village.evening(site,4,now) if kind=="orc" and not meal else ""
		if tune=="dance":
			life.clip="dance" if who.child else "clap" if who.role!="elder" else "warm";life.rate=1.05 if who.child else .95
			if who.child:life.goal=gap(place,kind,k,1.42)
		elif tune=="laugh" and not who.child and who.role!="elder":life.clip="warm"
		return life
	match str(who.role):
		"child":return child(site,life,i,who,now,place,spots,str(PLAY[kind][posmod(floori((now+id*9.)/TURN)+id,8)]))
		"elder":
			# Sits on a log and tells what was; now and then takes a turn through the camp with the cane.
			var play:=str(PLAY[kind][posmod(floori((now+id*9.)/TURN)+id,8)]);var seat_:=elder_log(place,kind,spots);life.goal=log_seat(place,kind,seat_) if seat_>=0 else gap(place,kind,3,.70);life.face=fire;life.act="sit";life.rate=.85
			life.clip="warm" if seat_<0 else "tell" if play=="story" else "sit_rest" if posmod(beat,3)!=1 else "listen_sit"
			if play=="watch" or play=="sneak":
				var see: Vector2=place.get("craft",place.rack);life.act="stroll";life.goal=see+see.direction_to(fire).rotated(-.8)*(3.2 if kind=="orc" else 2.2);life.face=see;life.clip="lean_staff";life.rate=1.
			life.stride="staff";life.speed=.62;return life
	# Wives: the kettle, the quern, the washing, wood for the fire, a word with each other.
	var work: Dictionary=place.get("work",{});var turn: String=(["stir","tub","stir","line","gossip","quern"] if kind=="goblin" else ["stir","stir","wood","stir","gossip","stir"] if who.role=="cook" else ["quern","tub","line","larder","gossip","quern"])[posmod(beat+id,6)]
	match turn:
		"quern","tub":
			if not work.has(turn):turn="stir"
			else:
				var spot: Array=work[turn];life.act=turn;life.goal=spot[0]+spot[1]*(.92 if kind=="orc" else .56);life.face=spot[0];life.clip="wash";life.rate=.85 if turn=="quern" else 1.
		"line":
			if not work.has("line"):turn="stir"
			else:
				var spot: Array=work.line;var side: Vector2=(spot[1] as Vector2).orthogonal();life.act="line";life.goal=spot[0]+spot[1]*(.72 if kind=="orc" else .5)+side*[-.8,.1,.9][posmod(floori(at/12.),3)]*(1. if kind=="orc" else .7);life.face=life.goal-spot[1];life.clip="kin_hang"
		"wood":
			var pile: Vector2=place.wood;var out:=floori(at/12.5)%2==0;life.act="wood";life.loaded=not out;life.stride="walk" if out else "carry"
			life.goal=pile+pile.direction_to(fire)*(2.5 if kind=="orc" else 1.8)+pile.direction_to(fire).orthogonal()*.9 if out else gap(place,kind,1,1.28);life.face=pile if out else fire;life.clip="lift"
		"larder":
			var store: Vector2=place.rack;life.act="larder";life.goal=store+store.direction_to(fire).orthogonal()*1.5;life.face=store;life.clip="butcher" if at<34. else "idle_2"
		"gossip":
			var mine:=1. if who.role=="cook" else -1.;var near:=pot+pot.direction_to(fire)*(1.5 if kind=="orc" else 1.);life.act="gossip"
			life.goal=near+beside*mine*(.62 if kind=="orc" else .42);life.face=near-beside*mine;var word:=posmod(floori(now/4.6),4);var speaks:=(word<2)==(mine>0.)
			life.clip=["talk","talk_point"][word%2] if speaks else ["yes","idle_2"][word%2]
			if kind=="goblin":life.goal=near;life.face=place.rack;life.clip="kin_scold" if word<3 else "idle_2"
	if turn=="stir":life.act="cook";life.goal=pot+beside*(.86 if kind=="orc" else .58);life.face=pot;life.clip="stir" if at<38. else "tend"
	return life

static func child(site: Dictionary,life: Dictionary,i: int,who: Dictionary,now: float,place: Dictionary,spots: Dictionary,play: String) -> Dictionary:
	var kind:=str(site.kind);var fire: Vector2=place.fire;var id:=int(site.id);var small:=.62 if kind=="goblin" else 1.;var at:=fposmod(now+id*9.,TURN);var mine: int=[0,0,1,0,2][i%5]
	life.act=play;life.speed=.9
	match play:
		"chase":
			# Round the logs, one behind the other; at the end they stand and laugh.
			var reach:=float(place.seat)+2.3*small;var pace:=1.95 if kind=="orc" else 1.75
			var way:=1. if posmod(id+floori((now+id*9.)/TURN),2)==0 else -1.;var angle: float=way*(minf(at,TURN-6.)*pace/reach-mine*(2.1*small)/reach)+id
			life.goal=fire+Vector2.from_angle(angle)*reach;life.face=fire;life.direct=true;life.speed=1.75;life.stride="run";life.clip="kin_giggle" if at>TURN-6. else "idle_2"
			if at<=TURN-6.:life.lead=true
		"duel":
			var ring: Vector2=fire+Vector2.from_angle(2.0+id)*(float(place.seat)+2.2*small);var side:=Vector2.from_angle(id*1.3)*(.52*small)*(1. if mine==0 else -1.)
			if mine==2:life.goal=ring+side.orthogonal()*2.4;life.face=ring;life.clip="clap" if fposmod(now,7.)<4. else "cheer";return life
			life.goal=ring+side;life.face=ring-side;var blow:=posmod(floori(now/.92),8)
			life.clip=(["spar","parry","brace","spar","spar","parry","brace","parry"] if mine==0 else ["parry","spar","brace","parry","parry","spar","brace","spar"])[blow];life.rate=.9
			if at>TURN-5.:life.clip="kin_giggle";life.rate=1.
		"story":
			var log_:=elder_log(place,kind,spots);if log_<0:log_=3
			var a: float=.3+TAU/(5. if kind=="orc" else 4.)*log_+[-.40,.40,0.][mine];life.goal=fire+Vector2.from_angle(a)*float(place.seat)*(.62 if mine<2 else .56);life.face=log_seat(place,kind,log_);life.clip="warm";life.rate=.85
		"help":
			var pile: Vector2=place.wood;var out:=floori((at+mine*4.)/13.)%2==0;life.loaded=not out;life.stride="walk" if out else "carry"
			life.goal=pile+pile.direction_to(fire).rotated(.5+mine*.35)*2.6*small if out else gap(place,kind,2+mine,1.30);life.face=pile if out else fire;life.clip="pick" if out else "lift"
		"watch":
			var see: Vector2=place.get("craft",place.rack);life.goal=see+see.direction_to(fire).rotated(.75+mine*.42)*2.9*small;life.face=see;life.clip=["idle_2","listen","clap","scratch"][posmod(floori(now/5.)+mine,4)]
		"sneak":
			# They practise what the grown-ups do: one behind the other, stopping all at once.
			var reach:=float(place.seat)+2.5;var way:=1. if posmod(id,2)==0 else -1.;var held: float=floori(at/5.2)*3.9+minf(fposmod(at,5.2),3.9)
			life.goal=fire+Vector2.from_angle(way*(held*.95/reach-mine*1.05/reach)+id*2.)*reach;life.face=life.goal+Vector2.from_angle(way*(held*.95/reach)+id*2.).orthogonal()*way;life.direct=true;life.stride="skulk";life.speed=.62;life.clip="listen";life.lead=fposmod(at,5.2)<3.9
		"thieve":
			# Something from the heap, quickly, and behind the nearest hut with it.
			var heap: Vector2=place.rack;var t: float=at-mine*2.2
			if t<11.:life.goal=heap+heap.direction_to(fire).rotated([.6,-.6,1.2][mine])*1.15;life.face=heap;life.clip="snatch" if t>7.5 else "pilfer";life.speed=1.2;life.stride="skulk"
			else:
				var huts: Array=place.plots;var hut: Dictionary=huts[4+posmod(id+mine,3)];var back: Vector2=fire.direction_to(hut.at)
				life.goal=hut.at+back.rotated([.0,.9,-.9][mine])*2.6;life.face=hut.at;life.speed=1.7;life.stride="escape";life.clip="rummage" if t<26. else "kin_giggle"
	return life

## The cub of a troll keeps near the old one, and does as it does.
static func cub(site: Dictionary,life: Dictionary,now: float,place: Dictionary,spots: Dictionary) -> Dictionary:
	var fire: Vector2=place.fire;var id:=int(site.id);var play:=str(PLAY.troll[posmod(floori((now+id*9.)/42.)+id,8)]);life.act=play;life.speed=.8
	match play:
		"fire":life.goal=fire+Vector2.from_angle(2.3)*float(place.seat)*.95;life.face=fire;life.clip="warm"
		"stomp":life.goal=fire+Vector2.from_angle(.9+floori(now/12.)*.7)*(float(place.seat)+1.6);life.face=life.goal*2.-fire;life.clip="stomp" if fposmod(now,12.)<8. else "cheer"
		"rummage":life.goal=place.rack+(place.rack as Vector2).direction_to(fire).rotated(.8)*1.5;life.face=place.rack;life.clip="rummage" if fposmod(now,11.)<7. else "scratch"
		"throw":life.goal=fire+Vector2.from_angle(1.4)*(float(place.seat)+2.2);life.face=life.goal*2.-fire;life.clip="throw" if fposmod(now,6.)<2.4 else "idle_2"
		"sniff":life.goal=fire+Vector2.from_angle(id+floori(now/16.)*1.1)*(float(place.seat)+3.);life.face=life.goal*2.-fire;life.clip="sniff"
		"follow":
			var old: Variant=spots.get(0);life.speed=1.1
			if old is Vector2:life.goal=old+(old as Vector2).direction_to(fire).rotated(1.75)*2.5;life.face=old if fposmod(now,14.)<8. else fire
			else:life.goal=fire+Vector2.from_angle(3.)*(float(place.seat)+1.);life.face=fire
			life.clip=["idle_2","scratch","listen","stretch"][posmod(floori(now/6.),4)]
	return life

## One frame of one figure. Walks like the members do, but its place in the camp binds nobody.
static func step(world: Node,model: Node3D,record: Dictionary,stopped: bool,delta: float) -> void:
	var context: Dictionary=model.get_meta("kin");var site: Dictionary=context.site;var kind:=str(site.kind);var i:=int(context.i);var now:=float(world.host.game.time);var who: Dictionary=context.who
	var survey: Variant=record.get("surveys",{}).get(site.id);var camera:=model.get_viewport().get_camera_3d() if model.is_inside_tree() else null
	var settled:bool=str(site.phase) in ["idle","away","alert","attack"] or (site.phase=="defeated" and has_homes(site))
	if survey!=null and not survey.valid or not settled or site.has("migration") or camera!=null and camera.global_position.distance_squared_to(model.global_position)>FAR*FAR and model.has_meta("motion_started"):
		if model.visible:model.hide()
		return
	if not model.visible:model.show();model.remove_meta("motion_started")
	var origin: Vector2=survey.base if survey!=null else Vector2(float(site.x),float(site.z));var place: Dictionary=survey.layout if survey!=null else Village.layout(site)
	var size:=float(model.get_meta("kin_size",1.));var folk: Dictionary=world.village_spots.get(str(site.id),{})
	var spots: Dictionary={}
	for m: Variant in folk:spots[m]=folk[m]-origin
	var life:=plan(site,i,who,now,place,spots);var goal:=origin+Vector2(life.goal)
	# Some places are right against a thing: the way leads to the nearest free ground, the last steps go straight there.
	var exact: bool=life.act in ["sleep","quern","tub","line","cook"];var via:=goal
	if survey!=null and not life.has("direct") and not survey.walkable(goal):
		via=open_ground(model,survey,goal,origin+gap(place,kind,i,1.3))
		if not exact:goal=via
	var here:=Vector2(model.position.x,model.position.z) if model.has_meta("motion_started") else goal
	var away:=here.distance_to(goal);var target:=goal;var walking:=false;var speed:=float(Village.SPEED[kind])*float(life.speed)*(lerpf(1.,size,.55))
	if away>.3 and not stopped:
		if not life.has("direct") or away>3.:
			if survey!=null and survey.walkable(here) and here.distance_squared_to(via)>.16:
				target=world.route_waypoint(model,survey,here,via)
				if target.distance_squared_to(here)<.0025 and here.distance_squared_to(via)<.8:target=goal
		elif model.has_meta("way_goal"):model.remove_meta("way_goal")
		# On the way people keep apart; the young ones sit down as close to each other as they like.
		var others: Array=[]
		if away>2.2:
			for m: Variant in folk:others.append(folk[m])
			for other: Node3D in world.kin_of(site.id):
				if other!=model:others.append(Vector2(other.position.x,other.position.z))
		var top:=speed
		if life.has("lead"):top=speed*clampf(away/.9,.55,1.5)
		if model.has_meta("rise_until") and now<float(model.get_meta("rise_until")):top=0.
		var next:=VillagerMotion.move(model,here,target,here+(goal-here)*4. if life.has("lead") else goal,top,delta,others)
		here=next if survey==null or exact and away<2. else survey.step_round(here,next,target)
		walking=float(model.get_meta("walk_speed",0.))>.10 and target.distance_squared_to(here)>.0004
	elif not stopped:
		model.set_meta("walk_speed",move_toward(float(model.get_meta("walk_speed",0.)),0.,3.*delta))
		if away>.01:here=here.move_toward(goal,.5*delta)
	if not stopped:
		# Feet move only as fast as the figure does: whoever is held up by the others stands and waits.
		var pace:=lerpf(float(model.get_meta("pace",0.)),here.distance_to(Vector2(model.position.x,model.position.z))/maxf(delta,.001),1.-exp(-delta*9.)) if model.has_meta("motion_started") else 0.
		model.set_meta("pace",pace);walking=walking and pace>.14*size
	if walking and str(model.get_meta("clip","")) in ["warm","wash","sit_rest","tell","listen_sit"] and not model.has_meta("rise_until"):model.set_meta("rise_until",now+.8)
	elif not walking and model.has_meta("rise_until"):model.remove_meta("rise_until")
	var face:=origin+Vector2(life.face);var heading:=atan2(target.x-here.x,target.y-here.y) if walking else atan2(face.x-here.x,face.y-here.y)
	var ground: float=survey.altitude(here) if survey!=null else Terrain.visual_rendered_height(record.heights,record.visual,here.x,here.y)
	if not model.has_meta("motion_started"):model.set_meta("motion_started",true);model.rotation.y=heading;model.position=Vector3(here.x,maxf(0.,ground),here.y)
	if not stopped:model.position=Vector3(here.x,maxf(0.,ground),here.y);model.rotation.y=lerp_angle(model.rotation.y,heading,1.-exp(-delta*8.))
	var player: AnimationPlayer=model.get_meta("player")
	if not model.has_meta("manual_anim"):player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL;model.set_meta("manual_anim",true)
	var clip:=str(life.stride) if walking else str(life.clip)
	if not walking and away>.3:clip="idle"
	if walking and clip=="run" and float(model.get_meta("pace",0.))<1.05*size:clip="walk"
	if not walking and life.act in ["quern","tub"]:model.set_meta("tools",{"wash":"grinder" if life.act=="quern" else "rag"})
	elif not walking and life.act=="line":model.set_meta("tools",{"kin_hang":"rag"})
	var rate:=Manners.steps(kind,"walk" if clip=="staff" else clip,false,float(model.get_meta("pace",0.))/size) if walking else float(life.rate)
	world.set_clip(model,clip,stopped,rate)
	if stopped:player.advance(0.)
	else:
		player.advance(delta);var eye:=float(Catalog.entry(kind).height)*.88*size;VillagerMotion.turn_head(model,glance(world,model,site,who,life,walking,now,camera,eye),eye,delta)
	WorkPose.animate(model,kind,clip,bool(life.loaded),player)
	world.sleeping_in_tent(model,life.act=="sleep" and kind!="troll" and not walking and away<=.3)

## The nearest free spot when something stands where one wants to go.
static func open_ground(model: Node3D,survey: Variant,goal: Vector2,other: Vector2) -> Vector2:
	if model.has_meta("detour") and (model.get_meta("detour")[0] as Vector2).distance_squared_to(goal)<.04:return model.get_meta("detour")[1]
	var found:=other
	for r: float in [.7,1.3,2.]:
		for k in 8:
			var q:=goal+Vector2.from_angle(k*TAU/8.)*r
			if survey.walkable(q):found=q;break
		if found!=other:break
	model.set_meta("detour",[goal,found]);return found

## Where the eyes go: to the one who tells, to the listeners, to a stranger who walks right up to them.
static func glance(world: Node,model: Node3D,site: Dictionary,who: Dictionary,life: Dictionary,walking: bool,now: float,camera: Camera3D,eye: float) -> Variant:
	if camera!=null and not walking and life.act not in ["quern","tub","cook","sleep"]:
		var to:=camera.global_position-model.global_position
		if absf(to.y-eye)<2.2 and to.length_squared()<64.:return camera.global_position
	if life.act=="story" or who.role=="elder" and life.clip=="tell":
		var other: Node3D=null;var n:=0
		for one: Node3D in world.kin_of(site.id):
			var role:=str(one.get_meta("kin").who.role)
			if who.child and role=="elder":other=one
			elif not who.child and role=="child":
				if other==null or n==posmod(floori(now/3.1),3):other=one
				n+=1
		if other!=null:return other.global_position+Vector3.UP*float(Catalog.entry(str(site.kind)).height)*(.62 if who.child else .40)
	return null
