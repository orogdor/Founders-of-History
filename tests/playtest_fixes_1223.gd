extends SceneTree
## Faults found while playing build 197: other games' autosaves, repeated raids,
## and news on foot. Uses disposable files only.
const Shelf=preload("res://scripts/save_shelf.gd")
const Raids=preload("res://scripts/world_raids.gd")
const Menu=preload("res://scripts/game_menu.gd")
const Main=preload("res://scripts/main.gd")
const Flora=preload("res://scripts/coastal_flora.gd")
const Cover=preload("res://scripts/detail_ground_cover.gd")
var failures:=0
func check(ok:bool,what:String)->void:
	if not ok:failures+=1;push_error(what)
func _initialize()->void:run.call_deferred()

func game(seed_:int,turn:int,name_:String,id:="")->Dictionary:
	var g:={"seed":seed_,"time":float(turn-1)*60.0,"cities":[{"team":0,"name":name_}]}
	if not id.is_empty():g.gameIdV1=id
	return g

func store(g:Dictionary,path:String)->void:
	check(Shelf.make_room(path,g),"room for "+str(g.cities[0].name))
	if FileAccess.file_exists(path):DirAccess.rename_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(path+".bak"))
	var f:=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify({"schema":1,"game":g}));f.close()
	Shelf.write_card(path,Shelf.describe(g))

func shelves()->void:
	for card:Dictionary in Shelf.previous_games():wipe(str(card.path))
	var path:="user://shelf_test_autosave.json"
	wipe(path)
	# A save from before cards existed.
	var f:=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify({"schema":1,"game":game(77,140,"Vanemuise")}));f.close()
	store(game(77,141,"Vanemuise"),path)
	check(Shelf.previous_games().is_empty(),"continuing the same game shelves nothing")
	store(game(900,1,"Uusküla","fresh-a"),path)
	var rows:=Shelf.previous_games()
	check(rows.size()==1 and rows[0].town=="Vanemuise" and int(rows[0].turn)==141,"the older game is kept with its name and turn: "+str(rows))
	check(FileAccess.file_exists(str(rows[0].path)+".bak"),"its backup travels along")
	var kept:Variant=JSON.parse_string(FileAccess.get_file_as_string(str(rows[0].path)))
	check(int(kept.game.seed)==77,"the shelved file holds the older world")
	store(game(900,9,"Uusküla","fresh-a"),path)
	check(Shelf.previous_games().size()==1,"later autosaves of the new game move nothing")
	# Same world seed, another game.
	store(game(900,1,"Kolmas","fresh-b"),path)
	check(Shelf.previous_games().size()==2,"two games on one seed stay apart")
	var broken:=FileAccess.open(path,FileAccess.WRITE);broken.store_string("{");broken.close()
	wipe(Shelf.card_path(path));wipe(path+".bak")
	store(game(5,1,"Neljas","fresh-c"),path)
	check(Shelf.previous_games().any(func(c):return c.id=="unknown"),"an unreadable save is moved aside, not destroyed")
	for i in 8:store(game(6,1,"Rida %d"%i,"row-%d"%i),path)
	check(Shelf.previous_games().size()==Shelf.KEEP,"the shelf stays bounded")
	for i in 7:store(game(7,1,"","empty-%d"%i),path)
	check(Shelf.previous_games().filter(func(c):return not str(c.town).is_empty()).size()==Shelf.KEEP,"abandoned worlds never push out a real game")
	for card:Dictionary in Shelf.previous_games():wipe(str(card.path))
	wipe(path)

func wipe(path:String)->void:
	for file:String in [path,path+".bak",Shelf.card_path(path)]:
		if FileAccess.file_exists(file):DirAccess.remove_absolute(ProjectSettings.globalize_path(file))

func raid_rules()->void:
	var base:={"pressure":6,"walls":0,"ring":false,"guarded":false,"strength":0}
	check(Raids.advice(base).begins_with("Build a palisade"),"an open town is told to build")
	check("opening" in Raids.advice(base.merged({"walls":9},true)),"a town with walls is told to close the ring")
	check(not "palisade" in Raids.advice(base.merged({"walls":9,"ring":true},true)),"a closed ring is not told to build a palisade")
	check(is_equal_approx(Raids.loss_share(.25,base),.25) and Raids.loss_share(.12,base.merged({"strength":5},true))<.04,"defenders who nearly hold lose little")
	check(Raids.losses_before({"civicRaidV1":{"hits":13}})==3 and Raids.losses_before({"raidLossesInRow":0,"civicRaidV1":{"hits":13}})==0,"old saves remember their losses once")
	var wall:=[]
	for x:float in [-12.,-6.,0.,6.,12.]:wall.append({"type":"palisade","x":x,"z":30.,"ready":true,"hp":350.})
	var town:={"id":1,"team":0,"c":10,"r":10,"economy":{"realms":[{"pop":31,"resources":{}}],"buildings":[{"type":"hall","x":0.,"z":0.,"ready":true,"hp":900.}]+wall}}
	var state:={"time":8400.,"cities":[town],"armies":[],"units":[]}
	var front:=Raids.defence(state,town,1,{"fc":10,"fr":30,"capital_assault":true,"pressure":6})
	var rear:=Raids.defence(state,town,1,{"fc":10,"fr":-20,"capital_assault":true,"pressure":6})
	check(int(front.walls)==5 and int(front.strength)==int(rear.strength)+1,"an unfinished wall helps only across the band's road")

func plants()->void:
	for kind:String in ["rush","bank_reed","meadow_bloom","meadow_gold","meadow_scrub"]:
		var mesh:=Cover.mesh_for(kind)
		var points:PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var widest:=0.0
		for i in range(0,points.size(),3):
			var a:=points[i];var b:=points[i+1];var c:=points[i+2]
			var longest:=maxf(a.distance_to(b),maxf(b.distance_to(c),c.distance_to(a)))
			if longest>.0001:widest=maxf(widest,(b-a).cross(c-a).length()/longest)
		check(widest<.11,"%s has a leaf %.2f m wide"%[kind,widest])
	var cover:=Cover.new()
	for i in 200:check(cover.scale_for("rush",i)*2.28<3.0,"reeds stay under three metres")
	cover.free()

func run()->void:
	shelves();raid_rules();plants()
	var install:=OS.get_executable_path().get_base_dir()
	check(Menu.inside_game_folder(install+"/a.json") and not Menu.inside_game_folder("/somewhere/else/a.json"),"exports avoid the folder that updates replace")
	check(not Menu.inside_game_folder(Menu.saves_folder()+"/a.json"),"the offered folder survives an update")
	print("PLAYTEST_FIXES failures=",failures)
	quit(1 if failures else 0)
