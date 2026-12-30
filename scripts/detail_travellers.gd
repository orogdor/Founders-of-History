extends Node3D
const Deploy=preload("res://scripts/detail_deployments.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const Army=preload("res://scripts/army_experience.gd")
const Districts=preload("res://scripts/district_context.gd")
const SiegeRules=preload("res://scripts/battle_siege_rules.gd")
const Battle=preload("res://scripts/battle_state.gd")
const View=preload("res://scripts/battle_view.gd")
const Marker=preload("res://scripts/world_marker_models.gd")
const Traders=preload("res://scripts/merchant_models.gd")
const Freight=preload("res://scripts/period_freight_visuals.gd")
const Motion=preload("res://scripts/human_motion.gd")
const Human=preload("res://assets/people/human_far.glb")
const Humans=preload("res://scripts/human_factory.gd")
const Dog=preload("res://scripts/scout_dog.gd")
const Cavalry=preload("res://scripts/cavalry.gd")
const Crew=preload("res://scripts/vehicle_crew.gd")
const Arsenal=preload("res://scripts/weapon_arsenal.gd")
const EquipmentRules=preload("res://scripts/wardrobe_issue.gd")
var host: Node
var center:=Vector2i.ZERO
var entries: Dictionary={}
var factory: Node
# Discovery scans all campaign armies and cargo. Only the nearby visible
# entries between scans need a frame-by-frame pose from their current clock.
const SCAN_PERIOD:=.05
const NEAR_DISTANCE:=110.
var refresh_clock:=SCAN_PERIOD
var last_frame:=-INF
var between_scans:=false

func setup(owner: Node,tile: Vector2i) -> void:
 host=owner;center=tile;factory=View.new();sync()
var changing_center:=false

func recenter(parent: Node,at: Vector2i) -> void:
 var shift:=Vector3((center.x-at.x)*225.0,0,(center.y-at.y)*195.0)
 changing_center=true
 reparent(parent,false)
 changing_center=false
 for entry: Dictionary in entries.values():
  entry.root.position+=shift
  if entry.has("last_point"):entry.last_point+=Vector2(shift.x,shift.z)
  var animal:=entry.root.get_node_or_null("DraughtAnimal") as Node3D
  if animal!=null and animal.has_meta("animal_at"):animal.set_meta("animal_at",animal.get_meta("animal_at")+shift)
 last_frame=-INF
 center=at
 refresh_clock=0.0

func _exit_tree() -> void:
 if changing_center:return
 if factory!=null:factory.free();factory=null

static func travel_pose(entity: Dictionary,tile: Vector2i) -> Dictionary:
 var c:=float(entity.c);var r:=float(entity.r);var moving:=false
 var path: Array=entity.get("path",[]);var duration:=float(entity.get("travelDuration",0))
 if not path.is_empty() and duration>0 and not entity.get("blocked",false) and float(entity.get("restLeft",0))<=0:
  var fraction:=clampf(float(entity.get("travelClock",0))/duration,0,1);c=lerpf(c,float(path[0].c),fraction);r=lerpf(r,float(path[0].r),fraction);moving=true
 if entity.get("mode")=="air" and entity.get("flightPosition") is Dictionary:
  c=float(entity.flightPosition.c);r=float(entity.flightPosition.r)
  moving=float(entity.get("flightLeft",0))>0.
 var x:float=(c-tile.x)*225.0;var z:float=(r-tile.y)*195.0
 var saved: Variant=entity.get("scoutDetailPoseV240")
 if not moving and saved is Dictionary and int(saved.get("c",-1))==int(entity.c) and int(saved.get("r",-1))==int(entity.r):x+=float(saved.x);z+=float(saved.z)
 return {"x":x,"z":z,"moving":moving}

func eligible(entity: Dictionary) -> bool:
 if int(entity.team)!=0 and not Campaign.visible_now(host.game,0,entity):return false
 var pose:=travel_pose(entity,center)
 return absf(float(pose.x))<=330 and absf(float(pose.z))<=285

func make_person(kind: String,team: int,phase: float,unit: Dictionary={}) -> Node3D:
 var info:Dictionary=factory.soldier_scene(kind,team);var person:Node3D=info.scene.instantiate();person.scale=Vector3.ONE*float(info.scale)
 var seed:=Humans.stable_hash("%s:%d:%f" % [kind,team,phase])
 var kit:=EquipmentRules.clean(kind,unit.get("kitPattern",{}))
 var styled_hands:=kit.has("shield") or kit.has("shield_mark") or kit.has("sword") or (kit.has("armour_mark") and kind in EquipmentRules.SHIELD_UNITS)
 # Up to the Middle Ages the garrison always carries the new weapons, not only a designed kit.
 var fresh:=Arsenal.Heritage.Attire.on(EquipmentRules.era_of(kind)) and Arsenal.LOADOUTS.has(kind)
 var armed:=(styled_hands or fresh) and Arsenal.arm(person,kind,seed,kit,team)
 factory.correct_soldier_materials(person,team)
 var dressed:=Humans.dress_soldier(person,kind,team,seed,float(info.scale),str(unit.get("kitIssue","standard")),str(unit.get("grade","standard")),kit,team_era(team) if kind=="scout" else -1)
 if armed:
  if kind in ["bronze_archer","iron_archer","crossbowman"] and not kit.has("sword"):Arsenal.show_mode(person,"ranged")
  if dressed:Arsenal.attach_near(person,Humans.SOLDIER_DETAIL_DISTANCE)
 Cavalry.mount(person,kind,team,seed)
 if kind=="scout":
  var dog:=Dog.new();dog.name="ScoutDog";dog.position=Vector3(0.55,0,-0.15)/float(info.scale);dog.scale=Vector3.ONE/float(info.scale);person.add_child(dog)
 var animator:AnimationPlayer=factory.animation_player(person)
 if animator!=null and info.animated:
  # Default AnimationPlayers keep running even when campaign time stops.
  animator.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
  if animator.has_animation("idle"):animator.play("idle")
  person.set_meta("traveller_animation",animator)
 else:
  var motion:=Motion.new();motion.phase=phase;person.set_meta("traveller_motion",motion)
 return person

func team_era(team: int) -> int:
 if host==null or not "game" in host or not host.game is Dictionary:return 0
 var ages: Array=host.game.get("ages",[])
 return int(ages[team]) if team>=0 and team<ages.size() else 0

func boat_era(team:int,unit:Dictionary)->int:
 if team_era(team)<5 or not unit.has("kind"):return team_era(team)
 return Traders.Naval.fleet_era(host.game,team)

func visual_stamp(kind: String,team: int,unit: Dictionary) -> String:
 if kind=="army":
  return str(unit.get("kind",""))+":"+str(Battle.living(unit))+":"+str(unit.get("kitIssue","standard"))+":"+str(unit.get("grade","standard"))+":"+str(unit.get("kitPattern",{}).hash())+(":era%d"%team_era(team) if str(unit.get("kind",""))=="scout" else "")
 if kind=="boat":return "%s:%d" % [unit.get("kind","transport"),boat_era(team,unit)]
 if kind in ["caravan","rail","air","settler"]:
  return "%s:%d" % [kind,team_era(team)]
 return kind

func create_entry(key: String,kind: String,team: int,unit: Dictionary={}) -> Dictionary:
 var era:=boat_era(team,unit) if kind=="boat" else team_era(team)
 var root:=Node3D.new();root.name="Traveller";root.set_meta("traveller_key",key);add_child(root)
 var people: Array=[]
 if kind=="army":
  var count:=maxi(1,Battle.living(unit))
  var rows:=ceili(count/4.)
  for i in count:
   var person:=make_person(str(unit.kind),team,float(i)*0.17,unit)
   var row:=floori(i/4.)
   var columns:=mini(4,count-row*4)
   person.position=Vector3((i%4-(columns-1)*.5)*.7,0,(row-(rows-1)*.5)*.8)
   root.add_child(person)
   people.append(person)
  if key.begins_with("unit:") and team==0 and host.has_method("detail_selection_valid"):
   var crest:=Sprite3D.new()
   crest.name="UnitCrest"
   crest.texture=preload("res://scripts/gilt_box.gd").kit("arms_0")
   crest.fixed_size=true
   crest.pixel_size=.00016
   crest.billboard=BaseMaterial3D.BILLBOARD_ENABLED
   crest.no_depth_test=true
   crest.position.y=2.6
   root.add_child(crest)
 elif kind=="settler":
  for i in 3:
   var person:=Humans.create(["man","woman","boy" if Humans.stable_hash(key)%2==0 else "girl"][i],era,"settler",Humans.stable_hash(key+str(i)));person.scale=Vector3.ONE*(1.66*Humans.size_factor(person));person.position=Vector3((i-1)*0.9,0,-i*0.5);root.add_child(person)
   var motion:=Motion.new();motion.phase=i*0.7;person.set_meta("traveller_motion",motion);people.append(person)
 elif kind=="boat":
  if key.begins_with("trade:"):
   root.add_child(Traders.make(true,era,team,false))
  else:
   Marker.add_ship(root,str(unit.get("kind","transport")),team,era,true);root.scale=Vector3.ONE*(16.0 if unit.has("kind") else 5.0)
 elif kind in ["rail","air"]:
  Freight.freight(root,kind,era,team,true);root.scale=Vector3.ONE*(4.5 if kind=="rail" else 7.8)
 else:
  var variant:=Humans.stable_hash(key)
  if era<5:
   var occupation: String="farm" if unit.get("farmer",false) else "merchant"
   var person:=Humans.create(Humans.pick_body(key,occupation),era,occupation,variant,team)
   person.scale=Vector3.ONE*1.66
   person.position=Vector3(0,0,1.8) if era==0 else Vector3(1.09,0,1.65)
   root.add_child(person)
   # Give a newly streamed merchant an initial pose even if the distance
   # scheduler defers the first walking update while the camera is moving.
   var motion:=Motion.new()
   var skeleton:=motion.skeleton_for(person)
   if skeleton!=null:motion.animate_pose(person,skeleton,float(host.elapsed),false,"",1.,0.)
   person.set_meta("traveller_motion",motion)
   people.append(person)
  if era in [1,2,3,4]:
   var draught: Node3D=preload("res://scripts/beasts.gd").make("ox" if era<=2 else "horse",team)
   draught.name="DraughtAnimal"
   draught.position.z=2.67 if era==4 else 2.25
   root.add_child(draught)
  root.add_child(Traders.make(false,era,team,false))
 if kind=="army" and unit.get("kind","")=="scout":
  var label:=Label3D.new();label.name="ScoutName";label.text=TranslationServer.translate("Explorer");label.position.y=2.8;label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.font_size=24;label.fixed_size=true;label.pixel_size=0.0008;label.no_depth_test=true
  label.modulate=preload("res://scripts/match_setup.gd").tint(team);label.outline_size=8;root.add_child(label)
  var ring:=MeshInstance3D.new();ring.name="ScoutRing";var ring_mesh:=TorusMesh.new();ring_mesh.inner_radius=1.25;ring_mesh.outer_radius=1.55;ring_mesh.rings=24;ring.mesh=ring_mesh;ring.position.y=0.13
  var material:=StandardMaterial3D.new();material.albedo_color=label.modulate;material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;ring.material_override=material;root.add_child(ring)
 var entry={"root":root,"people":people,"kind":kind,"team":team,"stamp":visual_stamp(kind,team,unit)};entries[key]=entry;return entry

func show_entry(key: String,kind: String,team: int,pose: Dictionary,unit: Dictionary={},heading:=0.0) -> void:
 var x:=float(pose.x);var z:=float(pose.z)
 if absf(x)>330 or absf(z)>285:return
 var entry:Variant=entries.get(key)
 # Creation, kit changes, and model swaps stay with the discovery scan.
 if between_scans and (entry==null or entry.kind!=kind or entry.team!=team):return
 var y:=0.
 if not pose.has("water_y"):y=host.detail_rendered_height(x,z)
 if kind=="boat" and y> -0.05 and not pose.has("water_y"):return
 var water_y:=float(pose.get("water_y",0. if key.begins_with("trade:") else .25))
 if kind not in ["boat","air"] and y< -0.15:return
 if kind=="air":y=maxf(y,0.)
 if not between_scans:
  if entry!=null and (entry.stamp!=visual_stamp(kind,team,unit) or int(entry.team)!=team):
   entry.root.queue_free();entries.erase(key);entry=null
  if entry==null:entry=create_entry(key,kind,team,unit)
  entry.root.set_meta("alive",true)
  entry.actor=unit
 var pos:=Vector2(x,z)
 var distance:=pos.distance_to(entry.get("last_point",pos))
 if distance>8.0:distance=0.0
 var dt:=maxf(0.0,float(host.elapsed)-float(entry.get("last_time",host.elapsed)))
 # The locomotive follows the exact track tangent. Other vehicles and
 # walkers steer through corners using the shortest arc, including +/- PI.
 if kind=="army":
  entry.pose=pose;entry.heading=heading
 if kind!="rail" and dt>0. and dt<.4:
  var rate:=9. if kind=="caravan" else 13.
  heading=lerp_angle(entry.root.rotation.y,heading,1.-exp(-dt*rate))
 entry.last_point=pos;entry.last_time=host.elapsed
 if key.begins_with("unit:") and team==0 and host.has_method("detail_selection_valid"):
  var chosen:bool=host.selected_entity=="detail_unit" and is_same(unit,host.selected_unit_record)
  host.campaign_pick.mark(entry.root,chosen)
  var crest:Sprite3D=entry.root.get_node_or_null("UnitCrest")
  if crest!=null:
   crest.visible=not host.fpv_walker.active and (chosen or (unit.kind!="scout" and host.zoom>34.))
   crest.modulate=Color(1.45,1.3,1.) if chosen else Color.WHITE
 entry.root.visible=true;entry.root.position=Vector3(x,water_y if kind=="boat" else y+float(pose.get("elevation",0)),z);entry.root.rotation.y=heading
 if kind in ["rail","air"]:Freight.update_freight(entry.root,kind,unit)
 if key.begins_with("fleet:"):Marker.animate_ship(entry.root,unit,float(host.elapsed))
 if key.begins_with("trade:") and kind in ["caravan","boat"]:
  var model:Node3D=entry.root.get_node("MerchantVessel" if kind=="boat" else "MerchantWagon")
  Traders.update(model,unit.get("goods",{}),float(host.elapsed),distance if pose.moving else 0.,kind=="boat",pose.moving,unit)
  if pose.has("load"):
   var parcel:Node3D=model.get_node_or_null("Load")
   if parcel!=null:
    if not parcel.has_meta("base_size"):parcel.set_meta("base_size",parcel.scale)
    var base:Vector3=parcel.get_meta("base_size")
    parcel.scale=Vector3(base.x,base.y*maxf(.01,pose.load),base.z)
    parcel.visible=pose.load>.01
 var draught: Node3D=entry.root.get_node_or_null("DraughtAnimal")
 if draught!=null:
  preload("res://scripts/animal_motion.gd").pose(draught,"pull" if pose.moving and distance>.001 else "idle",float(host.elapsed),float(Humans.stable_hash(key)%247)*.17)
 var label:Variant=entry.root.get_node_or_null("ScoutName")
 if label!=null:
  var near_camera:bool=is_instance_valid(host.fpv_walker) and host.fpv_walker.active and host.camera.global_position.distance_to(entry.root.global_position)<9
  label.visible=host.graphics_soldier_names and not near_camera
 for person in entry.people:
  var dog=person.get_node_or_null("ScoutDog")
  if dog!=null:dog.pose(float(host.elapsed),bool(pose.moving))
  var motion:Variant=person.get_meta("traveller_motion") if person.has_meta("traveller_motion") else null
  if motion!=null and not person.has_meta("war_machine"):motion.apply(person,float(host.elapsed),bool(pose.moving),"lead" if pose.moving and entry.kind=="caravan" and entry.root.has_node("DraughtAnimal") else pose.get("action",""),1.0,distance)
  var animator:Variant=person.get_meta("traveller_animation") if person.has_meta("traveller_animation") else null
  if animator!=null:
   var name: String="walk" if pose.moving and animator.has_animation("walk") else "idle"
   if animator.has_animation(name):
    if animator.current_animation!=name:animator.play(name,.14)
    animator.advance(minf(distance*animator.current_animation_length/Motion.STRIDE_METRES,dt*5.) if name=="walk" else dt)
  if Humans.is_dressed_soldier(person):
   person.set_meta("soldier_anim","march" if pose.moving else "idle")
   Humans.follow_soldier(person,dt,distance if pose.moving else -1.0)
   Cavalry.update(person,dt)
  elif person.has_meta("war_machine"):
   person.set_meta("soldier_anim","march" if pose.moving else "idle")
   Crew.animate(person,dt,distance if pose.moving else -1.0,false)

# Detail-only last-mile trips. The economy has already accounted for
# the goods. Reopening a tile never transfers stock or pays a second duty.
var local_trip:Dictionary={}
var review_at:=-1.
var review_tile:=Vector2i(-1,-1)

static func freight_pose(line:PackedVector2Array,seconds:float)->Dictionary:
 if line.size()<2 or seconds<0.:return {}
 var remaining:=maxf(0.,seconds-3.)*2.7
 for i in range(1,line.size()):
  var segment:=line[i]-line[i-1]
  var length:=segment.length()
  if length<.001:continue
  if remaining<length or i==line.size()-1:
   if remaining>length+8.1:return {}
   var at:=line[i-1]+segment*clampf(remaining/length,0.,1.)
   var moving:=seconds>=3. and remaining<length
   var load_fraction:=clampf(seconds/3.,0.,1.) if remaining<length else clampf(1.-(remaining-length)/8.1,0.,1.)
   return {"x":at.x,"z":at.y,"moving":moving,"heading":atan2(segment.x,segment.y),"load":load_fraction,"action":"" if moving else "carry"}
  remaining-=length
 return {}

func local_freight(state:Dictionary)->void:
 var now:=float(state.get("time",0))
 if center!=review_tile or now<review_at-5.:
  local_trip.clear()
  review_tile=center
  review_at=-1.
 if now>=review_at:
  review_at=now+5.
  var ctx:Variant=Districts.at_city(state.get("cities",[]),center)
  if ctx==null or not "city_runtimes" in host or not ctx.has("id"):return
  var key:=str(int(ctx.id))+(":%d:%d"%[ctx.c,ctx.r] if ctx.has("districtOf") else "")
  var runtime:Dictionary=host.city_runtimes.get(key,{})
  var nav:Variant=runtime.get("nav")
  if nav==null:return
  if local_trip.get("revision")!=nav.revision:local_trip.clear()
  var event:Dictionary=ctx.get("lastFreight",{})
  var village:bool=ctx.has("districtOf")
  if village:
   # Show the local weekly market only where both production and a post exist.
   if not preload("res://scripts/ai_rural.gd").has_post(ctx):return
   event={"at":floorf(now/100.)*100.,"incoming":true,"key":"grain","amount":6.}
  if not event.is_empty() and now-float(event.at)<60. and local_trip.get("at")!=event.at and not local_trip.get("running",false):
   var start:Dictionary={}
   var finish:Dictionary={}
   var rank:=-1
   for site:Dictionary in ctx.economy.buildings:
    if site.get("virtual",false) or not site.get("ready",false) or site.get("disabled",false) or float(site.get("hp",0))<=0:continue
    if village and site.type in ["farm","lumber","quarry","fisher","hunter","pasture"] and preload("res://scripts/ai_rural.gd").active_site(ctx,site):
     start=site
     event.key={"lumber":"wood","quarry":"stone","hunter":"meat","pasture":"meat","fisher":"fish"}.get(site.type,"grain")
    elif not village and site.type in ["woodgate","gatehouse","harbor","warehouse"]:
     if start.is_empty() or site.type in ["woodgate","gatehouse"]:start=site
    var priority:=["hall","merchant_house","market","trading_post"].find(site.type)
    if priority>rank:finish=site;rank=priority
   if start.is_empty() or finish.is_empty():return
   var a:=LocalNavigation.door(start)
   var b:=LocalNavigation.door(finish)
   var path:Variant=nav.route(a,b) if event.incoming else nav.route(b,a)
   if path==null:return
   var line:=PackedVector2Array()
   for point in path:line.append(Vector2(point.x,point.z))
   local_trip={"at":event.at,"start":now,"revision":nav.revision,"line":line,"team":ctx.team,"goods":{str(event.key):event.amount},"running":true,"farmer":village and start.type in ["farm","pasture"],"gate":start.type in ["gatehouse","woodgate"],"incoming":event.incoming}
 show_local_trip(now)

func show_local_trip(now:float)->void:
 if not local_trip.get("running",false):return
 var pose:=freight_pose(local_trip.line,now-float(local_trip.start))
 if pose.is_empty():
  local_trip.running=false
  return
 if local_trip.gate and not pose.moving and ((now-local_trip.start<3.)==local_trip.incoming):
  pose.action="talk"
  if not between_scans and get_parent().has_method("inspect_wagon"):get_parent().inspect_wagon(Vector2(pose.x,pose.z),now)
 show_entry("trade:local","caravan",local_trip.team,pose,local_trip,pose.heading)


# Preserve a cart's point and direction at the end of the lane instead of
# teleporting it to a generic parking space when the last path step clears.
func park(key:String,actor:Dictionary,pose:Dictionary)->float:
 var entry:Dictionary=entries.get(key,{})
 if not entry.is_empty() and entry.kind in ["caravan","settler"] and is_same(entry.actor,actor):
  var at:Vector2=entry.last_point
  if at.distance_squared_to(Vector2(pose.x,pose.z))<=25.*25.:
   pose.x=at.x;pose.z=at.y
   return entry.root.rotation.y
 pose.x=float(pose.x)+14+posmod(int(actor.id),3)*4
 pose.z=float(pose.z)+10+posmod(int(actor.id),2)*5
 return 0.

static func route_heading(actor:Dictionary)->float:
 var next:Dictionary=actor.path[0]
 return atan2((float(next.c)-float(actor.c))*225.,(float(next.r)-float(actor.r))*195.)

func show_settler(settler:Dictionary)->void:
 var pose:=travel_pose(settler,center)
 var key:="settler:%d" % int(settler.id)
 var heading:=0.
 if pose.moving:
  heading=route_heading(settler)
 else:heading=park(key,settler,pose)
 show_entry(key,"settler",int(settler.team),pose,settler,heading)

func show_ship(ship:Dictionary)->void:
 var pose:=travel_pose(ship,center)
 var heading:=float(ship.get("heading",0))
 if not ship.path.is_empty():
  var dx:float=(float(ship.path[0].c)-float(ship.c))*225.0
  var dz:float=(float(ship.path[0].r)-float(ship.r))*195.0
  var fraction:=clampf(float(ship.get("clock",0.0))/Traders.Naval.step_duration(ship,host.grid),0,1)
  pose.x+=dx*fraction;pose.z+=dz*fraction;pose.moving=true
  heading=atan2(dx,dz)
 show_entry("fleet:%d" % int(ship.id),"boat",int(ship.team),pose,ship,heading)

func show_cargo(cargo:Dictionary)->void:
 var mode: String=cargo.get("mode","road")
 var age:=team_era(int(cargo.team))
 if mode in ["air","rail"] and age<5:return
 var pose:=travel_pose(cargo,center)
 var kind: String={"sea":"boat","air":"air","rail":"rail"}.get(mode,"caravan")
 var heading:=float(cargo.get("railHeading",0.))
 if mode=="air":
  pose.elevation=18.*Freight.Vehicles.lift(cargo)
  var direction:=float(cargo.get("flightHeading",0.))
  heading=atan2(sin(direction)*225.,cos(direction)*195.)
 elif not cargo.get("path",[]).is_empty():
  heading=route_heading(cargo)
  if mode=="road":
   var roads:=get_parent().get_node_or_null("DetailRoads")
   if roads!=null:
    var aligned: Dictionary=roads.traffic_pose(cargo,cargo.path[0],Vector2(pose.x,pose.z))
    if not aligned.is_empty():
     pose.x=aligned.point.x;pose.z=aligned.point.y;heading=aligned.heading
 elif mode=="road":
  heading=park("trade:%d"%int(cargo.id),cargo,pose)
 if mode=="sea":
  var water:=Traders.detail_route(host,cargo,center,age)
  if not water.is_empty():
   pose.x=water.point.x;pose.z=water.point.y;heading=water.heading
   if water.has("water_y"):pose.water_y=water.water_y
 show_entry("trade:%d" % int(cargo.id),kind,int(cargo.team),pose,cargo,heading)

func sync() -> void:
 if host==null or not host.detail_mode:return
 last_frame=float(host.elapsed)
 for entry in entries.values():entry.root.set_meta("alive",false)
 var state:Dictionary=host.game
 for army in state.get("armies",[]):
  if army.get("embarked")!=null or army.get("hiddenInBandV274",false) or not eligible(army):continue
  var pose:=travel_pose(army,center);var members:=[]
  for i in state.get("units",[]).size():
   var unit:Dictionary=state.units[i]
   if int(unit.team)==int(army.team) and int(unit.get("armyId",0))==int(army.get("id",0)) and float(unit.get("hp",0))>0 and not Army.is_garrisoned(unit):members.append({"unit":unit,"source":i})
  for n in members.size():
   var data:Dictionary=members[n];var unit:Dictionary=data.unit;var p:=pose.duplicate();var heading:=float(army.get("heading",0))
   var local:Dictionary={}
   if int(army.c)==center.x and int(army.r)==center.y and not pose.moving:
    var deployment:Dictionary=Deploy.get_deployment(state,center,int(data.source),unit,n)
    if unit.kind!="scout" or deployment.get("scoutDetailActiveV240",false):
     local=deployment
     p.x=deployment.x;p.z=deployment.z;heading=float(deployment.get("heading",0));p.moving=deployment.get("moving",false)
   else:
    var columns:=maxi(1,ceili(sqrt(float(members.size()))));p.x=float(p.x)+(n%columns-(columns-1)*0.5)*4;p.z=float(p.z)+floori(float(n)/columns)*4
   if not army.get("path",[]).is_empty():heading=route_heading(army)
   if int(army.c)==center.x and int(army.r)==center.y and not pose.moving:
    var nav:Variant=host.detail_unit_nav(center,int(data.source))
    if nav!=null and not nav.is_open(float(p.x),float(p.z)):
     var safe:Variant=nav.nearest(p,80)
     if safe!=null:p.x=safe.x;p.z=safe.z;local={}
   var key:="unit:%d"%int(data.source)
   show_entry(key,"army",int(army.team),p,unit,heading)
   if entries.has(key):
    var entry:Dictionary=entries[key]
    entry.army=army;entry.deployment=local
    entry.offset=Vector2(p.x-pose.x,p.z-pose.z)
 # Garrisons remain on their actual fortification even when their army moves.
 for source in state.get("units",[]).size():
  var unit:Dictionary=state.units[source];var post:Variant=unit.get("garrison")
  if not post is Dictionary or float(unit.get("hp",0))<=0:continue
  var tile:=Vector2i(int(post.c),int(post.r));var observed={"team":unit.team,"c":tile.x,"r":tile.y}
  if not eligible(observed):continue
  var axis:=bool(post.get("wallAxis",false));var slot:=float(post.get("slot",0))-0.5
  var type:=str(post.get("wallType","palisade"));var elevation:=6.0 if type=="keep" else float(SiegeRules.PROFILES.get(type,{}).get("height",2.4))
  var context:Variant=Districts.at_city(state.get("cities",[]),tile)
  if context!=null and type in preload("res://scripts/fortification_profile.gd").TYPES:
   for building in context.economy.buildings:
    if building.type==type and float(building.x)==float(post.x) and float(building.z)==float(post.z):elevation=preload("res://scripts/fortification_profile.gd").floor_height(building,team_era(int(unit.team)));break
  var p={"x":(tile.x-center.x)*225.0+float(post.x)+(0 if axis else slot*1.6),"z":(tile.y-center.y)*195.0+float(post.z)+(slot*1.6 if axis else 0),"elevation":elevation,"moving":false}
  show_entry("garrison:%d" % source,"army",int(unit.team),p,unit,PI/2 if axis else 0.0)
 for settler in state.get("settlers",[]):
  if settler.get("landed",false) or settler.get("embarked")!=null or not eligible(settler):continue
  if is_same(settler,host.settler) and (not host.city_created or host.settler_mode):continue
  show_settler(settler)
 for ship:Dictionary in state.get("ships",[]):
  if float(ship.get("hp",0))<=0 or not eligible(ship):continue
  show_ship(ship)
 for cargo in state.get("shipments",[])+state.get("villageWagons",[]):
  if not eligible(cargo):continue
  show_cargo(cargo)
 local_freight(state)
 for key in entries.keys():
  if not entries[key].root.get_meta("alive",false):entries[key].root.queue_free();entries.erase(key)

# The regular scan has already resolved ownership, deployment and blocked
# positions. Read its live visual inputs without running navigation again.
func show_near_unit(key:String,entry:Dictionary)->void:
 var pose:Dictionary=entry.pose
 var heading:float=entry.heading
 if entry.has("army"):
  var army:Dictionary=entry.army
  var local:Dictionary=entry.deployment
  if not local.is_empty():
   pose.x=local.x;pose.z=local.z;pose.moving=local.get("moving",false)
   heading=float(local.get("heading",0))
  elif pose.moving and not army.get("path",[]).is_empty():
   pose=travel_pose(army,center)
   pose.x+=entry.offset.x;pose.z+=entry.offset.y
   heading=route_heading(army)
 show_entry(key,"army",entry.team,pose,entry.actor,heading)

func _process(delta: float) -> void:
 if host==null or not host.detail_mode:return
 var time:=float(host.elapsed)
 if time==last_frame:return
 refresh_clock-=delta
 if refresh_clock<=.000001 or time<last_frame or last_frame==-INF:
  refresh_clock=fposmod(refresh_clock,SCAN_PERIOD)
  if refresh_clock<=.000001:refresh_clock=SCAN_PERIOD
  sync()
  return
 last_frame=time
 var eye:=get_viewport().get_camera_3d()
 between_scans=true
 for key:String in entries:
  var entry:Dictionary=entries[key]
  var radius:=45. if entry.kind=="army" else NEAR_DISTANCE
  if eye!=null and eye.global_position.distance_squared_to(entry.root.global_position)>radius*radius:
   # Fast ships, aircraft and trains can cover several metres even in a
   # single discovery interval. Keep these smooth across the entire view.
   if entry.kind not in ["boat","air","rail"] or not eye.is_position_in_frustum(entry.root.global_position):continue
  if entry.kind=="army":show_near_unit(key,entry)
  elif key=="trade:local":show_local_trip(float(host.game.get("time",0.)))
  elif key.begins_with("trade:"):show_cargo(entry.actor)
  elif key.begins_with("fleet:"):show_ship(entry.actor)
  elif entry.kind=="settler":show_settler(entry.actor)
 between_scans=false

func select_near(point: Vector2,screen:=Vector2.INF) -> int:
 var best:=-1;var distance:=16. if screen.is_finite() else 3.0
 for key in entries:
  if not str(key).begins_with("unit:"):continue
  var entry:Dictionary=entries[key];var node:Node3D=entry.root
  if not node.is_visible_in_tree() or int(entry.team)!=0:continue
  var source:=int(str(key).substr(5))
  if source<0 or source>=host.game.units.size():continue
  var unit:Dictionary=host.game.units[source]
  if not is_same(unit,entry.actor) or int(unit.team)!=0 or float(unit.hp)<=0 or Army.is_garrisoned(unit):continue
  var present:=false
  for army in host.game.armies:
   if int(army.team)==int(unit.team) and int(army.get("id",0))==int(unit.get("armyId",0)) and int(army.c)==center.x and int(army.r)==center.y and army.get("embarked")==null:present=true;break
  if not present:continue
  var d:=point.distance_to(Vector2(node.position.x,node.position.z))
  if screen.is_finite():
   if host.camera.is_position_behind(node.global_position):continue
   var foot:Vector2=host.camera.unproject_position(node.global_position)
   var top:Vector2=host.camera.unproject_position(node.global_position+Vector3.UP*2.6)
   d=Geometry2D.get_closest_point_to_segment(screen,foot,top).distance_to(screen)
   if d>4. and entry.people.size()>1:
    for member:Node3D in entry.people:
     if not member.visible or host.camera.is_position_behind(member.global_position):continue
     var a:Vector2=host.camera.unproject_position(member.global_position)
     var b:Vector2=host.camera.unproject_position(member.global_position+Vector3.UP*1.8)
     d=minf(d,Geometry2D.get_closest_point_to_segment(screen,a,b).distance_to(screen))
  if d<distance:distance=d;best=source
 return best
