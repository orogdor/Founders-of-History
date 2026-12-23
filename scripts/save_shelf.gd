extends RefCounted
## One autosave per game. The newest game keeps the main autosave file; when a
## different game is about to be written there, the older one moves to a shelf
## of its own and stays loadable from the Saves page.
##
## A small card file beside each autosave names the game, its town and turn, so
## the menu never parses a whole world to draw a list.
const KEEP:=5
const PREFIX:="user://founders_previous_"

static func card_path(path:String)->String:
	return path.trim_suffix(".json")+".card"

## New games get a random id. Older saves are recognised by their world seed.
static func game_id(game:Dictionary)->String:
	if game.has("gameIdV1"):return str(game.gameIdV1)
	return "seed-%d" % int(game.get("seed",0))

static func fresh_id()->String:
	return "%x-%x" % [int(Time.get_unix_time_from_system()),randi()]

static func describe(game:Dictionary)->Dictionary:
	var town:=""
	for city:Dictionary in game.get("cities",[]):
		if int(city.get("team",-1))==0:town=str(city.get("name",""));break
	return {"id":game_id(game),"town":town,"turn":floori(float(game.get("time",0))/60.0)+1,"saved":floori(Time.get_unix_time_from_system())}

static func read_card(path:String)->Dictionary:
	var file:=FileAccess.open(card_path(path),FileAccess.READ)
	if file==null:return {}
	var data:Variant=JSON.parse_string(file.get_as_text())
	return data if data is Dictionary and data.has("id") else {}

static func write_card(path:String,card:Dictionary)->void:
	var file:=FileAccess.open(card_path(path),FileAccess.WRITE)
	if file!=null:file.store_string(JSON.stringify(card))

## The game stored in a file from before cards existed.
static func identify(path:String)->Dictionary:
	var card:=read_card(path)
	if not card.is_empty():return card
	for candidate:String in [path,path+".bak"]:
		if not FileAccess.file_exists(candidate):continue
		var parser:=JSON.new()
		if parser.parse(FileAccess.get_file_as_string(candidate))!=OK or not parser.data is Dictionary:continue
		var game:Variant=parser.data.get("game")
		if game is Dictionary and game.has("seed"):return describe(game)
	return {}

static func shelf_path(id:String)->String:
	return PREFIX+id.validate_filename().replace(".","_")+".json"

## Called before `game` is written to `path`. Returns false only when an older
## game is there and could not be moved to safety, so nothing is overwritten.
static func make_room(path:String,game:Dictionary)->bool:
	var primary:=FileAccess.file_exists(path)
	if not primary and not FileAccess.file_exists(path+".bak"):return true
	var card:=identify(path)
	if not card.is_empty() and str(card.id)==game_id(game):return true
	if card.is_empty():
		# Unreadable, so nobody can name it. Keep it all the same.
		card={"id":"unknown","town":"","turn":0,"saved":floori(Time.get_unix_time_from_system())}
	var target:=shelf_path(str(card.id))
	for suffix:String in [".bak",""]:
		if not FileAccess.file_exists(path+suffix):continue
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(path+suffix),ProjectSettings.globalize_path(target+suffix))!=OK:return false
	write_card(target,card)
	if FileAccess.file_exists(card_path(path)):DirAccess.remove_absolute(ProjectSettings.globalize_path(card_path(path)))
	trim()
	return true

## Newest first.
static func previous_games()->Array:
	var out:=[]
	for name:String in DirAccess.get_files_at("user://"):
		var path:="user://"+name
		if not path.begins_with(PREFIX) or not name.ends_with(".json"):continue
		var card:=read_card(path)
		if card.is_empty():card={"id":name,"town":"","turn":0,"saved":FileAccess.get_modified_time(path)}
		card.path=path
		out.append(card)
	out.sort_custom(func(a,b):return float(a.saved)>float(b.saved))
	return out

## Only shelved autosaves are ever retired; the three slots and exports are not touched.
static func trim()->void:
	# A world abandoned before its first town goes before any real game.
	var rows:=previous_games()
	rows.sort_custom(func(a,b):
		var settled_a:=not str(a.town).is_empty() or str(a.id)=="unknown";var settled_b:=not str(b.town).is_empty() or str(b.id)=="unknown"
		return float(a.saved)>float(b.saved) if settled_a==settled_b else settled_a)
	for card:Dictionary in rows.slice(KEEP):
		for file:String in [str(card.path),str(card.path)+".bak",card_path(str(card.path))]:
			if FileAccess.file_exists(file):DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
