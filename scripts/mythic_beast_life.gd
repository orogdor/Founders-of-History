extends RefCounted
## Koletiste loomulik elu oma pesa ümber (detailvaade). Ainult välimus: simulatsiooni olekut,
## rünnakuid ega tulemusi see ei muuda; saagiks on ainult vaates nähtav jänes (mängu ulukivarusid
## ei puututa). Iga liik elab oma päevarütmis (üks mängutund = üks mänguminut, nagu külades).
##
## - hunt: päeval puhkab kari koopa ees (üks valvab, noored mängivad, teised puhastavad karva);
##   öösel jahib: välja hiilimine, varitsus, ajujaht, saak või ebaõnnestumine, söömine, tagasitulek, ulgumine;
## - grifoon ja harpia: tiirutavad kõrgel, sukelduvad jänesele, viivad saagi pessa ja söövad;
##   pesas puhastavad sulgi ja valvavad, öösel magavad;
## - ükssarvik ja metsavaim: rändavad aeglaselt paigast paika, söövad või hoolitsevad taimede eest,
##   tõstavad vahel pea ja kuulatavad; ükssarvik puhkab öösel;
## - sookoll: varitseb paigal, hiilib, sööstab joogile tulnud jänese peale (vahel see pääseb);
## - draakon: magab aarde peal, ärkab, möirgab leegiga, lendab vabalt oma maa-ala kohal ja jahib
##   kitsekarja: sukeldub, haarab kitse küünistesse, viib aarde juurde ja sööb (vahel kari pääseb);
## - kivigargui: magab pikalt, ärkab, vaatab ringi ja astub mõne sammu.
##
## plan() tagastab: at (Vector2, pesa keskpunkti suhtes), alt (kõrgus maast), clip, rate,
## dir (Vector2, kuhu vaatab), valikuliselt prey: üks saakloom või nende loend
## {kind (hare/goat), at, state (graze/run/carried/carcass), visible, dir}.

const KINDS:=["wolf","griffin","harpy","unicorn","forest_spirit","bog_beast","dragon","stone_golem"]
const HUNT_CYCLE:=150.0
const DEN:=Vector2(0,4.5)   # pesa/koopa esine (pesa keskpunkti suhtes)

static func handles(kind: String) -> bool:
	return kind in KINDS

static func hour(time: float) -> float:
	return fposmod(8.0+time/60.0,24.0)

## Korduv pseudojuhuslik arv 0..1 (sama sisend annab alati sama tulemuse).
static func noise(a: int,b: int) -> float:
	var h: int=((a*73856093)^(b*19349663))&0x7fffffff
	h=(h*2654435761)&0xffffffff
	h=h^(h>>15)
	return float(h&0xffff)/65535.0

static func plan(site: Dictionary,member: int,time: float,open: Callable) -> Dictionary:
	match str(site.kind):
		"wolf":return wolf(site,member,time,open)
		"griffin":return sky(site,member,time,open,{"radius":24.0,"alt":16.0,"speed":6.0,"cycle":110.0})
		"harpy":return sky(site,member,time,open,{"radius":13.0,"alt":8.0,"speed":5.0,"cycle":80.0})
		"unicorn":return grazer(site,member,time,open,{"dwell":22.0,"move":9.0,"range":10.0,"rate":0.6,"rests":true})
		"forest_spirit":return grazer(site,member,time,open,{"dwell":16.0,"move":12.0,"range":12.0,"rate":0.45,"rests":false})
		"bog_beast":return ambusher(site,member,time,open)
		"dragon":return dragon(site,member,time,open)
		"stone_golem":return sleeper(site,member,time,false)
	return {"at":DEN,"clip":"idle","rate":1.0,"dir":Vector2(0,1)}

## Võtmeasendid [{t, at, clip, rate, alt, face}]: asukoht liigub võtmete vahel ühtlaselt,
## tegevus (clip) on eelmise võtme oma. dir: liikumise suund või face poole.
static func sample(keys: Array,t: float) -> Dictionary:
	for i in keys.size()-1:
		var a: Dictionary=keys[i];var b: Dictionary=keys[i+1]
		if t<float(b.t):return between(a,b,clampf((t-float(a.t))/maxf(0.001,float(b.t)-float(a.t)),0.0,1.0))
	return between(keys[-1],keys[-1],0.0)

static func between(a: Dictionary,b: Dictionary,f: float) -> Dictionary:
	var from: Vector2=a.at;var to: Vector2=b.at
	var at:=from.lerp(to,f)
	var out:={"at":at,"alt":lerpf(float(a.get("alt",0.0)),float(b.get("alt",0.0)),f),"clip":str(a.clip),"rate":float(a.get("rate",1.0)),"dir":Vector2.ZERO}
	if from.distance_to(to)>0.25:out.dir=(to-from).normalized()
	elif a.has("face") and (a.face as Vector2).distance_to(at)>0.01:out.dir=((a.face as Vector2)-at).normalized()
	return out

static func clear(open: Callable,points: Array) -> bool:
	for p: Vector2 in points:
		if not open.call(p):return false
	return true

# --- hunt -----------------------------------------------------------------------------------

static func wolf(site: Dictionary,member: int,time: float,open: Callable) -> Dictionary:
	var n:=maxi(1,(site.members as Array).size())
	var rest:=DEN+Vector2(cos(member*2.39),sin(member*2.39))*(1.6+0.55*(member%3))
	# jaht algab ainult öösel alanud tsükli algusest (pooleli tsükkel lõpetatakse ka koidu järel)
	var hunt:=wolf_hunt(site,member,time,open,rest)
	if not hunt.is_empty():return hunt
	return wolf_rest(site,member,time,rest)

static func wolf_rest(site: Dictionary,member: int,time: float,rest: Vector2) -> Dictionary:
	var n:=maxi(1,(site.members as Array).size())
	# päeval (või kui jahimaad pole): puhkus koopa ees; vahimees vahetub iga 2 minuti järel
	var shift:=fposmod(time+float(site.id)*13.0,120.0)
	var watch:=posmod(floori((time+float(site.id)*13.0)/120.0)+int(site.id),n)
	if member==watch:
		var post:=DEN+Vector2(0,2.6)
		if shift<3.0:return {"at":rest.lerp(post,shift/3.0),"clip":"walk","rate":0.7,"dir":(post-rest).normalized() if post.distance_to(rest)>0.1 else Vector2(0,1)}
		if shift>117.0:return {"at":post.lerp(rest,(shift-117.0)/3.0),"clip":"walk","rate":0.7,"dir":(rest-post).normalized() if post.distance_to(rest)>0.1 else Vector2(0,1)}
		return {"at":post,"clip":"alert","rate":0.8,"dir":Vector2(sin(time*0.21),1.0).normalized()}
	var play:=fposmod(time+float(site.id)*7.0,60.0)
	if n>=4 and member>=n-2 and play<16.0:
		# noored mängivad: ajavad teineteist ringiratast taga (jooksevad kohale ja tagasi)
		var angle:=time*1.7+(0.0 if member==n-1 else 1.1)
		var at:=DEN+Vector2(3.2,1.0)+Vector2(cos(angle),sin(angle))*2.2
		var blend:=clampf(minf(play,16.0-play)/2.0,0.0,1.0)
		return {"at":rest.lerp(at,blend),"clip":"run","rate":0.8,"dir":Vector2(-sin(angle),cos(angle))}
	var groom:=fposmod(time*0.7+member*13.0,47.0)<9.0
	return {"at":rest,"clip":"forage" if groom else "rest","rate":0.7,"dir":(rest-DEN).normalized()}

## Jahisuund: proovib 8 suunda, kuni kogu jahitee on kuival maal ja ruudu sees.
static func hunt_line(site: Dictionary,cycle: int,open: Callable) -> Dictionary:
	var start:=noise(int(site.id),cycle)*TAU
	for i in 8:
		var dir:=Vector2.from_angle(start+i*TAU/8.0)
		var line:=chase_points(dir)
		if clear(open,[line.stalk,line.p0,line.p1,line.p2,line.p3,(line.p3 as Vector2)+dir*14.0]):
			line["dir"]=dir;return line
	return {}

static func chase_points(dir: Vector2) -> Dictionary:
	var p0:=DEN+dir*24.0
	var p1:=p0+dir.rotated(0.6)*11.0
	var p2:=p1+dir.rotated(-0.5)*12.0
	return {"stalk":DEN+dir*12.0,"p0":p0,"p1":p1,"p2":p2,"p3":p2+dir.rotated(0.35)*9.0}

static func wolf_hunt(site: Dictionary,member: int,time: float,open: Callable,rest: Vector2) -> Dictionary:
	var shift:=float(posmod(int(site.id)*37,int(HUNT_CYCLE)))
	var cycle:=floori((time+shift)/HUNT_CYCLE)
	var u:=time+shift-cycle*HUNT_CYCLE
	var start_hour:=hour(time-u)
	if start_hour>=6.0 and start_hour<18.0:return {}
	var line:=hunt_line(site,cycle,open)
	if line.is_empty():return {}
	var dir: Vector2=line.dir;var lat:=Vector2(-dir.y,dir.x)
	var side:=1.0 if member%2==1 else -1.0
	var form:=-dir*(1.4*member)+lat*side*(0.0 if member==0 else 0.9+0.35*member)
	var p0: Vector2=line.p0;var p1: Vector2=line.p1;var p2: Vector2=line.p2;var p3: Vector2=line.p3
	var caught:=noise(int(site.id)+11,cycle)>0.33
	var start: Vector2=wolf_rest(site,member,time-u,rest).at
	var finish: Vector2=wolf_rest(site,member,time-u+HUNT_CYCLE,rest).at
	var keys:=[
		{"t":0.0,"at":start,"clip":"walk","rate":0.9},                     # kari lahkub koopast
		{"t":20.0,"at":(line.stalk as Vector2)+form,"clip":"walk","rate":0.45},  # hiilimine madalal
		{"t":33.0,"at":p0-dir*7.0+form*0.6,"clip":"run","rate":1.3},        # ajujaht
		{"t":36.0,"at":p1-dir*2.0+form*0.5,"clip":"run","rate":1.3},
		{"t":39.0,"at":p2-dir*1.5+form*0.5,"clip":"run","rate":1.3},
	]
	if caught:
		var ring:=p3+Vector2.from_angle(member*1.9)*(1.2+0.25*(member%2)) if member<5 else p3+Vector2.from_angle(member*1.3)*3.4
		keys.append_array([
			{"t":41.5,"at":p3-dir*0.9 if member==0 else p3+form*0.4,"clip":"attack" if member==0 else "run","rate":1.0},
			{"t":43.5,"at":ring,"clip":"feed" if member<5 else "idle","rate":0.9,"face":p3},   # söövad saaki
			{"t":82.0,"at":ring,"clip":"walk","rate":0.8},
			{"t":108.0,"at":rest,"clip":"howl","rate":1.0,"face":rest*2.0-DEN},     # ulg koopa ees
			{"t":116.0,"at":rest,"clip":"rest","rate":0.7},
			{"t":HUNT_CYCLE-3.0,"at":rest,"clip":"walk","rate":0.7},
			{"t":HUNT_CYCLE,"at":finish,"clip":"rest"}])
	else:
		keys.append_array([
			{"t":41.5,"at":p3+form*0.6,"clip":"idle","rate":1.3,"face":p3+dir*10.0},   # jänes pääses: hingeldavad
			{"t":52.0,"at":p3+form*0.6,"clip":"walk","rate":0.75},
			{"t":84.0,"at":rest,"clip":"rest","rate":0.7},
			{"t":HUNT_CYCLE-3.0,"at":rest,"clip":"walk","rate":0.7},
			{"t":HUNT_CYCLE,"at":finish,"clip":"rest"}])
	var out:=sample(keys,u)
	if member==0:
		var hare_keys:=[{"t":0.0,"at":p0,"clip":"graze"},{"t":33.0,"at":p0,"clip":"run"},{"t":36.0,"at":p1,"clip":"run"},{"t":39.0,"at":p2,"clip":"run"},
			{"t":41.6,"at":p3,"clip":"run"},{"t":44.5,"at":p3+dir*14.0,"clip":"gone"}]
		var hare:=sample(hare_keys,u)
		var visible:=u>=6.0 and (u<82.0 if caught else u<44.4)
		var state:="carcass" if caught and u>=41.7 else "run" if hare.clip=="run" else "graze"
		out["prey"]={"at":p3 if state=="carcass" else hare.at,"state":state,"visible":visible,"dir":hare.dir if hare.dir!=Vector2.ZERO else lat}
	return out

## Lendav kütt: tõuseb pesast, tiirutab, sukeldub jänesele, viib saagi pessa ja sööb.
static func sky(site: Dictionary,member: int,time: float,open: Callable,p: Dictionary) -> Dictionary:
	var nest:=Vector2(0,3)+Vector2.from_angle(member*2.1)*(1.6+0.6*member)
	var cycle: float=p.cycle
	var shift:=member*31.0+float(site.id)*11.0
	var k:=floori((time+shift)/cycle);var u:=time+shift-k*cycle
	var h:=hour(time-u)   # tsükli alguse tund: lend lõpetatakse pesas, ei katke õhus
	if h>=20.0 or h<5.5:return {"at":nest,"clip":"rest" if str(site.kind)=="griffin" else "sleep","rate":0.7,"dir":(nest-Vector2(0,3)).normalized()}
	var radius: float=p.radius;var high: float=p.alt
	var turn:=float(p.speed)/radius*(1.0 if member%2==0 else -1.0)
	var start:=noise(int(site.id)*7+member,k)*TAU
	var soar_end:=cycle-34.0
	var circle:=func(t: float)->Vector2:return Vector2(0,3)+Vector2.from_angle(start+turn*t)*radius
	var kill:=Vector2(0,3)+((circle.call(soar_end) as Vector2)-Vector2(0,3))*0.7
	var hunting: bool=noise(int(site.id)*13+member,k)>0.35 and open.call(kill) and open.call(kill+Vector2(4,0)) and open.call(kill+Vector2(16,0))
	var miss:=noise(int(site.id)*17+member,k)>0.72   # saak pääseb
	if not hunting:
		# pesas: puhastab sulgi, valvab, vaatab ringi
		var beat:=fposmod(u,23.0)
		var look:=Vector2.from_angle(member*2.1+sin(time*0.17)*0.8)
		return {"at":nest,"clip":"forage" if beat<9.0 else "idle" if beat<18.0 else "alert","rate":0.9,"dir":look}
	var out: Dictionary
	if u<8.0:
		var f:=u/8.0
		out={"at":nest.lerp(circle.call(8.0),f),"alt":high*f,"clip":"fly","rate":1.0}
		out["dir"]=((circle.call(8.0) as Vector2)-nest).normalized()
	elif u<soar_end:
		var angle:=start+turn*u
		out={"at":circle.call(u),"alt":high+0.6*sin(u*0.7),"clip":"glide" if fposmod(u+member*3.0,9.0)>5.0 else "fly","rate":0.8,"dir":Vector2.from_angle(angle+PI*0.5*signf(turn))}
	elif u<soar_end+5.0:
		var f:=(u-soar_end)/5.0
		var from: Vector2=circle.call(soar_end)
		out={"at":from.lerp(kill,f),"alt":lerpf(high,0.4,f*f),"clip":"dive","rate":1.0,"dir":(kill-from).normalized()}
	elif u<soar_end+6.2:
		out={"at":kill,"alt":0.4,"clip":"attack","rate":1.2,"dir":(kill-(circle.call(soar_end) as Vector2)).normalized()}
	elif u<soar_end+16.0:
		var f:=(u-soar_end-6.2)/9.8
		out={"at":kill.lerp(nest,f),"alt":4.0*sin(PI*f),"clip":"fly","rate":1.1,"dir":(nest-kill).normalized()}
	else:
		out={"at":nest,"alt":0.0,"clip":"alert" if miss else "feed","rate":0.9,"dir":(nest-kill).normalized()}
	# jänes sööb rohtu, märkab sukelduvat kütti ja jookseb: jääb küünistesse või pääseb
	var hare_from:=kill+Vector2(4,0)
	var hare_at:=hare_from
	var running:=false
	var away:=(hare_from-kill).normalized()
	if u>=soar_end+2.5:
		running=true
		if miss:hare_at=hare_from+away*clampf((u-soar_end-2.5)/4.0,0.0,1.0)*12.0
		else:hare_at=hare_from.lerp(kill,clampf((u-soar_end-2.5)/2.7,0.0,1.0))
	var shown:=u>=soar_end-14.0 and (u<soar_end+6.5 if miss else true)
	var state:="run" if running else "graze"
	if not miss and u>=soar_end+5.2:
		state="carried" if u<soar_end+16.0 else "carcass"
		hare_at=kill if state=="carried" else nest+(nest-kill).normalized()*0.7
	out["prey"]={"at":hare_at,"state":state,"visible":shown,"dir":away if miss and running else (kill-hare_from).normalized()}
	return out

## Rahulik rändaja: seisab ja sööb (või hoolitseb taimede eest), tõstab pea, liigub järgmisse paika.
static func grazer(site: Dictionary,member: int,time: float,open: Callable,p: Dictionary) -> Dictionary:
	var dwell: float=p.dwell;var cycle:=dwell+float(p.move)
	var shift:=float(site.id)*5.0
	var k:=floori((time+shift)/cycle);var u:=time+shift-k*cycle
	var offset:=Vector2.ZERO if member==0 else Vector2.from_angle(member*2.4)*(1.8+0.4*member)
	var here:=spot(site,k,open,float(p.range))+offset
	var h:=hour(time)
	var night:=bool(p.rests) and (h>=21.0 or h<5.0)
	if night and u<dwell:return {"at":here,"clip":"rest","rate":0.6,"dir":Vector2.from_angle(member*1.7)}
	if u<dwell:
		var look:=u>dwell*0.6 and u<dwell*0.72
		var clip:="alert" if look else "forage"
		return {"at":here,"clip":clip,"rate":0.8,"dir":Vector2.from_angle(member*1.3+k*0.9)}
	var next:=spot(site,k+1,open,float(p.range))+offset
	var f:=(u-dwell)/float(p.move)
	return {"at":here.lerp(next,f),"clip":"walk","rate":float(p.rate)*(0.7 if night else 1.0),"dir":(next-here).normalized() if next.distance_to(here)>0.1 else Vector2(0,1)}

static func spot(site: Dictionary,k: int,open: Callable,reach: float) -> Vector2:
	for attempt in 4:
		var point:=DEN+Vector2.from_angle(noise(int(site.id),k*5+attempt)*TAU)*(2.0+noise(int(site.id)+3,k*5+attempt)*reach)
		if open.call(point):return point
	return DEN

## Varitseja: passib liikumatult, hiilib lähemale, sööstab joogile tulnud jänese peale.
static func ambusher(site: Dictionary,member: int,time: float,open: Callable) -> Dictionary:
	var cycle:=100.0
	var shift:=member*41.0+float(site.id)*3.0
	var k:=floori((time+shift)/cycle);var u:=time+shift-k*cycle
	var lurk:=DEN+Vector2.from_angle(member*2.3)*(2.0+member)
	var angle:=noise(int(site.id)*3+member,k)*TAU
	var prey_at:=lurk+Vector2.from_angle(angle)*7.0
	if not open.call(prey_at):
		return {"at":lurk,"clip":"idle","rate":0.5,"dir":Vector2.from_angle(angle)}
	var close:=lurk+Vector2.from_angle(angle)*4.0
	var caught:=noise(int(site.id)+5,k*3+member)>0.4
	var keys:=[{"t":0.0,"at":lurk,"clip":"idle","rate":0.45,"face":prey_at},
		{"t":50.0,"at":lurk,"clip":"walk","rate":0.35},
		{"t":62.0,"at":close,"clip":"run","rate":1.4},
		{"t":63.6,"at":prey_at,"clip":"attack" if caught else "idle","rate":1.0,"face":prey_at+(prey_at-lurk)},
		{"t":65.2,"at":prey_at,"clip":"feed" if caught else "idle","rate":0.8,"face":prey_at+(prey_at-lurk)},
		{"t":86.0,"at":prey_at,"clip":"walk","rate":0.5},
		{"t":cycle,"at":lurk,"clip":"idle"}]
	var out:=sample(keys,u)
	var flee:=prey_at+Vector2.from_angle(angle)*12.0
	var hare_keys:=[{"t":0.0,"at":prey_at,"clip":"graze"},{"t":62.4,"at":prey_at,"clip":"run"},{"t":65.0,"at":flee,"clip":"gone"}]
	if caught:hare_keys=[{"t":0.0,"at":prey_at,"clip":"graze"},{"t":62.8,"at":prey_at,"clip":"run"},{"t":63.6,"at":prey_at+Vector2.from_angle(angle)*0.8,"clip":"gone"}]
	var hare:=sample(hare_keys,u)
	var state:="carcass" if caught and u>=63.6 else "run" if hare.clip=="run" else "graze"
	out["prey"]={"at":prey_at+Vector2.from_angle(angle)*0.8 if state=="carcass" else hare.at,"state":state,"visible":u>=44.0 and (u<86.0 if caught else u<65.0),"dir":Vector2.from_angle(angle)}
	return out

## Magaja: magab kaua, ärkab, vaatab ringi, käib tiiru. Draakon möirgab ja teeb lennuringi.
static func sleeper(site: Dictionary,member: int,time: float,flies: bool) -> Dictionary:
	var cycle:=540.0 if flies else 420.0
	var shift:=float(posmod(int(site.id)*97+member*61,int(cycle)))
	var k:=floori((time+shift)/cycle);var u:=time+shift-k*cycle
	var bed:=Vector2(0,2)+Vector2.from_angle(member*2.5)*(0.0 if member==0 else 3.5+member)
	var out_dir:=bed.normalized() if bed.length()>0.1 else Vector2(0,1)
	var wake:=cycle-160.0 if flies else cycle-90.0
	if u<wake:return {"at":bed,"clip":"sleep","rate":0.6,"dir":out_dir}
	var t:=u-wake
	if t<12.0:return {"at":bed,"clip":"alert","rate":0.8,"dir":out_dir.rotated(sin(t*0.6)*0.8)}
	if not flies:
		var step:=bed+out_dir.rotated(0.8)*3.2
		var keys:=[{"t":12.0,"at":bed,"clip":"walk","rate":0.4},{"t":24.0,"at":step,"clip":"idle","rate":0.7,"face":step+out_dir*5.0},
			{"t":36.0,"at":step,"clip":"walk","rate":0.4},{"t":48.0,"at":bed,"clip":"sleep","rate":0.6,"face":bed+out_dir},{"t":90.0,"at":bed,"clip":"sleep"}]
		return sample(keys,t)
	# draakon: tiir ümber aarde, möire leegiga taeva poole, lennuring ja maandumine
	if t<15.0:
		var first:=Vector2(0,2)+out_dir*4.0
		return {"at":bed.lerp(first,(t-12.0)/3.0),"clip":"walk","rate":0.7,"dir":(first-bed).normalized() if first.distance_to(bed)>0.1 else out_dir}
	if t<32.0:
		var angle:=lerpf(0.0,PI,(t-15.0)/17.0)
		var at:=Vector2(0,2)+Vector2.from_angle(out_dir.angle()+angle)*4.0
		return {"at":at,"clip":"walk","rate":0.7,"dir":Vector2.from_angle(out_dir.angle()+angle+PI*0.5)}
	var perch:=Vector2(0,2)+Vector2.from_angle(out_dir.angle()+PI)*4.0
	if t<36.0:return {"at":perch,"clip":"breath","rate":1.0,"dir":perch.normalized() if perch.length()>0.1 else Vector2(0,1),"roar":true}
	var loop_r:=40.0;var turn:=0.16
	var lap:=func(s: float)->Vector2:return Vector2(0,2)+Vector2.from_angle(perch.angle()+turn*s)*loop_r
	if t<44.0:
		var f:=(t-36.0)/8.0
		return {"at":perch.lerp(lap.call(0.0),f),"alt":22.0*f,"clip":"fly","rate":1.0,"dir":((lap.call(0.0) as Vector2)-perch).normalized()}
	if t<124.0:
		var s:=t-44.0
		return {"at":lap.call(s),"alt":22.0+1.5*sin(s*0.4),"clip":"glide" if fposmod(s,10.0)>5.5 else "fly","rate":0.8,"dir":Vector2.from_angle(perch.angle()+turn*s+PI*0.5)}
	if t<136.0:
		var f:=(t-124.0)/12.0
		var from: Vector2=lap.call(80.0)
		return {"at":from.lerp(bed,f),"alt":22.0*(1.0-f)*(1.0-f),"clip":"glide","rate":0.8,"dir":(bed-from).normalized()}
	return {"at":bed,"clip":"idle","rate":0.7,"dir":out_dir}

# --- draakon ------------------------------------------------------------------------------

const DRAGON_CYCLE:=420.0
const DRAGON_ALT:=24.0

## Draakoni päev: uni aarde peal, ärkamine ja tiir ümber aarde, möire leegiga, vaba lend maa-ala
## kohal (kaheksakujuline, kõrgus kõigub) ning jaht kitsekarjale või maandumine. Öösel alanud
## tsükli magab draakon läbi. Tsükkel algab ja lõpeb aarde peal, nii et liikumine on pidev.
static func dragon(site: Dictionary,member: int,time: float,open: Callable) -> Dictionary:
	var shift:=float(posmod(int(site.id)*97+member*151,int(DRAGON_CYCLE)))
	var k:=floori((time+shift)/DRAGON_CYCLE);var u:=time+shift-k*DRAGON_CYCLE
	var hoard:=Vector2(0,2)
	var bed:=hoard+Vector2.from_angle(member*2.5)*(0.0 if member==0 else 3.5+member)
	var out_dir:=bed.normalized() if bed.length()>0.1 else Vector2(0,1)
	var start_hour:=hour(time-u)
	if start_hour>=22.0 or start_hour<5.0:return {"at":bed,"clip":"sleep","rate":0.6,"dir":out_dir}
	if u<110.0:return {"at":bed,"clip":"sleep","rate":0.6,"dir":out_dir}
	if u<122.0:return {"at":bed,"clip":"alert","rate":0.8,"dir":out_dir.rotated(sin(u*0.6)*0.8)}
	var first:=hoard+out_dir*4.0
	if u<125.0:return {"at":bed.lerp(first,(u-122.0)/3.0),"clip":"walk","rate":0.7,"dir":(first-bed).normalized() if first.distance_to(bed)>0.1 else out_dir}
	if u<140.0:
		var angle:=lerpf(0.0,PI,(u-125.0)/15.0)
		return {"at":hoard+Vector2.from_angle(out_dir.angle()+angle)*4.0,"clip":"walk","rate":0.7,"dir":Vector2.from_angle(out_dir.angle()+angle+PI*0.5)}
	var perch:=hoard+Vector2.from_angle(out_dir.angle()+PI)*4.0
	var away:=perch-hoard
	if u<144.0:return {"at":perch,"clip":"breath","rate":1.0,"dir":away.normalized(),"roar":true}
	# vaba lend: kaheksakujuline tiir maa-ala kohal
	var phase:=noise(int(site.id)*5+member,k)*TAU
	var tour:=func(s: float)->Vector2:return hoard+Vector2(sin(0.05*s+phase)*52.0,sin(0.1*s+phase*2.0)*30.0)
	if u<152.0:
		var f:=(u-144.0)/8.0
		var to: Vector2=tour.call(0.0)
		return {"at":perch.lerp(to,f),"alt":DRAGON_ALT*f,"clip":"fly","rate":1.0,"dir":(to-perch).normalized()}
	var herd:=goat_herd(site,member,k,open)
	if u<242.0:
		var s:=u-152.0
		var ahead: Vector2=(tour.call(s+0.5) as Vector2)-(tour.call(s) as Vector2)
		var out:={"at":tour.call(s),"alt":DRAGON_ALT+3.0*sin(s*0.21),"clip":"glide" if fposmod(s,11.0)>6.0 else "fly","rate":0.8,"dir":ahead.normalized() if ahead.length()>0.001 else out_dir}
		if not herd.is_empty():out["prey"]=goats(herd,u)
		return out
	var end: Vector2=tour.call(90.0)
	if herd.is_empty():
		# saaki ei leitud: laskub tagasi aarde peale
		if u<256.0:
			var f:=(u-242.0)/14.0
			return {"at":end.lerp(bed,f),"alt":DRAGON_ALT*(1.0-f)*(1.0-f),"clip":"glide","rate":0.8,"dir":(bed-end).normalized()}
		if u<270.0:return {"at":bed,"clip":"idle","rate":0.7,"dir":out_dir}
		return {"at":bed,"clip":"sleep","rate":0.6,"dir":out_dir}
	var target: Vector2=herd.at;var dir: Vector2=herd.dir
	var above:=target-dir*22.0
	var out: Dictionary
	if u<254.0:
		var f:=(u-242.0)/12.0
		out={"at":end.lerp(above,f),"alt":lerpf(DRAGON_ALT,14.0,f),"clip":"fly","rate":1.1,"dir":(above-end).normalized()}
	elif u<260.0:
		var f:=(u-254.0)/6.0
		out={"at":above.lerp(target,f),"alt":lerpf(14.0,1.2,f*f),"clip":"dive","rate":1.0,"dir":dir}
	elif u<262.0:
		out={"at":target,"alt":1.2,"clip":"attack","rate":1.1,"dir":dir}
	elif u<276.0:
		var f:=(u-262.0)/14.0
		var lift:=10.0*sin(PI*f) if bool(herd.caught) else lerpf(1.2,0.0,f)+9.0*sin(PI*f)
		out={"at":target.lerp(bed,f),"alt":lift,"clip":"fly","rate":1.1,"dir":(bed-target).normalized()}
	elif u<330.0 and bool(herd.caught):
		out={"at":bed,"clip":"feed","rate":0.8,"dir":out_dir}   # sööb saaki aarde juures
	elif u<340.0:
		out={"at":bed,"clip":"idle" if bool(herd.caught) else "alert","rate":0.7,"dir":out_dir}
	else:
		out={"at":bed,"clip":"sleep","rate":0.6,"dir":out_dir}
	out["prey"]=goats(herd,u,bed+out_dir*2.4)
	return out

## Kitsekari (3 looma) kuival lagendikul 30-45 m aarde juurest; jahi õnnestumine on selle tsükli oma.
static func goat_herd(site: Dictionary,member: int,k: int,open: Callable) -> Dictionary:
	if noise(int(site.id)*19+member,k)<0.25:return {}   # seekord ainult lend
	var start:=noise(int(site.id)*23+member,k)*TAU
	for i in 6:
		var angle:=start+i*TAU/6.0
		var at:=Vector2(0,2)+Vector2.from_angle(angle)*(30.0+noise(int(site.id)+member,k*7+i)*15.0)
		var dir:=(at-Vector2(0,2)).normalized().rotated(0.9)   # draakon tuleb külje pealt
		if clear(open,[at,at-dir*22.0,at+dir*14.0,at+dir.rotated(0.8)*14.0,at+dir.rotated(-0.8)*14.0]):
			return {"at":at,"dir":dir,"caught":noise(int(site.id)*29+member,k)>0.3}
	return {}

## Kitsede asukohad: söövad rohtu, pagevad sukelduva draakoni eest; püütu on küünistes ja siis maas.
static func goats(herd: Dictionary,u: float,carcass:=Vector2.ZERO) -> Array:
	var out: Array=[]
	var at: Vector2=herd.at;var dir: Vector2=herd.dir
	for i in 3:
		var home:=at if i==0 else at+Vector2.from_angle(i*2.1+0.4)*1.8
		var flee:=home+dir.rotated([0.0,0.8,-0.8][i])*(1.0 if i==0 and bool(herd.caught) else 14.0)
		var entry:={"kind":"goat","at":home,"state":"graze","visible":u>=112.0 and u<340.0,"dir":Vector2.from_angle(i*1.7+u*0.02)}
		if u>=257.0:
			var f:=clampf((u-257.0)/4.0,0.0,1.0)
			entry.at=home.lerp(flee,f);entry.state="run" if f<1.0 else "graze";entry.dir=(flee-home).normalized()
		if i==0 and bool(herd.caught) and u>=261.0:
			entry.at=home;entry.state="carried" if u<276.0 else "carcass"
			if u>=276.0:entry.at=carcass
		out.append(entry)
	return out
