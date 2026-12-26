extends RefCounted

## Each visible trip belongs to one actor. The simulation owns its duty,
## resources and events. Camera changes never complete work or award goods.
const Trails=preload("res://scripts/mythic_village_trails.gd")
const WATCH:=["patrol","sneak"]
const RESET:=["journey","way_goal","way_path","way_i","fetch_leg","fetch_arrival",
	"was_walking","last_act","rise_until","settle_until","pause_state","walk_speed"]

static func clear(model:Node3D)->void:
	for key:String in RESET:
		if model.has_meta(key):model.remove_meta(key)

static func raid_clip(raid:Dictionary,now:float=-1.)->String:
	match str(raid.get("phase","")):
		"lurk":return "listen"
		"strike":return "pilfer"
		"returning":
			# A cart ambush is resolved in a single rules step. Use its saved
			# timestamp, including when a camera opens part-way through it.
			var elapsed:=now-float(raid.get("struckAt",now-10.))
			var fresh:=elapsed>=0. and elapsed<1.53
			for amount:Variant in raid.get("cargo",{}).values():
				if float(amount)>0.:return "snatch" if fresh else "escape"
			if raid.get("theftFailed",false):return "startled" if fresh else "run"
	return "skulk" if not raid.get("path",[]).is_empty() else "idle"

static func stride(kind:String,life:Dictionary)->String:
	if life.act=="fetch" and not life.get("dry",false):return "water_walk"
	if life.act=="carry" and life.get("loaded",false):return "shoulder" if kind=="troll" else "haul"
	if life.has("stride") and life.act not in ["fetch","carry"]:return life.stride
	if kind=="goblin":
		return "skulk" if life.act in ["sneak","trap","loot"] else "prowl"
	return "walk"

static func reached(model:Node3D,here:Vector2,goal:Vector2,now:float,trip:Dictionary,wait:float,clip:String="")->bool:
	if not model.has_meta("motion_started") or here.distance_squared_to(goal)>.0961 or (not clip.is_empty() and model.get_meta("clip","")!=clip):
		trip.erase("arrived")
		return false
	if not trip.has("arrived"):trip.arrived=now
	return now-float(trip.arrived)>=wait

# The return path starts after lifting, not every 14 seconds. A long route
# therefore never sends a carrier back and forth in the middle of the road.
static func carrier(model:Node3D,kind:String,life:Dictionary,places:Dictionary,base:Vector2,here:Vector2,now:float,trip:Dictionary)->void:
	var wood:Vector2=places.wood
	var fire:Vector2=places.fire
	var toward_fire:=wood.direction_to(fire)
	var pickup:=wood+toward_fire*(2.5 if kind=="troll" else 1.65 if kind=="orc" else 1.15)
	# Leave the chopping block and the seating ring free.
	pickup+=toward_fire.orthogonal()*(1.9 if kind=="troll" else 1.5)
	var delivery:=fire-toward_fire*(float(places.seat)+1.4)
	var loaded:bool=trip.get("loaded",false)
	var target:=delivery if loaded else pickup
	var station:Vector2=trip.spot if trip.get("desired")==target and trip.get("valid",false) else target
	if reached(model,here,base+station,now,trip,2.24,"lift"):
		trip.erase("arrived")
		loaded=not loaded
		trip.loaded=loaded
		target=delivery if loaded else pickup
	life.goal=target
	life.face=fire if loaded else wood
	life.clip="lift"
	life.rate=1.
	life.loaded=loaded

# Keep each destination stable until arrival. A moving target used to
# require a new path every frame and left a guard endlessly walking.
static func patrol(model:Node3D,site:Dictionary,member:int,life:Dictionary,places:Dictionary,base:Vector2,here:Vector2,now:float,trip:Dictionary,survey:Trails)->void:
	var quiet:bool=life.act=="sneak"
	var wait:=4.6 if quiet else 3.2
	var start:=int(site.id)*3+member*5
	var stop:=int(trip.get("stop",start))
	if trip.has("goal") and reached(model,here,base+Vector2(trip.goal),now,trip,wait):
		trip.erase("arrived")
		trip.erase("goal")
		stop+=1
	if not trip.has("goal"):
		var center:Vector2=places.fire*.5
		var candidate:Vector2=places.lookout
		var bearing:=Vector2.DOWN
		for i in 12:
			var dir:=Vector2.from_angle((stop+i)*TAU/12.+float(site.id)*.17)
			var pos:=center+dir*float(places.patrol)
			if survey!=null and not survey.walkable(base+pos):continue
			candidate=pos
			bearing=dir
			stop+=i
			break
		trip.goal=candidate
		trip.face=candidate+bearing
		trip.stop=stop
	life.goal=trip.goal
	life.face=trip.face
	life.clip="listen" if quiet else "lookout"
	life.rate=1. if quiet else .85

# Find the nearest clear working position once, even on an irregular village
# plan. The checked fresh-water route is exact and must not be offset.
static func resolve_spot(survey:Trails,life:Dictionary,base:Vector2,trip:Dictionary)->void:
	if life.act=="fetch" or life.act in WATCH:return
	var desired:Vector2=life.goal
	if trip.get("desired")!=desired:
		trip.desired=desired
		trip.valid=false
		var point:=desired
		for i in 25:
			if i>0:point=desired+Vector2.from_angle((i-1)*TAU/8.)*(1+floori((i-1)/8.))*.56
			if survey.walkable(base+point):
				trip.valid=true
				break
		trip.spot=point
	if trip.valid:life.goal=trip.spot
	else:
		life.goal=Vector2(survey.layout.fire)+Vector2(0,float(survey.layout.seat))
		life.clip="idle"
		life.blocked=true

static func prepare(model:Node3D,site:Dictionary,member:int,life:Dictionary,places:Dictionary,base:Vector2,now:float,survey:Trails)->void:
	var trip:Dictionary=model.get_meta("journey",{})
	# A rebuilt village might have a new gate, bank or store even on the
	# same tile. Do not retain an old path through the rebuilt houses.
	var revision:=survey.get_instance_id() if survey!=null else 0
	if trip.get("duty")!=life.act or trip.get("survey")!=revision:
		trip={"duty":life.act,"survey":revision}
		model.set_meta("journey",trip)
		if model.has_meta("way_goal"):model.remove_meta("way_goal")
	var here:=Vector2(model.position.x,model.position.z)
	if life.act=="carry":carrier(model,str(site.kind),life,places,base,here,now,trip)
	elif life.act in WATCH:patrol(model,site,member,life,places,base,here,now,trip,survey)
	if survey!=null:resolve_spot(survey,life,base,trip)
