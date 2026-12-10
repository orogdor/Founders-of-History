extends SceneTree
# Small deterministic geometry fixtures; no staged battle, long game, or GPU.
const Trails=preload("res://scripts/mythic_village_trails.gd")
const Plan=preload("res://scripts/mythic_village_plan.gd")
var checks:=0
var fails:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:fails+=1;push_error(msg)
func heights()->Array:
	var h:=[];h.resize(81);h.fill(2.);return h
func site(kind:String,offset:=Vector2.ZERO,source:="river")->Dictionary:
	return {"id":5,"kind":kind,"x":offset.x,"z":offset.y,"c":12,"r":15,"waterSource":{"c":12,"r":15,"bankC":12,"bankR":15,"walk":0,"kind":source}}
func fixture(s:Dictionary,blocked:=false)->Trails:
	var t:=Trails.new();t.tile=Vector2i(12,15)
	var river:=[Vector2(39.,-97.),Vector2(39.,97.),4.,4.,{}]
	t.add_tile(Vector2i.ZERO,heights(),PackedVector4Array(),[river])
	if blocked:t.record_resources([{"kind":"tree","x":s.x,"z":s.z+2.},{"kind":"stone","x":s.x+4.,"z":s.z}])
	t.survey(s);return t
func travel_checked(t:Trails)->void:
	for key:String in t.paths:
		var path:PackedVector2Array=t.paths[key]
		for i in range(1,path.size()):
			check(t.path_clear(path[i-1],path[i]),"Unsafe "+key)
func _initialize()->void:
	var o:=fixture(site("orc"));var g:=fixture(site("goblin"),true)
	for t:Trails in [o,g]:
		check(t.valid and t.layout.bank_valid,"No actual river bank")
		check(t.paths.size()==9,"Missing entrance or water trail: "+str(t.paths.keys()))
		check(t.walkable(t.base+Vector2(t.layout.water)) and t.river_wet(t.bank_wet),"Bucket is not on dry land beside wet river")
		check(t.bank_wet.distance_to(t.base+Vector2(t.layout.water))<3.,"Bank is remote from water")
		travel_checked(t)
	check(g.base.distance_squared_to(Vector2.ZERO)>4.,"No clearing chosen despite blocked fire")
	check(o.layout.plots[2].at.distance_to(o.layout.plots[3].at)>1.65*g.layout.plots[2].at.distance_to(g.layout.plots[3].at),"Service yards have identical scale/density")
	check(g.route(Vector2(30,40),Vector2(45,40),200).is_empty(),"Road crosses unbridged river")
	var dry:=site("goblin");dry.waterSource={}
	var no_source:=fixture(dry)
	check(not no_source.layout.bank_valid and not no_source.paths.has("bank"),"Rendered river creates water without a source")
	var sea:=site("orc",Vector2.ZERO,"sea")
	check(not fixture(sea).layout.bank_valid,"Coastal water mistaken for drinking water")
	var cliff:=Trails.new();cliff.tile=Vector2i(12,15)
	cliff.add_tile(Vector2i.ZERO,heights(),PackedVector4Array(),[])
	cliff.cliff_blocks=func(p:Vector2):return p.x>2. and p.x<2.8
	check(not cliff.path_clear(Vector2(0,20),Vector2(22,20)),"Route crosses a blocked cliff face")
	# A low patch separated from the lake by a dry ridge is not the lake.
	var lake:=Trails.new()
	var floor_:=heights();floor_.fill(-.9)
	lake.add_tile(Vector2i.ZERO,floor_,PackedVector4Array(),[])
	lake.add_tile(Vector2i.RIGHT,floor_,PackedVector4Array(),[])
	check(lake.connected_lake_surface(Vector2(55,0),Vector2.RIGHT,Vector2i.RIGHT),"Real adjoining lake disconnected")
	var ridge:=floor_.duplicate()
	for row in 9:ridge[row*9+7]=3.0
	lake.add_tile(Vector2i.ZERO,ridge,PackedVector4Array(),[])
	check(not lake.connected_lake_surface(Vector2(48,0),Vector2.RIGHT,Vector2i.RIGHT),"Pond or coastal inlet mislabelled as fresh lake")
	var split:=PackedVector4Array();split.resize(289);split.fill(Vector4(0,0,.4,-.23))
	lake.add_tile(Vector2i.ZERO,heights(),split,[])
	check(not lake.ground(Vector2.ZERO) and lake.lake_depth(Vector2.ZERO)>.22,"Standing in water drawn from W despite walkable Z")
	split.fill(Vector4(0,0,-.2,.3));lake.add_tile(Vector2i.ZERO,heights(),split,[])
	check(not lake.ground(Vector2.ZERO) and lake.lake_depth(Vector2.ZERO)<0.,"Nav flood mistaken for a rendered lake")
	# A spit blocks the direct ray, but the same real lake wraps around it.
	var lagoon:=floor_.duplicate();lagoon[4*9+7]=3.0
	lake.add_tile(Vector2i.ZERO,lagoon,PackedVector4Array(),[])
	check(lake.connected_lake_surface(Vector2(50,0),Vector2.RIGHT,Vector2i.RIGHT),"Bent but connected lake rejected")
	split.fill(Vector4(0,0,.026,.026));lake.add_tile(Vector2i.ZERO,heights(),split,[])
	lake.apron=PackedVector2Array([Vector2(-4,0),Vector2(4,0)])
	check(lake.ground(Vector2(2,0)) and not lake.ground(Vector2(2,2)),"Dry lake approach widened ordinary navigation")
	split.fill(Vector4(0,0,.026,-.05));lake.add_tile(Vector2i.ZERO,heights(),split,[])
	check(not lake.ground(Vector2.ZERO),"Terminal collection approach crossed physical water")
	var changed:=site("orc");var original:=changed.duplicate(true);fixture(changed);check(changed==original,"Survey changed authoritative site/save")
	print("VILLAGE_TRAIL_CHECKS=",checks," FAILURES=",fails);quit(1 if fails else 0)
