extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const DAY:=1440.0
const NAMES:=["Asta","Arvo","Leena","Existing","Mira","Eero","Aino","Ivo","Helmi","Arne","Lilli","Udo","Silva","Kuno","Eha","Hugo","Alma","Rivo","Hilda","Otto","Iris","Aado","Elna","Uno"]

static func child(person: Dictionary, now: float) -> bool:
	return now<float(person.get("adultAt",-1.0))

static func address_key(door:Vector2i)->String:
	return "%d,%d"%[door.x,door.y]

static func accepts_family(life:Dictionary,occupants:Dictionary,door:Vector2i,family:String)->bool:
	var limit:=int(life.get("unitLimits",{}).get(address_key(door),0))
	if limit<=0:return true
	var existing:Dictionary=occupants.get(door,{})
	return existing.has(family) or existing.size()<limit

static func register_family(life:Dictionary,occupants:Dictionary,door:Vector2i,family:String)->void:
	if not life.get("unitLimits",{}).has(address_key(door)):return
	if not occupants.has(door):occupants[door]={}
	occupants[door][family]=true

# Keep an occupied bed when a new district opens. If a house disappears,
# move its family together whenever the remaining housing has enough space.
static func assign_homes(life: Dictionary) -> void:
	Aside.breathe()
	var free: Dictionary={}
	for door: Array in life.homes:
		var key:=Vector2i(door[0],door[1])
		free[key]=int(free.get(key,0))+1
	var placed := {}
	var remaining := {}
	var occupants:Dictionary={}
	for person: Dictionary in life.people:
		var family:=str(int(person.get("familyId",person.id)))
		var title:Dictionary=life.get("familyHomes",{}).get(family,{})
		if title.is_empty():continue
		var beds:=int(remaining.get(family,title.beds))
		if beds<=0:continue
		var door:=Vector2i(title.door[0],title.door[1])
		if not accepts_family(life,occupants,door,family):continue
		person.home=title.door.duplicate()
		register_family(life,occupants,door,family)
		free[door]=maxi(0,int(free.get(door,0))-1)
		remaining[family]=beds-1
		placed[person.id]=true
	# Families still staying at the town hall can take a vacant rental unit.
	# Keep each family together and leave existing private homes untouched.
	var hall:=Vector2i(life.square[0],life.square[1])
	var waiting_at_hall:Dictionary={}
	for person:Dictionary in life.people:
		if life.get("unitLimits",{}).is_empty():break
		if placed.has(person.id):continue
		var home:Array=person.get("home",[])
		if home.size()!=2 or Vector2i(home[0],home[1])!=hall:continue
		var family:=str(int(person.get("familyId",person.id)))
		if not waiting_at_hall.has(family):waiting_at_hall[family]=[]
		waiting_at_hall[family].append(person)
	for family:String in waiting_at_hall:
		var group:Array=waiting_at_hall[family]
		for door:Vector2i in free:
			if not life.get("unitLimits",{}).has(address_key(door)) or int(free[door])<group.size() or not accepts_family(life,occupants,door,family):continue
			for person:Dictionary in group:
				person.home=[door.x,door.y]
				placed[person.id]=true
				free[door]-=1
			register_family(life,occupants,door,family)
			break
	var waiting: Array=[]
	var relatives: Dictionary={}
	for person: Dictionary in life.people:
		if placed.has(person.id):continue
		var last: Array=person.get("home",[])
		var family:=str(int(person.get("familyId",person.id)))
		if last.size()==2:
			var home:=Vector2i(last[0],last[1])
			if int(free.get(home,0))>0 and accepts_family(life,occupants,home,family):
				free[home]-=1
				register_family(life,occupants,home,family)
				relatives[int(person.get("familyId",person.id))]=home
				continue
		waiting.append(person)
	for person: Dictionary in waiting:
		var family:=str(int(person.get("familyId",person.id)))
		var target: Variant=relatives.get(int(person.get("familyId",person.id)))
		if target==null or int(free.get(target,0))<=0 or not accepts_family(life,occupants,target,family):
			target=null
			for home: Vector2i in free:
				if int(free[home])>0 and accepts_family(life,occupants,home,family):target=home;break
		if target==null:target=Vector2i(life.square[0],life.square[1])
		else:
			free[target]-=1
			register_family(life,occupants,target,family)
		person.home=[int(target.x),int(target.y)]
		relatives[int(person.get("familyId",person.id))]=target

# Families are identified by the founder's resident ID. A resident keeps these
# links when homes, jobs, the population or the formal city districts change.
static func settle(site: Dictionary, life: Dictionary, now: float) -> void:
	Aside.breathe()
	var homes: Dictionary={}
	var present: Dictionary={}
	var identity:=str(int(site.id)) if site.id is float else str(site.id)
	var seed_value:=absi(identity.hash())
	var children:=0
	for person: Dictionary in life.people:present[int(person.id)]=person
	for person: Dictionary in life.people:
		if int(person.get("partnerId",-1))>=0 and not present.has(int(person.partnerId)):person.partnerId=-1
	for person: Dictionary in life.people:
		var home:=Vector2i(person.home[0],person.home[1])
		if not homes.has(home):homes[home]=[]
		var neighbors: Array=homes[home]
		var shared_address:bool=life.get("unitLimits",{}).has(address_key(home))
		if not person.has("familyId"):
			var id:=int(person.id)
			person.familyId=id
			person.givenName=NAMES[posmod(seed_value+id*7,NAMES.size())]
			person.parents=[]
			person.partnerId=-1
			person.adultAt=-1.0
			var partner: Dictionary={}
			var parents: Dictionary={}
			for adult: Dictionary in ([] if shared_address else neighbors):
				if child(adult,now):continue
				if int(adult.partnerId)<0 and int(adult.familyId)==int(adult.id):
					partner=adult
				elif int(adult.partnerId)>=0:
					parents=adult
			if not parents.is_empty() and id%4 in [2,3] and life.people.size()>=6 and (neighbors.size()==2 or id%4==2):
				person.familyId=parents.familyId
				person.parents=[int(parents.id),int(parents.partnerId)]
				person.adultAt=now+DAY*(7+posmod(id,5))
			elif not partner.is_empty():
				person.familyId=partner.familyId
				person.partnerId=int(partner.id)
				partner.partnerId=id
		neighbors.append(person)
		children+=int(child(person,now))
	# Adults from different families may form a new household after moving in
	# together, including residents who have grown up since the previous day.
	for home:Vector2i in homes:
		if life.get("unitLimits",{}).has(address_key(home)):continue
		var group:Array=homes[home]
		var singles:Array=[]
		for person:Dictionary in group:
			if int(person.partnerId)>=0 or child(person,now):continue
			var matched:=false
			for other:Dictionary in singles:
				if int(person.familyId)==int(other.familyId) or int(other.id) in person.parents or int(person.id) in other.parents:continue
				var related:=false
				for parent_id in person.parents:
					if parent_id in other.parents:related=true;break
				if related:continue
				person.partnerId=int(other.id);other.partnerId=int(person.id)
				person.formerFamily=str(int(person.familyId))
				person.familyId=other.familyId
				singles.erase(other);matched=true;break
			if not matched:singles.append(person)
	life.children=children

static func family_text(person: Dictionary, people: Array, now: float) -> String:
	Aside.breathe()
	var relatives:=PackedStringArray()
	var id:=int(person.id)
	for other: Dictionary in people:
		if int(other.id)==id:continue
		if int(other.familyId)!=int(person.familyId) and int(other.id) not in person.parents and id not in other.parents:continue
		var tie:=TranslationServer.translate("family member")
		if int(person.partnerId)==int(other.id):tie=TranslationServer.translate("partner")
		elif int(other.id) in person.parents:tie=TranslationServer.translate("parent")
		elif id in other.parents:tie=TranslationServer.translate("child")
		relatives.append(tie+" "+str(other.givenName))
	var label:=TranslationServer.translate("child") if child(person,now) else TranslationServer.translate("adult")
	return str(person.givenName)+" · "+label+(" · "+", ".join(relatives) if not relatives.is_empty() else "")
