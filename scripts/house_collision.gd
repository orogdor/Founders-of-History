extends RefCounted
const PlanCollision=preload("res://scripts/house_plan_collision.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const Defaults=preload("res://data/house_default_designs.json")
const DATA=preload("res://data/house_collisions.json")
const FITS=preload("res://data/building_fits.json")
static var custom_cache: Dictionary={}
static var reach_cache: Dictionary={}

static func custom_walls(design: Dictionary) -> Array:
 var key:=JSON.stringify(design)
 if not custom_cache.has(key):
  if custom_cache.size()>=128:custom_cache.clear();reach_cache.clear()
  custom_cache[key]=PlanCollision.walls(design)
 return custom_cache[key]

# A designed yard can extend well beyond the building's ordinary navigation
# footprint. This radius includes all original or custom collision segments.
static func resolved_walls(id: String, design: Dictionary) -> Array:
 if design.get("id","")==id:return custom_walls(design)
 # The visible Stone Age house uses the live designer even when there is
 # no saved custom design. Its old baked collision leaves invisible jambs.
 if id=="house" and Defaults.data.has(id):return custom_walls(Period.get_plan(id))
 if Period.age_of(id)==0 and DATA.data.has(id):return DATA.data[id]
 return custom_walls(Period.get_plan(id)) if Defaults.data.has(id) else []

static func reach(detail: Node,building: Dictionary,age: int) -> float:
 var type:=str(building.get("type",""))
 var design: Dictionary=building.get("houseDesignV354",{})
 var id: String=detail.building_design_id(type,age,design,int(building.get("woodFortTierV1757",1)))
 if not FITS.data.has(id):return 0.0
 var key:=id+":"+(JSON.stringify(design) if design.get("id","")==id else "default")
 var radius:=float(reach_cache.get(key,-1))
 if radius<0:
  var fit:Dictionary=FITS.data[id];var walls:=resolved_walls(id,design);radius=0.0
  for wall in walls:
   for i in [0,2]:
    var point:=Vector2(float(wall[i])*float(fit.scale[0])+float(fit.offset[0]),float(wall[i+1])*float(fit.scale[2])+float(fit.offset[2]))
    radius=maxf(radius,point.length()+float(wall[4])*maxf(float(fit.scale[0]),float(fit.scale[2]))+0.22)
  reach_cache[key]=radius
 var scale:=1.12 if type=="house" and int(building.get("houseUpgradeLevelV218",0))>=1 and not design.has("lotOrigin") else 1.0
 if id=="house" and building.get("shellScale") is Array and building.shellScale.size()==3:scale=maxf(absf(float(building.shellScale[0])),absf(float(building.shellScale[2])))
 if type in ["palisade","stonewall","reinforced_wall"] and float(building.get("palisadeSpanV167",0))>0:scale=maxf(scale,(float(building.palisadeSpanV167)+float(building.get("cliffEmbedStartV179",0))+float(building.get("cliffEmbedEndV179",0)))/7)
 elif building.get("extendedPalisadeV166",false) and type in ["palisade","woodgate","gatehouse"]:scale=maxf(scale,2)
 return radius*scale+0.25

# Returns the original designer's deck height relative to the building base.
static func pier_surface(detail: Node,building: Dictionary,age: int,x: float,z: float,offset: Vector2=Vector2.ZERO) -> Variant:
 var type:=str(building.get("type",""))
 if not building.get("ready",false) or building.get("inlandCoast",false):return null
 if type=="dock":
  var pier=preload("res://scripts/shore_dock.gd")
  var point:=(Vector2(x,z)-offset-Vector2(building.x,building.z)).rotated(float(building.get("shoreAngle",0.0)))
  if building.get("cargoYard",false):
   if Rect2(-8.95,-.925,5.7,6.97).has_point(point) or Rect2(-3.3,3.68,1.7,1.6).has_point(point):return pier.DECK_HEIGHT
  return pier.DECK_HEIGHT if absf(point.x)<=pier.HALF_WIDTH and absf(point.y)<=pier.HALF_LENGTH else null
 if type not in ["fisher","harbor"]:return null
 var design: Dictionary=building.get("houseDesignV354",{})
 var id: String=detail.building_design_id(type,age,design)
 if not Defaults.data.has(id) or not FITS.data.has(id):return null
 if design.get("id","")!=id:design=Period.get_plan(id)
 var outline:=Plan.pier_outline(design.get("pier"))
 if outline.size()<3:return null
 var fit:Dictionary=FITS.data[id];var dx:=x-(float(building.x)+offset.x);var dz:=z-(float(building.z)+offset.y)
 var angle:=float(building.get("buildingRotationV228",building.get("shoreAngle",0)))
 if building.has("shoreAngle"):angle+=Period.coast_yaw(design)
 var c:=cos(angle);var sn:=sin(angle)
 var local_x:float=(dx*c-dz*sn-float(fit.offset[0]))/float(fit.scale[0]);var local_z:float=(dx*sn+dz*c-float(fit.offset[2]))/float(fit.scale[2])
 var plan:=Vector2(local_x,local_z)*Plan.PX_PER_M+PlanCollision.origin(design)
 if not Plan.inside(plan,outline) and Plan.nearest_wall(plan,Plan.edges(outline),0.11).is_empty():return null
 return 0.168*float(fit.scale[1])+float(fit.offset[1])

# null means that this is a later/non-designer model and the caller must use
# the normal game clearance. Empty collision lists are valid designer models.
static func hits(detail: Node,building: Dictionary,age: int,x: float,z: float,offset: Vector2=Vector2.ZERO) -> Variant:
 var type:=str(building.get("type",""))
 var design: Dictionary=building.get("houseDesignV354",{})
 var id: String=detail.building_design_id(type,age,design,int(building.get("woodFortTierV1757",1)))
 if not FITS.data.has(id) or (not Defaults.data.has(id) and not DATA.data.has(id)):return null
 var fit:Dictionary=FITS.data[id]
 var default_angle:=PI/2 if building.get("wallAxis",false) and type in ["palisade","stonewall","reinforced_wall","woodgate","gatehouse"] else 0.0
 var angle:=float(building.get("buildingRotationV228",building.get("wallAngleV175",building.get("shoreAngle",default_angle))))
 if building.has("shoreAngle"):
  angle+=Period.coast_yaw(design if design.get("id","")==id else Period.get_plan(id))
 var shift:float=(float(building.get("cliffEmbedEndV179",0))-float(building.get("cliffEmbedStartV179",0)))/2.0 if float(building.get("palisadeSpanV167",0))>0 else 0.0
 var wall_angle:=float(building.get("wallAngleV175",0))
 var dx:=x-(float(building.get("x",0))+offset.x+cos(wall_angle)*shift);var dz:=z-(float(building.get("z",0))+offset.y-sin(wall_angle)*shift)
 var c:=cos(angle);var s:=sin(angle);var scale_x:=1.0;var scale_z:=1.0
 if type=="house" and int(building.get("houseUpgradeLevelV218",0))>=1 and not design.has("lotOrigin"):scale_x=1.12;scale_z=1.10
 if id=="house" and building.get("shellScale") is Array and building.shellScale.size()==3:
  scale_x=maxf(.01,absf(float(building.shellScale[0])));scale_z=maxf(.01,absf(float(building.shellScale[2])))
 if type in ["palisade","stonewall","reinforced_wall"] and float(building.get("palisadeSpanV167",0))>0:scale_x=(float(building.palisadeSpanV167)+float(building.get("cliffEmbedStartV179",0))+float(building.get("cliffEmbedEndV179",0)))/7.0
 elif building.get("extendedPalisadeV166",false) and type in ["palisade","woodgate","gatehouse"]:scale_x=2.0
 var lx:float=(dx*c-dz*s)/scale_x;var lz:float=(dx*s+dz*c)/scale_z
 var sx:=float(fit.scale[0]);var sz:=float(fit.scale[2]);var cx:=float(fit.offset[0]);var cz:=float(fit.offset[2])
 var walls:=resolved_walls(id,design)
 for wall in walls:
  var a:=Vector2(float(wall[0])*sx+cx,float(wall[1])*sz+cz)
  var b:=Vector2(float(wall[2])*sx+cx,float(wall[3])*sz+cz)
  var point:=Vector2(lx,lz);var edge:=b-a;var t:float=clampf((point-a).dot(edge)/edge.length_squared(),0,1) if edge.length_squared()>0 else 0
  var radius:=float(wall[4])*minf(sx,sz)+0.22
  if point.distance_squared_to(a+edge*t)<radius*radius:return true
 return false
