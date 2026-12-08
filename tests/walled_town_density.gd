extends SceneTree
# Walled Bronze and Iron Age towns: fire works and yards outside the curtain,
# shallower plots and closer streets inside it, and no woodland in the town.
const Layout=preload("res://scripts/historic_city_layout.gd")
const Streets=preload("res://scripts/historical_streets.gd")
const Patterns=preload("res://scripts/historical_town_patterns.gd")
const Clearance=preload("res://scripts/town_clearance.gd")
const Economy=preload("res://scripts/economy_rules.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(label)

func _initialize()->void:run.call_deferred()

func ring(radius:float)->Array:
	var points:=[]
	for i in 24:
		var a:=TAU*i/24.
		points.append({"x":cos(a)*radius,"z":sin(a)*radius})
	return points

func town(team:int)->Dictionary:
	var economy:=Economy.initial_state(team+1,"inland",2)
	economy.buildings=[{"type":"hall","ready":true,"hp":400,"x":0,"z":0,"team":team}]
	var city:={"id":team+1,"c":5,"r":5,"team":team,"name":"Linn","economy":economy,"world":{"resources":[]},"stoneDefensePlanV166":{"outlineV176":ring(50.),"slots":[]}}
	for i in 12:
		var a:=TAU*i/12.
		city.world.resources.append({"id":i,"kind":"tree","x":cos(a)*(18.+i),"z":sin(a)*(18.+i),"amount":24.,"capacity":24.})
	city.world.resources.append({"id":12,"kind":"tree","x":75.,"z":0.,"amount":24.,"capacity":24.})
	return city

func run()->void:
	# Fire works and timber and stone yards stand outside a walled town.
	var city:=town(1)
	var layout:=Layout.context(city,2)
	check(layout.inner.size()>=3,"The test town has a curtain outline")
	var inside:=Vector2(20,0)
	var outside:=Vector2(70,0)
	for type in ["smelter","coal","bronze_foundry","pottery_kiln","saw","mason"]:
		check(Layout.priority(layout,type,outside)<Layout.priority(layout,type,inside),"%s prefers a site outside the curtain" % type)
	for type in ["bakery","smith","house"]:
		check(Layout.priority(layout,type,inside)<Layout.priority(layout,type,outside),"%s still prefers the walled town" % type)
	var stone_age:=Layout.context(city,0)
	check(Layout.priority(stone_age,"saw",inside)<Layout.priority(stone_age,"saw",outside),"Stone Age yards keep their old rule")
	# Compact survey inside the walls: shallower plots, more of them.
	var polygon:=PackedVector2Array()
	for p:Dictionary in ring(55.):polygon.append(Vector2(p.x,p.z))
	var base:={"age":2,"center":Vector2.ZERO,"gates":[],"inner":polygon,"packedOutlines":[polygon],"market":null,"slots":[],"streetBearing":.3,"streetSeed":5,"streetEra":2}
	var compact:=base.duplicate();compact.compactStreets=true
	var old_lots:Array=Streets.frontages(base,null,polygon,Vector2.ZERO)
	var new_lots:Array=Streets.frontages(compact,null,polygon,Vector2.ZERO)
	check(new_lots.size()>old_lots.size(),"A compact walled survey offers more plots (%d > %d)" % [new_lots.size(),old_lots.size()])
	check(new_lots.all(func(l):return l.get("denseRow",false)),"Protected street plots use connected house rows")
	check(new_lots.all(func(l):return float(l.width)>=6.6-.01 and float(l.width)<=8.4+.01),"Protected frontages retain varied house-sized widths")
	check(new_lots.all(func(l):return float(l.depth)<=Patterns.WALLED_DEPTHS.max()+.01),"Walled plots are shallower")
	check(old_lots.any(func(l):return float(l.depth)>Patterns.WALLED_DEPTHS.max()),"Towns without the compact survey keep their deeper plots")
	for i in 20:check(Patterns.walled_depth(1,["a",i]) in Patterns.WALLED_DEPTHS,"Bronze Age walled plots use the walled depths")
	# Woodland inside the curtain is cleared; the stumps do not regrow.
	var state:={"ages":[2,2],"time":100.}
	var before:=float(city.economy.realms[1].resources.get("wood",0))
	var total:=0
	for i in 5:total+=Clearance.clear(state,city)
	check(total==12,"Every tree inside the curtain is cleared (%d)" % total)
	check(city.world.resources.slice(0,12).all(func(r):return r.removed and r.cleared),"Cleared trees are marked as permanently cleared")
	check(not city.world.resources[12].get("removed",false),"Trees outside the curtain remain")
	check(float(city.economy.realms[1].resources.get("wood",0))>before,"Part of the timber goes to the town store")
	var player:=town(0)
	check(Clearance.clear({"ages":[2,2],"time":100.},player)==0,"The player's own town is left to the player")
	print("WALLED_TOWN_DENSITY checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
