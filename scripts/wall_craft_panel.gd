extends RefCounted
## A solid part of a wall after cutting openings and per-edge paint changes.
## x is along the wall, y up and z the projection beyond the load-bearing
## face. The construction routines work in fitted metres throughout.
const Batch=preload("res://scripts/wall_craft_batch.gd")
const Profiles=preload("res://scripts/envelope_profiles.gd")
var batch:Batch
var start:Vector3
var axis:Vector3
var out:Vector3
var scale_m:float
var width:float
var foot:float
var cut:Vector2
var batter:float
var top:float
var low:float
var high:float
var style:String
var station:float
var seed_:float
var phase:Vector2
var opening:bool
var left_end:bool
var right_end:bool
var left_joint:bool
var right_joint:bool

func _init(target:Batch,span:Dictionary,a:Vector3,b:Vector3,thickness:float,fit:float,bottom:float,ceiling:float) -> void:
	batch=target
	style=span.finish
	batch.select_finish(style)
	scale_m=fit
	start=a
	axis=a.direction_to(b)
	out=span.craft_normal
	width=a.distance_to(b)*fit
	low=bottom*fit
	high=ceiling*fit
	top=float(span.top)*fit
	foot=thickness*.5*fit
	opening=span.has("opening")
	left_end=span.a.is_equal_approx(span.craft_edge[0])
	right_end=span.b.is_equal_approx(span.craft_edge[1])
	var direction:=Vector3(-axis.z,0.,axis.x).dot(out)
	cut=span.get("miter",Vector2.ZERO)*direction*fit
	left_joint=left_end and cut.x<-.001 and not span.get("party_return",false)
	right_joint=right_end and cut.y>.001 and not span.get("party_return",false)
	var section:=Profiles.get_section(style)
	batter=section.head/section.foot-1. if span.has("outward") and not span.flush else 0.
	station=a.dot(axis)*fit
	# All wall segments using this plane share a bond and grain origin,
	# even across a window or a door. Opposite returns have other offsets.
	seed_=fposmod(roundf(a.dot(out)*fit*31.)*.773+batch.seed_tone*17.3+out.x*2.7+out.z,31.)
	phase=Vector2(noise(5)*4.,noise(21)*5.)

func reverse_side() -> void:
	batch.interior=not batch.interior
	out=-out
	cut=-cut

func noise(n:float) -> float:
	return fposmod(sin(n*51.379+seed_*113.17)*43758.545,1.)

func vertex(x:float,y:float,lift:float) -> Vector3:
	var t:=1.+batter*clampf(y/top,0.,1.)
	# Continue the mitre through the raised face so two rails meet
	# around a corner instead of leaving the bright core exposed.
	var edge:=minf(width*.5,.34)
	var u:=x+lerpf(cut.x,cut.y,clampf(x/width,0.,1.))*t
	u+=lift*(signf(cut.x)*(1.-smoothstep(0.,edge,x))+signf(cut.y)*smoothstep(width-edge,width,x))
	return start+(axis*u+Vector3.UP*y+out*(foot*t+lift))/scale_m

func colour(c:Color,amount:float) -> Color:
	return Color(clampf(c.r*amount,0.,1.),clampf(c.g*amount,0.,1.),clampf(c.b*amount,0.,1.))

func flat(x0:float,y0:float,x1:float,y1:float,z:float,tone:Color,kind:int,layer:=Batch.BODY) -> void:
	if x1-x0<.001 or y1-y0<.001:return
	var coords:=PackedVector2Array([Vector2(x0,y0),Vector2(x1,y0),Vector2(x1,y1),Vector2(x0,y1)])
	var pts:=PackedVector3Array()
	var shift:=phase+Vector2(station,0.)
	for i in 4:
		var v:=coords[i]
		pts.append(vertex(v.x,v.y,z))
		coords[i]=Vector2(v.y,v.x+station)+phase if kind==Batch.WOOD else v+shift
	batch.face(pts,coords,out,tone,kind,layer)

# Build a battered face with sloping, independently shaded returns. The
# inner ring follows the grain of a diagonal brace or the line of a course.
func relief(ring:PackedVector2Array,core:PackedVector2Array,base:float,rise:float,tone:Color,kind:int,grain_axis:Vector2,offset:Vector2,layer:=Batch.BODY) -> void:
	var upper:=PackedVector3Array()
	var lower:=PackedVector3Array()
	var coords:=PackedVector2Array()
	var transverse:=grain_axis.orthogonal()
	for i in ring.size():
		var toe:=ring[i]
		var crown:=core[i]
		lower.append(vertex(toe.x,toe.y,base))
		upper.append(vertex(crown.x,crown.y,rise))
		coords.append(Vector2(crown.dot(grain_axis),crown.dot(transverse))+offset)
	batch.face(upper,coords,out,tone,kind,layer)
	batch.count+=1
	batch.max_lift=maxf(batch.max_lift,rise)
	for i in ring.size():
		var j:=(i+1)%ring.size()
		var v:=ring[j]-ring[i]
		var side:=axis*v.y-Vector3.UP*v.x
		var shade:=colour(tone,.81+.13*clampf(-v.x/maxf(.001,v.length()),-1.,1.))
		var bevel:=PackedVector3Array([lower[i],lower[j],upper[j],upper[i]])
		var a:=coords[i]
		var b:=coords[j]
		var lip:=a.direction_to(b).orthogonal()*(rise-base)
		var uv:=PackedVector2Array([a+lip,b+lip,b,a])
		batch.face(bevel,uv,out+side.normalized(),shade,kind,maxi(layer,Batch.EDGE))

# Grain runs from a to b. End cuts are square and stay inside their bay.
func beam(a:Vector2,b:Vector2,girth:float,base:float,rise:float,tone:Color,kind:=Batch.WOOD,layer:=Batch.BODY) -> void:
	var run:=a.distance_to(b)
	if run<.015 or girth<.006 or rise<=base:return
	var along:=a.direction_to(b)
	var flank:=-along.orthogonal()
	var half:=flank*girth*.5
	var bevel:=minf(.018,minf(run,girth)*.17)
	var toe:=a+along*bevel
	var end:=b-along*bevel
	var crown:=half-flank*bevel
	var rim:=PackedVector2Array([a-half,b-half,b+half,a+half])
	var cap:=PackedVector2Array([toe-crown,end-crown,end+crown,toe+crown])
	var offset:=phase+Vector2(noise(a.y+station),noise(a.x+station))
	relief(rim,cap,base,rise,tone,kind,along,offset,layer)

func peg(pos:Vector2,radius:float,z:float,metal:=false) -> void:
	if pos.x<radius or pos.x>width-radius or pos.y<low+radius or pos.y>high-radius:return
	var rim:=PackedVector2Array()
	var cap:=PackedVector2Array()
	var count:=5 if metal else 7
	for i in count:
		var delta:=Vector2.from_angle(TAU*i/count+.38)*radius
		rim.append(pos+delta)
		cap.append(pos+delta*.78)
	var tint:=Color("544c40") if metal else Color("be8c59")
	relief(rim,cap,z-.002,z+.013,tint,Batch.IRON if metal else Batch.WOOD,Vector2.UP,phase,Batch.PEG)
