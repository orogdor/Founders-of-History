extends SceneTree
const Motion=preload("res://scripts/animal_motion.gd")
func _initialize():run.call_deferred()
func run():
 for n in ["wolf","horse","deer"]:
  var a=Motion.Beasts.make(n,27)
  root.add_child(a)
  var s=a.get_node("Skeleton3D")
  var player=a.get_node("AnimationPlayer")
  var counts=[]
  for tag in ["Near","Mid","Far"]:
   var m=s.get_node(tag)
   var ar=m.mesh.surface_get_arrays(0)
   counts.append(ar[12].size()/3)
   assert(m.skin and m.material_override.get_shader_parameter("hide_tex"))
   for i in ar[0].size():
    var total=0.
    for j in range(i*4,i*4+4):
     assert(ar[10][j]<m.skin.get_bind_count())
     total+=ar[11][j]
    assert(abs(total-1.)<.001)
  assert(counts[0]<=24000 and counts[1]<=6500 and counts[2]<=1800)
  var t=0.
  for clip in player.get_animation_list():
   for i in 12:
    t+=.1
    Motion.pose(a,clip,t,.1)
    for k in s.get_bone_count():assert(s.get_bone_global_pose(k).is_finite())
  print(n,counts,player.get_animation_list())
  a.free()
 quit()
