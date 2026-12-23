extends RefCounted
const Aside=preload("res://scripts/aside.gd")

# Body clearance is defined in model metres before the stock fit is applied.
# The same exterior portal is cut into the plan, walls and roof. Keep the low
# eaves and small windows elsewhere instead of stretching the entire house.
const MIN_WIDTH_PX:=86.0
const MIN_HEAD:=1.64
const ROOF_MARGIN:=.13

static func exterior(design:Dictionary,opening:Dictionary)->bool:
 var early:bool=design.has("historicalPlanV1") and design.proportionsV1.age==0 and design.get("build","wall")=="wall"
 return (early or str(design.get("id",""))=="house") and opening.get("group","")=="outer" and opening.get("type","")=="door" and not design.get("upperLevel",false)

static func head(style:String,wall_height:float)->float:
 match style:
  "arched":return MIN_HEAD+.23
  "double":return MIN_HEAD+.055
  "workBay":return maxf(MIN_HEAD,wall_height-.16)
 return MIN_HEAD

# Only the bit of roof in front of this doorway is lifted. The curve relaxes
# outside the approach and neither creates a tall eave all the way around nor
# depends on the camera position. Extra clearance also covers thatch courses.
static func ceiling(point:Vector3,low:float,openings:Array)->float:
 Aside.breathe()
 var limit:=low
 for opening:Dictionary in openings:
  if not opening.get("walkEntry",false):continue
  var p:=Vector2(point.x,point.z)-Vector2(opening.start)
  var axis:Vector2=opening.axis
  var along:=p.dot(axis)
  var past:=maxf(-along,along-float(opening.length))
  var side:=absf(p.cross(axis))
  var gate:float=(1.-smoothstep(.14,.43,past))*(1.-smoothstep(.93,1.44,side))
  limit=maxf(limit,lerpf(low,float(opening.height),gate))
 return limit

# Exact cut points keep the cap above both doors and windows. A fixed
# uniform segmentation could otherwise clip the corner of narrower apertures.
static func gable_cuts(from:Vector3,to:Vector3,openings:Array)->Array[float]:
 Aside.breathe()
 var cuts:Array[float]=[]
 var a:=Vector2(from.x,from.z)
 var ray:=Vector2(to.x,to.z)-a
 var span:=ray.length()
 if span<.001:return cuts
 var along:=ray/span
 for opening:Dictionary in openings:
  if not opening.get("walkEntry",false) and not opening.get("window",false):continue
  var start:Vector2=opening.start
  var axis:Vector2=opening.axis
  if absf(along.dot(axis))<.985 or absf((a-start).cross(axis))>.075:continue
  for at:Vector2 in [start-axis*.018,start+axis*(float(opening.length)+.018)]:
   var cut:=(at-a).dot(along)/span
   if cut>0. and cut<1.:cuts.append(cut)
 return cuts

static func end_bottom(point:Vector3,base:float,openings:Array)->float:
 Aside.breathe()
 var bottom:=base
 for opening:Dictionary in openings:
  if not opening.get("walkEntry",false) and not opening.get("window",false):continue
  var d:=Vector2(point.x,point.z)-Vector2(opening.start)
  var axis:Vector2=opening.axis
  var along:=d.dot(axis)
  if absf(d.cross(axis))<.075 and along>=-.018 and along<=float(opening.length)+.018:
   var above:=.070 if opening.get("window",false) else ROOF_MARGIN
   bottom=maxf(bottom,float(opening.height)-above)
 return bottom
