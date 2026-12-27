extends RefCounted

# Forward is +Z. One shared, vertex-coloured mesh per rigid assembly.
# Keep the driving pins, rods, axles and propellers as independent pivots.
const STEEL:=Color("405064")
const BLACK:=Color("182230")
const BRASS:=Color("ecb955")
const IVORY:=Color("eee3bf")
const WINE:=Color("a42c27")
const GREEN:=Color("114a42")
const SKY:=Color("74abba")
const NAVY:=Color("15345a")
const PAINT:=Color("215594")
const CORAL:=Color("de432a")
const ORANGE:=Color("f78829")
const GAUGE:=.52
const DETAIL_RAIL:=1.12
const ATLAS_RAIL:=.096
const TILES:=Vector2(225.,195.)
static var meshes:Dictionary={}
static var finish:StandardMaterial3D

class Kit:
 var tool:=SurfaceTool.new()

 func _init()->void:
  tool.begin(Mesh.PRIMITIVE_TRIANGLES)

 func face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,colour:Color,outside:Vector3)->void:
  var n:=(b-a).cross(c-a).normalized()
  if n.is_zero_approx():n=(c-a).cross(d-a).normalized()
  var flip:=n.dot(outside)>0.
  tool.set_normal(n if flip else -n)
  tool.set_color(colour)
  if flip:
   tool.add_vertex(a);tool.add_vertex(c);tool.add_vertex(b)
   tool.add_vertex(a);tool.add_vertex(d);tool.add_vertex(c)
  else:
   tool.add_vertex(a);tool.add_vertex(b);tool.add_vertex(c)
   tool.add_vertex(a);tool.add_vertex(c);tool.add_vertex(d)

 func box(p:Vector3,size:Vector3,colour:Color,turn:=Basis.IDENTITY)->void:
  var x:=turn.x*size.x*.5
  var y:=turn.y*size.y*.5
  var z:=turn.z*size.z*.5
  for s:float in [-1.,1.]:
   var f:=p+z*s
   face(f-x-y,f+x-y,f+x+y,f-x+y,colour,z*s)
   f=p+x*s
   face(f-z-y,f+z-y,f+z+y,f-z+y,colour,x*s)
   f=p+y*s
   face(f-z-x,f+z-x,f+z+x,f-z+x,colour.lightened(.055) if s>0 else colour.darkened(.16),y*s)

 func tube(a:Vector3,b:Vector3,r:float,colour:Color,end_r:=-1.,segments:=12)->void:
  var axis:=(b-a).normalized()
  var u:=axis.cross(Vector3.UP if absf(axis.y)<.9 else Vector3.RIGHT).normalized()
  var v:=axis.cross(u)
  if end_r<0.:end_r=r
  var current:=u
  for i in range(1,segments+1):
   var angle:=TAU*float(i)/segments
   var next:=u*cos(angle)+v*sin(angle)
   face(a+current*r,a+next*r,b+next*end_r,b+current*end_r,colour,current+next)
   face(a,a+current*r,a+next*r,a,colour,-axis)
   face(b,b+current*end_r,b+next*end_r,b,colour,axis)
   current=next

 # A tapered, rounded fuselage with separate paint bands.
 func hull(rings:Array,paint:Color,banded:=false)->void:
  for i in range(1,rings.size()):
   var a:Vector4=rings[i-1]
   var b:Vector4=rings[i]
   var pa:=Vector3(0,a.y,a.x)
   var pb:=Vector3(0,b.y,b.x)
   for j in 24:
    var angle:=TAU*float(j)/24.
    var next:=TAU*float(j+1)/24.
    var u:=Vector3(cos(angle),sin(angle),0)
    var v:=Vector3(cos(next),sin(next),0)
    var shade:=paint
    if banded and j>=12:shade=Color("d73b28") if j in [12,23] else Color("15345a")
    face(pa+u*Vector3(a.z,a.w,0),pa+v*Vector3(a.z,a.w,0),pb+v*Vector3(b.z,b.w,0),pb+u*Vector3(b.z,b.w,0),shade,u+v)

 func wing(a:Vector3,b:Vector3,chord_a:float,chord_b:float,height:float,paint:Color)->void:
  var af:=a+Vector3.BACK*chord_a*.5
  var ab:=a-Vector3.BACK*chord_a*.5
  var bf:=b+Vector3.BACK*chord_b*.5
  var bb:=b-Vector3.BACK*chord_b*.5
  var h:=Vector3.UP*height*.5
  face(af+h,ab+h,bb+h,bf+h,paint,Vector3.UP)
  face(af-h,ab-h,bb-h,bf-h,paint.darkened(.12),Vector3.DOWN)
  face(af+h,bf+h,bf-h,af-h,paint,Vector3.BACK)
  face(ab+h,bb+h,bb-h,ab-h,paint,Vector3.FORWARD)
  face(bf+h,bb+h,bb-h,bf-h,paint,b-a)

static func steam(k:Kit)->void:
 k.box(Vector3(0,.61,0),Vector3(1.22,.19,4.35),BLACK)
 k.box(Vector3(0,.74,0),Vector3(1.32,.08,4.31),WINE)
 k.tube(Vector3(0,1.19,-1.06),Vector3(0,1.19,1.44),.47,GREEN,-1.,24)
 k.tube(Vector3(0,1.19,1.44),Vector3(0,1.19,1.97),.48,BLACK,-1.,24)
 for z:float in [-.84,-.23,.38,.99,1.43,1.97]:
  k.tube(Vector3(0,1.19,z-.022),Vector3(0,1.19,z+.022),.487,BRASS,-1.,24)
 k.tube(Vector3(0,1.19,1.99),Vector3(0,1.19,2.06),.406,STEEL,-1.,24)
 k.tube(Vector3(0,1.19,2.06),Vector3(0,1.19,2.105),.33,BLACK,-1.,20)
 k.tube(Vector3(0,1.19,2.105),Vector3(0,1.19,2.14),.08,BRASS)
 for z:float in [-.42,.51]:
  k.tube(Vector3(0,1.62,z),Vector3(0,1.87,z),.18,BRASS,.137)
  k.tube(Vector3(0,1.87,z),Vector3(0,1.916,z),.145,GREEN,.09)
 k.tube(Vector3(0,1.62,1.58),Vector3(0,1.98,1.58),.14,BLACK,.123)
 k.tube(Vector3(0,1.98,1.58),Vector3(0,2.19,1.58),.123,BLACK,.25)
 k.tube(Vector3(0,2.19,1.58),Vector3(0,2.235,1.58),.253,BRASS)
 k.tube(Vector3(0,2.235,1.58),Vector3(0,2.245,1.58),.21,BLACK)
 k.box(Vector3(0,1.31,-1.49),Vector3(1.18,1.12,1.1),GREEN)
 k.box(Vector3(0,1.94,-1.49),Vector3(1.44,.14,1.31),BLACK)
 k.box(Vector3(0,1.855,-1.49),Vector3(1.33,.045,1.24),BRASS)
 k.box(Vector3(0,.57,2.15),Vector3(1.46,.21,.17),WINE)
 k.tube(Vector3(0,1.69,1.89),Vector3(0,1.69,2.03),.122,BRASS)
 k.tube(Vector3(0,1.69,2.03),Vector3(0,1.69,2.045),.092,IVORY)
 for side:float in [-1.,1.]:
  k.tube(Vector3(side*.48,.6,2.19),Vector3(side*.48,.6,2.36),.077,STEEL)
  k.tube(Vector3(side*.48,.6,2.36),Vector3(side*.48,.6,2.41),.132,BLACK)
  k.tube(Vector3(side*.53,1.27,-1.),Vector3(side*.53,1.27,1.55),.024,BRASS)
  for z:float in [-.9,-.08,.72,1.5]:
   k.tube(Vector3(side*.39,1.27,z),Vector3(side*.54,1.27,z),.017,BRASS)
  for z:float in [-1.7,-1.26]:
   k.box(Vector3(side*.595,1.5,z),Vector3(.028,.48,.399),BRASS)
   k.box(Vector3(side*.615,1.5,z),Vector3(.02,.4,.32),SKY)
  k.box(Vector3(side*.31,1.64,-.93),Vector3(.39,.34,.026),SKY)
  k.box(Vector3(side*.593,1.02,-1.49),Vector3(.028,.18,.39),BRASS)
  k.box(Vector3(side*.61,1.02,-1.49),Vector3(.018,.122,.31),WINE)
  k.tube(Vector3(side*.55,.39,1.22),Vector3(side*.55,.39,1.85),.156,STEEL)
  for i in 6:k.box(Vector3(side*(.05+.095*i),.32,2.34),Vector3(.048,.43,.045),BLACK,Basis(Vector3.RIGHT,-.55))

static func diesel(k:Kit)->void:
 k.box(Vector3(0,.47,0),Vector3(1.29,.19,4.35),BLACK)
 k.box(Vector3(0,.63,0),Vector3(1.37,.19,4.39),WINE)
 k.box(Vector3(0,1.09,-.45),Vector3(1.15,.85,3.04),PAINT)
 k.box(Vector3(0,1.22,1.29),Vector3(1.285,1.13,1.06),PAINT)
 k.box(Vector3(0,1.79,1.29),Vector3(1.4,.11,1.21),NAVY)
 k.box(Vector3(0,1.01,1.87),Vector3(1.22,.63,.54),CORAL)
 k.box(Vector3(0,.96,2.149),Vector3(1.22,.09,.024),IVORY)
 k.box(Vector3(0,.84,2.149),Vector3(1.22,.04,.024),IVORY)
 for side:float in [-1.,1.]:
  for y:float in [.84,.96]:
   k.box(Vector3(side*.579,y,-.45),Vector3(.026,.085 if y>.9 else .04,3.04),IVORY)
   k.box(Vector3(side*.651,y,1.29),Vector3(.02,.085 if y>.9 else .04,1.06),IVORY)
  k.box(Vector3(side*.305,1.5,1.884),Vector3(.565,.39,.066),BLACK,Basis(Vector3.RIGHT,-.235))
  k.box(Vector3(side*.305,1.51,1.918),Vector3(.502,.32,.052),SKY,Basis(Vector3.RIGHT,-.235))
  k.box(Vector3(side*.65,1.5,1.28),Vector3(.02,.34,.74),SKY)
  k.box(Vector3(side*.664,1.5,1.21),Vector3(.016,.37,.036),NAVY)
  k.box(Vector3(side*.54,1.18,2.157),Vector3(.137,.101,.031),IVORY)
  k.box(Vector3(side*.59,1.27,-1.11),Vector3(.043,.376,1.37),BLACK)
  for i in 12:k.box(Vector3(side*.619,1.274,-1.71+i*.11),Vector3(.021,.356,.034),STEEL)
  for z:float in [-1.87,-.57,.62]:
   k.tube(Vector3(side*.685,.67,z),Vector3(side*.685,1.15,z),.019,BRASS)
  k.tube(Vector3(side*.685,1.15,-1.89),Vector3(side*.685,1.15,.66),.018,BRASS)
 for z:float in [-1.37,-.34]:
  k.tube(Vector3(0,1.51,z),Vector3(0,1.558,z),.399,BLACK,-1.,20)
  for i in 6:k.box(Vector3(0,1.57,z),Vector3(.657,.022,.024),STEEL,Basis(Vector3.UP,float(i)*PI/6.))
 k.box(Vector3(0,1.558,.42),Vector3(.25,.135,.407),STEEL)

static func carriage(k:Kit,kind:String)->void:
 var length:=2.13 if kind=="tender" else 3.78
 k.box(Vector3(0,.51,0),Vector3(1.265,.165,length),BLACK)
 k.box(Vector3(0,.411,0),Vector3(.185,.146,length+.38),STEEL)
 if kind=="tender":
  k.box(Vector3(0,.839,0),Vector3(1.2,.532,length),GREEN)
  for side:float in [-1.,1.]:
   k.box(Vector3(side*.58,1.169,0),Vector3(.087,.21,length),GREEN)
   k.box(Vector3(side*.602,.884,0),Vector3(.02,.06,length),BRASS)
  for i in 5:
   for j in 3:
    var y:=1.13+.11*sin(float(i*3+j))
    k.box(Vector3(float(j-1)*.32,y,-.78+float(i)*.39),Vector3(.385,.253,.393),BLACK if (i+j)%2==0 else STEEL,Basis(Vector3.UP,float(i)))
  return
 if kind=="boxcar":
  var wood:=Color("9e552d")
  k.box(Vector3(0,1.1,0),Vector3(1.2,1.07,length),wood)
  k.box(Vector3(0,1.69,0),Vector3(1.32,.12,length+.07),BLACK)
  for s:float in [-1.,1.]:
   for i in 12:k.box(Vector3(s*.61,1.119,-1.79+float(i)*.326),Vector3(.031,1.055,.043),Color("5f3b2b"))
   k.box(Vector3(s*.643,1.111,0),Vector3(.045,.99,1.21),Color("b66b35"))
   for sign_:float in [-1.,1.]:
    k.box(Vector3(s*.672,1.111,0),Vector3(.027,.043,1.476),IVORY,Basis(Vector3.RIGHT,sign_*.643))
    k.box(Vector3(s*.662,1.111,sign_*.589),Vector3(.041,1.01,.04),STEEL)
  return
 var paint:=Color("b74a2e") if kind=="rust" else Color("1d8789")
 k.box(Vector3(0,1.117,0),Vector3(1.229,1.039,length),paint)
 for side:float in [-1.,1.]:
  for i in 22:k.box(Vector3(side*.621,1.117,-1.787+float(i)*.17),Vector3(.024,.964,.057),paint.darkened(.17))
  for z:float in [-1.861,1.861]:
   k.box(Vector3(side*.626,1.117,z),Vector3(.048,1.044,.074),IVORY)
   k.box(Vector3(side*.326,1.117,z*1.022),Vector3(.033,.922,.027),STEEL)
  for y:float in [.62,1.613]:k.box(Vector3(side*.617,y,0),Vector3(.063,.061,length),paint.lightened(.21))
 for i in 11:k.box(Vector3(0,1.643,-1.72+float(i)*.342),Vector3(1.15,.02,.034),paint.darkened(.12))

static func axle(k:Kit,driver:bool)->void:
 var r:=.354 if driver else .245
 k.tube(Vector3(-GAUGE,.0,.0),Vector3(GAUGE,.0,.0),.067,BLACK)
 for side:float in [-1.,1.]:
  var x:=GAUGE*side
  k.tube(Vector3(x-.045,0,0),Vector3(x+.045,0,0),r,BLACK,-1.,20)
  k.tube(Vector3(x,0,0),Vector3(x+side*.056,0,0),r-.033,WINE if driver else STEEL,-1.,20)
  for i in (6 if driver else 3):
   k.box(Vector3(x+side*.065,0,0),Vector3(.02,.032,r*1.68),CORAL if driver else BLACK,Basis(Vector3.RIGHT,float(i)*PI/(6. if driver else 3.)))
  k.tube(Vector3(x,0,0),Vector3(x+side*.084,0,0),.086,BRASS if driver else IVORY)
  if driver:k.tube(Vector3(x,.203,0),Vector3(x+side*.129,.203,0),.059,BRASS)

static func turboprop(k:Kit)->void:
 # Stations are z, height of the centreline and the two elliptical radii.
 k.hull([Vector4(-2.39,1.14,.015,.022),Vector4(-2.1,1.112,.105,.127),Vector4(-1.32,.972,.294,.311),Vector4(-.91,.891,.397,.38),Vector4(.98,.891,.397,.38),Vector4(1.37,.885,.374,.337),Vector4(1.68,.814,.281,.237),Vector4(1.89,.784,.166,.146),Vector4(1.978,.791,.011,.01)],IVORY,true)
 # The fin has a swept leading edge, an inset rudder and a high tailplane.
 for side:float in [-1.,1.]:
  var x:=side*.052
  k.face(Vector3(x,1.12,-2.337),Vector3(x,1.133,-1.401),Vector3(x,1.993,-2.069),Vector3(x,1.993,-2.438),NAVY,Vector3.RIGHT*side)
  k.face(Vector3(x*1.03,1.72,-2.396),Vector3(x*1.03,1.72,-1.872),Vector3(x*1.03,1.838,-1.959),Vector3(x*1.03,1.838,-2.411),CORAL,Vector3.RIGHT*side)
  k.box(Vector3(x*1.06,1.954,-2.246),Vector3(.012,.077,.374),ORANGE)
  k.wing(Vector3(0,1.61,-2.061),Vector3(side*.98,1.661,-2.272),.512,.293,.059,IVORY)
  k.wing(Vector3(side*.98,1.661,-2.272),Vector3(side*1.136,1.669,-2.309),.293,.247,.06,ORANGE)
  # Roof-mounted wings, tapered panels with orange outboard tips.
  k.wing(Vector3(0,1.182,.179),Vector3(side*1.29,1.181,.119),1.01,.787,.124,IVORY)
  k.wing(Vector3(side*1.29,1.181,.119),Vector3(side*2.88,1.335,-.106),.787,.443,.104,IVORY)
  k.wing(Vector3(side*2.88,1.335,-.106),Vector3(side*3.25,1.383,-.167),.443,.332,.092,ORANGE)
  k.tube(Vector3(side*1.412,1.247,-.13),Vector3(side*2.875,1.391,-.264),.012,STEEL)
  k.tube(Vector3(side*3.242,1.381,-.141),Vector3(side*3.242,1.427,-.141),.043,CORAL if side>0. else Color("50d693"))
  # Twin nacelles, inlet mouths and spinner cones.
  var engine_x:=side*1.106
  k.tube(Vector3(engine_x,.997,-.506),Vector3(engine_x,.997,.14),.106,NAVY,.227,18)
  k.tube(Vector3(engine_x,.997,.14),Vector3(engine_x,.997,.738),.227,IVORY,.206,18)
  k.tube(Vector3(engine_x,.997,.738),Vector3(engine_x,.997,.807),.206,CORAL,.197,18)
  k.tube(Vector3(engine_x,.997,.807),Vector3(engine_x,.997,.83),.181,BLACK,-1.,18)
  k.tube(Vector3(engine_x,.997,.831),Vector3(engine_x,.997,1.047),.129,STEEL,.015,16)
  k.tube(Vector3(engine_x,.867,-.295),Vector3(engine_x,.867,-.602),.065,STEEL,.055)
  # Cargo door frame and cockpit glazing.
  for z:float in [-.81,-.194]:
   k.box(Vector3(side*.401,.909,z),Vector3(.018,.403,.019),STEEL)
  for y:float in [.71,1.103]:
   k.box(Vector3(side*.401,y,-.502),Vector3(.015,.021,.623),STEEL)
  for z:float in [-.651,-.475,-.3,.428,.727,.982]:
   k.box(Vector3(side*.399,1.009,z),Vector3(.016,.11,.103),NAVY)
  k.box(Vector3(side*.354,1.019,1.327),Vector3(.047,.154,.289),NAVY,Basis(Vector3.UP,-side*.207))
  k.face(Vector3(side*.023,1.013,1.729),Vector3(side*.267,.992,1.593),Vector3(side*.248,1.147,1.431),Vector3(side*.022,1.182,1.497),SKY,Vector3.BACK)
  k.tube(Vector3(side*.258,.982,1.582),Vector3(side*.365,1.096,1.466),.023,NAVY)
 k.face(Vector3(-.052,1.136,-1.395),Vector3(.052,1.136,-1.395),Vector3(.052,1.998,-2.068),Vector3(-.052,1.998,-2.068),IVORY,Vector3.BACK)
 k.face(Vector3(-.052,1.119,-2.337),Vector3(.052,1.119,-2.337),Vector3(.052,1.994,-2.438),Vector3(-.052,1.994,-2.438),NAVY,Vector3.FORWARD)
 k.box(Vector3(0,1.996,-2.254),Vector3(.112,.022,.369),ORANGE)
 k.tube(Vector3(0,1.189,1.493),Vector3(0,1.014,1.732),.016,NAVY)

static func gear(k:Kit)->void:
 for offset:float in [-1.,0.,1.]:
  var x:=offset*.57
  var z:=1.219 if offset==0. else -.267
  k.tube(Vector3(x,.142,z),Vector3(x*.445,.702,z-.121),.04,STEEL)
  k.tube(Vector3(x,.254,z),Vector3(x*.51,.725,z+.243),.021,BLACK)
  k.tube(Vector3(x-.087,.143,z),Vector3(x+.087,.143,z),.142,BLACK,-1.,16)
  k.tube(Vector3(x-.094,.143,z),Vector3(x+.094,.143,z),.061,STEEL)

static func propeller(k:Kit)->void:
 for i in 4:
  var turn:=Basis(Vector3.BACK,PI*.5*i)
  k.box(turn*Vector3(0,.35,0),Vector3(.079,.539,.046),BLACK,turn)
  k.box(turn*Vector3(0,.641,0),Vector3(.081,.068,.047),ORANGE,turn)

static func mesh_for(kind:String)->ArrayMesh:
 if meshes.has(kind):return meshes[kind]
 var kit:=Kit.new()
 match kind:
  "steam":steam(kit)
  "diesel":diesel(kit)
  "tender","boxcar","rust","teal":carriage(kit,kind)
  "driver","axle":axle(kit,kind=="driver")
  "plane":turboprop(kit)
  "landing":gear(kit)
  "propeller":propeller(kit)
  "rod":
   for s:float in [-1.,1.]:
    kit.box(Vector3(s*.667,0,0),Vector3(.048,.082,2.4),IVORY)
    for pin in 4:kit.tube(Vector3(s*.655,0,-1.155+pin*.77),Vector3(s*.712,0,-1.155+pin*.77),.065,BRASS)
 if finish==null:
  finish=StandardMaterial3D.new()
  finish.vertex_color_use_as_albedo=true
  finish.vertex_color_is_srgb=true
  finish.roughness=.61
  finish.metallic=.14
 kit.tool.set_material(finish)
 kit.tool.index()
 var result:=kit.tool.commit()
 meshes[kind]=result
 return result

static func part(parent:Node3D,kind:String,title:String,point:=Vector3.ZERO)->MeshInstance3D:
 var node:=MeshInstance3D.new()
 node.name=title
 node.mesh=mesh_for(kind)
 node.position=point
 parent.add_child(node)
 return node

static func assemble(parent:Node3D,kind:String,age:int,detail:bool)->Node3D:
 var shell:=Node3D.new()
 shell.name="PeriodFreight"
 parent.add_child(shell)
 shell.set_meta("detail",detail)
 if kind=="air":
  shell.scale=Vector3.ONE*.48
  part(shell,"plane","Turboprop")
  part(shell,"propeller","PortPropeller",Vector3(-1.106,.997,.88))
  part(shell,"propeller","StarboardPropeller",Vector3(1.106,.997,.88))
  part(shell,"landing","LandingGear")
  return shell
 # The local wheel contact lines are at ±GAUGE. Both views put the
 # wheels exactly on their respective rail strips.
 var gauge:=DETAIL_RAIL/4.5 if detail else ATLAS_RAIL
 shell.scale=Vector3.ONE*(gauge/GAUGE)
 shell.position.y=.128/4.5 if detail else .026
 var bodies:=["steam","tender","boxcar"] if age==5 else ["diesel","rust","teal"]
 var centres:=[0.,-3.39,-6.61] if age==5 else [0.,-4.25,-8.25]
 for i in 3:
  var body:=part(shell,bodies[i],["Locomotive","CarA","CarB"][i],Vector3(0,0,centres[i]))
  body.set_meta("centre",centres[i])
  var wheels:=[]
  var driver:bool=bodies[i]=="steam"
  var bogies:=[-1.42,-.89,.89,1.42]
  if driver:bogies=[-1.341,-.571,.199,.969]
  elif bodies[i]=="tender":bogies=[-.626,.626]
  for z:float in bogies:
   wheels.append(part(body,"driver" if driver else "axle","Axle%d"%wheels.size(),Vector3(0,.354 if driver else .245,z)))
  body.set_meta("wheels",wheels)
  if driver:part(body,"rod","CouplingRods",Vector3(0,.557,-.186))
 return shell

# Returns normalized lift. On approach the gear extends in reverse order.
const Motion=preload("res://scripts/freight_motion.gd")

static func lift(cargo:Dictionary)->float:
 return smoothstep(0.,1.,Motion.climb(cargo))

static func aircraft(shell:Node3D,cargo:Dictionary)->void:
 var u:=Motion.climb(cargo)
 # +Z is the nose. Negative rotation about X raises it.
 shell.rotation.x=-.205*4.*u*(1.-u)*signf(.5-Motion.progress(cargo))
 var turn:=Motion.rotor(cargo)
 if shell.has_node("LandingGear"):
  shell.get_node("LandingGear").visible=u<.34
  shell.get_node("PortPropeller").rotation.z=turn
  shell.get_node("StarboardPropeller").rotation.z=.785-turn
 elif shell.has_node("Propeller"):
  shell.get_node("Propeller").rotation.z=turn

# Sample lagging axles along the actual intervening tile edges. A car pivots
# about its own centreline, never across the inside of a corner.
static func behind(cargo:Dictionary,tiles:Vector2,lag:float,aim:Vector2,travel:float)->Vector2:
 if lag<=travel:return -aim*lag
 var p:=-aim*travel
 lag-=travel
 var trail:Array=cargo.get("railTrail",[])
 var tip:=Vector2(cargo.c,cargo.r)
 var direction:=-aim
 for index in range(trail.size()-1,-1,-1):
  var prev:=Vector2(trail[index].c,trail[index].r)
  var delta:=(prev-tip)*tiles
  var length:=delta.length()
  if length<.001:continue
  direction=delta/length
  if lag<=length:return p+lag*direction
  p+=delta
  tip=prev
  lag-=length
 return p+lag*direction

static func train(shell:Node3D,cargo:Dictionary,heading:float,world_tile:float)->void:
 var detail:bool=shell.get_meta("detail")
 var tiles:=TILES if detail else Vector2.ONE*world_tile
 var scale_factor:=shell.scale.x*(4.5 if detail else 1.)
 var aim:=Vector2(sin(heading),cos(heading))
 var distance:=0.
 if not cargo.get("path",[]).is_empty() and not cargo.get("blocked",false):
  var next:Dictionary=cargo.path[0]
  var span:=Vector2(next.c-cargo.c,next.r-cargo.r)*tiles
  var t:=clampf(float(cargo.get("travelClock",0))/maxf(.001,float(cargo.get("travelDuration",1.))),0.,1.)
  distance=span.length()*t
 var rolled:=(float(cargo.get("railMetres",0.)) if detail else float(cargo.get("railSteps",0))*world_tile)+distance
 for body:Node3D in shell.get_children():
  var lag:=-float(body.get_meta("centre"))*scale_factor
  var at:=behind(cargo,tiles,lag,aim,distance)
  body.position=Vector3(at.x,0,at.y).rotated(Vector3.UP,-heading)/scale_factor
  var lead:=behind(cargo,tiles,lag-scale_factor*.84,aim,distance)
  var rear:=behind(cargo,tiles,lag+scale_factor*.84,aim,distance)
  body.rotation.y=atan2(lead.x-rear.x,lead.y-rear.y)-heading
  var driver:=body.has_node("CouplingRods")
  var angle:=fposmod(rolled/scale_factor/(.354 if driver else .245),TAU)
  for axle_node:Node3D in body.get_meta("wheels"):axle_node.rotation.x=angle
  if driver:
   body.get_node("CouplingRods").position=Vector3(0,.354+.203*cos(angle),-.186+.203*sin(angle))
