extends SceneTree

const Atlas=preload("res://scripts/fantasy_atlas.gd")
const Projectiles=preload("res://scripts/battle_projectiles.gd")
var errors:Array[String]=[]

func check(condition:bool,message:String) -> void:
	if not condition:errors.append(message);push_error(message)

func _initialize():run.call_deferred()

func run() -> void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.begin_world_generation(12345)
	while scene.generation_thread!=null:await process_frame
	scene.set_process(false)
	var fantasy=scene.fantasy_sites
	var sites:Dictionary={}
	for site:Dictionary in fantasy.rows:sites[site.kind]=site
	check(sites.size()==4,"Missing a landmark family on the default campaign")
	if sites.size()!=4:scene.free();quit(1);return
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
	var site:Dictionary=sites.marsh
	person.c=site.entry.c;person.r=site.entry.r;person.path=[]
	fantasy.act(site,"travel")
	check(person.path.size()==1 and person.path[0].get("fantasyPassage",false) and Atlas.tile(person.path[0])==Atlas.tile(site.exit),"Missing passage through marsh")
	person.c=site.exit.c;person.r=site.exit.r;person.path=[]
	fantasy.act(site,"travel")
	check(person.path.size()==1 and Atlas.tile(person.path[0])==Atlas.tile(site.entry),"Missing return path through marsh")
	check(stock.gold==10,"The guide must be paid once")
	var man={"hp":100.,"x":1.,"z":2.}
	var target={"m":man,"u":{"hp":100.,"team":0}}
	var battle={"elapsed":0.,"cell":sites.bones}
	fantasy.set_battle_cover(battle)
	check(is_equal_approx(Projectiles.damage_man(battle,null,target,10.,false,"arrow"),6.5),"Ribs did not protect a soldier")
	man.x=22.;check(is_equal_approx(Projectiles.damage_man(battle,null,target,10.,false,"arrow"),10.),"Cover extends outside ribs")
	person.path=[]
	person.c=0;person.r=0
	check(fantasy.visit_party(amber).is_empty(),"Remote party can harvest amber")
	# Write a legacy campaign with both kinds of cave and a lit watchtower.
	var fall:Dictionary={"id":"cave-0","kind":"cave","c":3,"r":4,"x":1.0,"z":2.0,"yaw":0.0,"level":{"x":1.0,"z":2.0,"width":1.0},"spring":{"x":1.1,"z":2.2}}
	scene.game.fantasySites.append_array([fall,{"kind":"cave"},{"kind":"tower","lit":true}])
	var save_file:="user://fantasy_sites_test_%d.json"%OS.get_process_id()
	check(scene.save_partial(true,save_file),"Campaign save failed")
	scene.load_partial(save_file)
	check(scene.generation_thread!=null,"Legacy save was rejected")
	while scene.generation_thread!=null:await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_file))
	check(fantasy.rows.size()==5,"Legacy migration lost a natural site or retained an entrance or tower")
	var spring:Dictionary=fantasy.rows[-1]
	check(spring.kind=="waterfall" and spring.spring==fall.spring and spring.level==fall.level,"Lost the spring waterfall")
	check(fantasy.tile_site(Atlas.tile(spring)).is_empty(),"Waterfall offers a passage action")
	check(fantasy.tile_site(Atlas.tile(sites.marsh)).get("guided",false),"Lost purchased marsh guide")
	fantasy.bind_world(scene)
	check(fantasy.rows.size()==5,"Repeated load duplicated a waterfall")
	print("FANTASY SITES ",sites.keys()," errors ",errors.size())
	scene.free();quit(0 if errors.is_empty() else 1)
