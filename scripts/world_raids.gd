class_name WorldRaids
extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Rural=preload("res://scripts/ai_rural.gd")
const Watch=preload("res://scripts/civic_watch.gd")
const Kinds=preload("res://scripts/raid_kinds.gd")
const INTERVAL:=420.0
const LONGEST_RESPITE:=3600.0
# Men in the field for each point of a band's strength.
const MEN_PER_POINT:=6
const RANGE:=28
const WALLS:=["palisade","stonewall","reinforced_wall","woodgate","gatehouse"]
const SCREEN_REACH:=9.0

## What the town should do next, given what it already has. A town with a
## palisade is never told to build one.
static func advice(guard:Dictionary)->String:
	if int(guard.get("walls",0))>0 and not guard.get("ring",false):
		return "The wall ring still has an opening: close it, or station soldiers in the town."
	if guard.get("ring",false):
		return "The ring held only part of the band: man a tower on their road or station soldiers in the town."
	if guard.get("guarded",false):
		return "One tower is not enough here: close a palisade ring or station soldiers in the town."
	return "Build a palisade and a manned watchtower, or keep warriors in the town."

## Defenders who almost hold lose little; an open town loses the full share.
static func loss_share(base:float,guard:Dictionary)->float:
	var pressure:=maxf(1.0,float(guard.get("pressure",1)))
	return base*clampf((pressure-float(guard.get("strength",0)))/pressure,0.25,1.0)

## Saves from before losses were counted still remember recent hits.
static func losses_before(town:Dictionary)->int:
	if town.has("raidLossesInRow"):return int(town.raidLossesInRow)
	return mini(3,int(town.get("civicRaidV1",{}).get("hits",0)))

static func distance(a: Dictionary,b: Dictionary) -> int:
	return absi(int(a.c)-int(b.c))+absi(int(a.r)-int(b.r))

static func defence(state: Dictionary,town: Dictionary,age: int,raid: Dictionary={}) -> Dictionary:
	Aside.breathe()
	var owner:=Watch.source_at(state,town)
	var hall := Vector2.ZERO
	for b: Dictionary in town.economy.buildings:
		if b.type=="hall":
			hall=Vector2(float(b.get("x",0)),float(b.get("z",0)))
			break
	var direction:=Vector2(float(raid.get("fc",town.c))-float(town.c),float(raid.get("fr",town.r))-float(town.r))
	var approach:=hall+direction.normalized()*70.
	var guarded := false
	var walls := 0
	var screened := false
	for b: Dictionary in town.economy.buildings:
		if b.type in WALLS and b.get("ready",false) and float(b.get("hp",1))>0.:
			walls+=1
			var piece:=Vector2(float(b.get("x",0)),float(b.get("z",0)))
			if direction!=Vector2.ZERO and piece.distance_to(Geometry2D.get_closest_point_to_segment(piece,hall,approach))<=SCREEN_REACH:screened=true
	for b: Dictionary in town.economy.buildings:
		if b.type not in ["watchtower","stonetower","keep","gatehouse"] or not b.get("ready",false) or b.get("disabled",false) or float(b.get("hp",0))<=0.:continue
		var point:=Vector2(float(b.get("x",0)),float(b.get("z",0)))
		var reach:=31. if b.type in ["stonetower","keep","gatehouse"] else 25.
		var on_route:=point.distance_to(Geometry2D.get_closest_point_to_segment(point,hall,approach))<=reach if direction!=Vector2.ZERO else point.distance_to(hall)<=reach
		if on_route and float(b.get("assigned",0))>=.75:
			guarded=true
			break
	var present: Dictionary={}
	for army: Dictionary in state.get("armies",[]):
		if int(army.team)==int(town.team) and army.get("embarked")==null and distance(town,army)<=1:
			present[int(army.get("id",0))]=true
	var men:=0
	for unit: Dictionary in state.get("units",[]):
		if int(unit.team)!=int(town.team) or float(unit.get("hp",0))<=0. or unit.kind=="scout":continue
		var post: Variant=unit.get("garrison")
		if post is Dictionary:
			if int(post.get("c",-1))==int(town.c) and int(post.get("r",-1))==int(town.r):men+=1
		elif present.has(int(unit.get("armyId",0))):men+=1
	var ring: bool=town.get("civicWallClosedV2",town.get("perimeterIntegrity",{}).get("closed",false))
	var civic:=Watch.patrol_strength(owner,town)
	if raid.get("kind","")=="night":civic=floori(civic*.5)
	var pressure:=int(raid.get("pressure",Watch.raid_pressure(state,owner,age)))
	# Trained field units are stronger than civic patrols, but civilian
	# watch alone can only fully repel small bands.
	var organized:bool=raid.get("capital_assault",false)
	# A lone tower covers one approach, not the entire capital. A standing
	# enclosure connects the defenders; a large army can still substitute.
	# An unfinished ring helps only where it stands across the band's road.
	var support: int=(3 if ring else 1 if screened else 0)+(1 if guarded else 0) if organized else 0
	var hero_power := 0 if organized else clampi(int(raid.get("heroCoverV1",{}).get("power",0)),0,6)
	var strength:=men*2+civic+support+hero_power
	var full: bool=(guarded and not organized) or strength>=pressure
	return {"strength":strength,"walls":walls,"guarded":guarded,"support":support+civic,"full":full,"some":ring or guarded or men>0 or civic>0 or hero_power>0,"civic":civic,"military":men,"pressure":pressure,"ring":ring,"organized":organized}

## Seconds until the next band arrives, or -1.
static func arrival(state: Dictionary,town: Dictionary) -> int:
	var soonest:=-1
	for raid: Dictionary in state.get("raidsV276",[]):
		if int(raid.to)!=int(town.id):continue
		var eta:=maxi(0,ceili(float(raid.start)+float(raid.eta)-float(state.time)))
		if soonest<0 or eta<soonest:soonest=eta
	return soonest

static func warning(state: Dictionary,town: Dictionary) -> String:
	for raid: Dictionary in state.get("raidsV276",[]):
		if int(raid.to)!=int(town.id):continue
		var eta := maxi(0,ceili(float(raid.start)+float(raid.eta)-float(state.time)))
		if raid.get("capital_assault",false):
			return "The capital will be attacked in about %d s. Close the wall ring or bring a larger army into the town." % eta
		return "A raiding band arrives in about %d s. Check the town watch's coverage; against a stronger band, man a tower or bring an army to help." % eta
	return ""

# fight(raid,town,site,guard) may take over a raid that meets soldiers. It
# returns true when a real battle has begun; settle() then reports its end.
static func tick(state: Dictionary,dt: float,peace: bool,fight:=Callable()) -> Array:
	Aside.breathe()
	var messages: Array=[]
	if not state.has("raidsV276"):state.raidsV276=[]
	if state.has("residentRaidTail"):
		var tail: Array = state.residentRaidTail
		while not tail.is_empty() and float(tail[0].get("retired",0))+6 < float(state.time):
			tail.pop_front()
	if peace:return messages
	messages.append_array(Kinds.return_camps(state))
	for city:Dictionary in state.get("cities",[]):
		if int(city.team)!=0 or not Watch.capital_alarm(state,city) or city.get("civicWallClosedV2",false) or city.get("civicWallNoticeV2",false):continue
		if float(city.get("civicWallNoticeCheckAtV2",0.0))>float(state.time):continue
		city.civicWallNoticeCheckAtV2=float(state.time)+45.0
		if not state.get("landmarks",[]).any(func(site):return Watch.distance(city,site)<=Watch.CAPITAL_RAID_RANGE and is_raider(site)):continue
		city.civicWallNoticeV2=true
		messages.append({"warn":true,"text":"At the end of the Stone Age larger bands threaten the capital. Close the palisade ring; the town watch alone is not enough."})
	for landmark in state.get("landmarks",[]):
		if not is_raider(landmark):continue
		landmark.raidClockV276=float(landmark.get("raidClockV276",Discoveries.text_hash(str(landmark.id)+"r")*INTERVAL))+dt
		var travelling:=false
		for raid in state.raidsV276:
			if raid.from==landmark.id:travelling=true;break
		if float(landmark.raidClockV276)<INTERVAL or travelling:continue
		var target: Dictionary={};var site:Dictionary={};var best:=1000;var travel_distance:=0
		for city in state.cities:
			if city.get("districtOf")!=null or float(city.get("raidRecoveryUntil",0))>float(state.time):continue
			if float(state.time)-float(city.get("foundedAt",0.0))<Watch.NEW_TOWN_GRACE:continue
			var occupied:=false
			for raid in state.raidsV276:
				if raid.to==city.id:occupied=true;break
			if occupied:continue
			for candidate:Dictionary in Watch.rural_contexts(city):
				var d:=distance(candidate,landmark)
				var organized:=Watch.capital_assault(state,city,candidate)
				if d>(Watch.CAPITAL_RAID_RANGE if organized else RANGE):continue
				# A nearby late-era capital is worth seeking out, but
				# do not skip a much closer settlement across the map.
				var priority:=d-(7 if organized else 0)
				if priority>=best:continue
				target=city;site=candidate;best=priority;travel_distance=d
		if target.is_empty():continue
		landmark.raidClockV276=0
		var eta:=90+travel_distance*6;var age:=clampi(int(state.ages[int(target.team)]),0,6)
		var organized:=Watch.capital_assault(state,target,site)
		var pressure:=maxi(6,Watch.raid_pressure(state,target,age)) if organized else Watch.raid_pressure(state,target,age)
		var raid:Dictionary={"id":str(landmark.id)+"@"+str(floori(float(state.time)+0.5)),"from":landmark.id,"to":target.id,"start":state.time,"eta":eta,"fc":landmark.c,"fr":landmark.r,"age":age,"men":pressure,"pressure":pressure,"capital_assault":organized,"target_c":site.c,"target_r":site.r}
		Kinds.shape(state,raid,landmark,target,Kinds.choose(state,landmark,target,float(eta)))
		state.raidsV276.append(raid)
		Watch.remember(target,raid,float(state.time))
		if int(target.team)==0:
			var alert:=Kinds.alert(raid,raid_label(target,site),int(raid.pressure)*MEN_PER_POINT)
			if organized and not target.get("civicWallClosedV2",false):alert+=" The capital's wall ring is open."
			messages.append({"warn":true,"text":alert,"city":int(target.id),"notice_id":"raider:"+str(raid.id)+":warn","notice_kind":"ransom" if raid.has("ransom") else "raid","raid_id":str(raid.id),"c":int(site.c),"r":int(site.r)})
	for raid in state.raidsV276.duplicate():
		if float(state.time)-float(raid.start)<float(raid.eta):continue
		state.raidsV276.erase(raid)
		var town: Dictionary={}
		for city in state.cities:
			if city.id==raid.to:town=city;break
		if town.is_empty():continue
		var site:=raid_site(town,raid)
		raid.tc=site.c;raid.tr=site.r;raid.retired=state.time
		if not state.has("residentRaidTail"):state.residentRaidTail=[]
		state.residentRaidTail.append(raid)
		var age:=int(raid.get("age",0));var guard:=defence(state,site,age,raid)
		if fight.is_valid() and int(town.team)==0 and int(guard.military)>0 and fight.call(raid,town,site,guard):
			town.raidRecoveryUntil=float(state.time)+INTERVAL
			messages.append({"warn":true,"text":"Battle at %s: your soldiers meet the raiding band." % raid_label(town,site),"city":int(town.id),"notice_id":"raider:"+str(raid.id)+":battle","notice_kind":"raid","c":int(site.c),"r":int(site.r)})
			continue
		messages.append_array(settle(state,raid,town,site,guard))
	return messages

## A rival's soldiers learn from a fight with bandits just as the player's do in the
## battle he sees: about as much as the same number of beaten men would teach them.
static func seasoned(state:Dictionary,site:Dictionary,team:int,pressure:int,won:bool)->void:
	var here:Array=state.get("armies",[]).filter(func(a):return int(a.team)==team and a.get("embarked")==null and distance(site,a)<=1 and state.units.any(func(u):return int(u.team)==team and int(u.get("armyId",0))==int(a.get("id",0)) and float(u.get("hp",0))>0.))
	if here.is_empty():return
	var earned:=(100.+minf(150.,pressure*MEN_PER_POINT*.8)*25.)*(1. if won else .4)/here.size()
	for army:Dictionary in here:
		army.xp=minf(ArmyExperience.xp_for_level(10),float(army.get("xp",0) if army.get("xp")!=null else 0.)+minf(1500.,earned))
		ArmyExperience.sync_army_stats(state,army)

static func settle(state:Dictionary,raid:Dictionary,town:Dictionary,site:Dictionary,guard:Dictionary)->Array:
	Aside.breathe()
	var messages:Array=[]
	var age:=int(raid.get("age",0))
	var earlier:=losses_before(town)
	Watch.remember(town,raid,float(state.time),not guard.full)
	# A second camp cannot immediately dispatch against the same town.
	var small:=float(town.economy.realms[town.team].get("pop",0))<12
	# A town that has just been stripped has little left to take. Each loss
	# in a row doubles the respite, and the first successful defence ends it.
	var losses:=0 if guard.full else earlier+1
	town.raidLossesInRow=losses
	town.raidRecoveryUntil=float(state.time)+minf(LONGEST_RESPITE,(900. if small else INTERVAL)*pow(2.,maxi(0,losses-1)))
	if int(town.team)>0 and int(guard.military)>0:seasoned(state,site,int(town.team),int(raid.get("pressure",1)),bool(guard.full))
	if guard.full:
		preload("res://scripts/city_culture.gd").remember(town,"defence",float(state.time))
		if int(town.team)==0:messages.append({"text":"A raiding band was beaten back near "+raid_label(town,site)+".","city":int(town.id),"notice_id":"raider:"+str(raid.id)+":result","notice_kind":"raid_result","c":int(site.c),"r":int(site.r)})
		if raid.has("heroCoverV1"):
			var h:=preload("res://scripts/hero_campaign.gd").hero_for(state,int(raid.heroCoverV1.get("id",-1)))
			var earned:={}
			if not h.is_empty() and not raid.get("capital_assault",false):
				earned=preload("res://scripts/hero_progression.gd").reward(h,"raid:"+str(raid.id),"quest",int(raid.get("pressure",1)))
			if int(town.team)==0:
				var success:=TranslationServer.translate("%s helped turn back the band of thieves.") % str(raid.heroCoverV1.name)
				if int(earned.get("earned",0))>0:success+=" +%d XP." % int(earned.earned)
				messages.append({"text":success,"city":int(town.id),"notice_id":"hero:"+str(raid.id)+":defended","notice_kind":"hero_result","c":int(site.c),"r":int(site.r)})
		for landmark in state.landmarks:
			if landmark.id==raid.from:landmark.raidClockV276=-INTERVAL*0.5;break
		return messages
	var share:=.12 if guard.some else .25
	if small:
		share=.08 if guard.some and not raid.get("capital_assault",false) else minf(.15,share)
	share=loss_share(share,guard)
	var realm: Dictionary=town.economy.realms[town.team];var resources: Dictionary=realm.resources
	var keys: Array=["bread","wood","stone","gold"]
	if age>=1:keys.append_array(["bronze","copper"])
	if age>=2:keys.append_array(["iron","weapons"])
	var taken:=PackedStringArray()
	var camp:=Kinds.camp_of(state,raid)
	if Kinds.kind(raid)=="cattle":
		taken=Kinds.drive_off(town,camp,share)
		keys=[]
	var booty:={}
	for key in keys:
		var amount:=mini((60+age*30)*(3 if key=="gold" else 1),floori(float(resources.get(key,0))*share))
		if amount>0:resources[key]=float(resources[key])-amount;booty[key]=amount;taken.append("%d %s" % [amount,TranslationServer.translate(str(preload("res://data/economy.json").data.resource_names.get(key,key)))])
	Kinds.store(camp,booty)
	var captive: bool=not guard.some and not small
	if captive:realm.pop-=1
	if int(town.team)==0:
		var goods: String=", ".join(taken) if not taken.is_empty() else "there was nothing to take"
		messages.append({"warn":true,"text":"Bandits plundered "+raid_label(town,site)+": "+goods+(" and took one resident captive" if captive else "")+". "+advice(guard),"city":int(town.id),"notice_id":"raider:"+str(raid.id)+":result","notice_kind":"raid_result","c":int(site.c),"r":int(site.r)})
	return messages

static func is_raider(site:Dictionary)->bool:
	return Discoveries.village_type(site)=="raiders" and not site.get("destroyedV276",false) and site.get("raiderV280",true)!=false

static func raid_site(town:Dictionary,raid:Dictionary)->Dictionary:
	var c:=int(raid.get("target_c",town.c))
	var r:=int(raid.get("target_r",town.r))
	var match_key:="%d:%d" % [c,r]
	return town if c==int(town.c) and r==int(town.r) else town.get("districts",{}).get(match_key,town)

static func raid_label(town:Dictionary,site:Dictionary)->String:
	if not site.has("districtOf"):return str(town.name)
	return str(town.name)+location_suffix(town,site)

# The simulation and the map button use zero-based cells, the HUD starts at 1.
static func location_suffix(town:Dictionary,site:Dictionary)->String:
	var kind:=""
	if site.has("economy") and site.economy.has("buildings"):
		kind=Rural.village_kind(town,site)
	if kind.is_empty():kind="District"
	return TranslationServer.translate(" · %s (%d, %d)") % [TranslationServer.translate(kind),int(site.c)+1,int(site.r)+1]

# Old saves contain already formatted messages in both the notice board and
# the event log. Only rewrite the exact former label, never the map target.
static func restore_labels(state:Dictionary)->void:
	var old:RegEx
	for entries:Array in [state.get("townNoticeBoardV1",{}).get("items",[]),state.get("events",[])]:
		for entry:Variant in entries:
			if not entry is Dictionary:continue
			var message:=str(entry.get("text",""))
			if not " nearby village (" in message:continue
			if old==null:old=RegEx.create_from_string(" nearby village [(]([0-9]+), ([0-9]+)[)]")
			var found:=old.search(message)
			if found==null:continue
			var c:=int(found.get_string(1))
			var r:=int(found.get_string(2))
			var key:="%d:%d"%[c,r]
			for town:Dictionary in state.get("cities",[]):
				if not message.left(found.get_start()).ends_with(str(town.name)):continue
				var site:Dictionary=town.get("districts",{}).get(key,{"c":c,"r":r})
				entry.text=message.replace(found.get_string(),location_suffix(town,site))
				break

static func position(state: Dictionary,raid: Dictionary) -> Dictionary:
	var town: Dictionary={}
	for city in state.cities:
		if city.id==raid.to:town=city;break
	if town.is_empty():return {}
	town=raid_site(town,raid)
	var t:=clampf((float(state.time)-float(raid.start))/float(raid.eta),0,1)
	return {"c":lerpf(float(raid.fc),float(town.c),t),"r":lerpf(float(raid.fr),float(town.r),t),"heading":atan2(float(town.c)-float(raid.fc),float(town.r)-float(raid.fr))}
