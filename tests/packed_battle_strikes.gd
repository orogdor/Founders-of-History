extends SceneTree
var failures:=0
var count:=0
func _initialize() -> void:run.call_deferred()
func check(ok: bool,msg: String) -> void:
 count+=1
 if not ok:failures+=1;printerr("FAIL: ",msg)
func facing(a: Dictionary,b: Dictionary) -> float:return atan2(float(b.x)-float(a.x),float(b.z)-float(a.z))
func run() -> void:
 var a:=OS.get_cmdline_user_args()
 if not ProjectSettings.load_resource_pack(a[0],false):quit(3);return
 var Sim=load("res://scripts/battle_simulation.gd")
 var View=load("res://scripts/battle_view.gd")
 var Moves=load("res://scripts/combat_moves.gd")
 var Strike=load("res://scripts/battle_strikes.gd")
 var State=load("res://scripts/battle_state.gd")
 var Arsenal=load("res://scripts/weapon_arsenal.gd")
 if [Sim,View,Moves,Strike,State,Arsenal].any(func(x):return x==null or not x.can_instantiate()):
  printerr("Pack dependency failed");quit(4);return
 var sim=Sim.new()
 var Forms=load("res://scripts/battle_formations.gd")
 var view=View.new()
 var actor=Node3D.new()
 var picks: Array=[]
 for i in 12:
  var picked: Dictionary=view.attack_variant(actor,"0:17","axe",false,float(i))
  picks.append(picked.number)
  check(view.attack_variant(actor,"0:17","sword",false,float(i))==picked,"one clip per strike")
 for i in range(1,12):check(picks[i]!=picks[i-1],"regular selection does not repeat")
 for i in range(0,12,3):check({picks[i]:1,picks[i+1]:1,picks[i+2]:1}.size()==3,"all three regular clips")
 var hero_seed={"kind":"infantry","team":0,"hp":800.,"maxHp":800.,"menCount":1,"combatMode":"auto","heroId":99,"heroName":"Roog","heroLevel":1,"heroAttackMultiplier":1.0,"heroDefense":0}
 var opposing={"kind":"axeman","team":1,"hp":900.,"maxHp":900.,"menCount":1,"combatMode":"manual"}
 var b: Dictionary=State.create({"c":3,"r":4},[hero_seed,opposing])
 if not State.initialize_men(b):
  printerr("Setup failed");quit(5);return
 var us: Dictionary=b.squads[0];var them: Dictionary=b.squads[1]
 # Pure test positioning: make an opponent stand off-axis inside reach.
 var man: Dictionary=us.men[0];var enemy: Dictionary=them.men[0]
 man.x=0.;man.z=0.;enemy.x=0.;enemy.z=1.2
 us.x=0.;us.z=0.;us.anchor={"x":0.,"z":0.};us.deployment=us.anchor.duplicate()
 them.x=0.;them.z=1.2;them.anchor={"x":0.,"z":1.2};them.deployment=them.anchor.duplicate()
 man.heading=PI*.5;enemy.heading=PI;us.heading=man.heading;them.heading=PI
 Forms.set_formation(us,"line",0.0,true)
 Forms.set_formation(them,"hold",0.0,true)
 them.guardPost=true
 man.cool=0.
 var n:=0;var seen: Array=[];var damage: Array=[];var last_at:=-1.
 for i in 4800:
  enemy.x=0.;enemy.z=1.2;enemy.heading=PI
  enemy.fatigue=0.;them.morale=100.
  enemy.routing=false;them.routing=false
  sim.step(b,0.05,0)
  if float(man.get("attackTime",-99.))<=last_at:continue
  last_at=man.attackTime;n+=1
  var heavy:=int(man.get("strikeHeavyV1",0))
  seen.append(heavy)
  damage.append(float(man.get("damageDealt",0.)))
  check(absf(wrapf(float(man.heading)-float(man.strikeAimV1),-PI,PI))<Strike.HERO_AIM+.005,"hero faces choice before sim hit "+str(n))
  print("HIT ",n," ",man.get("heading")," ",man.get("strikeAimV1")," at=",last_at," amount=",damage[-1]-(damage[-2] if damage.size()>1 else 0.)," formation=",us.get("formation"))
  if n==1:check(float(b.elapsed)>.15,"did not strike before turning")
  if n==9:break
 check(seen==[0,0,1,0,0,2,0,0,3],"all three heavy strikes occur in a live simulation")
 if seen.size()==9:
  for i in [2,5,8]:
   var ratio: float=(damage[i]-damage[i-1])/(damage[i-1]-damage[i-2])
   print("HEAVY ",seen[i]," ratio=",ratio)
   check(absf(ratio-Strike.damage_factor(seen[i]))<.002,"actual HP damage uses hero factor")
 view.battle={"elapsed":25.0}
 var sample:={"x":0.,"z":0.,"heading":PI/2.,"attackTime":25.,"strikeAtV1":25.,"strikeAimV1":0.,"strikeHeavyV1":2,"targetId":77}
 view.battle_teams[1]=true
 view.men_lookup["1:77"]={"x":-1.0,"z":0.0,"hp":99.}
 view.face_dt=.02
 for i in 10: view.facing("test_face",sample,{"team":0,"heroId":4})
 check(is_zero_approx(view.facing("test_face",sample,{"team":0,"heroId":4})),"new nearby enemy cannot turn the hero mid-strike")
 var model: Node3D=view.soldier_scene("infantry",0).scene.instantiate();root.add_child(model)
 check(Arsenal.arm(model,"infantry",42,{},0,true),"real default hero skeleton is armed")
 var player: AnimationPlayer=model.get_meta("arsenal_player",null)
 if player!=null:
  var family: String=Arsenal.family(Arsenal.current(model))
  for i in range(1,4):check(player.has_animation(Moves.clip(family,"power",i)),"new animation exists on actual hero model")
  check(player.has_animation(Moves.clip(family,"attack",1)),"actual hero still has basic animations")
 model.queue_free()
 actor.free()
 view.free()
 print("STRIKE_PACK checked=",count," failures=",failures," regular=",picks," hero=",seen," health_left=",enemy.hp)
 quit(0 if failures==0 else 1)
