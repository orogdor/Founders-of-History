extends RefCounted
## The Windows build keeps most artwork in content packs beside the main file (docs/GAME_FILES.md).
## The main file lists them in content_packs.json. Without that list (the editor, Android, HD)
## everything is in one place and nothing here runs.
const LIST:="res://content_packs.json"
const UPDATER_COPY:="res://updater/Founders-of-History-Updater.exe.bin"
const UPDATER:="Founders-of-History-Updater.exe"
const GAME_FOLDER:="Founders-of-History-Game"
const DOWNLOAD_PAGE:="https://github.com/orogdor/Founders-of-History/releases/tag/windows-updater"
## Files that are absent, cut short or from another build.
static var missing: PackedStringArray=[]
static var mounted: PackedStringArray=[]

static func mount(folder: String=OS.get_executable_path().get_base_dir()) -> void:
	missing.clear();mounted.clear()
	if not FileAccess.file_exists(LIST):return
	var list: Variant=JSON.parse_string(FileAccess.get_file_as_string(LIST))
	if not list is Dictionary or not list.get("packs") is Array:
		missing.append("content_packs.json");return
	for pack: Dictionary in list.packs:
		var file:=str(pack.file);var path:=folder.path_join(file)
		if size_of(path)!=int(pack.size) or not ProjectSettings.load_resource_pack(path,false) or FileAccess.get_file_as_string("res://content/%s.id"%pack.name)!=str(pack.id):missing.append(file)
		else:mounted.append(file)

static func size_of(path: String) -> int:
	var file:=FileAccess.open(path,FileAccess.READ)
	return file.get_length() if file!=null else -1

## An updater from before the content packs installs only the main file. Put the
## current updater in its place and start it; it fetches the rest and starts the game.
static func start_updater(folder: String=OS.get_executable_path().get_base_dir()) -> bool:
	if OS.get_name()!="Windows":return false
	var at:=replace_updater(folder)
	return not at.is_empty() and OS.create_process(at,[],true)>0

## Returns the path of the new updater, or "" when there is nothing to replace.
static func replace_updater(folder: String) -> String:
	var games:=folder.get_base_dir()
	if games.get_file()!=GAME_FOLDER or not FileAccess.file_exists(UPDATER_COPY):return ""
	var target:=games.get_base_dir().path_join(UPDATER)
	var bytes:=FileAccess.get_file_as_bytes(UPDATER_COPY)
	# The current updater is already there, so starting it again would only go round in circles.
	if FileAccess.file_exists(target) and FileAccess.get_file_as_bytes(target)==bytes:return ""
	var file:=FileAccess.open(target+".new",FileAccess.WRITE)
	if file==null:return ""
	file.store_buffer(bytes);file.close()
	if FileAccess.get_file_as_bytes(target+".new")!=bytes:return ""
	# Windows lets a running program be renamed, but not overwritten.
	if FileAccess.file_exists(target+".old"):DirAccess.remove_absolute(target+".old")
	var had:=FileAccess.file_exists(target)
	if had and DirAccess.rename_absolute(target,target+".old")!=OK:return ""
	if DirAccess.rename_absolute(target+".new",target)!=OK:
		if had:DirAccess.rename_absolute(target+".old",target)
		return ""
	return target
