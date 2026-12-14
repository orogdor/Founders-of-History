class_name WorldRaids
extends RefCounted
const Discoveries=preload("res://scripts/world_discoveries.gd")
const INTERVAL:=420.0
const RANGE:=28

static func distance(a: Dictionary,b: Dictionary) -> int:
	return absi(int(a.c)-int(b.c))+absi(int(a.r)-int(b.r))

static func defence(state: Dictionary,town: Dictionary,age: int,raid: Dictionary={}) -> Dictionary:
	var hall := Vector2.ZERO
	for b: Dictionary in town.economy.buildings:
		if b.type=="hall":
			hall=Vector2(float(b.get("x",0)),float(b.get("z",0)))
			break
	var direction:=Vector2(float(raid.get("fc",town.c))-float(town.c),float(raid.get("fr",town.r))-float(town.r))
	var approach:=hall+direction.normalized()*70.
	var guarded := false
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
	var ring: bool=town.get("perimeterIntegrity",{}).get("closed",false)
	return {"full":guarded or men>=2+age,"some":ring or men>0}

static func warning(state: Dictionary,town: Dictionary) -> String:
	for raid: Dictionary in state.get("raidsV276",[]):
		if int(raid.to)!=int(town.id):continue
		var eta := maxi(0,ceili(float(raid.start)+float(raid.eta)-float(state.time)))
		return "Röövsalk saabub umbes %d s pärast. Mehita valvetorn või too vägi linna." % eta
	return ""

static func tick(state: Dictionary,dt: float,peace: bool) -> Array:
	var messages: Array=[]
	if not state.has("raidsV276"):state.raidsV276=[]
	if state.has("residentRaidTail"):
		var tail: Array = state.residentRaidTail
		while not tail.is_empty() and float(tail[0].get("retired",0))+6 < float(state.time):
			tail.pop_front()
	if peace:return messages
	for landmark in state.get("landmarks",[]):
		if Discoveries.village_type(landmark)!="raiders" or landmark.get("destroyedV276",false):continue
		landmark.raidClockV276=float(landmark.get("raidClockV276",Discoveries.text_hash(str(landmark.id)+"r")*INTERVAL))+dt
		var travelling:=false
		for raid in state.raidsV276:
			if raid.from==landmark.id:travelling=true;break
		if float(landmark.raidClockV276)<INTERVAL or travelling:continue
		var target: Dictionary={};var best:=RANGE+1
		for city in state.cities:
			if city.get("districtOf")!=null or float(city.get("raidRecoveryUntil",0))>float(state.time):continue
			var d:=distance(city,landmark)
			if d>RANGE or d>=best:continue
			var occupied:=false
			for raid in state.raidsV276:
				if raid.to==city.id:occupied=true;break
			if not occupied:target=city;best=d
		if target.is_empty():continue
		landmark.raidClockV276=0
		var eta:=90+best*6;var age:=Discoveries.village_age(state,landmark);var men:=3+age*2
		state.raidsV276.append({"id":str(landmark.id)+"@"+str(floori(float(state.time)+0.5)),"from":landmark.id,"to":target.id,"start":state.time,"eta":eta,"fc":landmark.c,"fr":landmark.r,"age":age,"men":men})
		if int(target.team)==0:messages.append({"warn":true,"text":TranslationServer.translate("%d raiders are heading for %s. About %d s left to staff a watchtower or bring defenders.") % [men,target.name,eta]})
	for raid in state.raidsV276.duplicate():
		if float(state.time)-float(raid.start)<float(raid.eta):continue
		state.raidsV276.erase(raid)
		var town: Dictionary={}
		for city in state.cities:
			if city.id==raid.to:town=city;break
		if town.is_empty():continue
		raid.tc=town.c;raid.tr=town.r;raid.retired=state.time
		if not state.has("residentRaidTail"):state.residentRaidTail=[]
		state.residentRaidTail.append(raid)
		var age:=int(raid.get("age",0));var guard:=defence(state,town,age,raid)
		# A second camp cannot immediately dispatch against the same town.
		var small:=float(town.economy.realms[town.team].get("pop",0))<12
		town.raidRecoveryUntil=float(state.time)+(900. if small else INTERVAL)
		if guard.full:
			preload("res://scripts/city_culture.gd").remember(town,"defence",float(state.time))
			if int(town.team)==0:messages.append({"text":"Röövsalk löödi "+str(town.name)+" juures tagasi."})
			for landmark in state.landmarks:
				if landmark.id==raid.from:landmark.raidClockV276=-INTERVAL*0.5;break
			continue
		var share:=(.08 if guard.some else .15) if small else (.12 if guard.some else .25)
		var realm: Dictionary=town.economy.realms[town.team];var resources: Dictionary=realm.resources
		var keys: Array=["bread","wood","stone","gold"]
		if age>=1:keys.append_array(["bronze","copper"])
		if age>=2:keys.append_array(["iron","weapons"])
		var taken:=PackedStringArray()
		for key in keys:
			var amount:=mini(60+age*30,floori(float(resources.get(key,0))*share))
			if amount>0:resources[key]=float(resources[key])-amount;taken.append("%d %s" % [amount,key])
		var captive: bool=not guard.some and not small
		if captive:realm.pop-=1
		if int(town.team)==0:
			var goods: String=", ".join(taken) if not taken.is_empty() else "midagi polnud võtta"
			messages.append({"warn":true,"text":"Röövlid rüüstasid "+str(town.name)+": "+goods+(" ja viisid ühe elaniku vangi" if captive else "")+". Ehita palisaad/vahitorn või hoia linnas sõdalasi."})
	return messages

static func position(state: Dictionary,raid: Dictionary) -> Dictionary:
	var town: Dictionary={}
	for city in state.cities:
		if city.id==raid.to:town=city;break
	if town.is_empty():return {}
	var t:=clampf((float(state.time)-float(raid.start))/float(raid.eta),0,1)
	return {"c":lerpf(float(raid.fc),float(town.c),t),"r":lerpf(float(raid.fr),float(town.r),t),"heading":atan2(float(town.c)-float(raid.fc),float(town.r)-float(raid.fr))}
