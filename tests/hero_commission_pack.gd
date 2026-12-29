extends SceneTree
var C: GDScript
var Q: GDScript
var H: GDScript
var I: GDScript
var V: GDScript
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL ",what)
func route(from:Dictionary,to:Dictionary,_team:int)->Array:
 var c:=int(from.c);var r:=int(from.r);var path:Array=[]
 while c!=int(to.c):
  c+=1 if int(to.c)>c else -1
  path.append({"c":c,"r":r})
 while r!=int(to.r):
  r+=1 if int(to.r)>r else -1
  path.append({"c":c,"r":r})
 return path
func traversable(p:Dictionary)->bool:return int(p.c)>=0 and int(p.r)>=0
func fixture()->Dictionary:
 return {"time":0.0,"ages":[1],"cities":[{"id":10,"team":0,"c":6,"r":6,"name":"Taaramäe","economy":{"buildings":[{"kind":"tailor"},{"kind":"pottery_kiln"},{"kind":"mill"},{"kind":"pasture"}],"realms":[{"resources":{"bread":30.0,"gold":500.0,"pottery":14.0,"grain":30.0}}]}}],"explored":[{}],"raidsV276":[]}
func exercise(d:Dictionary,do_reload:bool,aid:bool)->void:
 var state:=fixture();state.ages=[int(d.age)];H.tick(state,0.0,true,route,traversable)
 Q.data(state).nextScan=999999.
 var city:Dictionary=state.cities[0];var hero:Dictionary=state.roamingHeroesV1.heroes[0]
 var sites:Array=[{"c":5,"r":8,"count":int(d.count)}]
 if d.id=="crab_shell":sites=[{"c":7,"r":6,"count":4},{"c":7,"r":8,"count":3},{"c":9,"r":8,"count":3}]
 var q:Dictionary=Q.spawn(state,city,d,sites,0.0,route)
 check(not q.is_empty(),"incident created "+str(d.id))
 if q.is_empty():return
 var id:=int(q.id);var seen:={}
 var loaded:=false;var was_helped:=false;var attempted_duplicate:=false
 for tick: int in range(1,1401):
  state.time=float(tick)
  Q.observe(state,[],0,route,traversable) if q.status=="incident" else null
  H.tick(state,1.0,true,route,traversable)
  seen[q.status]=true
  if aid and not was_helped and q.needsHelp:
   var answer:String=Q.help(state,id,10)
   check(answer=="The supplies were sent on their way.","optional aid accepted")
   var duplicate:String=Q.help(state,id,10)
   check(duplicate!="The supplies were sent on their way.","aid cannot be sent twice")
   was_helped=true
  if do_reload and not loaded and q.status=="work" and float(q.progress)>=1:
   var load_state: Variant=JSON.parse_string(JSON.stringify(state))
   check(load_state is Dictionary,"JSON roundtrip "+str(d.id))
   if not load_state is Dictionary:break
   state=load_state
   q=Q.quest(state,id)
   hero=state.roamingHeroesV1.heroes[0]
   city=state.cities[0]
   loaded=true
  if q.status in ["done","failed"]:break
 check(q.status=="done","finished "+str(d.id)+" status="+str(q.status))
 check(seen.has("track") and seen.has("work") and seen.has("return"),"real route/work/return "+str(d.id))
 check(int(hero.get("questGold",0))>0,"resident paid "+str(d.id))
 check(is_equal_approx(float(Q.stock(city).get("gold",0.)),500.0),"town gold untouched "+str(d.id))
 check(int(q.get("earned",0))>0,"earned personal XP "+str(d.id))
 var paid:=int(hero.get("questGold",0));var xp:=int(hero.get("xp",0))
 Q.finish(state,q,hero,city,float(state.time))
 check(paid==int(hero.get("questGold",0)) and xp==int(hero.get("xp",0)),"no duplicate reward "+str(d.id))
 if d.id=="crab_shell":
  check(loaded and int(q.delivered)==10,"all ten shells across JSON")
  var ids: Dictionary={}
  for o:Dictionary in q.objects:
   ids[str(o.id)]=true
   check(o.status=="delivered" and o.kind=="crab_shell","delivered shell ID")
  check(ids.size()==10,"unique shells")
  state.time=float(state.time)+28.0;Q.craft(state,[hero])
  check(hero.has("carapaceArmourV1"),"tailor finished one actual armour reward")
  check(was_helped and int(hero.loyalty.get("10",{}).get("rank",0))==1,"aid improved local loyalty")
  check(is_equal_approx(float(Q.stock(city).bread),26.0),"sent four bread once")
 if d.id=="lost_factor":check(int(hero.get("roadScout",{}).get("quest",-1))==id,"the missing factor earns the actual travelling scout")
 if d.id=="lists":check(int(hero.get("guildPennants",0))==1,"one pennant per completed tournament")
 if d.id=="ruin_blade":
  var without:=hero.duplicate(true)
  without.erase("patternBlade")
  check(int(Q.XP.stats(hero).attack)==int(Q.XP.stats(without).attack)+1,"the recovered weapon affects combat once")
 if d.id=="family_heirloom":
  check(int(q.delivered)==1 and q.objects.size()==1 and q.objects[0].owner==q.objects[0].originalOwner,"actual item and owner conserved")
 if d.id=="potter_cargo":
  check(is_equal_approx(float(Q.stock(city).pottery),8.0+float(q.delivered)),"real resource lost and restored only if returned")
 print("QUEST ",d.id," status=",q.status," time=",state.time," paid=",paid," xp=",xp," amount=",q.get("delivered",-1))
func run()->void:
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty() and not ProjectSettings.load_resource_pack(args[0],false):quit(5);return
 C=load("res://scripts/hero_quest_catalog.gd");Q=load("res://scripts/hero_quests.gd");H=load("res://scripts/roaming_heroes.gd")
 I=load("res://scripts/hero_quest_incident.gd");V=load("res://scripts/hero_quest_view.gd")
 var data: Array=C.all();check(data.size()==37,"catalog size")
 for d:Dictionary in data:exercise(d,d.id=="crab_shell",d.id=="crab_shell")
 var stage:=fixture()
 var map:Array=[]
 for r in 15:
  for c in 15:map.append({"land":true,"mountain":false,"biome":"forest","river":c==7 or r==8})
 var sites:Array=Q.choose_sites(stage,stage.cities[0],C.get_quest("crab_shell"),map,15,route,traversable)
 check(sites.size()==3,"three reachable fresh water sites chosen from map")
 for site:Dictionary in sites:check(Q.water_near(map,15,int(site.c),int(site.r)),"fresh water adjacent")
 var indoors:Array=[]
 for j in 225:indoors.append({"land":true,"biome":"forest"})
 check(Q.choose_sites(stage,stage.cities[0],C.get_quest("crab_shell"),indoors,15,route,traversable).is_empty(),"no unreachable inland promise")
 var assets=load("res://scripts/hero_quest_crab_art.gd")
 var crab:Node3D=assets.make(123);root.add_child(crab)
 for state_name in ["idle","walk","attack","retreat","fallen"]:assets.pose(crab,state_name,.49)
 var carapace:Node3D=assets.shell(123);root.add_child(carapace)
 check(crab.find_child("BodyRig",true,false)!=null and carapace.get_child_count()>0,"real articulated crab and shell")
 var w:Window=load("res://scripts/hero_quest_window.gd").new();root.add_child(w);w.open([],10)
 await process_frame
 check(w.has_node("QuestLedgerRoot") or w.get_child_count()>0,"native ledger opens")
 w.queue_free();crab.queue_free();carapace.queue_free()
 print("HERO_COMMISSION_PACK checks=",checks," failures=",failures)
 quit(0 if failures==0 else 1)
