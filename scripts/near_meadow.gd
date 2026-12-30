extends Node3D
## A close field of real grass that follows the camera across the borders of the detail
## tiles. The decorative cover keeps its identities; this layer only fills the ground
## between them and reads the same roads, plots and water.
const Terrain=preload("res://scripts/detail_terrain.gd")
const Scatter=preload("res://scripts/forest_scatter.gd")
const PAINT=preload("res://scripts/near_meadow.gdshader")
const Wild=preload("res://scripts/wild_flora.gd")
const Aside=preload("res://scripts/aside.gd")
const CELL:=7.5
const STEPS:=6
## clumps per square metre, reach in metres
const FULL:=[12.0,20.0]
const THIN:=[4.4,46.0]
const MAX_HEIGHT:=34.0
## The sward: broad tufts and flowers that carry the meadow through the usual height of
## the town view. It is planted around the point the camera looks at.
const SWARD_CELL:=15.0
const SWARD:=2.1
const SWARD_REACH:=78.0
const SWARD_HEIGHT:=82.0
## Hues of Wild.MEADOW and Wild.WOODLAND: from afar a patch shows what grows in it.
const BLOOMS:=[Color("ece7d8"),Color("e3c23c"),Color("9c84c8"),Color("cf86a4"),Color("7a92d6"),Color("c9503a")]
const BLOOMS_WOOD:=[Color("ece9e6"),Color("e4c848"),Color("7c84d0"),Color("cf7fa6"),Color("9c84c8"),Color("ece9e6")]
## Colonies of real flowers for a walker: number tried on a square metre and their reach.
const COLONIES:=.62
const COLONY_REACH:=24.0
var sward:Dictionary={}
var sward_waiting:Array[Vector2i]=[]
var sward_centre:=Vector2i(9999,9999)
static var meshes:Dictionary={}
static var paints:Dictionary={}
const TILE:=Vector2(225.,195.)
## Points on a border belong to both tiles; the tile itself ends just inside.
const EDGE:=Vector2(112.38,97.38)
var host:Node
## The tile the lattice counts from and the one in the middle of the scene now.
var base:=Vector2i.ZERO
var centre_tile:=Vector2i.ZERO
var covers:Dictionary={}
var known:Dictionary={}
var survey_time:=0
var stale:Dictionary={}
var sward_stale:Dictionary={}
var cells:Dictionary={}
var waiting:Array[Vector2i]=[]
var centre:=Vector2i(9999,9999)
var close_up:=true
## Cells that grow beside the picture, in each of the two fields.
var growing:Dictionary={}
var growing_sward:Dictionary={}
const AT_ONCE:=3

## One tuft of bent blades. Kinds: turf, tall (seed heads), herb (broad leaves).
static func mesh(name_:String)->ArrayMesh:
	if meshes.has(name_):return meshes[name_]
	var kind:=name_
	var r:=RandomNumberGenerator.new()
	r.seed=hash(kind)
	# Away from the feet a tuft has fewer, broader blades.
	var lite:=kind.ends_with("_lite")
	kind=kind.trim_suffix("_lite")
	var v:=PackedVector3Array();var n:=PackedVector3Array();var c:=PackedColorArray();var ix:=PackedInt32Array()
	if kind=="bloom":
		meshes[name_]=bloom_mesh(r)
		return meshes[name_]
	var herb:=kind=="herb"
	var broad:=kind=="sward"
	var tall:=kind=="tall"
	for b in (9 if broad else 6 if lite else 9 if herb else 13 if tall else 15):
		var a:=TAU*b*.382+r.randf()*.6
		var ray:=Vector3(cos(a),0,sin(a))
		var side:=Vector3(-ray.z,0,ray.x).rotated(Vector3.UP,r.randf_range(-.5,.5))
		var high:=r.randf_range(.30,.62) if tall else r.randf_range(.05,.12) if herb else r.randf_range(.09,.23)
		var out:=high*(r.randf_range(.15,.55) if tall else r.randf_range(.7,1.4) if herb else r.randf_range(.25,.85))
		if broad:high=r.randf_range(.16,.40);out=high*r.randf_range(.35,.95)
		var wide:=r.randf_range(.016,.026) if broad else (1.9 if lite else 1.)*(.0045 if tall else r.randf_range(.012,.020) if herb else r.randf_range(.0045,.0075))
		var root:=ray*r.randf_range(.02,.19 if broad else .10)+side*r.randf_range(-.05,.05)
		var tone:=Color("5f7a38").lerp(Color("8c9a55"),r.randf()) if not herb else Color("527034").lerp(Color("6c8242"),r.randf())
		if r.randf()<(.30 if tall else .10):tone=Color("a49c70")
		tone=tone.srgb_to_linear()
		var first:=v.size()
		var parts:=2 if lite or broad else 3
		for k in parts+1:
			var t:=float(k)/parts
			var p:=root+ray*out*t*t+Vector3.UP*high*(t-.18*t*t)/.82
			var w:=wide*(sin(PI*(.18+.80*t)) if herb else 1.-t*t*.92)
			var normal:=(Vector3.UP*out+ray*-high*.5).normalized()
			tone.a=t
			v.append(p-side*w);v.append(p+side*w)
			n.append((normal-side*.35).normalized());n.append((normal+side*.35).normalized())
			c.append(tone);c.append(tone)
			if k>0:
				var q:=first+k*2
				ix.append_array([q-2,q-1,q,q-1,q+1,q])
		if tall and b%2==0:
			# Seed head: a loose spindle about the last bend.
			var top:=root+ray*out+Vector3.UP*high
			var axis:=(ray*out*.8+Vector3.UP*high*.6).normalized()
			var seed_:=Color("8f8a68").srgb_to_linear();seed_.a=1.
			for turn in 2:
				var s:=(side if turn==0 else axis.cross(side)).normalized()*.0048
				var q:=v.size()
				for p:Vector3 in [top-axis*.02,top+axis*.035-s,top+axis*.035+s,top+axis*.105]:
					v.append(p);n.append(Vector3.UP);c.append(seed_)
				ix.append_array([q,q+2,q+1,q+1,q+2,q+3])
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_COLOR]=c;arrays[Mesh.ARRAY_INDEX]=ix
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	meshes[name_]=result
	return result

## Five blossoms on thin stalks. White in the mesh; the instance carries the hue.
static func bloom_mesh(r:RandomNumberGenerator)->ArrayMesh:
	var v:=PackedVector3Array();var n:=PackedVector3Array();var c:=PackedColorArray();var ix:=PackedInt32Array()
	var stalk:=Color("6d8a3c").srgb_to_linear()
	for b in 7:
		var foot:=Vector3(r.randf_range(-.24,.24),0,r.randf_range(-.24,.24))
		var head:=foot+Vector3(r.randf_range(-.05,.05),r.randf_range(.20,.38),r.randf_range(-.05,.05))
		var q:=v.size()
		for p:Vector3 in [foot-Vector3(.005,0,0),foot+Vector3(.005,0,0),head]:
			var tone:=stalk;tone.a=0. if p.y<=0. else .8
			v.append(p);n.append(Vector3.UP);c.append(tone)
		ix.append_array([q,q+1,q+2])
		var wide:=r.randf_range(.018,.029);var lean:=Basis(Vector3(r.randf()-.5,0,r.randf()-.5).normalized(),r.randf_range(.1,.6))
		q=v.size();v.append(head);n.append(Vector3.UP);c.append(Color(.75,.68,.42,.9))
		for k in 6:
			v.append(head+lean*Vector3(cos(TAU*k/6.)*wide,.012,sin(TAU*k/6.)*wide));n.append(Vector3.UP);c.append(Color(1,1,1,1))
		for k in 6:ix.append_array([q,q+1+(k+1)%6,q+1+k])
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_COLOR]=c;arrays[Mesh.ARRAY_INDEX]=ix
	var result:=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result

## Turf reaches down onto the upper beach in tongues. The land shader draws the same field.
static func beach_turf(world:Vector2,sea:float)->float:
	var field:=sin(world.x*.083+1.9*sin(world.y*.051))*sin(world.y*.097+1.7*sin(world.x*.043))
	return smoothstep(-.10,.26,field*.55+(.32-sea)*5.)

static func paint(reach:float,hand_over:=0.)->ShaderMaterial:
	if not paints.has(reach):
		var m:=ShaderMaterial.new()
		m.shader=PAINT
		m.set_shader_parameter("reach",reach)
		m.set_shader_parameter("hand_over",hand_over)
		paints[reach]=m
	return paints[reach]

func _init(main:Node=null)->void:
	host=main
	name="NearMeadow"

## The tile in the middle of the scene has changed. The field stays where it grows: only
## its own origin moves with the ground below it.
func recentre(tile:Vector2i)->void:
	if cells.is_empty() and sward.is_empty() and growing.is_empty() and growing_sward.is_empty():base=tile
	centre_tile=tile
	position=Vector3((base.x-tile.x)*TILE.x,0,(base.y-tile.y)*TILE.y)
	survey_time=0

## Cell of the lattice at a point of the scene. The lattice counts from the corner of the
## first tile, so its lines fall on the borders of every tile.
func cell_at(point:Vector2,size:float)->Vector2i:
	return Vector2i(((point+Vector2(centre_tile-base)*TILE+TILE*.5)/size).floor())

func tile_of(cell:Vector2i,size:float)->Vector2i:
	return base+Vector2i(((Vector2(cell)+Vector2(.5,.5))*size/TILE).floor())

## Corner of a cell in the coordinates of its own tile, and in those of this node.
func corner(cell:Vector2i,size:float)->Vector2:
	return Vector2(cell)*size-Vector2(tile_of(cell,size)-base)*TILE-TILE*.5

func spot(cell:Vector2i,size:float)->Vector3:
	var at:=Vector2(cell)*size-TILE*.5
	return Vector3(at.x,0,at.y)

## The plants of every tile in sight that has them, by tile.
func survey()->void:
	var found:Dictionary={}
	var view:Node=host.detail_root
	if is_instance_valid(view) and is_instance_valid(view.get("ground_cover")):found[centre_tile]=view.ground_cover
	var around:Node=view.get_node_or_null("NeighborTiles") if is_instance_valid(view) else null
	if around!=null:
		for tile:Node in around.get_children():
			var nature:Node=tile.get_node_or_null("Nature")
			if nature!=null and is_instance_valid(nature.get("ground_cover")):found[tile.get_meta("coords")]=nature.ground_cover
	var changed:=false
	for tile:Vector2i in found:
		var id:int=found[tile].get_instance_id()
		if int(known.get(tile,0))==id:continue
		# A denser cover of the same tile keeps the same roads, plots and water.
		if not known.has(tile):changed=true
		known[tile]=id
		found[tile].clearance_changed.connect(ground_changed.bind(tile))
	for tile:Vector2i in known.keys():
		if not found.has(tile):known.erase(tile)
	covers=found
	if changed:centre=Vector2i(9999,9999);sward_centre=centre

## Roads, houses or footways of a tile have changed at these places. The cells there grow
## again one by one, and the old grass stands until the new one is there.
func ground_changed(where:Array,tile:Vector2i)->void:
	for pair:Array in [[cells,stale,CELL],[sward,sward_stale,SWARD_CELL]]:
		var size:float=pair[2]
		for key:Vector2i in pair[0]:
			if tile_of(key,size)!=tile or pair[1].has(key):continue
			var ground:=Rect2(corner(key,size),Vector2.ONE*size).grow(1.6)
			for place:Rect2 in where:
				if ground.intersects(place):pair[1][key]=true;break

## How green a biome stands: density, share of tall grass, tint.
static func habit(biome:String)->Array:
	match biome.trim_prefix("coastal_"):
		"desert","mesa":return [.0,.0,Color.WHITE]
		"snow","snow_mountain":return [.10,.1,Color(.86,.84,.70)]
		"tundra":return [.45,.1,Color(.98,.90,.66)]
		"steppe":return [.85,.55,Color(1.18,1.02,.66)]
		"forest","taiga":return [.95,.12,Color(.94,1.0,.84)]
		"jungle":return [.8,.16,Color(.80,1.0,.72)]
		"mountain","hills":return [.72,.22,Color(1.02,.98,.82)]
		"sea":return [.0,.0,Color.WHITE]
	return [1.,.20,Color.WHITE]

func _process(_delta:float)->void:
	var camera:=get_viewport().get_camera_3d()
	if camera==null or host==null or not host.detail_mode or host.battle_view!=null or not is_instance_valid(host.detail_root):
		hide();return
	var now:=Time.get_ticks_msec()
	if now>=survey_time:
		survey_time=now+260
		survey();forget_lost(growing);forget_lost(growing_sward)
	if covers.is_empty():return
	var eye:=camera.global_position
	var view:Node=host.detail_root
	var above:=eye.y-float(view.display_height(clampf(eye.x,-112.,112.),clampf(eye.z,-97.,97.)))
	if above>SWARD_HEIGHT:
		if visible:hide()
		return
	show()
	var ahead:=-camera.global_basis.z
	var far:=minf(above/maxf(.05,-ahead.y),42.+above*.9)
	var look:=Vector2(eye.x,eye.z)+Vector2(ahead.x,ahead.z)*far
	var focus:=cell_at(look,SWARD_CELL)
	if focus!=sward_centre:
		sward_centre=focus
		plan_sward()
	var close:=above<=MAX_HEIGHT
	if close!=close_up:
		close_up=close
		for key:Vector2i in cells:
			for node:Node3D in cells[key]:node.visible=close
	var beside:bool=host.aside.live()
	if beside:send(sward_waiting,sward_stale,sward,growing_sward,SWARD_CELL,grow_sward)
	var until:=Time.get_ticks_usec()+2200
	while not beside and (not sward_waiting.is_empty() or not sward_stale.is_empty()):
		var key:=take(sward_waiting,sward_stale,sward)
		if key.x==9999:break
		renew(key,SWARD_CELL,sward,grow_sward)
		if Time.get_ticks_usec()>until:break
	if not close:return
	var at:=cell_at(Vector2(eye.x,eye.z),CELL)
	if at!=centre:
		centre=at
		plan()
	if beside:send(waiting,stale,cells,growing,CELL,grow);return
	until=Time.get_ticks_usec()+2600
	while not waiting.is_empty() or not stale.is_empty():
		var key:=take(waiting,stale,cells)
		if key.x==9999:break
		renew(key,CELL,cells,grow)
		if Time.get_ticks_usec()>until:break

## Hand the next cells to the worker. Only a few at a time, so that the order still follows
## the camera.
func send(bare:Array[Vector2i],old:Dictionary,field:Dictionary,under_way:Dictionary,size:float,plant:Callable)->void:
	while under_way.size()<AT_ONCE and (not bare.is_empty() or not old.is_empty()):
		var key:=take(bare,old,field)
		if key.x==9999:return
		var cover:Variant=covers.get(tile_of(key,size))
		if under_way.has(key) or not is_instance_valid(cover):continue
		var ticket:=Time.get_ticks_usec()
		under_way[key]=ticket
		host.aside.submit_look(func()->void:Aside.later(arrive.bind(key,ticket,field,under_way,plant.call(key,cover))),[self,cover],true)

func arrive(key:Vector2i,ticket:int,field:Dictionary,under_way:Dictionary,made:Array)->void:
	var wanted:bool=under_way.get(key,0)==ticket
	if wanted:under_way.erase(key)
	var middle:=sward_centre if is_same(field,sward) else centre
	var far:=ceili(SWARD_REACH/SWARD_CELL)+1.5 if is_same(field,sward) else ceili((float(THIN[1])+CELL)/CELL)+1.0
	if not wanted or (middle.x!=9999 and (key-middle).length()>far):
		for node:Node in made:node.free()
		return
	for node:Node in field.get(key,[]):node.queue_free()
	field[key]=made
	for node:Node3D in made:
		if is_same(field,cells):node.visible=close_up
		add_child(node)

## Work that never came back (its tile left the scene) must not hold up the rest.
var dropped_before:=0
func forget_lost(under_way:Dictionary)->void:
	if host.get("aside")!=null and host.aside.dropped!=dropped_before:
		dropped_before=host.aside.dropped
		growing.clear();growing_sward.clear();centre=Vector2i(9999,9999);sward_centre=centre
	var now:=Time.get_ticks_usec()
	for key:Vector2i in under_way.keys():
		if now-int(under_way[key])>3000000:under_way.erase(key)

func _notification(what:int)->void:
	if what==NOTIFICATION_PREDELETE:Aside.going(self)

## Bare cells come first, then those whose ground has changed.
static func take(bare:Array[Vector2i],old:Dictionary,field:Dictionary)->Vector2i:
	if not bare.is_empty():return bare.pop_front()
	for key:Vector2i in old:
		old.erase(key)
		if field.has(key):return key
		return take(bare,old,field)
	return Vector2i(9999,9999)

func renew(key:Vector2i,size:float,field:Dictionary,growing_:Callable)->void:
	var before:Array=field.get(key,[])
	var cover:Variant=covers.get(tile_of(key,size))
	if not is_instance_valid(cover):return
	var made:Array=growing_.call(key,cover)
	field[key]=made
	for node:Node in made:add_child(node)
	for node:Node in before:node.queue_free()

func plan()->void:
	var far:=ceili((float(THIN[1])+CELL)/CELL)
	for key:Vector2i in cells.keys():
		if (key-centre).length()>far+1:
			for node:Node in cells[key]:node.queue_free()
			cells.erase(key)
	waiting.clear()
	for z in range(-far,far+1):
		for x in range(-far,far+1):
			var key:=centre+Vector2i(x,z)
			if Vector2(x,z).length()>far or cells.has(key) or growing.has(key) or not covers.has(tile_of(key,CELL)):continue
			waiting.append(key)
	waiting.sort_custom(func(a:Vector2i,b:Vector2i)->bool:return (a-centre).length_squared()<(b-centre).length_squared())

func plan_sward()->void:
	var far:=ceili(SWARD_REACH/SWARD_CELL)
	for key:Vector2i in sward.keys():
		if (key-sward_centre).length()>far+1.5:
			for node:Node in sward[key]:node.queue_free()
			sward.erase(key)
	sward_waiting.clear()
	for z in range(-far,far+1):
		for x in range(-far,far+1):
			var key:=sward_centre+Vector2i(x,z)
			if Vector2(x,z).length()>far or sward.has(key) or growing_sward.has(key) or not covers.has(tile_of(key,SWARD_CELL)):continue
			sward_waiting.append(key)
	sward_waiting.sort_custom(func(a:Vector2i,b:Vector2i)->bool:return (a-sward_centre).length_squared()<(b-sward_centre).length_squared())

func grow_sward(key:Vector2i,cover:Node)->Array:
	var made:=[]
	var kind:=habit(cover.biome)
	if kind[0]<=0.:return made
	var origin:=corner(key,SWARD_CELL)
	var r:=RandomNumberGenerator.new();r.seed=hash([origin,cover.tile_origin,"sward"])
	var tufts:=PackedFloat32Array();var blooms:=PackedFloat32Array()
	var tone:Color=kind[2]
	for i in int(SWARD_CELL*SWARD_CELL*SWARD*float(kind[0])):
		if i%16==0:Aside.breathe()
		var local:=Vector2(r.randf(),r.randf())*SWARD_CELL
		var roll:=r.randf();var big:=r.randf();var turn:=r.randf()*TAU;var warm:=.80+.34*r.randf()
		var p:=(origin+local).clamp(-EDGE,EDGE)
		var world:Vector2=cover.tile_origin+p
		var drift:=.5+.5*sin(world.x*.31+1.7*sin(world.y*.19))*sin(world.y*.27+1.3*sin(world.x*.13))
		var patch:=.5+.5*sin(world.x*.093+2.1*sin(world.y*.061))*sin(world.y*.113+1.8*sin(world.x*.047))
		# Rank grass stands in islands; the ground between is grazed short.
		if roll>.10+.90*smoothstep(.24,.72,patch*.62+drift*.38):continue
		var open:float=cover.grass_left(p)
		if open<=0. or r.randf()>open:continue
		var h:=Terrain.visual_rendered_height(cover.heights,cover.visual_heights,p.x,p.y)
		if h<.72:continue
		if cover.by_sea and h<6. and r.randf()>beach_turf(world,cover.sea_share(world)):continue
		if cover.woods:
			var shade:=Scatter.canopy(world.x,world.y,cover.forest_seed)
			if r.randf()<.78*smoothstep(.36,.62,shade):continue
		var size:=(.70+.62*big)*(.74+.55*patch)
		var cs:=cos(turn)*size;var sn:=sin(turn)*size
		if big<.16*smoothstep(.45,.8,drift)*(1.4-float(kind[1])):
			# One hue holds a patch, with a few strangers in it.
			var hue:Color=(BLOOMS_WOOD if cover.woods else BLOOMS)[flower_at(world,r.randf())]
			blooms.append_array([cs,0.,sn,local.x,0.,size*1.1,0.,h-.01,-sn,0.,cs,local.y,hue.r,hue.g,hue.b,1.])
			continue
		var dry:=smoothstep(.55,.95,drift)*.14
		tufts.append_array([cs,0.,sn,local.x,0.,size*(.80+.45*patch),0.,h-.015,-sn,0.,cs,local.y,tone.r*warm*(1.+dry),tone.g*warm,tone.b*warm*(1.-dry),1.])
	for entry:Array in [["sward",tufts],["bloom",blooms]]:
		var data:PackedFloat32Array=entry[1]
		if data.is_empty():continue
		var many:=MultiMesh.new()
		many.transform_format=MultiMesh.TRANSFORM_3D;many.use_colors=true
		many.mesh=mesh(entry[0]);many.instance_count=data.size()/16;many.buffer=data
		var node:=MultiMeshInstance3D.new()
		node.multimesh=many;node.material_override=paint(150.,15.) if entry[0]=="sward" else paint(140.,21.)
		node.position=spot(key,SWARD_CELL)
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		made.append(node)
	return made

## One species holds a patch, with a few strangers in it.
static func flower_at(world:Vector2,roll:float)->int:
	return posmod(int(floor(world.x/19.+sin(world.y*.07)*1.4))*7+int(floor(world.y/17.))*3+(1 if roll<.18 else 0),6)

func grow_flowers(made:Array,key:Vector2i,cover:Node,free:PackedFloat32Array,high:PackedFloat32Array,share:float,tall:float)->void:
	var r:=RandomNumberGenerator.new();r.seed=hash([key-Vector2i(tile_of(key,CELL)-base)*Vector2i(30,26),cover.tile_origin,"flowers"])
	var origin:=corner(key,CELL);var step:=CELL/STEPS;var lists:Dictionary={}
	for i in int(CELL*CELL*COLONIES*share):
		if i%16==0:Aside.breathe()
		var at:=Vector2(r.randf(),r.randf())*CELL;var roll:=r.randf();var turn:=r.randf()*TAU;var size:=r.randf_range(.78,1.16);var other:=r.randf()
		var cell:=Vector2i((at/step).floor()).clamp(Vector2i.ZERO,Vector2i.ONE*(STEPS-1));var f:=at/step-Vector2(cell)
		var k:=cell.y*(STEPS+1)+cell.x
		# A flower needs the open sward on every side.
		if minf(minf(free[k],free[k+1]),minf(free[k+STEPS+1],free[k+STEPS+2]))<.30:continue
		var world:Vector2=cover.tile_origin+origin+at
		var drift:=.5+.5*sin(world.x*.31+1.7*sin(world.y*.19))*sin(world.y*.27+1.3*sin(world.x*.13))
		if roll>.05+.62*smoothstep(.42,.80,drift)*(1.4-tall):continue
		if cover.on_cleared_way(origin+at):continue
		var name_:String=(Wild.WOODLAND if cover.woods else Wild.MEADOW)[flower_at(world,other)]
		if not lists.has(name_):lists[name_]=PackedFloat32Array()
		var y:=lerpf(lerpf(high[k],high[k+1],f.x),lerpf(high[k+STEPS+1],high[k+STEPS+2],f.x),f.y)
		var cs:=cos(turn)*size;var sn:=sin(turn)*size;var tone:=.88+.24*r.randf()
		lists[name_].append_array([cs,0.,sn,at.x,0.,size,0.,y,-sn,0.,cs,at.y,tone,tone,tone,1.])
	for name_:String in lists:
		var many:=MultiMesh.new();many.transform_format=MultiMesh.TRANSFORM_3D;many.use_colors=true
		many.mesh=Wild.mesh_for("flower_"+name_);many.instance_count=lists[name_].size()/16;many.buffer=lists[name_]
		var node:=MultiMeshInstance3D.new();node.multimesh=many;node.material_override=Wild.paint("flower_"+name_,COLONY_REACH)
		node.position=spot(key,CELL);node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end=COLONY_REACH+CELL*.75
		made.append(node)

func grow(key:Vector2i,cover:Node)->Array:
	var made:=[]
	var kind:=habit(cover.biome)
	if kind[0]<=0.:return made
	var origin:=corner(key,CELL)
	var step:=CELL/STEPS
	var free:=PackedFloat32Array();var high:=PackedFloat32Array()
	var any:=false
	for z in STEPS+1:
		Aside.breathe()
		for x in STEPS+1:
			var p:=(origin+Vector2(x,z)*step).clamp(-EDGE,EDGE)
			var h:=Terrain.visual_rendered_height(cover.heights,cover.visual_heights,p.x,p.y)
			var open:=0.
			var left:float=cover.grass_left(p) if h>.72 else 0.
			if left>0. and h<6. and cover.by_sea:left*=beach_turf(cover.tile_origin+p,cover.sea_share(cover.tile_origin+p))
			if left>0.:
				var world:Vector2=cover.tile_origin+p
				var shade:=Scatter.canopy(world.x,world.y,cover.forest_seed) if cover.woods else 0.
				open=left*(1.-.62*smoothstep(.36,.62,shade))
				any=true
			free.append(open);high.append(h)
	if not any:return made
	if cover.biome not in ["desert","mesa","snow","snow_mountain","tundra"]:grow_flowers(made,key,cover,free,high,float(kind[0]),float(kind[1]))
	for layer in 2:
		var rule:Array=THIN if layer==0 else FULL
		var r:=RandomNumberGenerator.new()
		r.seed=hash([key-Vector2i(tile_of(key,CELL)-base)*Vector2i(30,26),cover.tile_origin,layer])
		var total:=int(CELL*CELL*float(rule[0])*float(kind[0]))
		var lists:={"turf":PackedFloat32Array(),"tall":PackedFloat32Array(),"herb":PackedFloat32Array()}
		for i in total:
			if i%24==0:Aside.breathe()
			var u:=r.randf()*STEPS;var w:=r.randf()*STEPS
			var roll:=r.randf();var turn:=r.randf()*TAU;var big:=r.randf()
			var a:=mini(int(u),STEPS-1);var b:=mini(int(w),STEPS-1)
			var fu:=u-a;var fw:=w-b
			var k:=b*(STEPS+1)+a
			var open:=lerpf(lerpf(free[k],free[k+1],fu),lerpf(free[k+STEPS+1],free[k+STEPS+2],fu),fw)
			if r.randf()>open:continue
			if minf(minf(free[k],free[k+1]),minf(free[k+STEPS+1],free[k+STEPS+2]))<=0. and cover.grass_left((origin+Vector2(u,w)*step).clamp(-EDGE,EDGE))<=0.:continue
			if cover.on_cleared_way(origin+Vector2(u,w)*step):continue
			var world:Vector2=cover.tile_origin+origin+Vector2(u,w)*step
			# Swards, not an even lawn: length and hue drift over metres.
			var drift:=.5+.5*sin(world.x*.31+1.7*sin(world.y*.19))*sin(world.y*.27+1.3*sin(world.x*.13))
			var name_:="tall" if roll<float(kind[1])*(drift*1.7-.35) else "herb" if roll>.86 else "turf"
			var size:=(.72+.55*big)*(.78+.50*drift)*(.55+.45*open)
			var y:=lerpf(lerpf(high[k],high[k+1],fu),lerpf(high[k+STEPS+1],high[k+STEPS+2],fu),fw)-.012
			var tone:Color=kind[2]
			var warm:=.86+.30*r.randf()
			var dry:=smoothstep(.62,.98,drift)*.22
			var cs:=cos(turn)*size;var sn:=sin(turn)*size
			lists[name_].append_array([cs,0.,sn,u*step,0.,size*(.85+.4*big),0.,y,-sn,0.,cs,w*step,tone.r*warm*(1.+dry),tone.g*warm,tone.b*warm*(1.-dry),1.])
		for name_:String in lists:
			var data:PackedFloat32Array=lists[name_]
			if data.is_empty():continue
			var many:=MultiMesh.new()
			many.transform_format=MultiMesh.TRANSFORM_3D
			many.use_colors=true
			many.mesh=mesh(name_+("_lite" if layer==0 else ""))
			many.instance_count=data.size()/16
			many.buffer=data
			var node:=MultiMeshInstance3D.new()
			node.multimesh=many
			node.material_override=paint(rule[1])
			node.position=spot(key,CELL)
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_end=float(rule[1])+CELL
			made.append(node)
	return made
