extends SceneTree
# Usage: godot --headless -s tests/iron_network.gd -- SEED OUTDIR [inland|continents|tectonic] [rivals] [step] [war]
# Run at Normal speed with coarse headless frames. The first realm completing
# the Iron Age topic count and prerequisites ends the run. Civics stays locked.
const AIResearch=preload("res://scripts/ai_research.gd")
const District=preload("res://scripts/district_context.gd")
const Needs=preload("res://scripts/city_needs.gd")
const RuralSites=preload("res://scripts/ai_rural.gd")
const AIMilitary=preload("res://scripts/ai_military.gd")
var raids:={}
var out: String
const Science=preload("res://scripts/research_rules.gd")
var step_size:=3.
var policy_note:="Player policy uses explicit plot offers, builder staffing and focused iron research; technology ages not forced. The test player pays to recruit a settler and follows normal settlement rules. Trade volume is separate from payments."
func _initialize():run.call_deferred()
func save_report(scene,seed:int,phase:String,first_iron:float,events:Array,records:Dictionary)->void:
 var cities:=[]
 for city:Dictionary in scene.game.cities:
  var team:int=city.team
  var buildings:=District.all_buildings(city)
  var counts:={}
  for b:Dictionary in buildings:
   if float(b.get("hp",0))<=0:continue
   var k:=str(b.type)+( "_valmis" if b.get("ready",false) else "_ehitusel")
   counts[k]=int(counts.get(k,0))+1
  var realm:Dictionary=city.economy.realms[team]
  var needs:Dictionary=Needs.calculate(city,int(scene.game.ages[team]))
  var villages:=0
  for site:Dictionary in city.get("districts",{}).values():
   if not RuralSites.village_kind(city,site).is_empty():villages+=1
  var rural:=[]
  for site:Dictionary in city.get("districts",{}).values():
   if site.has("village"):rural.append(site.village)
  cities.append({"network":rural,"delivered":city.get("villageReceived",0.),"trips":city.get("villageTrips",0),"focus":city.get("nationalFocus",""),"chartered":city.has("charterOrigin"),"fetch":needs.waterFetch,"thirst":realm.get("waterShortage",false),"villages":villages,"nimi":city.name,"id":city.id,"team":team,"c":city.c,"r":city.r,"era":scene.game.ages[team],"population":realm.pop,"resources":realm.resources,"buildings":counts,"trade_totals":city.get("tradeTotals",{}),"ledger":city.get("tradeLedger",[]),"perimeter":city.get("perimeterIntegrity",{}),"food_need":realm.get("foodNeed"),"starving":realm.get("foodShortage"),"trade_income":city.get("tradeIncome",{}),"trade_income_goods":city.get("tradeIncomeGoods",{}),"trade_history_collected":records.get(str(city.id),{}).values(),"happiness":needs.happiness,"happiness_target":needs.happiness_target,"housing_ratio":needs.housing,"employment_ratio":needs.employment,"water_minutes":needs.water_minutes,"need_targets":needs.need,"food_minutes":needs.food_minutes,"food_variety":needs.foods,"clothing_variety":needs.fabrics,"luxury_variety":needs.luxuries})
 var file:=FileAccess.open(out+"/tulemus-%05d.json"%int(scene.game.time),FileAccess.WRITE)
 file.store_string(JSON.stringify({"seed":seed,"phase":phase,"time":scene.game.time,"first_player_iron":first_iron,"ages":scene.game.ages,"strategy":scene.game.get("realmStrategies",{}),"iron":scene.game.research.map(func(r):return Science.age_count(r.known,2)),"roads":scene.game.get("worldRoads",{}).size(),"timestep":step_size,"cities":cities,"history":scene.game.get("conflictHistory",[]),"relations":scene.game.get("relations",{}),"events":events,"raids":raids,"wages":scene.game.get("armyPayV1",{}),"research":scene.game.research.map(func(v):return [v.get("active"),v.get("ageWait"),v.get("known",[]).size()]),"traders":scene.game.get("merchants",[]).size(),"plans":scene.game.get("aiCampaign",{}),"armies":scene.game.armies,"soldiers":scene.game.units.filter(func(u):return AIMilitary.combat(u)).map(func(u):return [u.team,u.kind,u.get("hp",0)]),"army_count":scene.game.get("armies",[]).size(),"note":policy_note},"  "))
 file.close()
func collect(scene,events:Array,records:Dictionary)->void:
 for e in scene.game.get("events",[]):
  if e not in events:events.append(e.duplicate(true))
 for city:Dictionary in scene.game.cities:
  var id:=str(city.id)
  if not records.has(id):records[id]={}
  for row:Dictionary in city.get("tradeHistory",[]):
   var k:="%s:%s:%s:%s"%[row.slot,row.partner,row.key,row.incoming]
   records[id][k]=row.duplicate(true)
# Player policy explicitly advertises plots through the same public action.
# Families still decide whether they can afford and settle the offered land.
func offer_player_plot(scene,city:Dictionary,frame:int)->void:
 if city.get("landOffers",[]).filter(func(l):return l.get("type","")=="house").size()>=3:return
 var hall:Dictionary=city.economy.buildings[0]
 var offset:=int(frame/240)%32
 for j in 16:
  var i:=(offset+j)%32
  var angle:=float(i)*TAU/16.
  var radius:=22. if i<16 else 40.
  var p:=Vector2(hall.x,hall.z)+Vector2(cos(angle),sin(angle))*radius
  scene.offer_draft={"type":"house","width":22.,"depth":20.,"clipped":true}
  scene.build_position=p
  var before:int=city.get("landOffers",[]).size()
  scene.publish_offer(city)
  if city.get("landOffers",[]).size()>before:
   print("PLAYER_PLOT_GRANTED ",scene.game.time," ",p)
   break
 scene.offer_draft={}

func iron_complete(state:Dictionary)->bool:
 for team in state.ages.size():
  if int(state.ages[team])<2:continue
  var r:Dictionary=state.research[team]
  if Science.age_count(r.known,2)>=int(Science.DATA.data.ageGoals[2]) and Science.DATA.data.techs.civics.requires.all(func(id):return id in r.known):return true
 return false

func run()->void:
 var args:=OS.get_cmdline_user_args()
 if args.size()<2:
  push_error("Specify seed and output directory")
  quit(2)
  return
 var seed:=int(args[0]);out=args[1]
 DirAccess.make_dir_recursive_absolute(out)
 var world_type:=args[2] if args.size()>2 else "inland"
 var scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
 await process_frame
 var menu=scene.game_hud.game_menu;menu.open_menu();menu.seed.text=str(seed)
 for i in menu.world_type.item_count:
  if menu.world_type.get_item_metadata(i)==world_type:menu.world_type.select(i)
 menu.size_choice.select(0);menu.opponents.select(int(args[3])-1 if args.size()>3 else 1)
 if args.size()>4:step_size=clampf(float(args[4]),.25,8.)
 for i in menu.tempo.item_count:
  if menu.tempo.get_item_metadata(i)=="normal":menu.tempo.select(i);break
 menu.difficulty.select(1);menu.start_new()
 while scene.generation_thread!=null or not scene.pending_load.is_empty():await process_frame
 menu.close_menu();scene.set_process(false);scene.paused=false;scene.autosave_suspended=true
 print("WORLD_READY ",seed," ",world_type," tempo ",menu.tempo.get_item_metadata(menu.tempo.selected)," grid ",scene.grid.size()," teams ",scene.game.ages.size())
 var frame:=0
 while scene.game.time<121.:
  scene._process(step_size)
  frame+=1
  if frame%40==0:await process_frame
 scene.found_suggested_migration_city()
 if not scene.city_created:
  print("PLAYER_FOUNDING_FAILED ",seed);quit(2);return
 var city:Dictionary=scene.game.cities[scene.active_city_index]
 var runtime:Dictionary=scene.ensure_city_runtime(city)
 var colonist:=false
 var expanded:=false
 var first_bronze:=false
 var first_iron:=-1.
 var war_policy:=args.size()>5 and args[5]=="war"
 var war_attempted:=false
 if war_policy:policy_note+=" War scenario: the player declares war on the closest rival after sixty minutes and uses normal AI recruitment and attack planning."
 var events:=[];var records:Dictionary={}
 var last_record:=0
 var last_save:=0
 var last_snapshot:=0
 var previous_battle:=false
 var saved_battles:=0
 var battle_ref:Dictionary={}
 var recorded_end:=false
 var wall_start:=Time.get_ticks_msec()
 while true:
  scene._process(step_size)
  frame+=1
  if int(scene.game.ages[0])>=1 and not first_bronze:
   first_bronze=true
   print("BRONZE_REACHED ",scene.game.time)
  if frame%4==0 and not expanded:
   if not colonist and scene.game.time>=600. and city.economy.realms[0].pop>=8:
    var recruitment:=preload("res://scripts/settlement_rules.gd").recruit_settler(scene.game,city)
    if recruitment.has("settler"):
     colonist=true
     print("SETTLER_RECRUITED ",scene.game.time)
    elif frame%100==0:print("WAIT_SETTLER ",scene.game.time," ",recruitment.error)
   if colonist:
    scene.manage_ai_settlers(0)
    for town:Dictionary in scene.game.cities:
     if town.team==0 and town.id!=city.id:
      print("SECOND_CITY ",scene.game.time," ",town.name)
      expanded=true
  if frame%4==0:
   if expanded:
    for town:Dictionary in scene.game.cities:
     if town.team==0 and town.id!=city.id:
      scene.tick_ai_build(town,scene.ensure_city_runtime(town))
      scene.tick_ai_field(town,town)
   scene.tick_ai_build(city,runtime);scene.tick_ai_field(city,city)
  if frame%4==0:
   var research:Dictionary=scene.game.research[0]
   if research.active==null:
    var goal:Variant=AIResearch.next_for_goals(research,["hunting","settlement","water","woodworking","learning","agriculture","iron","civics"])
    if goal!=null:preload("res://scripts/research_rules.gd").start_research(scene.game,0,str(goal))
    else:AIResearch.plan(scene.game,0,scene.ai_has_coastal_county(0))
  if frame%40==0:
   for idx in scene.game.cities.size():
    var town:Dictionary=scene.game.cities[idx]
    if town.team!=0:continue
    var prev:int=scene.active_city_index
    scene.active_city_index=idx
    offer_player_plot(scene,town,frame*6)
    scene.active_city_index=prev
  if scene.game.time>=24000.:
   save_report(scene,seed,"ajalimiit",first_iron,events,records)
   scene.save_partial(false,out+"/seis.json")
   print("TIME_LIMIT");quit(3);return
  if frame%100==0:
   var desired:=clampf(floorf(float(city.economy.realms[0].pop)*.15),1.,5.)
   if float(city.get("builderCount",1))!=desired:
    scene.change_builder_limit(desired)
    print("PLAYER_BUILDERS_SET ",scene.game.time," ",desired)
  if war_policy and not war_attempted and float(scene.game.time)>=3600.:
   var closest:Dictionary={};var distance:=INF
   for rival:Dictionary in scene.game.cities:
    if int(rival.team)==0:continue
    var d:=Vector2(city.c,city.r).distance_to(Vector2(rival.c,rival.r))
    if d<distance:closest=rival;distance=d
   if not closest.is_empty():
    var result:=preload("res://scripts/diplomacy_rules.gd").change_player_relation(scene.game,int(closest.team),"war")
    if result.has("ok"):
     war_attempted=true
     print("PLAYER_DECLARED_WAR ",scene.game.time," team=",closest.team," city=",closest.name)
  if war_policy and war_attempted:
   if frame%4==0:preload("res://scripts/ai_military.gd").tick(scene.game,city)
   if frame%120==0:preload("res://scripts/ai_military.gd").plan_attack(scene.game,0,scene.merchant_land_path)
  if frame%10==0:
   for raid:Dictionary in scene.game.get("raidsV276",[]):
    raids[str(raid.get("id",raid.start))]=[raid.start,raid.get("to"),raid.get("kind"),raid.get("men")]
  var battle=scene.game.get("battle")
  if not battle_ref.is_empty() and not recorded_end and battle_ref.get("result")!=null:
   events.append({"time":scene.game.time,"battle_result":battle_ref.get("result"),"winner_team":battle_ref.get("winnerTeam"),"cell":battle_ref.get("cell",{})})
   recorded_end=true
  if battle is Dictionary and not previous_battle:
   battle_ref=battle
   recorded_end=false
   events.append({"time":scene.game.time,"battle_start":true,"cell":battle.get("cell",{}),"teams":battle.get("squads",[]).map(func(a):return a.get("team"))})
   saved_battles+=1
   var battle_folder:=out+"/battles"
   DirAccess.make_dir_recursive_absolute(battle_folder)
   scene.save_partial(false,battle_folder+"/lahing-%02d.json"%saved_battles)
  previous_battle=battle is Dictionary
  if first_iron<0 and int(scene.game.ages[0])>=2:
   first_iron=float(scene.game.time);print("IRON_REACHED ",seed," ",first_iron)
  if int(scene.game.time)-last_record>=60:
   collect(scene,events,records);last_record=int(scene.game.time)
  if int(scene.game.time)-last_save>=300:
   save_report(scene,seed,"pooleli",first_iron,events,records);last_save=int(scene.game.time)
   print("SCIENCE ",scene.game.research[0].active," wait=",scene.game.research[0].get("ageWait"))
   print("PROGRESS ",seed," T=",last_save," ages=",scene.game.ages," cities=",scene.game.cities.size()," iron=",scene.game.research.map(func(r):return Science.age_count(r.known,2))," elapsed=",(Time.get_ticks_msec()-wall_start)/1000.)
   await process_frame
  if int(scene.game.time)-last_snapshot>=3600 or (iron_complete(scene.game)):
   if scene.save_partial(false,out+"/seis.json"):
    last_snapshot=int(scene.game.time)
    DirAccess.remove_absolute(out+"/seis.json.bak")
    print("SNAPSHOT ",seed," ",last_snapshot)
   else:print("SAVE_FAILED ",seed)
  if scene.game.get("winner")!=null:
   collect(scene,events,records);save_report(scene,seed,"mäng lõppes",first_iron,events,records)
   scene.save_partial(false,out+"/seis.json")
   print("GAME_OVER ",seed," ",scene.game.winner)
   quit();return
  if iron_complete(scene.game):break
 collect(scene,events,records);save_report(scene,seed,"valmis",first_iron,events,records)
 print("CAMPAIGN_DONE ",seed," ",scene.game.time)
 scene.queue_free()
 await process_frame
 await process_frame
 quit()
