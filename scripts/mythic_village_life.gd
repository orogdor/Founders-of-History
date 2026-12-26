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
const KINDS:=["orc","goblin","troll"]
const SPEED:={"orc":1.45,"goblin":1.75,"troll":1.15}
## Igapäevased tööd (valvur, käsitööline ja veekandja määratakse eraldi).
## Orkid hoiavad ka loodust: istutavad ja hoolitsevad pühas salus. Goblinid seavad laagri ümber püüniseid.
## Trollid veeretavad kivirahne. „trap“ on mythic_rules.gd röövretke liikmete loetelus nagu teised välitööd.
const ORC_DAY:=["chop","hides","carry","patrol","tend","train","gather"]
const GOBLIN_NIGHT:=["loot","sneak","carry","patrol","trap","salvage"]
const TROLL_NIGHT:=["smash","carry","patrol","boulder","track"]
## The first two of a camp lead it: the chief oversees, holds council and trains, the shaman brews, prays and tends the grove.
## With too few grown hands at home they take ordinary work like everyone else.
const LEADERS:={
	"orc":[["oversee","council","train","patrol"],["brew","council","rite","tend"]],
	"goblin":[["tally","oversee","tally","sneak"],["brew","salvage","rite","brew"]]}
const ACTS:=["guard","sit","eat","sleep","chop","smash","hides","loot","carry","patrol","sneak","craft","fetch","tend","train","trap","boulder","gather","salvage","track","offering","council","oversee","rite","brew","tally"]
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
	for leaders: bool in [false,true]:
		for offset in members.size():
			var i:=posmod(shift+offset,members.size())
			if not leaders and i<2 and LEADERS.has(str(site.kind)):continue
			if i!=away and float(members[i].get("hp",0))>0:return i
	return -1

# Choose the first living, present member after the watch. An absent
# workshop keeper should not silently cost the whole settlement its shift.
static func worker(site: Dictionary,sentry: int,away: int) -> int:
	var members:Array=site.members
	for leaders: bool in [false,true]:
		for k in members.size():
			var i:=posmod(sentry+1+k,members.size())
			if not leaders and i<2 and LEADERS.has(str(site.kind)):continue
			if i!=sentry and i!=away and float(members[i].get("hp",0.))>0.:return i
	return -1

## Chief and shaman keep to their own work while others can do the rest.
static func leads(site: Dictionary,member: int,sentry: int,away: int,artisan: int) -> bool:
	if member>1 or not LEADERS.has(str(site.kind)):return false
	for i in range(2,site.members.size()):
		if i!=sentry and i!=away and i!=artisan and float(site.members[i].hp)>0.:return true
	return false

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
	if leads(site,member,sentry,away,artisan):
		var turn:=floori(fposmod(time,1440.)/120.) if kind=="orc" else floori(night/80.)
		return LEADERS[kind][member][posmod(offset+floori(time/1440.)+turn,4)]
	var slot:=0
	for i in member:
		if i!=sentry and i!=artisan and i!=away and float(site.members[i].hp)>0. and not leads(site,i,sentry,away,artisan):slot+=1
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

## Where the shaman's kettle stands: beside the larder (folk_camp.gd puts it there).
static func kettle(place: Dictionary) -> Vector2:
	for p: Dictionary in place.get("plots",[]):
		if p.role=="food":
			var way: Vector2=(p.entry-p.at).normalized();return p.at+way*(p.entry-p.at).length()*.62+way.orthogonal()*(-2.3 if place.seat>3. else 1.7)
	return place.fire+Vector2(float(place.seat)+1.6,0)

## An orc evening: the chief tells a tale and the others listen, laugh and drink; then the shaman drums and they dance.
static func evening(site: Dictionary,member: int,time: float) -> String:
	var beat:=fposmod(time+float(site.get("id",0))*7.,76.)
	if beat<30.:return "tell" if member==0 else "listen_sit"
	if beat<37.:return "drink" if member==0 else "laugh"
	if beat<64.:return "drum" if member==1 else "laugh" if member==0 else ["dance","sit_rest","dance","sharpen"][posmod(member,4)]
	return ["drink","sit_rest","laugh","drink"][posmod(member+floori(beat/7.),4)]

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
			clip=evening(site,member,time) if kind=="orc" and act=="sit" else variant(kind,act,member,time,act);rate=.8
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
			# Bouts at the straw enemy: ready, two strokes, a parry, a heavy blow.
			var dummy: Vector2=place.get("dummy",fire)
			var a:=member*2.1
			goal=dummy+Vector2(cos(a),sin(a))*1.45;face=dummy
			clip=["brace","spar","spar","parry","brace","cleave","brace","spar","parry"][posmod(floori((time+member*3.)/1.35),9)]
		"council":
			# Chief and shaman before the door of the hall.
			var door: Vector2=place.get("hall",fire);var side:=door.direction_to(fire).orthogonal()*(.85 if member==0 else -.85)
			goal=door+side;face=door-side;clip=["talk","idle_3","talk_point","talk","yes","laugh_stand"][posmod(floori(time/6.5)+member*3,6)]
			if clip=="laugh_stand":clip="idle_2"
		"oversee":
			# Stands by the others, watches, points, nods.
			var spots: Array=[place.get("craft",fire),place.wood,place.get("dummy",place.rack)] if kind=="orc" else [place.get("craft",fire),place.rack,place.wood]
			var spot: Vector2=spots[posmod(floori(time/34.)+int(site.get("id",0)),3)]
			goal=spot+spot.direction_to(fire).rotated(.95)*(3.4 if kind=="orc" else 2.3);face=spot
			clip=["idle_2","talk_point","idle_3","yes","talk_point","scratch"][posmod(floori(time/5.5),6)]
		"rite":
			var grove: Vector2=place.get("grove",fire)
			var stand:=1.75 if kind=="orc" else float(place.seat)*.62
			goal=grove+(grove.direction_to(fire) if grove!=fire else Vector2.from_angle(1.9))*stand;face=grove;clip="pray" if fposmod(time,17.)<11.2 else "cheer"
		"brew":
			var pot:=kettle(place);goal=pot+pot.direction_to(fire)*(.72 if kind=="orc" else .50);face=pot;clip="stir" if fposmod(time,21.)<15.6 else "tend"
		"tally":
			var r: Vector2=place.rack
			goal=r+fire.direction_to(r)*1.12;face=r
			clip=["count","inspect","count","show_find" if not site.get("loot",{}).is_empty() else "scratch","rummage"][posmod(floori(time/8.),5)]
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
	var armed:=act in ["guard","patrol","sneak","track","train"] and clip!="signal" or act in ["council","oversee","rite"] and member==1
	return {"act":act,"goal":goal,"face":face,"clip":clip,"rate":rate,"armed":armed}
