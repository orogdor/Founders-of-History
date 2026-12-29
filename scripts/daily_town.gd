extends RefCounted

const Family=preload("res://scripts/resident_families.gd")
const Door=preload("res://scripts/local_navigation.gd")
const Rules=preload("res://data/build_rules.json")
const Shifts=preload("res://scripts/resident_shifts.gd")
const Venues:=["guildhall","university","printer","observatory","polytechnic","railstation","laboratory","airfield"]
const Workshops:=["smith","mason","carpenter","weaver","silk_weaver","tailor","armor_workshop","master_workshop","jeweler","tannery","windmill","watermill","cartwright"]
const Technicians:=["steelworks","engineworks","autofactory","powerplant","refinery","electronics_factory","oilwell"]
const Students:=["study","scriptorium","library","school","academy","public_school","high_school","polytechnic","university","laboratory","observatory"]

static func collect(life:Dictionary,city:Dictionary,buildings:Array,age:int)->void:
 var places:={"age":age}
 var homes:={"hall":"hearth","house":"yard","well":"pump","fisher":"nets","dock":"landing","farm":"thresh","smith":"repair","bronze_foundry":"repair","civic_watch_house":"watch","barracks":"watch","market":"fair","trading_post":"fair","inn":"taproom","taberna":"taproom"}
 for b:Dictionary in buildings:
  if b.get("virtual",false) or b.get("disabled",false) or not b.get("ready",false) or float(b.get("hp",0))<=0.:continue
  if homes.has(b.type) and not b.get("shopClosed",false):
   var venue:String=homes[b.type]
   if not places.has(venue):places[venue]=[]
   var anchor:=Door.door(b)
   var normal:=Vector2(anchor.x-b.x,anchor.z-b.z).normalized()
   if b.type=="dock" and not b.has("landEntry"):
    normal=Vector2(sin(float(b.get("shoreAngle",0))),cos(float(b.get("shoreAngle",0))))
    anchor={"x":b.x+normal.x*6.,"z":b.z+normal.y*6.}
   if normal==Vector2.ZERO:normal=Vector2.DOWN
   places[venue].append([anchor.x,anchor.z,normal.x,normal.y])
  if age>=3 and b.type in Venues:
   if age<int(Rules.data.age[b.type]) or float(b.get("assigned",0))<.25 or b.get("shopClosed",false):continue
   var door:=Door.door(b)
   var front:=Vector2(door.x-b.x,door.z-b.z).normalized()
   if front==Vector2.ZERO:front=Vector2.DOWN
   places.hasVenues=true
   if not places.has(b.type):places[b.type]=[]
   places[b.type].append([door.x,door.z,front.x,front.y])
   continue
  if b.type not in ["inn","taberna","warehouse","market","trading_post","dock","harbor","barracks"]:continue
  var d:=Door.door(b)
  var kind:String={"trading_post":"market","taberna":"inn","harbor":"dock"}.get(b.type,b.type)
  if not places.has(kind):places[kind]=[]
  places[kind].append([d.x,d.z])
 # One stable index per resident, including towns without a public square.
 if not life.get("people",[]).is_empty():
  var residents:Array=life.get("people",[])
  places.residents=residents.size()
  for i in residents.size():residents[i].visitIndex=i
 places.festival=city.get("celebrationUntil",0.)
 life.places=places

static func spot(places:Dictionary,key:String,id:int)->Vector2:
 var coords:Array=places[key][id%places[key].size()]
 return Vector2(coords[0],coords[1])

static func visit(activity:String,where:Vector2,id:int)->Dictionary:
 var offset:=Vector2(posmod(id,5)-2,1.+posmod(id/5,2))
 return {"activity":activity,"goal":where+offset,"face":where,"civicCenter":where}

# Six standing places on the public side of each doorway, rotated as a
# group once a day. There are no building scans in the movement loop.
static func late_visit(places:Dictionary,key:String,action:String,rank:int)->Dictionary:
 var doors:Array=places.get(key,[])
 if rank>=doors.size()*6:return {}
 var door:Array=doors[rank%doors.size()]
 var center:=Vector2(door[0],door[1])
 var front:=Vector2(door[2],door[3])
 var seat:=floori(float(rank)/doors.size())
 var side:=(-1. if seat%2==0 else 1.)*(.75+floorf(float(seat)/2.)*.79)
 return {"activity":action,"goal":center+front*(.98+absf(side)*.19)+front.orthogonal()*side,"face":center,"civicCenter":center}

static func late_plan(person:Dictionary,places:Dictionary,minute:float,day:int,job:String,activity:String)->Dictionary:
 var age:=int(places.age)
 var rank:=posmod(int(person.get("visitIndex",person.id))-day*3,maxi(1,int(places.get("residents",1))))
 # The station and airfield use their own staff, without creating any
 # deliveries or changing actual freight. Work never sends them off site.
 if activity=="work":
  if job not in ["railstation","airfield"] or not places.has(job):return {}
  var duty_minute:=fposmod(minute-float(person.get("phase",0))-Shifts.offset(job,int(person.id)),1440.)
  if duty_minute>=780. and duty_minute<900.:
   var duty:Array=person.get("job",[])
   if duty.size()==2:return visit("rail_parcel" if job=="railstation" else "flight_manifest",Vector2(duty[0],duty[1]),person.id)
  return {}
 if activity not in ["chat","idle","family","square_chat","garden_visit","relax"]:return {}
 var afternoon:=minute>=780. and minute<900.
 var evening:=minute>=1020. and minute<1080.
 if not afternoon and not evening and not (minute>=1140. and minute<1200.):return {}
 if minute>=1140.:
  if age>=4 and places.has("observatory") and (job in Students or rank%2==0):
   return late_visit(places,"observatory","star_chart",rank)
  return {}
 # A trained worker visits the guild or technical school, while the
 # general public rotates between demonstrations, readings and lectures.
 if age>=5 and job in Technicians and places.has("polytechnic"):
  return late_visit(places,"polytechnic","technical_class",rank)
 if job in Workshops and places.has("guildhall"):
  return late_visit(places,"guildhall","guild_meeting",rank)
 if age>=6 and places.has("laboratory") and (day%2==0 or job in Students):
  return late_visit(places,"laboratory","lab_demo",rank)
 if age>=5 and places.has("railstation") and (afternoon or day%3==0):
  return late_visit(places,"railstation","timetable",rank)
 if age>=4 and places.has("printer") and (day%2==0 or not places.has("university")):
  return late_visit(places,"printer","broadsheet",rank)
 if places.has("university"):return late_visit(places,"university","lecture",rank)
 if places.has("guildhall"):return late_visit(places,"guildhall","guild_meeting",rank)
 return {}

# People can use the existing pre-shift market hour for errands. A small
# rotating group has first choice. Everyone else keeps their ordinary civic
# plan, including children, performances, work, school and family meals.
static func errand(person:Dictionary,life:Dictionary,now:float,base:Dictionary)->Dictionary:
 if not life.has("localDay") or not life.has("places") or life.get("raining",false):return {}
 var before:bool=base.get("beforeShift",false)
 if not before and base.activity not in ["chat","idle"]:return {}
 if Family.child(person,now):return {}
 var minute:=fposmod(now+480.,1440.)
 if minute<420. or minute>=1200.:return {}
 var day:=floori((now+480.)/1440.)
 if before and posmod(int(person.id)+day,3)==0:return {}
 if not before and minute>=660. and minute<1020. and life.localDay.policy=="" and now-float(life.localDay.port)>160.:return {}
 return neighbours(person,life,now,day,minute)

static func plan(person:Dictionary,life:Dictionary,now:float,base:Dictionary,home:Vector2)->Dictionary:
 if not life.has("places") or base.activity in ["panic","sleep","fetch_water","hungry","learn"]:return base
 var places:Dictionary=life.places
 var minute:=fposmod(now+480.,1440.)
 var day:=floori((now+480.)/1440.)
 var id:=int(person.id)
 var square:=Vector2(life.square[0],life.square[1])
 var job:=str(person.get("jobKind",""))
 var free:bool=base.activity in ["idle","chat","family","play","shopping","relax","cheer","clap","garden_visit"]
 if life.get("raining",false) and free:
  return {"activity":"shelter","goal":home}
 if Family.child(person,now):return base
 if places.get("hasVenues",false) and not life.get("raining",false):
  var later:=late_plan(person,places,minute,day,job,base.activity)
  if not later.is_empty():return later
 if minute>=420. and minute<540. and places.has("market") and job in ["farm","pasture","orchard","fisher","vegetable_garden"]:
  return visit("show_goods",spot(places,"market",id),id)
 if base.activity=="work" and job in ["warehouse","cartwright","harbor","dock","merchant_house","trading_post"]:
  var key:="dock" if job in ["dock","harbor"] else "warehouse"
  if places.has(key) and fposmod(minute+id*8.,60.)<30.:return visit("loading",spot(places,key,id),id)
 if places.has("inn") and life.get("supplied",true) and posmod(day+id,3)!=0:
  if base.activity=="eat" and minute>=720. and minute<780.:return visit("eat",spot(places,"inn",id),id)
  if free and minute>=1080. and minute<1200.:
   # Later instruments need a purpose-built music stand. An inn patron
   # claps along instead of playing a keyboard that is not there.
   var song:="drum" if places.age==0 else "lyre" if places.age<3 else "clap"
   return visit(song if id%5==1 else "drink",spot(places,"inn",id),id)
 if free and not base.has("civicCenter") and life.has("localDay") and minute>=360. and minute<1200.:
  var trip:=neighbours(person,life,now,day,minute)
  if not trip.is_empty():return trip
 if free or (base.activity=="work" and minute<600.):
  if day%7==6 and places.has("barracks") and minute>=540. and minute<600.:
   if job in ["barracks","archery","civic_watch_house"]:return {"activity":"parade","goal":square+Vector2(id%3-1,2.+fposmod(minute*.5+id,8.))}
   return visit("cheer",square,id)
  if day%3==1 and places.has("market") and minute>=480. and minute<600. and id%3==1:return visit("shopping",spot(places,"market",id),id)
  if free and now<float(places.get("festival",0.)):return visit("clap" if id%2 else "drum",square,id)
 return base

# Only unoccupied adults participate. A single rank picks a unique spot and a
# different cohort each shift, even when the candidate list has holes.
const ERA_ACTS:=["knapping","bronze_trade","inspect_arms","guild_talk","read_news","shift_change","city_commute"]
static func neighbours(person:Dictionary,life:Dictionary,now:float,day:int,minute:float)->Dictionary:
 var places:Dictionary=life.places
 var pulse:Dictionary=life.localDay
 var rank:=posmod(int(person.get("visitIndex",person.id))-day*7-floori(minute/180.)*3,maxi(1,int(places.get("residents",1))))
 var age:=clampi(int(places.age),0,6)
 var policy:=str(pulse.get("policy","")) if now<float(pulse.get("until",0)) else ""
 if pulse.alarm and policy not in ["clinic","shelter","bucket"]:
  if places.has("watch") and rank<2:return late_visit(places,"watch","watch_brief",rank)
  return {}
 if pulse.short and policy not in ["supper","oven","clinic"]:return {}
 var since:=now-float(pulse.port)
 if pulse.port>=0. and since>=0. and since<160. and places.has("landing") and rank<6:
  return late_visit(places,"landing","count_goods" if rank%2 else "quay_trade",rank)
 if rank<6 and policy!="":
  var target:String={"fair":"fair","watch":"watch","clinic":"pump","bucket":"pump","oven":"thresh","craft":"repair"}.get(policy,"hearth")
  if not places.has(target):target="hearth"
  var act:String={"fair":"quay_trade","watch":"watch_brief","festival":"clap","clinic":"draw_water","bucket":"draw_water","supper":"eat","oven":"share_bread","craft":ERA_ACTS[age],"scout":"trail_news","shelter":"family_chat"}.get(policy,"square_chat")
  return late_visit(places,target,act,rank)
 if minute<660.:
  var seat:=rank
  if places.has("pump"):
   if seat<3:return late_visit(places,"pump","draw_water" if seat==0 else "rinse_linen",seat)
   seat-=3
  if places.has("nets"):
   if seat<5:return late_visit(places,"nets","mend_net",seat)
   seat-=5
  if places.has("thresh") and seat<4:return late_visit(places,"thresh","sort_grain",seat)
 if minute>=1020. and places.has("yard") and rank<6:
  return late_visit(places,"yard","family_chat" if rank%2 or pulse.wealth>1 else "patch_clothes",rank)
 if rank<4+int(pulse.wealth):
  var where:String=["hearth","repair","watch","taproom","fair","fair","fair"][age]
  return late_visit(places,where if places.has(where) else "hearth",ERA_ACTS[age],rank)
 return {}
