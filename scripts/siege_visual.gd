extends RefCounted
## The bolt-thrower on wall towers and what it shoots (war_machines.gd "ballista").
const Machines=preload("res://scripts/war_machines.gd")
const Builder=preload("res://scripts/heritage_mesh.gd")
static func ballista(team:=0) -> Node3D:
 return Machines.scene("ballista",team).instantiate()
static func bolt() -> Node3D:
 var root:=Node3D.new();var m:=Builder.new()
 m.pole(Vector3(0,0,-1.1),Vector3(0,0,1.2),0.035,0.035,"timber",Machines.PALE,8);m.pole(Vector3(0,0,1.2),Vector3(0,0,1.55),0.075,0.004,"iron",Machines.STEEL,4)
 for i in 3:
  var a:=TAU*i/3.0;var d:=Vector3(cos(a),sin(a),0)
  m.quad(Vector3(0,0,-1.1),Vector3(0,0,-1.1)+d*0.13,Vector3(0,0,-0.75)+d*0.10,Vector3(0,0,-0.6),"paint",Color(0.72,0.66,0.52));m.quad(Vector3(0,0,-0.6),Vector3(0,0,-0.75)+d*0.10,Vector3(0,0,-1.1)+d*0.13,Vector3(0,0,-1.1),"paint",Color(0.72,0.66,0.52))
 m.install(root,1.0);return root
