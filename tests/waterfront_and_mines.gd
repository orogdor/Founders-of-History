extends SceneTree
## Quays, breakwaters, cranes and lighthouses along a drawn shore, the jetties of older
## games, and the hills, yards and equipment of mines.
const Rules:=preload("res://scripts/waterfront.gd")
const Models:=preload("res://scripts/waterfront_models.gd")
const Kit:=preload("res://scripts/harbor_kit.gd")
const Ports:=preload("res://scripts/port_operations.gd")
const Growth:=preload("res://scripts/harbor_growth.gd")
const Repair:=preload("res://scripts/shore_repair.gd")
const Coast:=preload("res://scripts/coastal_placement.gd")
const Gear:=preload("res://scripts/mine_gear.gd")
const Hill:=preload("res://scripts/mineral_hill.gd")
const Works:=preload("res://scripts/mine_works.gd")
const Land:=preload("res://scripts/mine_ground.gd")
const Rock:=preload("res://scripts/rock_kit.gd")
const Minerals:=preload("res://scripts/mineral_sites.gd")
const Grounds:=preload("res://scripts/resource_grounds.gd")
var checks:=0
var failures:=0
# The jetty test asks its host for the same things as the game does.
var game:={"terrainRevision":0}
var grid:=[]
var moved_shore:=40.

func check(value:bool,label:String)->void:
	checks+=1
	if value:return
	failures+=1
	push_error(label)

func _initialize()->void:run.call_deferred()

func surface(x:float,z:float)->float:return (z-3.*sin(x*.05))*.12
func ocean(x:float,z:float)->bool:return surface(x,z)<0.
func no_rock(_x:float,_z:float)->bool:return false

func placed(plan:Dictionary)->Array:
	var made:=[]
	for section:Dictionary in plan.get("segments",[]):
		var b:=section.duplicate(true)
		b.hp=350.;b.ready=true;b.team=0
		made.append(b)
	return made

func run()->void:
	quays()
	old_jetties()
	equipment()
	hills()
	yards()
	await process_frame
	print("WATERFRONT_AND_MINES checks=",checks," failed=",failures)
	quit(0 if failures==0 else 1)

# ------------------------------------------------------------------ waterfront
func quays()->void:
	var stroke:=[Vector2(-30,2),Vector2(0,1),Vector2(30,3)]
	var plan:=Rules.plan("quay",stroke,surface,ocean,[],no_rock)
	check(not plan.has("error") and plan.segments.size()>=6 and plan.segments.size()<=Rules.MOST,"A stroke along the shore becomes a row of sections")
	var row:=placed(plan)
	for i in row.size()-1:
		for side:float in [-Rules.FRONT,Rules.BACK]:
			check(Rules.at(row[i],1.,side).distance_to(Rules.at(row[i+1],0.,side))<.05,"Neighbouring sections meet without a gap")
	for b:Dictionary in row:
		var middle:=Rules.centre(b);var front:=middle-Rules.inland(b.shoreAngle)*Rules.FRONT;var back:=middle+Rules.inland(b.shoreAngle)*Rules.BACK
		check(ocean(front.x,front.y) and not ocean(back.x,back.y),"A quay stands with its front in the sea and its back on the shore")
		check(is_equal_approx(float(Rules.deck(b,middle)),.48),"People walk on the quay")
	check(Rules.deck(row[0],Vector2(0,60))==null,"No deck beside the quay")
	check(Rules.plan("quay",[Vector2(-20,60),Vector2(20,60)],surface,ocean,[],no_rock).has("error"),"No quay far from the water")
	check(Rules.plan("quay",stroke,surface,ocean,[],func(_x,_z):return true).has("error"),"No quay under a cliff")
	check(Rules.plan("quay",stroke,surface,ocean,row,no_rock).has("error"),"No second quay on the same shore")
	for age in range(1,7):
		var berths:=Rules.mark_berths(row,age)
		check(berths>=1 and berths*Rules.berth_span(age)<=row.size()*Rules.SECTION+1.,"Ships fit along the quay in age %d"%age)
	Rules.mark_berths(row,2)
	var free:Array=row.filter(func(b):return b.get("berth",false))
	var ctx:={"economy":{"buildings":row}}
	Rules.refresh(ctx,2)
	var berth:Dictionary=free[0]
	check(Ports.is_berth(berth) and not Ports.is_berth({"type":"breakwater"}),"A long enough run is a berth")
	check(Rules.site("harborcrane",Vector2(0,0),surface,ocean,[]).has("error"),"A crane needs a quay")
	var bare:=Ports.rate(berth)
	var spot:=Rules.site("harborcrane",Rules.centre(berth),surface,ocean,row)
	check(not spot.has("error"),"A crane stands on a finished quay: "+str(spot.get("error","")))
	if not spot.has("error"):
		var crane:={"type":"harborcrane","x":spot.p.x,"z":spot.p.z,"shoreAngle":spot.get("shoreAngle",0.),"hp":350.,"ready":true}
		row.append(crane);Rules.refresh(ctx,2)
		check(berth.get("craneNear",false) and Ports.rate(berth)>bare,"The crane helps the berth beside it")
		crane.ready=false;Rules.refresh(ctx,2)
		check(not berth.get("craneNear",false),"An unfinished crane lifts nothing")
	# A breakwater begins at the shore, leads out and shelters what lies behind it.
	var arm:=Rules.plan("breakwater",[Vector2(50,1),Vector2(52,-16),Vector2(46,-30)],surface,ocean,row,no_rock)
	check(not arm.has("error"),"A breakwater leads out into the sea: "+str(arm.get("error","")))
	var open_:=float(berth.get("shelter",0.))
	row.append_array(placed(arm));Rules.refresh(ctx,2)
	check(float(berth.get("shelter",0.))>open_ and float(berth.shelter)<=1.,"The berth behind it is sheltered")
	check(Rules.plan("breakwater",[Vector2(0,70),Vector2(20,80)],surface,ocean,[],no_rock).has("error"),"No breakwater on dry land")
	check(not Rules.site("lighthouse",Vector2(-60,16),surface,ocean,row).has("error"),"A lighthouse stands on dry ground near the sea")
	check(Rules.site("lighthouse",Vector2(-60,-30),surface,ocean,row).has("error"),"No lighthouse in open water")
	# Every age has its own look, whole and in parts for the builders.
	for age in range(1,7):
		for kind:String in Rules.TYPES:
			for ready in [true,false]:
				var b:={"type":kind,"ready":ready}
				var node:=Models.create(b,age,7,[])
				var size:=triangles(node)
				check(size>200 and size<90000,"%s in age %d has %d triangles"%[kind,age,size])
				if not ready:check(node.has_meta("early_court"),"Builders add %s in stages"%kind)
				node.free()

## With `far` only what is drawn at every distance.
func triangles(node:Node,far:=false)->int:
	var sum:=0
	for item:Node in node.find_children("*","GeometryInstance3D",true,false)+([node] if node is GeometryInstance3D else []):
		var mesh:Mesh=item.mesh if item is MeshInstance3D else item.multimesh.mesh if item is MultiMeshInstance3D else null
		if mesh==null or far and item.visibility_range_end>0.:continue
		var count:=0
		for s in mesh.get_surface_count():
			var indexed:int=mesh.surface_get_array_index_len(s) if mesh is ArrayMesh else 0
			count+=(indexed if indexed>0 else mesh.surface_get_array_len(s) if mesh is ArrayMesh else 36)/3
		sum+=count*(item.multimesh.instance_count if item is MultiMeshInstance3D else 1)
	return sum

# ------------------------------------------------------------------ old saves
func detail_visual_for(_c:int,_r:int)->PackedVector4Array:
	var field:=PackedVector4Array();field.resize(289)
	for r in 17:
		for c in 17:
			var z:=(r/16.-.5)*195.
			field[r*17+c]=Vector4(0,0,(z-moved_shore)*.05,-1. if z<moved_shore else 1.)
	return field

func old_jetties()->void:
	grid.resize(Rules.Channel.Grid.COLS*Rules.Channel.Grid.ROWS)
	grid.fill({"land":false})
	grid[6*Rules.Channel.Grid.COLS+6]={"land":true}
	var dock:={"type":"dock","x":10.,"z":0.,"shoreAngle":0.,"hp":350.,"ready":true,"harborOffice":true,"fittings":{"hoist":true},"approach":{"drift":0.},"baseY":.22}
	var house:={"type":"house","x":10.,"z":moved_shore+9.,"hp":100.,"ready":true}
	var ctx:={"c":6,"r":6,"economy":{"buildings":[dock,house]}}
	moved_shore=-2.
	check(not Repair.tend(self,ctx) and dock.x==10.,"A jetty at the water stays where it is")
	moved_shore=-45.
	dock.shoreChecked=100000+int(game.get("terrainRevision",0)) # Saved before the steeper coast.
	house.z=moved_shore+9.
	check(Repair.tend(self,ctx),"A stranded jetty moves to the present shore")
	check(absf(float(dock.z)-moved_shore)<6. and dock.harborOffice and dock.fittings.hoist and not dock.has("approach"),"It keeps its office and is surveyed again")
	check(Vector2(dock.x,dock.z).distance_to(Vector2(house.x,house.z))>=11.,"It keeps clear of houses")
	var there:=Vector2(dock.x,dock.z)
	check(not Repair.tend(self,ctx) and there==Vector2(dock.x,dock.z),"It moves once")
	var river:={"type":"dock","x":0.,"z":0.,"shoreAngle":0.,"hp":350.,"ready":true,"riverBankV276":true}
	check(not Repair.tend(self,{"c":6,"r":6,"economy":{"buildings":[river]}}) and river.x==0.,"A river jetty keeps its bank")

# ------------------------------------------------------------------ mines
func equipment()->void:
	var stock:={"wood":60.,"plank":30.,"stone":30.}
	var pit:={"type":"mine","hp":300.,"ready":true,"assigned":2.,"x":0.,"z":0.}
	var city:={"id":3,"team":1,"economy":{"realms":[{"resources":{}},{"resources":stock}],"buildings":[pit]}}
	check(Gear.bonus(pit)==1. and not Gear.fit(city,pit,"props",0,[]),"Nothing before the Bronze Age")
	check(Gear.fit(city,pit,"props",1,[]) and is_equal_approx(stock.wood,34.) and is_equal_approx(stock.plank,24.),"Timbering costs its materials")
	check(is_equal_approx(Gear.bonus(pit),1.12) and not Gear.fit(city,pit,"props",1,[]),"Each part works once")
	check(not Gear.fit(city,pit,"track",1,[]) and not Gear.fit(city,pit,"drain",4,[]) and Gear.open(pit,"drain",2,["drainage_adits"]),"Age and knowledge open the parts")
	check(not Gear.fit(city,{"type":"house","hp":100.,"ready":true},"props",3,[]),"Only mines take mine equipment")
	stock.wood=5.
	check(not Gear.fit(city,pit,"hoist",3,[]) and stock.wood==5.,"No work without materials")
	var state:={"time":200.,"ages":[1,1],"research":[{"known":[]},{"known":[]}]}
	check(not Gear.consider(state,city,[city]),"A poor town keeps its timber")
	stock.merge({"wood":400.,"plank":200.,"stone":200.},true);state.time=400.
	check(Gear.consider(state,city,[city]) and pit.mineGear.size()==2,"A rich town adds one part")
	check(not Gear.consider(state,city,[city]),"One part at a time")
	var guide:={}
	for line:String in FileAccess.get_file_as_string("res://data/i18n/interface.et.po").split("\n"):
		if line.begins_with("msgid "):guide[line.trim_prefix("msgid \"").trim_suffix("\"")]=true
	for part:String in Gear.PARTS:
		check(ResourceLoader.exists("res://assets/ui/fleet/pit_%s.webp"%part),"Picture of "+part)
		for name:String in Gear.NAMES[part]:check(guide.has(name),"Estonian name of "+name)

func place_of(good:String,size:int,age:int)->Dictionary:
	return {"good":good,"kind":good,"hill":true,"at":Vector2.ZERO,"size":size,"radius":Land.reach(good,size)/4.2,"yaw":.7,"worked":true,"age":mini(age,4),"era":age,"variant":1,
		"gear":{"props":true,"hoist":true,"track":true,"drain":true}}

func meadow(p:Vector2)->float:return 1.2+.01*p.x-.006*p.y

## The land and the rock of a mineral, in three sizes.
func hills()->void:
	var counts:=[0,0,0]
	for i in 3000:counts[Minerals.tile_size("ore",Vector2i(i%60,i/60))]+=1
	check(counts.min()>500,"All three sizes are common: %s"%[counts])
	check(Minerals.size_of({"kind":"stone","capacity":2100.},Vector2i.ZERO)==0 and Minerals.size_of({"kind":"stone","capacity":9240.},Vector2i.ZERO)==1 and Minerals.size_of({"kind":"stone","capacity":25200.},Vector2i.ZERO)==2,"The stock of a deposit decides its size")
	for size in 3:check(Minerals.tile_size("tin",Vector2i(3,size))==Minerals.size_of({"kind":"tin","capacity":Minerals.STOCK[Minerals.tile_size("tin",Vector2i(3,size))]},Vector2i(3,size)),"A new deposit keeps the size of its tile")
	for good:String in Grounds.HILLS:
		var last_reach:=0.;var last_top:=0.
		for size in 3:
			var top:=0.;var wide:=0.
			for piece:Array in Land.rocks(good,size,1,false):
				if piece[0]=="crags":top=maxf(top,piece[2].origin.y+Land.CRAGS[piece[1]][1]*piece[2].basis.get_scale().y)
			for worked in [true,false]:
				var place:=place_of(good,size,2);place.worked=worked
				var start:=Time.get_ticks_msec()
				var mesh:=Hill.build(place,Vector2.ZERO,1.2,meadow,func(_p):return true)
				check(Time.get_ticks_msec()-start<1500,"The ground of %s is quick to build"%good)
				var arrays:=mesh.surface_get_arrays(0)
				var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var index:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
				var edges:={};var sound:=true;var up:=0
				for v:Vector3 in points:
					if not v.is_finite():sound=false
				for i in range(0,index.size(),3):
					# Godot draws triangles that run clockwise.
					if (points[index[i+1]]-points[index[i]]).cross(points[index[i+2]]-points[index[i]]).y>.0001:up+=1
					for k in 3:
						var a:=index[i+k];var b:=index[i+(k+1)%3]
						var key:=Vector2i(mini(a,b),maxi(a,b));edges[key]=int(edges.get(key,0))+1
				check(sound and up==0,"The ground of %s is whole and faces the sky"%good)
				var gaps:=0
				for key:Vector2i in edges:
					if edges[key]==1 and points[key.x].y+1.2>meadow(Vector2(points[key.x].x,points[key.x].z))+.02:gaps+=1
				check(gaps==0,"The ground of %s ends below the meadow (%d, %s: %d)"%[good,size,worked,gaps])
				if worked:check(Land.rise(good,size,1,true,0.,Land.foot(good,size)+.2)<.35,"The yard of %s is level at the rock face"%good)
				for piece:Array in Land.rocks(good,size,1,worked):
					wide=maxf(wide,Vector2(piece[2].origin.x,piece[2].origin.z).length())
			if good not in ["clay","oil"]:check(top>last_top*1.25 and wide>last_reach,"%s grows from size to size (%.1f m high)"%[good,top])
			last_top=top;last_reach=wide
			var pile:=Rock.deposit(good,size,2,Vector2(3,4),meadow)
			check(pile.get_child_count()>0 and triangles(pile)<160000,"A deposit of %s, size %d, %d triangles"%[good,size,triangles(pile)])
			pile.free()

func yards()->void:
	for good:String in Grounds.HILLS:
		for age in range(0,7):
			for size in 3:
				var holder:=Node3D.new();root.add_child(holder)
				Works.build(holder,place_of(good,size,age),Vector2(6,-4),22.,meadow)
				var works:=holder.get_node_or_null("MineWorks")
				check(works!=null and works.get_child_count()>=3,"Works of %s in age %d"%[good,age])
				var drawn:=triangles(works);var always:=triangles(works,true)
				check(drawn<420000 and always<60000,"Works of %s in age %d draw %d triangles, %d of them always"%[good,age,drawn,always])
				for piece:Node3D in works.get_children():
					var at:=Vector2(piece.position.x,piece.position.z)
					check(absf(piece.position.y-meadow(at))<.01,"%s of %s stands on the ground"%[piece.name,good])
				if good not in ["stone","clay","oil"]:
					check((size==0 or works.has_node("Adit")) and works.has_node("Track") and works.has_node("Shaft") and works.has_node("Props") and works.has_node("Drain"),"A mine shows its equipment")
				holder.free()
	# Water is no place for a yard.
	var sea:=Node3D.new();root.add_child(sea)
	Works.build(sea,place_of("ore",1,2),Vector2.ZERO,20.,func(_p):return -.4)
	check(sea.get_node("MineWorks").get_child_count()==0,"No works on water")
	sea.free()
