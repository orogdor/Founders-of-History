extends RefCounted

const Family=preload("res://scripts/resident_families.gd")
const Door=preload("res://scripts/local_navigation.gd")

static func collect(life:Dictionary,city:Dictionary,buildings:Array,age:int)->void:
 var places:={"age":age}
 for b:Dictionary in buildings:
  if b.get("virtual",false) or b.get("disabled",false) or not b.get("ready",false) or float(b.get("hp",0))<=0.:continue
  if b.type not in ["inn","taberna","warehouse","market","trading_post","dock","harbor","barracks"]:continue
  var d:=Door.door(b)
  var kind:String={"trading_post":"market","taberna":"inn","harbor":"dock"}.get(b.type,b.type)
  if not places.has(kind):places[kind]=[]
  places[kind].append([d.x,d.z])
 places.festival=city.get("celebrationUntil",0.)
 life.places=places

static func spot(places:Dictionary,key:String,id:int)->Vector2:
 var coords:Array=places[key][id%places[key].size()]
 return Vector2(coords[0],coords[1])

static func visit(activity:String,where:Vector2,id:int)->Dictionary:
 var offset:=Vector2(posmod(id,5)-2,1.+posmod(id/5,2))
 return {"activity":activity,"goal":where+offset,"face":where,"civicCenter":where}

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
 if minute>=420. and minute<540. and places.has("market") and job in ["farm","pasture","orchard","fisher","vegetable_garden"]:
  return visit("show_goods",spot(places,"market",id),id)
 if base.activity=="work" and job in ["warehouse","cartwright","harbor","dock","merchant_house","trading_post"]:
  var key:="dock" if job in ["dock","harbor"] else "warehouse"
  if places.has(key) and fposmod(minute+id*8.,60.)<30.:return visit("loading",spot(places,key,id),id)
 if places.has("inn") and life.get("supplied",true) and posmod(day+id,3)!=0:
  if base.activity=="eat" and minute>=720. and minute<780.:return visit("eat",spot(places,"inn",id),id)
  if free and minute>=1080. and minute<1200.:
   return visit(("lyre" if int(places.age)>=1 else "drum") if id%5==1 else "drink",spot(places,"inn",id),id)
 if free or (base.activity=="work" and minute<600.):
  if day%7==6 and places.has("barracks") and minute>=540. and minute<600.:
   if job in ["barracks","archery","civic_watch_house"]:return {"activity":"parade","goal":square+Vector2(id%3-1,2.+fposmod(minute*.5+id,8.))}
   return visit("cheer",square,id)
  if day%3==1 and places.has("market") and minute>=480. and minute<600. and id%3==1:return visit("shopping",spot(places,"market",id),id)
  if free and now<float(places.festival):return visit("clap" if id%2 else "drum",square,id)
 return base
