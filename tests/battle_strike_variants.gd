extends SceneTree
const Strike=preload("res://scripts/battle_strikes.gd")
const Moves=preload("res://scripts/combat_moves.gd")
var checks:=0
var failures:=0
func check(ok: bool,message: String) -> void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",message)
func _initialize() -> void:run.call_deferred()
func run() -> void:
 var rig:=Skeleton3D.new();root.add_child(rig)
 for group: String in Moves.BONES:
  var label: String=Moves.BONES[group][0]
  rig.add_bone(label)
  rig.set_bone_rest(rig.find_bone(label),Transform3D(Basis.IDENTITY,Vector3(0,-.28,0)))
 var families:=Moves.FAMILIES.keys()
 var checked_clips:=0
 var soldiers:=Moves.build_library(rig,"Skeleton3D",false,families)
 var champions:=Moves.build_library(rig,"Skeleton3D",false,families,true)
 var mounted:=Moves.build_library(rig,"Skeleton3D",true,families)
 for family: String in families:
  for mode: bool in [true,false]:
   var pool:=Moves.attack_pool(family,mode)
   for seed: int in [-198,-100,-55,-2,0,1,7,17,234]:
    var sequence: Array=[]
    for i: int in 18:sequence.append(Strike.variant(pool,i,seed))
    for k: int in range(0,18,3):
     check({sequence[k]:1,sequence[k+1]:1,sequence[k+2]:1}.size()==3,family+" three distinct clips")
    for k: int in range(1,18):
     check(sequence[k]!=sequence[k-1],family+" no adjacent duplicates")
   var attack_tracks: Dictionary={}
   for n: int in pool:
    var name:="%s_attack_%d"%[family,n]
    check(soldiers.has_animation(name) and mounted.has_animation(name),name+" present")
    var clip:=soldiers.get_animation(name)
    var track:=clip.find_track(NodePath("Skeleton3D:upperArm_R"),Animation.TYPE_ROTATION_3D)
    var lower:=clip.find_track(NodePath("Skeleton3D:thigh_L"),Animation.TYPE_ROTATION_3D)
    if track>=0 and lower>=0:
     var sig:=""
     for frame: int in [5,10,14,18]:
      sig+=str(clip.track_get_key_value(track,frame))+str(clip.track_get_key_value(lower,frame))
     attack_tracks[sig]=true
   check(attack_tracks.size()==3,family+" poses differ at frame 10")
   checked_clips+=3
  var power_tracks: Dictionary={}
  for n in range(1,4):
   var name:="%s_power_%d"%[family,n]
   check(champions.has_animation(name) and not soldiers.has_animation(name) and not mounted.has_animation(name),name+" only on a champion")
   var clip:=champions.get_animation(name)
   check(is_equal_approx(clip.length,Strike.HEAVY_DURATION),name+" heavy duration")
   var track:=clip.find_track(NodePath("Skeleton3D:upperArm_R"),Animation.TYPE_ROTATION_3D)
   if track>=0:power_tracks[str(clip.track_get_key_value(track,14))]=true
  check(power_tracks.size()==3,family+" powerful poses differ at impact")
 for i in range(1,22):
  var n:=Strike.heavy_number(i)
  check(n==(0 if i%3!=0 else (i/3-1)%3+1),"cadence %d"%i)
  check((Strike.damage_factor(n)>1.)==(n>0),"damage modifier %d"%i)
  check((Strike.recovery(n)>0.)==(n>0),"longer recovery %d"%i)
 var actor:={"x":0.0,"z":0.0,"attackTime":14.0,"heading":-PI/2}
 Strike.lock_angle(actor,{"x":0.0,"z":2.0},14.0,false)
 check(Strike.locked(actor,14.4,1.) and is_zero_approx(actor.strikeAimV1),"attack direction uses target, not walking direction")
 check(not Strike.locked(actor,15.2,1.),"expired lock")
 print("STRIKE_UNIT checked=",checks," failed=",failures," regular_slots=",checked_clips)
 quit(0 if failures==0 else 1)
