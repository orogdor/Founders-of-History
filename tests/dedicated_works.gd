extends SceneTree
# These buildings have a shoreline or monument mesh, and never enter the
# house designer. Exercise the same preview used by the build tool as well
# as their live construction queue, map marker and completed world object.
const Detail=preload("res://scripts/detail_view.gd")
const Shore=preload("res://scripts/waterfront.gd")
const Harbor=preload("res://scripts/harbor_builder.gd")
const Models=preload("res://scripts/waterfront_models.gd")
const Works=preload("res://scripts/great_works.gd")
const City=preload("res://scripts/city_build_rules.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Research=preload("res://data/research.json")
const PARTS:={"quay":"Quay_*","breakwater":"Breakwater_*","lighthouse":"Fire","harborcrane":"Hoist","standing_stones":"Stones_*","great_fountain":"Falls","triumphal_arch":"Work_*"}
var checks:=0
var failures:=0

class Coast extends Node:
 var game:Dictionary
 var active_city_index:=0
 var nav:=LocalNavigation.new(-104,-90,208,180,func(_x,z):return z>0.)
 func current_build_context()->Dictionary:return game.cities[0]
 func ensure_city_runtime(_ctx:Dictionary)->Dictionary:return {"nav":nav}
 func visible_city_detail(_ctx:Dictionary)->Node:return null
 func city_build_error(ctx:Dictionary,kind:String)->String:
  return City.urban_rule(game,ctx,{"mountain":false},kind,true)

func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(label)

static func authored(model:Node3D,kind:String)->bool:
 if model==null or not PARTS.has(kind):return false
 var key:="waterfront" if kind in Shore.TYPES else "great_work"
 if model.get_meta(key,"")!=kind or model.find_child(PARTS[kind],true,false)==null:return false
 for node:Node in model.find_children("*","MeshInstance3D",true,false):
  if node.mesh!=null and node.mesh.get_surface_count()>0 and node.mesh.get_aabb().has_volume():return true
 return false

static func preview(detail:Detail,kind:String,age:int)->bool:
 var model:=detail.create_designed_building(kind,age)
 var valid:=authored(model,kind)
 if model!=null:model.free()
 var overview:=Models.map_mesh(kind,age) if kind in Shore.TYPES else Works.map_mesh(kind)
 return valid and overview!=null and overview.get_surface_count()>0 and overview.get_aabb().has_volume()

static func height(_x:float,z:float)->float:return z*.08
static func wet(_x:float,z:float)->bool:return z<0.
static func rock(_x:float,_z:float)->bool:return false

func exercise(kind:String,age:int)->void:
 var ctx:=Coast.new()
 var econ:=Economy.initial_state(12,"continents",2)
 econ.buildings=[]
 econ.realms[0].pop=42.
 var stock:Dictionary=econ.realms[0].resources
 for good in ["wood","plank","stone","cutstone","gold","bread","water"]:stock[good]=3000.
 var tech:String=Research.data.build_tech[kind]
 var city:={"id":1,"c":1,"r":1,"team":0,"economy":econ,"world":{"resources":[],"revision":0},"districts":{},"builderCount":4}
 ctx.game={"time":1200.,"cities":[city],"ages":[age,0],"research":[{"known":[],"active":null},{"known":[]}],"units":[]}
 var label:="%s age %d"%[kind,age]
 var bill:Dictionary=Economy.DATA.data.buildings[kind].cost
 ctx.game.research[0].known.append(tech)
 check(not ctx.city_build_error(city,kind).is_empty(),"Requires actual prerequisites "+label)
 for facility in ["hall","market","mason","quarry","dock"]:
  var x:float=-80.+25.*econ.buildings.size()
  econ.buildings.append({"type":facility,"team":0,"hp":1000.,"x":x,"z":52. if facility!="dock" else 4.,"ready":true})
 var point:=Vector2(-60,16)
 if kind=="harborcrane":
  var base:=Shore.plan("quay",[Vector2(-42,1),Vector2(-10,1)],height,wet,econ.buildings,rock)
  check(base.has("segments"),"Quay for crane "+label)
  if base.has("segments"):
   for segment:Dictionary in base.segments:econ.buildings.append(segment.merged({"team":0,"hp":350.,"ready":true}))
   point=Shore.centre(econ.buildings.back())
 ctx.game.research[0].known.clear()
 check(not ctx.city_build_error(city,kind).is_empty(),"Technology lock "+label)
 ctx.game.research[0].known.append(tech)
 var error:=ctx.city_build_error(city,kind)
 check(error.is_empty(),label+" eligible "+error)
 if not error.is_empty():ctx.free();return
 var earliest:=int(City.DATA.data.age[kind])
 if earliest>0:
  ctx.game.ages[0]=earliest-1
  check(not ctx.city_build_error(city,kind).is_empty(),"Age gate "+label)
  ctx.game.ages[0]=age
 if kind in Shore.TYPES:check(not City.urban_rule(ctx.game,city,{"mountain":false},kind,false).is_empty(),"Shore gate "+label)
 var before:=stock.duplicate()
 var index:int=econ.buildings.size()
 if kind in Shore.LINES:
  var builder:=Harbor.new(ctx)
  var stroke:=[Vector2(-42,1),Vector2(-10,1)] if kind=="quay" else [Vector2(-42,1),Vector2(-42,-23)]
  var proposal:=Shore.plan(kind,stroke,height,wet,econ.buildings,rock)
  var result:=builder.place(kind,proposal)
  check(int(result.get("built",0))>0,label+" waterfront queue "+str(result.get("error",proposal.get("error",""))))
 else:
  var placement:={}
  if kind in Shore.TYPES:
   placement=Shore.site(kind,point,height,wet,econ.buildings)
   check(placement.has("p"),label+" site "+str(placement.get("error","")))
   if not placement.has("p"):ctx.free();return
   point=Vector2(placement.p.x,placement.p.z)
  var result:=Economy.place_building(econ,0,kind,point,func(_x,z,_team):return z>0 or kind=="harborcrane",Callable(),true)
  check(result.has("building"),label+" construction queue "+str(result.get("error","")))
  if result.has("building"):result.building.merge(placement)
 var count:int=econ.buildings.size()-index
 if count==0:ctx.free();return
 for key in bill:
  check(is_equal_approx(before[key]-stock[key],bill[key]*count),label+" bill "+key)
 var work:Dictionary=econ.buildings[index]
 check(not work.ready and work.constructionReservation==bill,label+" paid work under construction")
 if kind in Works.TYPES:check(not ctx.city_build_error(city,kind).is_empty(),"Monument is unique "+label)
 for finished in [false,true]:
  work.ready=finished
  var model:=Models.create(work,age,7,econ.buildings) if kind in Shore.TYPES else Works.create(kind,age,7,finished)
  if finished:
   check(authored(model,kind),"Completed model "+label)
  else:
   check(model.has_meta("early_court") and model.get_children().any(func(n):return n.has_meta("early_stage")),"Staged model "+label)
  model.free()
 ctx.free()

func breakwater_lifetime()->void:
 var initial:=Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
 for reversed in [0,1]:
  var arm:=Models.create({"type":"breakwater","edge":{"l":8.,"a":0.,"b":0.,"r":reversed}},2,7)
  check(authored(arm,"breakwater"),"Both breakwater directions have geometry")
  arm.free()
 check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==initial,"No orphaned nodes after breakwater previews")

func _initialize()->void:
 var detail:=Detail.new()
 var cases:=0
 for age in 7:
  for kind:String in Shore.TYPES+Works.TYPES:
   if age<int(City.DATA.data.age[kind]):continue
   cases+=1
   check(preview(detail,kind,age),"Preview and overview %s in age %d"%[kind,age])
   exercise(kind,age)
 detail.free()
 breakwater_lifetime()
 check(cases==40,"Every available monument and waterfront building across seven eras")
 print("DEDICATED_WORKS %d cases, %d checks, %d failures"%[cases,checks,failures])
 quit(1 if failures>0 else 0)
