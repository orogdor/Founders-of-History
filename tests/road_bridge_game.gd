extends SceneTree
# Exercise the normal AI survey, delivery and bridge activation without
# rendering or advancing an entire world. The two navigation grids represent
# an owned, open ford beside a town and a surveyed loading bay.

const Main=preload("res://scripts/main.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const District=preload("res://scripts/district_context.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const Road=preload("res://scripts/world_roads.gd")
const Crews=preload("res://scripts/district_builders.gd")

class FordMap extends Main:
 var bank:=LocalNavigation.new(-24,-24,49,49,func(_x,_z):return true)
 var town:=LocalNavigation.new(-24,-24,49,49,func(_x,_z):return true)
 func ensure_city_runtime(city:Dictionary)->Dictionary:
  return {"nav":bank if city.has("districtOf") else town}

func _initialize()->void:
 var host:=FordMap.new()
 host.add_child(host.fantasy_sites)
 host.add_child(host.mythic_world)
 host.grid.resize(Grid.COLS*Grid.ROWS)
 host.grid.fill({"land":true,"mountain":false,"webGeneratedV331":true})
 var ford:={"land":true,"mountain":false,"webGeneratedV331":true,"river":true,"ford":true}
 host.grid[5*Grid.COLS+6]=ford
 host.territory_allocation={"territory":{"6:5":{"id":3}}}
 var city:={"id":3,"name":"East","team":1,"c":5,"r":5,"districts":{},"economy":Econ.initial_state(3,"inland",2),"world":{"resources":[]}}
 var stock:={"wood":100.,"stone":100.,"bread":100.,"water":100.}
 city.economy.realms[1].resources=stock
 city.economy.realms[1].pop=15.
 city.economy.buildings=[{"type":"hall","x":0.,"z":0.,"hp":100.,"ready":true,"team":1}]
 host.game={"time":1200.,"ages":[1,1],"research":[{},{"known":["bridges"]}],"cities":[city],"seed":3,"units":[]}
 var ctx:=District.create(city,Vector2i(6,5),{"resources":[]},3,host.game.time)
 host.town.bind_world(city.world)
 host.town.rebuild(city.economy.buildings,[])
 host.bank.bind_world(ctx.world)
 host.bank.rebuild(ctx.economy.buildings,[])
 for i in 4:
  Road.record_step(host.game,city,ctx,"caravan",host.game.time)
  Road.record_step(host.game,ctx,{"c":7,"r":5},"caravan",host.game.time)
 host.plan_ai_rural(city)
 var job:Dictionary=ctx.economy.buildings.back()
 if job.type!="bridge" or stock.wood!=46. or stock.stone!=82.:
  push_error("No paid bridge in the AI build queue")
  host.free()
  quit(1)
  return
 city.buildersAssigned=3.
 var deliveries:=0
 for tick in 1600:
  if job.ready:break
  host.game.time+=1.
  city.economy.time+=1.
  var remaining:float=job.materialsRemaining
  var event:=Crews.tick(host.game,city,1.,func(tile):return host.district_context_at(city,tile,true),host.district_nav_for,host.district_land_path.bind(city))
  if job.materialsRemaining<remaining:deliveries+=1
  for done:Dictionary in event.get("district_completed",[]):
   if done.building.type=="bridge":host.activate_city_bridge(done.ctx)
 var ok:bool=job.ready and job.materialsRemaining==0. and deliveries>0 and ford.get("bridge",false) and host.game.get("crossingRevision",0)==1
 print("ROAD_BRIDGE_GAME ready=",job.ready," deliveries=",deliveries," activated=",ford.get("bridge",false))
 if not ok:push_error("Builders must deliver all materials before the crossing opens")
 host.free()
 quit(0 if ok else 1)
