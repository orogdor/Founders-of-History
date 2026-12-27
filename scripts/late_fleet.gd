extends RefCounted

# Small-ship silhouettes used by the world and detail renderers. The bows
# point along +Z, as do the merchant hulls and the fleet movement markers.
const Kit=preload("res://scripts/freight_vehicles.gd").Kit
const Teams=preload("res://scripts/match_setup.gd")
const IVORY:=Color("eae2ca")
const GLASS:=Color("265266")
const RED:=Color("bc372b")
const STEEL:=Color("687a84")
const IRON:=Color("293644")
const DECK:=Color("a17c51")
const BRASS:=Color("d8a657")
const ORANGE:=Color("ea731f")
const SLATE:=Color("92a6b0")
const LIGHT:=Color("c4d2d7")
static var paint:StandardMaterial3D
static var models:Dictionary={}

static func surface(parent:Node3D,title:String,key:String,make:Callable,place:=Vector3.ZERO)->MeshInstance3D:
 if not models.has(key):
  var kit:=Kit.new()
  make.call(kit)
  if paint==null:
   paint=StandardMaterial3D.new()
   paint.vertex_color_use_as_albedo=true
   paint.vertex_color_is_srgb=true
   paint.metallic=.16
   paint.roughness=.57
  kit.tool.set_material(paint)
  kit.tool.index()
  models[key]=kit.tool.commit()
 var node:=MeshInstance3D.new()
 node.name=title
 node.mesh=models[key]
 node.position=place
 parent.add_child(node)
 return node

static func hull(k:Kit,modern:bool,scout:bool)->void:
 var side:=IVORY if scout and modern else SLATE if modern else IRON
 var deck:=STEEL if modern else DECK
 var stripe:=ORANGE if scout and modern else IVORY if not modern else IRON
 # Transverse frame stations, from the transom to the stem.
 var stations:=[Vector2(-14.,1.78),Vector2(-13.,2.74),Vector2(-10.,3.24),Vector2(-6.,3.58),Vector2(4.,3.58),Vector2(8.,3.21),Vector2(11.,2.59),Vector2(14.,1.29),Vector2(16.,.02)]
 for i in range(1,stations.size()):
  var a:Vector2=stations[i-1]
  var b:Vector2=stations[i]
  var x:=Vector3(a.y,2.4,a.x)
  var y:=Vector3(b.y,2.4,b.x)
  var mirror:=Vector3(-1,1,1)
  k.face(x,y,y*mirror,x*mirror,deck,Vector3.UP)
  for s:float in [-1.,1.]:
   var up:=Vector3.UP
   var out:=Vector3.RIGHT*s
   var multiplier:=Vector3(s,1.,1.)
   var left:=x*multiplier
   var right:=y*multiplier
   k.face(left,right,right-up*.23,left-up*.23,stripe,out)
   k.face(left-up*.23,right-up*.23,right-up*2.08,left-up*2.08,side,out)
   var bottom:=Vector3(.68,1.,1.)
   k.face(left-up*2.08,right-up*2.08,right*bottom-up*3.1,left*bottom-up*3.1,RED,out)
   var n:=maxi(1,ceili((b.x-a.x)/2.4))
   for j in n:
    var post:=left.lerp(right,float(j)/n)
    k.tube(post,post+up*.72,.043,LIGHT,-1.,6)
   for h:float in [.39,.73]:k.tube(left+up*h,right+up*h,.031,LIGHT,-1.,6)
 k.box(Vector3(0,1.14,-14.),Vector3(3.55,2.48,.06),side)
 k.box(Vector3(0,2.31,-14.03),Vector3(3.55,.22,.07),stripe)
 for s:float in [-1.,1.]:
  for i in 12:
   var z:=-8.5+float(i)*1.48
   var x:=3.58 if z<=4. and z>=-6. else 3.58-.085*(-6.-z) if z< -6. else 3.58-.0925*(z-4.)
   k.tube(Vector3((x-.06)*s,1.58,z),Vector3((x+.05)*s,1.58,z),.172,BRASS if not modern else LIGHT)
   k.tube(Vector3((x+.05)*s,1.58,z),Vector3((x+.07)*s,1.58,z),.114,GLASS)
  if scout and modern:
   k.box(Vector3(s*3.59,1.24,2.48),Vector3(.06,1.96,1.06),ORANGE,Basis(Vector3.RIGHT,.32))
   k.box(Vector3(s*3.59,1.24,1.61),Vector3(.06,1.96,.29),GLASS,Basis(Vector3.RIGHT,.32))

static func bridge(k:Kit,modern:bool,scout:bool,heavy:bool)->void:
 var wall:=IVORY if scout else LIGHT if modern else Color("cdc3a7")
 var top:=ORANGE if scout and modern else IRON
 k.box(Vector3(0,3.38,-.58),Vector3(4.4,1.99,7.44),wall)
 k.box(Vector3(0,4.4,-.54),Vector3(4.72,.23,7.65),top)
 k.box(Vector3(0,5.25,1.34),Vector3(4.,1.62,3.24),wall)
 k.box(Vector3(0,6.12,1.34),Vector3(4.53,.21,3.64),top)
 for i in 5:
  k.box(Vector3(-1.57+i*.782,5.52,2.984),Vector3(.62,.67,.085),GLASS,Basis(Vector3.RIGHT,.13 if modern else 0.))
 for s:float in [-1.,1.]:
  for z:float in [-2.84,-1.62,-.4,.8,2.]:k.box(Vector3(2.22*s,3.55,z),Vector3(.07,.6,.83),GLASS)
  for z:float in [.35,1.32,2.27]:k.box(Vector3(2.034*s,5.55,z),Vector3(.088,.69,.8),GLASS)
  k.tube(Vector3(s*2.06,6.23,2.68),Vector3(s*2.06,6.45,2.68),.113,RED if s<0. else Color("21ac77"))
  k.box(Vector3(s*2.56,2.57,-1.42),Vector3(.63,.28,4.),STEEL)
  for t in 9:
   k.box(Vector3(s*2.55,2.81+t*.196,-3.21+t*.39),Vector3(.76,.11,.44),wall)
  k.tube(Vector3(s*2.92,3.41,-3.21),Vector3(s*2.92,4.99,.04),.054,IRON)
 # Life rings on the bridge wings.
 for s:float in [-1.,1.]:
  var centre:=Vector3(s*2.35,3.54,2.73)
  for i in 12:
   var a:=TAU*float(i)/12.
   var b:=TAU*float(i+1)/12.
   k.tube(centre+Vector3(0,sin(a),cos(a))*.37,centre+Vector3(0,sin(b),cos(b))*.37,.094,IVORY if i%3==0 else RED,-1.,6)
 var mast_z:=.28
 for s:float in [-1.,1.]:
  k.tube(Vector3(1.13*s,6.18,mast_z),Vector3(.13*s,9.97,mast_z),.08,STEEL)
 for h:float in [7.6,8.71,9.97]:
  k.box(Vector3(0,h,mast_z),Vector3(3.9 if h<9. else 2.2,.106,.14),IRON)
 k.tube(Vector3(0,6.15,mast_z),Vector3(0,10.36,mast_z),.115,STEEL)
 for z:float in ([-2.2] if not heavy or modern else [-2.2,-5.72]):
  var shade:=SLATE if modern else Color("bd8643")
  var r:=.82 if modern else .92
  k.tube(Vector3(0,2.42,z),Vector3(0,6.82,z-.46),r,shade,r*.94,16)
  k.tube(Vector3(0,6.82,z-.46),Vector3(0,7.03,z-.49),r*.96,RED if not modern else IVORY,r*.95,16)
  k.tube(Vector3(0,7.03,z-.49),Vector3(0,7.63,z-.54),r*.95,IRON,r*.918,16)
 for i in 3:
  var y:=6.35+i*.24
  k.tube(Vector3(-.69,y,mast_z),Vector3(.69,y,mast_z),.048,STEEL)

static func mount(k:Kit,modern:bool,scout:bool,heavy:bool)->void:
 if scout:
  # Launch and survey equipment in the work deck aft.
  k.box(Vector3(0,2.71,-8.5),Vector3(2.24,.59,4.74),ORANGE if modern else DECK)
  for s:float in [-1.,1.]:
   k.tube(Vector3(s,3.,-10.46),Vector3(s,3.,-6.36),.32,IRON if modern else IVORY)
   k.tube(Vector3(s*2.3,2.41,-6.8),Vector3(s*2.3,5.34,-7.83),.097,BRASS)
   k.tube(Vector3(s*2.3,5.34,-7.83),Vector3(s*2.3,2.4,-8.71),.097,BRASS)
  k.tube(Vector3(-2.39,5.34,-7.83),Vector3(2.39,5.34,-7.83),.127,BRASS)
  for z:float in [-9.6,-8.,-6.51]:k.box(Vector3(0,3.09,z),Vector3(1.64,.12,.48),IVORY)
  for z:float in [6.,9.2]:
   k.tube(Vector3(0,2.41,z),Vector3(0,3.,z),.76,STEEL)
   k.tube(Vector3(0,3.,z),Vector3(0,3.16,z),.88,ORANGE)
 elif not heavy:
  # Lighter single bow gun, aft boat cradle, and deck winch.
  k.tube(Vector3(0,2.4,8.),Vector3(0,3.54,8.),1.41,LIGHT,.94,16)
  k.tube(Vector3(0,3.18,8.52),Vector3(0,3.7,12.31),.167,IRON,.096)
  for s:float in [-1.,1.]:
   k.box(Vector3(s*1.04,2.62,-9.4),Vector3(.32,.43,4.4),IRON)
   k.tube(Vector3(s*.97,3.,-11.35),Vector3(s*.97,3.,-7.38),.25,SLATE)
  k.box(Vector3(0,2.84,-9.4),Vector3(1.91,.37,4.),IVORY)
  for z:float in [-10.8,-9.5,-8.14]:k.box(Vector3(0,3.08,z),Vector3(1.58,.12,.25),DECK)
  k.tube(Vector3(0,2.4,-12.56),Vector3(0,3.,-12.56),.6,IRON)
 else:
  for s:float in [-1.,1.]:
   if modern and s<0.:
    # A helicopter landing circle replaces the stern gun on the frigate.
    k.box(Vector3(0,2.57,-9.41),Vector3(5.83,.34,7.77),IRON)
    k.tube(Vector3(0,2.74,-9.41),Vector3(0,2.76,-9.41),2.59,IVORY,-1.,32)
    k.tube(Vector3(0,2.76,-9.41),Vector3(0,2.78,-9.41),2.4,STEEL,-1.,32)
    for z:float in [-.92,.92]:k.box(Vector3(0,2.81,-9.41+z),Vector3(2.46,.06,.33),IVORY)
    k.box(Vector3(0,2.81,-9.41),Vector3(.32,.06,2.),IVORY)
    for x:float in [-1.17,1.17]:
     k.box(Vector3(x,3.12,-4.99),Vector3(1.38,1.23,1.34),SLATE)
     k.tube(Vector3(x,3.7,-4.99),Vector3(x,4.32,-4.99),.65,LIGHT,.44)
    continue
   var z:=7.4 if s>0. else -9.56
   k.tube(Vector3(0,2.36,z),Vector3(0,2.94,z),1.85,IRON,-1.,20)
   k.tube(Vector3(0,2.94,z),Vector3(0,4.21,z),1.68,SLATE if modern else IRON,1.25 if modern else 1.68,20)
   k.tube(Vector3(0,4.2,z),Vector3(0,4.32,z),1.27 if modern else 1.72,LIGHT,-1.,20)
   for x:float in [-.45,.45]:
    k.tube(Vector3(x,3.73,z+s*.81),Vector3(x,4.24,z+s*4.68),.2,STEEL,.134)
    k.tube(Vector3(x,4.21,z+s*4.46),Vector3(x,4.26,z+s*4.75),.18,IRON)
 for s:float in [-1.,1.]:
  k.tube(Vector3(2.39*s,2.35,-11.63),Vector3(2.39*s,2.89,-11.63),.14,IRON)

static func antenna(k:Kit)->void:
 k.box(Vector3.ZERO,Vector3(3.37,.37,.31),IVORY)
 k.box(Vector3(0,.01,.16),Vector3(3.15,.22,.03),GLASS)

static func ensign(k:Kit,team:int)->void:
 k.tube(Vector3.ZERO,Vector3(0,3.,0),.062,STEEL)
 k.box(Vector3(.682,2.49,0),Vector3(1.35,.94,.055),Teams.tint(team))
 k.box(Vector3(.29,2.49,0),Vector3(.123,.94,.072),IVORY)

static func build(root:Node3D,kind:String,team:int,age:int)->void:
 var scout:=kind=="dispatch"
 var modern:=age>=6
 var heavy:=kind=="ram_galley"
 var id:=("fast" if scout else "guard")+str(age)
 root.scale*=.71 if scout else 1.06 if heavy else .92
 surface(root,"PatrolHull" if scout else "ArmouredHull",id+"Hull",hull.bind(modern,scout))
 surface(root,"Wheelhouse",kind+str(age)+"Bridge",bridge.bind(modern,scout,heavy))
 surface(root,"SurveyLaunch" if scout else "Turrets",kind+str(age)+"Duty",mount.bind(modern,scout,heavy))
 surface(root,"Ensign","flag"+Teams.tint(team).to_html(),ensign.bind(team),Vector3(0,2.39,-13.7))
 if modern:surface(root,"Radar","radar",antenna,Vector3(0,10.39,.28))

static func animate(model:Node3D,time:float,ship:Dictionary)->void:
 var radar:=model.get_node_or_null("Radar")
 var t:=time+fposmod(float(ship.get("id",0))*2.39996,TAU)
 if radar!=null:radar.rotation.y=fposmod(t*.89,TAU)
 var wake:MeshInstance3D=model.get_node_or_null("Wake")
 if wake==null:return
 var moving:bool=not ship.get("path",[]).is_empty()
 var swell:=1. if moving else .44
 model.rotation.z=.023*sin(t*1.63)*swell
 model.rotation.x=.007*sin(t*1.24+.7)*swell
 model.position.y=model.scale.y*.097*sin(t*1.32)*swell
 wake.visible=moving
 var plume:=model.get_node_or_null("PeriodVapor")
 if plume!=null:plume.visible=moving
 if not moving:return
 wake.set_instance_shader_parameter("voyage",Vector2(t,1.))
 # The existing wake shader is sized for a ten-unit keel. Detail fleets
 # sit .25 m above mean water and the moving foam should follow the water.
 var level:=model.basis.inverse()
 wake.basis=level*Basis.from_scale(Vector3(float(model.get_meta("wake_width"))*3.,1.,3.)*model.scale)
 wake.position=level*Vector3(0.,-.205/model.get_parent().scale.y-model.position.y,-10.2*model.scale.z)
