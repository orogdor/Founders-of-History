extends RefCounted

const Catalog=preload("res://scripts/mythic_catalog.gd")
const KEEP:=36
const SUPPLY_WAIT:=90.

static func data(state:Dictionary)->Dictionary:
	if not state.has("townNoticeBoardV1"):state.townNoticeBoardV1={"items":[],"next":1,"seen":{},"pressures":{}}
	return state.townNoticeBoardV1

static func post(state:Dictionary,key:String,kind:String,city:Dictionary,message:String,where:Dictionary={})->void:
	if city.is_empty() or int(city.get("team",-1))!=0:return
	var board:=data(state)
	if board.seen.has(key):return
	var id:=int(board.next)
	board.next=id+1
	board.seen[key]=id
	board.items.push_front({"id":id,"kind":kind,"city":int(city.id),"city_name":str(city.name),"c":int(where.get("c",city.c)),"r":int(where.get("r",city.r)),"time":float(state.get("time",0)),"text":message,"read":false})
	if where.has("hero_id"):
		board.items[0].hero_id=int(where.hero_id)
		board.items[0].hero_raid=str(where.hero_raid)
	if board.items.size()>KEEP:board.items.pop_back()
	for old in board.seen.keys():
		if int(board.seen[old])<id-128:board.seen.erase(old)

static func items(state:Dictionary)->Array:
	return state.get("townNoticeBoardV1",{}).get("items",[])

static func unread(state:Dictionary)->int:
	var count:=0
	for entry:Dictionary in items(state):
		if not entry.get("read",false):count+=1
	return count

static func mark_read(state:Dictionary,id:=-1)->void:
	for entry:Dictionary in items(state):
		if id<0 or int(entry.id)==id:entry.read=true

static func city_for(state:Dictionary,id:int)->Dictionary:
	for city:Dictionary in state.get("cities",[]):
		if int(city.id)==id and int(city.team)==0:return city
	return {}

static func world_message(state:Dictionary,event:Dictionary)->void:
	if not event.has("notice_id"):return
	var city:=city_for(state,int(event.get("city",-1)))
	post(state,str(event.notice_id),str(event.get("notice_kind","raid")),city,str(event.text),event)

static func scarcity(city:Dictionary,kind:String)->bool:
	var realm:Dictionary=city.economy.realms[0]
	match kind:
		"food":return bool(realm.get("foodShortage",false))
		"water":return bool(realm.get("waterShortage",false))
		"housing":
			var capacity:=float(realm.get("housingCapacity",0))
			return capacity>0. and float(realm.pop)>=capacity and not realm.get("foodShortage",false) and not realm.get("waterShortage",false)
	return false

static func observe(state:Dictionary)->void:
	var own:Array=state.get("cities",[]).filter(func(city):return int(city.team)==0)
	if own.is_empty():return
	var board:=data(state)
	var time:=float(state.time)
	if not board.get("intro",false):
		board.intro=true
		post(state,"intro","intro",own[0],TranslationServer.translate("Teadetetahvlile ilmuvad tähtsamad teated sinu linnadest. Lugemata teateid näed päeviku nupul."))
	if time<float(board.get("next_check",0)):return
	board.next_check=time+5.
	for raid:Dictionary in state.get("mythicWorld",{}).get("raids",[]):
		if int(raid.get("team",-1))!=0 or int(raid.get("target",-1))<0:continue
		var town:=city_for(state,int(raid.target))
		if town.is_empty():continue
		var id:=str(raid.get("id",""));var phase:=str(raid.get("phase",""))
		var name:=str(Catalog.entry(str(raid.kind)).name)
		if phase in ["outbound","strike"]:
			post(state,"mythic:"+id+":warn","raid",town,TranslationServer.translate("Linnale läheneb oht: %s. Vaata kaitset või jälgi salka kaardil.") % name)
		elif phase=="returning":
			var goods:=PackedStringArray()
			for good:String in raid.get("cargo",{}):
				var caption:=str(preload("res://data/economy.json").data.resource_names.get(good,good))
				goods.append("%s %s"%[str(raid.cargo[good]),caption])
			var result:String=TranslationServer.translate("Retk lõppes, röövitud varu ei ole kirjas.") if goods.is_empty() else TranslationServer.translate("Rüüsteretkel viidi ära: %s.") % ", ".join(goods)
			post(state,"mythic:"+id+":result","raid_result",town,result)
	for city:Dictionary in own:
		for kind in ["food","water","housing"]:
			var key:="%s:%s"%[city.id,kind]
			if not scarcity(city,kind):
				board.pressures.erase(key)
				continue
			if not board.pressures.has(key):board.pressures[key]=time
			var since:=float(board.pressures[key])
			if time-since<SUPPLY_WAIT:continue
			var message:String=TranslationServer.translate("Eluruumid on täis. Vaata, kuhu järgmine elumaja mahub.")
			if kind=="food":message=TranslationServer.translate("Toidupuudus püsib. Kontrolli linna varusid, telli turult juurde või eelista toidutootmist.")
			elif kind=="water":message=TranslationServer.translate("Vett napib. Vaata veevaru ja kaevu ehitamise võimalust.")
			post(state,key+":"+str(floori(since)),kind,city,message)
