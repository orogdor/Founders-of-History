extends SceneTree
## Testimäng valitud ajastus: uus maailm, ränne, linnad, siis kõik riigid valitud ajastusse ja
## N minutit mänguaega (mängija linna ehitab automaatika nagu AI-linnu). Kontrollib majandust,
## ehitamist, inimesi ja liigutusi ning teeb pildid mängija linnast ja lähimast orkide/goblinite/
## trollide külast.
## godot --path . --resolution 1600x900 -s tests/era_playtest.gd -- <seemne> <maailm: inland|continents|tectonic> <ajastu 0-2> <minutid> [piltide kaust]
const Humans=preload("res://scripts/human_factory.gd")
const Research=preload("res://scripts/research_rules.gd")
const EraEconomy=preload("res://data/era_economy.json")
const Village=preload("res://scripts/mythic_village_life.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const AIResearch=preload("res://scripts/ai_research.gd")

var problems: Array=[]
var out_dir:=""
var tag:=""

func _initialize():call_deferred("run")

func note(text: String) -> void:
	if text in problems:return
	problems.append(text);print("PROBLEEM ",text)

func run():
	var a:=OS.get_cmdline_user_args()
	var seed_text:=a[0] if a.size()>0 else "4242";var world:=a[1] if a.size()>1 else "inland"
	var era:=int(a[2]) if a.size()>2 else 0;var minutes:=float(a[3]) if a.size()>3 else 10.0
	out_dir=a[4] if a.size()>4 else "";tag="e%d_%s" % [era,seed_text]
	var scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await process_frame
	var menu=scene.game_hud.game_menu;menu.open_menu();menu.seed.text=seed_text
	var picked:=false
	for i in menu.world_type.item_count:
		if menu.world_type.get_item_metadata(i)==world:menu.world_type.select(i);picked=true
	if not picked:note("maailmatüüpi %s pole menüüs" % world)
	menu.difficulty.select(1);menu.start_new()
	var started:=Time.get_ticks_msec()
	while scene.generation_thread!=null or not scene.pending_load.is_empty():
		if Time.get_ticks_msec()-started>300000:note("maailma loomine üle 5 minuti");break
		await process_frame
	menu.close_menu();scene.set_process(false);scene.paused=false
	var steps:=0
	while float(scene.game.time)<121.0 and steps<1200:
		scene._process(0.25);steps+=1
		if steps%40==0:await process_frame
	var mine:=-1
	# Since the migration rework the player picks the town site; take the
	# suggested one as a player would.
	if not scene.city_created:
		scene.found_suggested_migration_city()
		for f in 30:
			scene._process(0.25);await process_frame
	for i in scene.game.cities.size():
		if int(scene.game.cities[i].team)==0:mine=i;break
	if mine<0:
		note("mängijal pole rände lõpus linna");finish();return
	# kõik riigid valitud ajastusse
	var techs: Dictionary=Research.DATA.data.techs
	for team in scene.game.ages.size():
		scene.game.ages[team]=era
		var known: Array=scene.game.research[team].known
		for id in techs:
			if int(techs[id].age)<era and id not in known:known.append(id)
	var city: Dictionary=scene.game.cities[mine]
	print("ALGUS ",tag," linnu ",scene.game.cities.size()," ajastud ",scene.game.ages)
	var runtime: Dictionary=scene.ensure_city_runtime(city)
	var last_ready:={};var stalled:={}
	var total_steps:=int(minutes*60.0/0.25)
	var trace:=OS.get_environment("TRACE_BUILDERS")!=""
	var trace_ai:=OS.get_environment("TRACE_AI")!=""
	for s in total_steps:
		scene._process(0.25)
		if s%8==0 and is_instance_valid(scene) and scene.game.cities.size()>mine:
			# mängija linna automaatika (sama mis AI-linnadel)
			scene.tick_ai_build(city,runtime);scene.tick_ai_field(city,city)
		if s%48==0:AIResearch.plan(scene.game,0,scene.ai_has_coastal_county(0))
		if s%40==0:await process_frame
		if s%240==239:check_minute(scene,mine,s,last_ready,stalled)
		if trace_ai and s%480==0:
			var planner=load("res://scripts/ai_build_planning.gd").new()
			var plan_city: Dictionary=city.duplicate();plan_city.economy=city.economy.duplicate()
			var d: Variant=planner.choose(scene.game,plan_city,func(_t):return "")
			var realm_now: Dictionary=city.economy.realms[int(city.team)]
			print("  AI T%.0f valik %s kandidaadid %s rahvas %.1f varud %s" % [float(scene.game.time),str(d),str(planner.candidates),float(realm_now.pop),str(realm_now.resources)])
		if trace and s%40==0:
			for agent: Dictionary in city.get("builderAgents",[]):print("  T%.0f ehitaja %s @%.1f,%.1f laadung %.0f ladu %s" % [float(scene.game.time),agent.get("status",""),float(agent.x),float(agent.z),float(agent.get("materialLoad",0)),str(agent.get("materialDepot"))])
			for b: Dictionary in city.economy.buildings:
				if not b.get("ready",false) and not b.get("virtual",false):print("    ehitus %s @%.1f,%.1f mat %.0f prog %.1f" % [b.type,float(b.x),float(b.z),float(b.get("materialsRemaining",0)),float(b.get("progress",0))])
	print("LÕPP ",tag," mänguaeg ",snappedf(float(scene.game.time),1)," ajastud ",scene.game.ages)
	for town: Dictionary in scene.game.cities:
		var done:=0
		for b: Dictionary in town.economy.buildings:
			if b.get("ready",false) and not b.get("virtual",false):done+=1
		var realm_end: Dictionary=town.economy.realms[int(town.team)]
		print("  LINN %s tiim %d hooneid %d rahvas %.1f toit %.0f puit %.0f vesi %.0f" % [town.get("name","?"),int(town.team),done,float(realm_end.get("pop",0)),preload("res://scripts/city_needs.gd").food_total(realm_end.resources),float(realm_end.resources.get("wood",0)),float(realm_end.resources.get("water",0))])
		var needs:=preload("res://scripts/city_needs.gd").calculate(town,int(scene.game.ages[town.team]))
		print("  MARKET %s meals=%.2f min happiness=%.1f food=%d cloth=%d luxury=%d deliveries=%d" % [town.name,needs.food_minutes,needs.happiness,needs.foods.size(),needs.fabrics.size(),needs.luxuries.size(),town.get("tradeHistory",[]).size()])
	check_locks(scene)
	await detail_city(scene,mine,era)
	await detail_mythic(scene)
	finish()

func finish() -> void:
	print("PROBLEEME ",tag," ",problems.size())
	for p in problems:print("  - ",p)
	print("ERA_PLAYTEST_DONE ",tag);quit()

func check_minute(scene,mine: int,step: int,last_ready: Dictionary,stalled: Dictionary) -> void:
	var minute:=int((step+1)*0.25/60.0)
	for city: Dictionary in scene.game.cities:
		var econ:Dictionary=city.economy;var ready:=0;var pending:=0;var work_sum:=0.0
		var active_sites:Array=[]
		for ctx:Dictionary in preload("res://scripts/district_context.gd").contexts(city):
			for b:Dictionary in ctx.economy.buildings:
				if b.get("virtual",false):continue
				for k in ["x","z","hp"]:
					if b.has(k) and (is_nan(float(b[k])) or is_inf(float(b[k]))):note("hoone %s väli %s on NaN" % [b.type,k])
				if b.get("ready",false):ready+=1
				var site:Dictionary=b.get("wallUpgradeV184",{}) if b.get("ready",false) else b
				if site.get("floodDelayed",false) and scene.construction_flood_wait(city,ctx):continue
				if site.is_empty() or b.get("disabled",false) or float(b.get("hp",0))<=0 or float(b.get("workerLimit",1))==0:continue
				pending+=1
				work_sum+=float(site.get("progress",0))-float(site.get("materialsRemaining",0))*10.
				active_sites.append([int(ctx.c),int(ctx.r),str(b.type),roundi(site.get("materialsRemaining",0)),roundi(site.get("progress",0))])
		var key:=str(int(city.id))
		var travel:Array=[]
		for worker:Dictionary in city.get("builderAgents",[]):
			travel.append([int(worker.get("c",city.c)),int(worker.get("r",city.r)),roundi(worker.x),roundi(worker.z),roundi(worker.get("materialLoad",0))])
		var shift:=preload("res://scripts/resident_shifts.gd").available(city.get("residentLife",{}),"builder",float(scene.game.time),60.)
		var previous:Dictionary=stalled.get(key,{})
		var quiet:=0.;var no_delivery:=0.
		if pending>0 and not previous.is_empty() and ready==previous.ready and active_sites==previous.sites and is_equal_approx(work_sum,previous.work):
			no_delivery=float(previous.no_delivery)+shift
			quiet=float(previous.quiet)+shift if previous.travel==travel else 0.
			if (quiet>=240. and float(previous.quiet)<240.) or (no_delivery>=1920. and float(previous.no_delivery)<1920.):
				note("Linn %s: ehitajad paigal %.1f töömin, tarneta %.1f töömin, platsid %s" % [city.name,quiet/60.,no_delivery/60.,str(active_sites)])
		stalled[key]={"ready":ready,"sites":active_sites,"work":work_sum,"travel":travel,"quiet":quiet,"no_delivery":no_delivery}
		var res: Dictionary=econ.realms[int(city.team)].resources
		for r in res:
			if float(res[r])<-0.01:note("tiim %d ressurss %s on negatiivne (%.1f)" % [int(city.team),r,float(res[r])])
			if is_nan(float(res[r])):note("tiim %d ressurss %s on NaN" % [int(city.team),r])
		for agent: Dictionary in city.get("builderAgents",[]):
			if is_nan(float(agent.get("x",0))) or is_nan(float(agent.get("z",0))):note("ehitaja asukoht NaN")
		if int(city.team)==0:
			print("MINUT ",minute," mängija: valmis ",ready," ehituses ",pending," rahvas ",snappedf(float(econ.realms[int(city.team)].get("pop",0)),0.1)," puit ",snappedf(float(res.get("wood",0)),1)," toit ",snappedf(preload("res://scripts/city_needs.gd").food_total(res),1))
	for army: Dictionary in scene.game.get("armies",[]):
		if is_nan(float(army.get("c",0))) or is_nan(float(army.get("r",0))):note("armee asukoht NaN")

func check_locks(scene) -> void:
	var techs: Dictionary=Research.DATA.data.techs
	for team in scene.game.research.size():
		if int(scene.game.ages[team])>Research.MAX_AGE:note("tiim %d lukus ajastus %d" % [team,scene.game.ages[team]])
		for id in scene.game.research[team].known:
			if int(techs[id].age)>Research.MAX_AGE:note("tiim %d uuris lukus teema %s" % [team,id])

# Check the actual room polygons used by paint_courtyard_rooms.
# The plot's rotated bounding box also includes usable open courtyards.
func inside_solid_room(b:Dictionary,local:Vector3)->bool:
	var plan:Dictionary=b.get("houseDesignV354",{})
	var offset:=Vector2(local.x-float(b.x),local.z-float(b.z))
	var size:Variant=Nav.clearance(b)
	if size==null:return false
	if b.type=="house" and not plan.get("rooms",[]).is_empty() and (plan.get("streetLineV1",false) or plan.get("fences",[]).any(func(f):return f.get("domesticWall",false))):
		var fit:Dictionary=preload("res://data/building_fits.json").data[plan.id]
		var geometry:=preload("res://scripts/house_plan_geometry.gd")
		var scale:=Vector2(fit.scale[0],fit.scale[2])/geometry.PX_PER_M
		var point:Vector2=(offset.rotated(float(b.get("buildingRotationV228",0)))-Vector2(fit.offset[0],fit.offset[2]))/scale+preload("res://scripts/house_plan_collision.gd").origin(plan)
		var path:Array=plan.get("coveredPassage",[])
		for i in range(1,path.size()):
			var closest:=Geometry2D.get_closest_point_to_segment(point*scale,geometry.point(path[i-1])*scale,geometry.point(path[i])*scale)
			if closest.distance_squared_to(point*scale)<=.75:return false
		for room:Dictionary in plan.rooms:
			if Geometry2D.is_point_in_polygon(point,geometry.room_polygon(room)):return true
		return false
	# clearance() already includes the building yaw.
	return absf(offset.x)<float(size.rx)*.6 and absf(offset.y)<float(size.rz)*.6

func detail_city(scene,mine: int,era: int) -> void:
	var city: Dictionary=scene.game.cities[mine]
	scene.active_city_index=mine;scene.player=Vector2i(int(city.c),int(city.r))
	scene.toggle_detail()
	if not scene.detail_mode or not is_instance_valid(scene.detail_root):note("detailkaart ei avanenud");return
	for f in 300:
		scene._process(1.0/30.0);await process_frame
		if not scene.detail_root.tree_pending and f>60:break
	for f in 120:
		scene._process(1.0/30.0);await process_frame
	var detail=scene.detail_root;var people:=0;var still:=0;var old:=0;var clips:={}
	for node in detail.find_children("*","Node3D",true,false):
		if not node.has_meta("human_real") or not node.is_visible_in_tree():continue
		people+=1
		if not node.has_meta("human_hc"):old+=1
		var pl: AnimationPlayer=node.get_meta("human_player") if node.has_meta("human_player") else null
		var c:=str(pl.current_animation) if pl!=null else "(rig)"
		clips[c]=int(clips.get(c,0))+1
		if pl!=null and c=="":still+=1
		if not node.has_meta("human_unit") and int(node.get_meta("human_era",era))!=era:note("inimene %s riided ajastust %s, linn ajastus %d" % [node.name,node.get_meta("human_era"),era])
		var p:Vector3=node.global_position
		if is_nan(p.x) or p.y<-5 or p.y>60:note("inimene %s vales kohas %s" % [node.name,p])
		var local: Vector3=detail.to_local(p)
		for b: Dictionary in city.economy.buildings:
			if b.get("virtual",false) or not b.get("ready",false) or str(b.type) in ["field","road","palisade","stonewall","reinforced_wall","woodgate","gatehouse","pasture","bridge","farm"]:continue
			if inside_solid_room(b,local):
				note("inimene (%s, %s) seisab hoone %s sees" % [node.name,str(node.get_meta("human_job",node.get_meta("human_unit","")))," "+str(b.type)])
	print("DETAIL ",tag," inimesi ",people," vanu ",old," seisjaid ",still," klipid ",clips)
	if people==0:note("detailkaardil pole ühtegi inimest")
	if still>0:note("%d inimest seisab ilma liigutuseta" % still)
	if out_dir!="":
		var hall: Dictionary=city.economy.buildings[0]
		scene.camera_target=Vector3(float(hall.x),0,float(hall.z));scene.zoom=95.0;scene.update_camera()
		for f in 8:
			scene._process(1.0/30.0);await process_frame
		save("%s/%s_linn.png" % [out_dir,tag])
		var cam:=Camera3D.new();cam.fov=38;root.add_child(cam);cam.current=true
		var shown:=0
		for node in detail.find_children("*","Node3D",true,false):
			if shown>=2 or not node.has_meta("human_real") or not node.is_visible_in_tree():continue
			var p:Vector3=node.global_position
			# kaamera hoonetest eemale jäävale küljele, et pilt ei jääks seina taha
			var local_p: Vector3=detail.to_local(p);var away:=Vector2(4.5,5.5);var nearest:=INF
			for b: Dictionary in city.economy.buildings:
				if b.get("virtual",false) or str(b.type) in ["field","road","pasture","farm"]:continue
				var off:=Vector2(local_p.x-float(b.x),local_p.z-float(b.z))
				if off.length()<nearest and off.length()>0.01:nearest=off.length();away=off.normalized()*7.0
			cam.global_position=p+Vector3(away.x,3.4,away.y);cam.look_at(p+Vector3(0,1.3,0))
			for f in 3:
				scene._process(1.0/30.0);await process_frame
			save("%s/%s_inimene%d.png" % [out_dir,tag,shown]);shown+=1
		cam.queue_free()
	scene.toggle_detail()
	for f in 10:
		scene._process(1.0/30.0);await process_frame

func detail_mythic(scene) -> void:
	var sites: Array=scene.game.get("mythicWorld",{}).get("sites",[])
	var city: Dictionary=scene.game.cities[0]
	var best: Dictionary={};var best_d:=INF
	for site: Dictionary in sites:
		if not Village.has_life(site) or site.get("cleared",false):continue
		var d:=Vector2(float(site.c),float(site.r)).distance_to(Vector2(float(city.c),float(city.r)))
		if d<best_d:best_d=d;best=site
	if best.is_empty():print("MÜÜTILINE ",tag," külasid pole");return
	scene.reveal_all=true;scene.selected=Vector2i(int(best.c),int(best.r))
	scene.open_selected_tile()
	if not scene.detail_mode:note("olendi ruudu detailkaart ei avanenud");return
	for f in 300:
		scene._process(1.0/30.0);await process_frame
		if is_instance_valid(scene.detail_root) and not scene.detail_root.tree_pending and f>60:break
	for f in 90:
		scene._process(1.0/30.0);await process_frame
	var acts:={};var count:=0;var focus:=Vector3.ZERO
	for node in scene.detail_root.find_children("*","Node3D",true,false):
		if node.has_meta("village_act"):
			count+=1;acts[str(node.get_meta("village_act"))]=int(acts.get(str(node.get_meta("village_act")),0))+1
			focus=node.global_position
			var shown:=0
			for child in node.get_children():
				if child is Node3D and child.visible:shown+=1
			print("  OLEND ",node.get_meta("village_act")," koht ",node.global_position," nähtav ",node.is_visible_in_tree()," lapsi nähtaval ",shown," klipp ",node.get_meta("clip","")," skaala ",node.scale)
	print("MÜÜTILINE ",tag," ",best.kind," faas ",best.phase," elanikke tegevusega ",count," ",acts)
	if count==0 and str(best.phase) in ["idle","away"]:note("%s küla elanikel pole tegevust" % best.kind)
	if out_dir!="" and count>0:
		var cam:=Camera3D.new();cam.fov=45;root.add_child(cam);cam.current=true
		cam.global_position=focus+Vector3(9,8,11);cam.look_at(focus+Vector3(0,1,0))
		for f in 4:
			scene._process(1.0/30.0);await process_frame
		save("%s/%s_kyla_%s.png" % [out_dir,tag,best.kind]);cam.queue_free()

func save(path: String) -> void:
	root.get_texture().get_image().save_png(path);print("PILT ",path)
