extends SceneTree
## The Windows build's content packs: finding, checking and repairing them.
const Packs:=preload("res://scripts/content_packs.gd")
var failures:=0

func check(ok: bool,text: String) -> void:
	if not ok:failures+=1;printerr("FAIL ",text)

func pack(path: String,files: Dictionary) -> int:
	var packer:=PCKPacker.new();packer.pck_start(path)
	for name: String in files:
		var source:=path.get_basename()+"-"+name.get_file()
		var file:=FileAccess.open(source,FileAccess.WRITE);file.store_string(files[name]);file.close()
		packer.add_file("res://"+name,source)
	packer.flush()
	return Packs.size_of(path)

func write(path: String,text: String) -> void:
	var file:=FileAccess.open(path,FileAccess.WRITE);file.store_string(text);file.close()

func _init() -> void:
	var root:=OS.get_cache_dir().path_join("foh-content-%d"%Time.get_ticks_usec())
	var folder:=root.path_join("Founders-of-History-Game/7-abc")
	DirAccess.make_dir_recursive_absolute(folder)
	# The editor, Android and HD have no list and need nothing.
	Packs.mount(folder);check(Packs.missing.is_empty() and Packs.mounted.is_empty(),"a single-file game asked for packs")
	check(Packs.replace_updater(folder)=="","nothing to replace the updater with")

	var list:=[]
	for name: String in ["alpha","beta"]:
		var file:="Founders-of-History-%s.pck"%name
		list.append({"name":name,"file":file,"size":pack(folder.path_join(file),{"content/%s.id"%name:"id-"+name,"content_test/%s.txt"%name:name}),"id":"id-"+name})
	list.append({"name":"gamma","file":"Founders-of-History-gamma.pck","size":100,"id":"id-gamma"})
	# Same size and name, but made for another build.
	list.append({"name":"delta","file":"Founders-of-History-delta.pck","size":pack(folder.path_join("Founders-of-History-delta.pck"),{"content/delta.id":"id-older"}),"id":"id-delta"})
	list.append({"name":"short","file":"Founders-of-History-short.pck","size":1+pack(folder.path_join("Founders-of-History-short.pck"),{"content/short.id":"id-short"}),"id":"id-short"})
	pack(root.path_join("main.pck"),{"content_packs.json":JSON.stringify({"schema":1,"packs":list}),"updater/Founders-of-History-Updater.exe.bin":"new updater"})
	check(ProjectSettings.load_resource_pack(root.path_join("main.pck")),"main pack")
	Packs.mount(folder)
	check(Array(Packs.mounted)==["Founders-of-History-alpha.pck","Founders-of-History-beta.pck"],"mounted %s"%Packs.mounted)
	check(Array(Packs.missing)==["Founders-of-History-gamma.pck","Founders-of-History-delta.pck","Founders-of-History-short.pck"],"missing %s"%Packs.missing)
	check(FileAccess.get_file_as_string("res://content_test/beta.txt")=="beta","pack contents")

	# The game replaces an updater that does not know the packs, once.
	var updater:=root.path_join(Packs.UPDATER)
	write(updater,"old updater")
	check(Packs.replace_updater(folder)==updater,"the old updater was not replaced")
	check(FileAccess.get_file_as_string(updater)=="new updater" and FileAccess.get_file_as_string(updater+".old")=="old updater","updater files")
	check(Packs.replace_updater(folder)=="","the current updater was replaced again")
	check(Packs.replace_updater(root.path_join("Elsewhere/7-abc"))=="","touched a folder that the updater does not own")
	print("Content packs: ","ok" if failures==0 else "%d failures"%failures)
	quit(mini(failures,1))
