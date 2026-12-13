extends SceneTree
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL ",what)
func run()->void:
 var args:=OS.get_cmdline_user_args()
 if not ProjectSettings.load_resource_pack(args[0],false):quit(5);return
 var ext:=GDExtensionManager.load_extension("res://addons/terrain_3d/terrain.gdextension")
 if ext!=OK and not ClassDB.class_exists("Terrain3D"):quit(6);return
 var Q=load("res://scripts/hero_quests.gd");var H=load("res://scripts/roaming_heroes.gd")
 var scene: Node=load("res://main.tscn").instantiate()
 root.add_child(scene);current_scene=scene
 await process_frame
 var menu=scene.game_hud.game_menu
 menu.open_menu()
 menu.seed.text="4242"
 for i: int in menu.world_type.item_count:
  if menu.world_type.get_item_metadata(i)=="inland":menu.world_type.select(i)
 menu.difficulty.select(1);menu.start_new()
 var deadline:=Time.get_ticks_msec()+300000
 while scene.generation_thread!=null or not scene.pending_load.is_empty():
  if Time.get_ticks_msec()>deadline:check(false,"native map generated");stop();return
  await process_frame
 menu.close_menu()
 scene.set_process(false);scene.paused=false
 var it:=0
 while float(scene.game.time)<122. and it<1500:
  scene._process(.25);it+=1
  if it%40==0:await process_frame
 var own:=-1
 for i in scene.game.cities.size():
  if int(scene.game.cities[i].team)==0:own=i;break
 check(own>=0,"native new game founded a town")
 if own<0:stop();return
 scene.active_city_index=own;scene.city_created=true
 var state:Dictionary=scene.game;var city: Dictionary=state.cities[own]
 state.ages[0]=1
 if not state.has("roamingHeroesV1"):state.roamingHeroesV1={"heroes":[],"origins":[]}
 H.spawn(state,state.roamingHeroesV1)
 # Wait for the next resident survey after the Bronze Age test advance.
 for step in 90:
  state.time=float(state.time)+1.0
  H.tick(state,1.0,true,scene.merchant_land_path,scene.army_can_traverse,scene.grid,load("res://scripts/campaign_grid.gd").COLS)
  if Q.rows(state).any(func(q):return int(q.city)==int(city.id)):
   break
 var count:=0
 for q:Dictionary in Q.rows(state):
  if int(q.city)==int(city.id):count+=1;print("NATIVE_POST ",q.key," status=",q.status)
 check(count>0,"new map generated commission using actual navigation")
 scene.open_hero_ledger()
 await process_frame
 var button:=scene.hero_ledger.find_child("HeroCommissions",true,false) as Button
 check(button!=null,"entry button exists in hero ledger")
 if button!=null:button.pressed.emit()
 await process_frame
 var win:Window=scene.hero_commissions
 check(is_instance_valid(win) and win.visible,"actual commission journal opened")
 var completed:=false
 for t in 950:
  state.time=float(state.time)+1.0
  H.tick(state,1.0,true,scene.merchant_land_path,scene.army_can_traverse,scene.grid,load("res://scripts/campaign_grid.gd").COLS)
  if t%24==0:
   scene.update_hero_commission_views()
   await process_frame
  for q:Dictionary in Q.rows(state):
   if int(q.city)!=int(city.id) or str(q.status)!="done":continue
   print("NATIVE_COMPLETE ",q.key," time=",state.time," hero=",q.get("heroName")," payout=",q.get("paid")," items=",q.get("delivered"))
   completed=true;break
  if completed:break
 check(completed,"native path route from town to commission and back")
 stop()

func stop()->void:
 print("HERO_COMMISSION_ENTRY checks=",checks," failures=",failures)
 quit(0 if failures==0 else 1)
