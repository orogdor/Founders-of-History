extends Node3D
## Linna koduloomad detailvaates (ainult välimus: majandust, toitu ega salvestust ei mõjuta).
##
## - Kanad nokivad majade hoovides: kõnnivad paarisammu, nokivad, kraabivad. Kui inimene tuleb
##   lähemale kui 2,2 m, pagevad nad tiibu lehvitades eemale. Öösel on kanad kanalas (peidus).
##   Kanu on alates pronksiajast (Euroopasse jõudsid kanad pronksi- ja rauaajal).
## - Koer (igal ajastul, umbes igal kolmandal majal) lebab ukse ees, tõuseb ja vaatab möödujat,
##   käib vahel hoovis ringi nuuskimas ja tuleb ukse juurde tagasi.
## Hoov leitakse maja ümbert vabalt maalt, mis pole tallatud tänav. Kaamerast kaugemal kui 55 m
## loomi ei uuendata ega näidata.

const Dog=preload("res://scripts/scout_dog.gd")
const Beasts=preload("res://scripts/beasts.gd")
const AnimalMotion=preload("res://scripts/animal_motion.gd")
const Navigation=preload("res://scripts/local_navigation.gd")
const HOUSES:=["house","merchant_house"]
const SHOW_DISTANCE:=55.0
const FLEE_RADIUS:=2.2
const DOG_ALERT:=3.5

var view: Node3D                 # detail_view (display_height)
var homes: Dictionary={}         # maja võti -> {hens: Array, dog: Dictionary}
var stamp:Array=[]
var unsettled:=false

static func noise(a: int,b: int) -> float:
	var h: int=((a*73856093)^(b*19349663))&0x7fffffff
	h=(h*2654435761)&0xffffffff
	return float((h^(h>>15))&0xffff)/65535.0

## Kana või kukk (nina +Z suunas).
static func build_hen(seed: int,cock:=false) -> Dictionary:
	var node:=Beasts.make("cock" if cock else "hen",seed);node.name="Cock" if cock else "Hen"
	node.scale=Vector3.ONE*(.95+.03*posmod(seed,4))
	return {"node":node}

## Hoovi keskpunkt: vaba maa maja ümber, mis pole tallatud tänav ega ukse ees.
static func yard(nav,house: Vector2,door: Vector2) -> Variant:
	var best: Variant=null;var best_score:=-INF
	for ring: float in [5.0,6.2,7.4]:
		for i in 12:
			var p: Vector2=house+Vector2.from_angle(TAU*i/12.0)*ring
			if not nav.is_open(p.x,p.y):continue
			var k: int=nav.index(p.x,p.y)
			if k>=0 and nav.road_level(nav.road_strength(k))>=1:continue
			var score: float=p.distance_to(door)-ring*0.3
			if score>best_score:best_score=score;best=p
	return best

## city: linna andmed (hooned), nav: linna LocalNavigation, people: inimeste asukohad (Vector2).
func update(city: Dictionary,time: float,delta: float,nav,era: int,hour: float,people: Array,eye: Vector3) -> void:
	if view==null or nav==null:return
	var houses: Array=[]
	for b: Dictionary in city.get("economy",{}).get("buildings",[]):
		if str(b.get("type","")) in HOUSES and b.get("ready",false) and float(b.get("hp",1))>0 and absf(float(b.x))<112.5 and absf(float(b.z))<97.5:houses.append(b)
	var next_stamp:Array=[era]
	for b in houses:
		next_stamp.append(Vector3(b.x,b.z,b.get("buildingRotationV228",0.)))
		var entry:Dictionary=b.get("landEntry",b.get("accessEntry",{}))
		if entry.has("x"):next_stamp.append(Vector2(entry.x,entry.z))
	if next_stamp!=stamp:rebuild(houses,nav,era);stamp=next_stamp
	var night: bool=hour>=21.0 or hour<6.0
	unsettled=bool(city.get("residentLife",{}).get("raining",false)) or bool(city.get("townDays",{}).get("alarm",false))
	for key in homes:
		var home: Dictionary=homes[key]
		var near: bool=Vector2(eye.x,eye.z).distance_to(home.house)<SHOW_DISTANCE
		for hen: Dictionary in home.hens:
			(hen.node as Node3D).visible=near and not night
			if near and not night:step_hen(hen,home,time,delta,nav,people)
		if not home.dog.is_empty():
			(home.dog.node as Node3D).visible=near
			if near:step_dog(home.dog,time,delta,nav,people,night)

func rebuild(houses: Array,nav,era: int) -> void:
	# A coat seed can collide. Preserve the actual occupants of all other
	# yards (and their current pose) when a house is built or demolished.
	var previous:=homes
	homes={}
	for b: Dictionary in houses:
		var house:=Vector2(float(b.x),float(b.z))
		var seed:=roundi(float(b.x)*31.0+float(b.z)*17.0)
		var door_d: Dictionary=Navigation.door(b)
		var door:=Vector2(float(door_d.x),float(door_d.z))
		if homes.has(house):continue
		if previous.has(house) and previous[house].door==door and previous[house].era==era:
			homes[house]=previous[house]
			previous.erase(house)
			continue
		var home:={"era":era,"house":house,"door":door,"hens":[],"dog":{}}
		var anchor: Variant=yard(nav,house,door) if era>=1 else null
		if anchor!=null:
			for i in posmod(seed,4)+(1 if era>=2 else 0):
				var hen:=build_hen(seed+i*7,i==2)
				add_child(hen.node)
				var at: Vector2=(anchor as Vector2)+Vector2.from_angle(i*2.4)*0.8
				hen.merge({"anchor":anchor,"at":at,"target":at,"next":0.0,"flee_until":-1.0,"heading":noise(seed,i)*TAU,"phase":noise(seed+1,i)*10.0})
				home.hens.append(hen)
		if noise(seed,99)<0.34:
			var dog:=Dog.new();dog.name="HouseDog";dog.coat=posmod(seed,23);add_child(dog)
			var spot:=door+(door-house).normalized()*0.9
			if not nav.is_open(spot.x,spot.y):spot=door
			home.dog={"node":dog,"bed":spot,"at":spot,"target":spot,"next":40.0+noise(seed,7)*40.0,"heading":atan2((door-house).x,(door-house).y),"mode":"rest"}
		homes[house]=home
	for home in previous.values():
		for hen in home.hens:(hen.node as Node3D).queue_free()
		if not home.dog.is_empty():(home.dog.node as Node3D).queue_free()

func ground(p: Vector2) -> float:
	return maxf(0.0,float(view.display_height(p.x,p.y)))

func nearest_person(p: Vector2,people: Array) -> Variant:
	var best: Variant=null;var best_d:=INF
	for q: Vector2 in people:
		var d:=q.distance_to(p)
		if d<best_d:best_d=d;best=q
	return best

func step_hen(hen: Dictionary,home: Dictionary,time: float,delta: float,nav,people: Array) -> void:
	var at: Vector2=hen.at;var anchor: Vector2=hen.anchor
	var person: Variant=nearest_person(at,people)
	var moving:=false;var speed:=0.0
	if person!=null and (person as Vector2).distance_to(at)<FLEE_RADIUS:hen.flee_until=time+0.9
	if time<float(hen.flee_until) and person!=null:
		# pageb eemale, kuid jääb oma hoovi lähedale
		var away:=(at-(person as Vector2)).normalized()
		var goal:=at+away*1.5
		if goal.distance_to(anchor)>3.5:goal=anchor+(goal-anchor).limit_length(3.5)
		hen.target=goal;speed=1.5
	elif unsettled:
		hen.target=anchor
		speed=.98
	elif time>=float(hen.next):
		hen.next=time+2.0+noise(int(time),int(hen.phase*100))*3.0
		var p:=anchor+Vector2.from_angle(noise(int(time*3.0),int(hen.phase*31))*TAU)*noise(int(time*5.0),7)*1.6
		hen.target=p if nav.is_open(p.x,p.y) else anchor
		speed=0.35
	var target: Vector2=hen.target
	if at.distance_to(target)>0.03:
		if speed==0.0:speed=0.35 if time>=float(hen.flee_until) else 1.5
		var next:=at.move_toward(target,speed*delta)
		if nav.is_open(next.x,next.y):
			hen.heading=lerp_angle(float(hen.heading),atan2(target.x-at.x,target.y-at.y),1.-exp(-delta*10.))
			moving=next!=at
			at=next
		else:hen.target=at
	hen.at=at
	var node: Node3D=hen.node
	node.position=Vector3(at.x,ground(at),at.y);node.rotation.y=float(hen.heading)
	var calm:="lie" if fposmod(time*0.013+float(hen.phase),1.0)<0.12 else "idle" if fposmod(time*0.09+float(hen.phase),1.0)<0.3 else "graze"
	AnimalMotion.pose(node,"run" if time<float(hen.flee_until) and moving else "walk" if moving else calm,time,float(hen.phase))

func step_dog(dog: Dictionary,time: float,delta: float,nav,people: Array,night: bool) -> void:
	var at: Vector2=dog.at;var bed: Vector2=dog.bed
	var person: Variant=nearest_person(at,people)
	var alert: bool=person!=null and (person as Vector2).distance_to(at)<DOG_ALERT
	var moving:=false
	if not night and not alert and time>=float(dog.next) and dog.mode=="rest":
		# käib hoovis nuuskimas ja tuleb tagasi
		var p:=bed+Vector2.from_angle(noise(int(time),3)*TAU)*(2.0+noise(int(time),5)*2.5)
		if nav.is_open(p.x,p.y):dog.target=p;dog.mode="roam"
		dog.next=time+45.0+noise(int(time),9)*40.0
	var target: Vector2=dog.target
	if dog.mode=="roam" and at.distance_to(target)<0.1:
		if target==bed:dog.mode="rest"
		else:dog.target=bed;target=bed
	var node:Dog=dog.node
	var player:AnimationPlayer=node.animal.get_meta("animal_player") if node.animal.has_meta("animal_player") else null
	# Request a standing pose first. The dog must not slide along the
	# ground during the 1.5 s rise clip.
	var waking:=player!=null and (player.assigned_animation in ["lie","lie_down"] or (player.assigned_animation=="rise" and player.is_playing()))
	if at.distance_to(target)>0.1 and not alert and not waking:
		var next:=at.move_toward(target,1.3*delta)
		if nav.is_open(next.x,next.y):
			dog.heading=lerp_angle(float(dog.heading),atan2(target.x-at.x,target.y-at.y),1.-exp(-delta*8.))
			moving=next!=at
			at=next
		else:dog.target=bed
	elif alert:
		dog.heading=lerp_angle(float(dog.heading),atan2((person as Vector2).x-at.x,(person as Vector2).y-at.y),1.-exp(-delta*5.))
	dog.at=at
	node.position=Vector3(at.x,ground(at),at.y)
	node.rotation.y=float(dog.heading)
	node.act("walk" if moving else "sit" if alert else "sniff" if dog.mode=="roam" else "lie",time)
