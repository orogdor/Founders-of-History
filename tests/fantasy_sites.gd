extends SceneTree

const Atlas=preload("res://scripts/fantasy_atlas.gd")
const Projectiles=preload("res://scripts/battle_projectiles.gd")
var errors:Array[String]=[]

func check(condition:bool,message:String) -> void:
	if not condition:errors.append(message);push_error(message)

func _initialize():run.call_deferred()

func run() -> void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene);scene.set_process(false)
	var fantasy=scene.fantasy_sites
	var sites:Dictionary={}
	for site:Dictionary in fantasy.rows:sites[site.kind]=site
	check(sites.size()==6,"Missing a landmark family on the default campaign")
	if sites.size()!=6:scene.free();quit(1);return
	var person:Dictionary=scene.game.settlers[0]
	person.path=[];person.cargo={"gold":4,"stone":22,"wood":30}
	var stock:Dictionary=person.cargo
	var amber:Dictionary=sites.amber
	person.c=amber.c;person.r=amber.r
	scene.reveal_all=true;scene.selected=Atlas.tile(amber);scene.open_selected_tile()
	fantasy.refresh_ui()
	check(fantasy.panel.visible and fantasy.buttons.get_child_count()==1,"Missing detail-map gathering action")
	if fantasy.buttons.get_child_count()==1:fantasy.buttons.get_child(0).pressed.emit()
	fantasy.act(amber,"gather")
	scene.toggle_detail()
	check(stock.get("amber")==2,"Duplicate amber harvest")
	var market:Dictionary=sites.market
	person.c=market.c;person.r=market.r
	fantasy.act(market,"sell");check(stock.amber==1 and stock.gold==12,"Amber sale failed")
	check(market.has("alternate"),"Missing second market mooring")
	scene.game.time=181.
	check(Atlas.tile(fantasy.where(market))!=Atlas.tile(market),"Market did not migrate")
	var tower:Dictionary=sites.tower
	person.c=tower.c;person.r=tower.r
	fantasy.act(tower,"light")
	check(not tower.get("lit",false),"Stone Age tower restoration")
	scene.game.ages[0]=1;fantasy.act(tower,"light");fantasy.act(tower,"light")
	check(tower.get("lit",false) and stock.wood==18 and stock.stone==14,"Tower restoration cost or repeat")
	for kind:String in ["cave","marsh"]:
		var site:Dictionary=sites[kind]
		person.c=site.entry.c;person.r=site.entry.r;person.path=[]
		fantasy.act(site,"travel")
		check(person.path.size()==1 and person.path[0].get("fantasyPassage",false) and Atlas.tile(person.path[0])==Atlas.tile(site.exit),"Missing passage through "+kind)
		person.c=site.exit.c;person.r=site.exit.r;person.path=[]
		fantasy.act(site,"travel")
		check(person.path.size()==1 and Atlas.tile(person.path[0])==Atlas.tile(site.entry),"Missing return path through "+kind)
	check(stock.gold==10,"The guide must be paid once")
	var man={"hp":100.,"x":1.,"z":2.}
	var target={"m":man,"u":{"hp":100.,"team":0}}
	var battle={"elapsed":0.,"cell":sites.bones}
	fantasy.set_battle_cover(battle)
	check(is_equal_approx(Projectiles.damage_man(battle,null,target,10.,false,"arrow"),6.5),"Ribs did not protect a soldier")
	man.x=22.;check(is_equal_approx(Projectiles.damage_man(battle,null,target,10.,false,"arrow"),10.),"Cover extends outside ribs")
	person.path=[]
	# The second tower enables warnings only while a hostile army is in range.
	for other:Dictionary in fantasy.rows:
		if other.kind=="tower" and not other.get("lit",false):
			person.c=other.c;person.r=other.r
			fantasy.act(other,"light")
	var foe:Dictionary={"team":1,"id":6377,"c":tower.c,"r":tower.r,"path":[]}
	scene.game.armies.append(foe)
	scene.game.units.append({"team":1,"id":6377,"armyId":6377,"hp":100,"kind":"scout"})
	scene.game.peaceUntilV276=0
	preload("res://scripts/diplomacy_rules.gd").set_relation(scene.game,0,1,"war")
	fantasy.watch_valley()
	check(fantasy.warned.has("1:6377"),"Two beacons did not detect a hostile army")
	var old_events:int=scene.game.events.size()
	fantasy.watch_valley()
	check(scene.game.events.size()==old_events,"Beacon warning repeats for a stationary army")
	person.c=0;person.r=0
	check(fantasy.visit_party(amber).is_empty(),"Remote party can harvest amber")
	scene.game.armies.erase(foe)
	scene.game.units.pop_back()
	var save_file:="user://fantasy_sites_test_%d.json"%OS.get_process_id()
	check(scene.save_partial(true,save_file),"Campaign save failed")
	var restored:Variant=JSON.parse_string(FileAccess.get_file_as_string(save_file)).game.fantasySites
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_file))
	scene.game.fantasySites=restored;fantasy.bind_world(scene)
	check(fantasy.rows.size()==7,"Lost landmark after reload")
	var lit:=false;var guide:=false
	for site:Dictionary in fantasy.rows:
		lit=lit or site.get("lit",false)
		guide=guide or site.get("guided",false)
	check(lit and guide,"Lost purchased landmark state")
	print("FANTASY SITES ",sites.keys()," errors ",errors.size())
	scene.free();quit(0 if errors.is_empty() else 1)
