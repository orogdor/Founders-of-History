class_name WorldRivers
extends RefCounted

const Grid=preload("res://scripts/campaign_grid.gd")
const Terrain=preload("res://scripts/world_terrain.gd")
const Geography=preload("res://scripts/world_geography.gd")
const Visual=preload("res://scripts/visual_elevation.gd")
const Estuary=preload("res://scripts/natural_estuary.gd")
const Reach=preload("res://scripts/river_reach.gd")
const WORLD_SCALE:=0.04

static func smooth(value: float) -> float:
	var t:=clampf(value,0,1)
	return t*t*(3-2*t)

static func noise_smooth(x: float,z: float,seed: int) -> float:
	var i:=floori(x);var j:=floori(z);var u:=smooth(x-i);var v:=smooth(z-j)
	return (Geography.noise(i,j,seed)*(1-u)+Geography.noise(i+1,j,seed)*u)*(1-v)+(Geography.noise(i,j+1,seed)*(1-u)+Geography.noise(i+1,j+1,seed)*u)*v

static func index_of(cell: Dictionary) -> int:
	return int(cell.r)*Grid.COLS+int(cell.c)

static func center(cell: Dictionary) -> Vector2:
	return Grid.center(int(cell.c),int(cell.r))

static func cell_at(cells: Array,p: Dictionary) -> Dictionary:
	var c:=int(p.c);var r:=int(p.r)
	return cells[r*Grid.COLS+c] if c>=0 and c<Grid.COLS and r>=0 and r<Grid.ROWS else {}

static func point(cell: Dictionary,anchors: Dictionary) -> Vector2:
	return anchors.get(index_of(cell),center(cell))

static func prepare(cells: Array,seed: int,planet:=false) -> Dictionary:
	var incoming: Dictionary={};var sources: Array=[];var anchors: Dictionary={};var lakes: Dictionary={}
	for cell in cells:
		if not cell.get("river",false) or not cell.get("riverTo") is Dictionary:continue
		var target:=cell_at(cells,cell.riverTo)
		if target.is_empty():continue
		sources.append(cell)
		var key:=index_of(target)
		if not incoming.has(key):incoming[key]=[]
		incoming[key].append(cell)
	for key in incoming:
		incoming[key].sort_custom(func(a,b):return float(a.get("riverFlow",0))>float(b.get("riverFlow",0)))
	for cell in sources:
		var key:=index_of(cell);var branches: Array=incoming.get(key,[])
		var up: Dictionary=branches[0] if not branches.is_empty() else {}
		var down:=cell_at(cells,cell.riverTo)
		if not cell.get("ford",false) and not cell.get("bridge",false) and not up.is_empty() and down.get("land",false) and branches.size()==1:
			var before:=center(up);var here:=center(cell);var after:=center(down)
			var diff:=after-before;var length:=maxf(diff.length(),0.0001)
			var low:=1.0-smooth(((float(up.h)+float(cell.h)+float(down.h))/3.0-18.0)/14.0)
			var bend: float=(noise_smooth(here.x/145.0+13.7,here.y/145.0+5.1,seed)-0.5)*2.0
			var shift:=7.5*low*bend
			anchors[key]=here+Vector2(clampf((before.x+after.x-2*here.x)*0.18-diff.y/length*shift,-13,13),clampf((before.y+after.y-2*here.y)*0.18+diff.x/length*shift,-13,13))
		if branches.size()<2 or not cell.land or not down.get("land",false) or cell.get("ford",false) or cell.get("bridge",false) or float(cell.h)<4:continue
		var random:=sin((float(cell.c)+seed*0.013)*127.1+(float(cell.r)-seed*0.017)*311.7)*43758.5453
		var chance:=random-floorf(random)
		if chance>=0.28:continue
		var flow:=float(cell.get("riverFlow",0))
		lakes[key]=clampf(12+sqrt(flow)*(0.48+chance*0.7),14,32)
	for pass_index in 3:
		var next:=anchors.duplicate()
		for cell in sources:
			var key:=index_of(cell)
			if not anchors.has(key):continue
			var up: Dictionary=incoming[key][0];var down:=cell_at(cells,cell.riverTo)
			if not down.get("land",false):continue
			var a:=point(up,anchors);var p: Vector2=anchors[key];var b:=point(down,anchors);var origin:=center(cell)
			next[key]=origin+Vector2(clampf((a.x+2*p.x+b.x)/4.0-origin.x,-13,13),clampf((a.y+2*p.y+b.y)/4.0-origin.y,-13,13))
		anchors=next
	if planet:
		# Vary the centreline at valley scale after smoothing. The same
		# anchors drive detail, navigation, banks and the overview mesh.
		# Keep crossings, confluences and endpoints at their fixed stations.
		for key: int in anchors:
			var cell: Dictionary=cells[key]
			var up: Dictionary=incoming[key][0]
			var down:=cell_at(cells,cell.riverTo)
			var origin:=center(cell)
			var axis:=(center(down)-center(up)).normalized()
			var low:=1.-smoothstep(14.,32.,cell.h)
			var bend:=noise_smooth(origin.x/98.+3.7,origin.y/98.+4.4,seed)-.5
			var offset:Vector2=anchors[key]-origin
			# Retain the rounded inner bank on a corner.
			var strength:=1.-smoothstep(4.,16.,offset.length())
			offset+=axis.orthogonal()*bend*(14.+25.*low)*strength
			anchors[key]=origin+offset.clamp(Vector2(-16.,-16.),Vector2(16.,16.))
	var profiles: Dictionary={}
	for cell: Dictionary in sources:
		var id:=index_of(cell)
		profiles[id]=Reach.character(cell,cell_at(cells,cell.riverTo),lakes.has(id))
	return {"seed":seed,"incoming":incoming,"sources":sources,"anchors":anchors,"lakes":lakes,"reach_profiles":profiles,"springs":lake_springs(cells,sources,incoming)}

# A broad river that begins beside a lake flows out of it. The reach from the lake
# to the first river tile exists only in the picture; the campaign tiles stay as they are.
static func lake_springs(cells: Array,sources: Array,incoming: Dictionary) -> Dictionary:
	var found: Dictionary={}
	for cell: Dictionary in sources:
		var id:=index_of(cell)
		if incoming.has(id) or float(cell.get("riverWidth",0))<5.0 or cell.get("bridge",false) or cell.get("ford",false):continue
		var down:=center(cell_at(cells,cell.riverTo))-center(cell);var best:=INF;var lake: Dictionary={}
		for step: Vector2i in Grid.DIRECTIONS:
			var other:=cell_at(cells,{"c":int(cell.c)+step.x,"r":int(cell.r)+step.y})
			if other.is_empty() or other.get("land",false):continue
			# The straightest way through the river tile.
			var turn:=down.normalized().dot(Vector2(step))
			if turn<best:best=turn;lake=other
		if lake.is_empty() or best>.35:continue
		found[id]={"c":int(lake.c),"r":int(lake.r),"h":float(lake.get("h",0)),"land":false,"river":true,"spring":true,
			"riverTo":{"c":int(cell.c),"r":int(cell.r)},"riverWidth":float(cell.riverWidth)*.94,"riverFlow":float(cell.get("riverFlow",0))}
	for id: int in found:incoming[id]=[found[id]]
	return found

# The river of a tile, and the reach that feeds it from a lake.
static func reaches_at(cells: Array,graph: Dictionary,id: int) -> Array:
	var spring:Dictionary=graph.get("springs",{}).get(id,{})
	return [cells[id]] if spring.is_empty() else [cells[id],spring]

static func mouth(cells: Array,heights: PackedFloat32Array,cell: Dictionary,target: Dictionary,seed_value:=0) -> Vector2:
	if target.get("land",false):return center(target)
	var a:=center(cell)
	var b:=center(target)
	if Visual.base(heights,b.x,b.y,seed_value)>.69:
		# The detailed coastal geology can lift a nominal sea cell above
		# the sea plane. Seek a nearby actual wet point before drawing the
		# terminal curve there. Do not straighten an entire river for it.
		var direction:=(b-a).normalized()
		var cross:=direction.orthogonal()
		var best:=INF
		var credible:=b
		for i in [8.,15.,23.,31.,41.]:
			for side in [0.,8.,-8.,16.,-16.]:
				var p:=b+direction*float(i)+cross*float(side)
				var rank:=b.distance_squared_to(p)+absf(side)*6.
				if rank>=best or Visual.base(heights,p.x,p.y,seed_value)>.49:continue
				best=rank
				credible=p
		b=credible
	var length:=maxf(.001,a.distance_to(b))
	var lo:=0.
	var hi:=1.
	for i in 12:
		var t:float=(lo+hi)*.5
		var p:=a.lerp(b,t)
		if Visual.base(heights,p.x,p.y,seed_value)>.70:lo=t
		else:hi=t
	return a.lerp(b,minf(1.,(lo+hi)*.5+11.5/length))

static func marine_tip(cells:Array,heights:PackedFloat32Array,source:Dictionary,target:Dictionary,graph:Dictionary)->Vector2:
	if not graph.has("terminal_tips"):graph.terminal_tips={}
	var tips:Dictionary=graph.terminal_tips
	var id:=index_of(source)
	if not tips.has(id):tips[id]=mouth(cells,heights,source,target,int(graph.get("seed",0)))
	return tips[id]

# Fluvial geometry and sediment advection share a world-space outlet
# reference. The same candidate set is used on either side of a tile edge.
static func marine_outlets(cells: Array, heights: PackedFloat32Array, c: int, r: int, graph: Dictionary,limit:=4,margin:=0.0) -> Array:
	if heights.is_empty() or graph.is_empty():return []
	if not graph.has("outlet_cache"):graph.outlet_cache={}
	var cache:Dictionary=graph.outlet_cache
	var found:Array=[];var candidates:Array=[]
	var tile:=Grid.center(c,r)
	var seed_value:=int(graph.get("seed",0))
	for sr in range(maxi(0,r-3),mini(Grid.ROWS,r+4)):
		for sc in range(maxi(0,c-3),mini(Grid.COLS,c+4)):
			var id:int=sr*Grid.COLS+sc
			var outlet:Dictionary=cache.get(id,{})
			if outlet.is_empty():
				var source:Dictionary=cells[id]
				if not source.get("river",false) or not source.get("riverTo") is Dictionary:continue
				var target:=cell_at(cells,source.riverTo)
				if target.is_empty() or target.get("land",false):continue
				var path:=sample(cells,heights,source,graph,24)
				if path.size()<2:continue
				var head:=Vector2(path[0].x,path[0].z)
				if Visual.base(heights,head.x,head.y,seed_value)<1.17:
					# Drowned valleys may start one segment earlier than the
					# map's first sea cell. Anchor the plume at the crossing.
					var before:Array=graph.incoming.get(id,[])
					if not before.is_empty():
						var upstream:=sample(cells,heights,before[0],graph,18).duplicate()
						if upstream.size()>1:
							upstream.pop_back();upstream.append_array(path);path=upstream
				var sea_hint:=center(target)
				outlet=Estuary.describe(path,source,{"x":sea_hint.x,"z":sea_hint.y},func(p:Vector2):return Visual.base(heights,p.x,p.y,seed_value),func(p:Vector2):return Visual.smooth_atlas(heights,p.x,p.y),seed_value)
				if outlet.is_empty():continue
				outlet.id=id
				cache[id]=outlet
			candidates.append(outlet)
	for id: int in graph.get("springs",{}):
		var at:=center(cells[id])
		if maxf(absf(at.x-tile.x),absf(at.y-tile.y))>200.0:continue
		var key:=-1-id
		if not cache.has(key):
			var spring:Dictionary=graph.springs[id]
			var path:=sample(cells,heights,spring,graph,24).duplicate();path.reverse()
			var lake:=center(spring)
			var made:=Estuary.describe(path,spring,{"x":lake.x,"z":lake.y},func(p:Vector2):return Visual.base(heights,p.x,p.y,seed_value),func(p:Vector2):return Visual.smooth_atlas(heights,p.x,p.y),seed_value) if path.size()>1 else {}
			if not made.is_empty():made.id=key;made.delta=false;made.speed=float(made.speed)*.5
			cache[key]=made
		if not cache[key].is_empty():candidates.append(cache[key])
	for outlet: Dictionary in candidates:
		var a:Vector2=Vector2(outlet.origin)-Vector2(outlet.axis)*28.
		var b:Vector2=Vector2(outlet.origin)+Vector2(outlet.axis)*float(outlet.length)
		var pad:=Vector2.ONE*(float(outlet.width)*3.2+10.+margin)
		var lo:=a.min(b)-pad
		var hi:=a.max(b)+pad
		if lo.x>tile.x+25. or hi.x<tile.x-25. or lo.y>tile.y+25. or hi.y<tile.y-25.:continue
		found.append(outlet)
	return found.slice(0,limit) if limit>0 else found

static func tangent(cells: Array,heights: PackedFloat32Array,cell: Dictionary,graph: Dictionary,previous: Dictionary={}) -> Vector2:
	var branches: Array=graph.incoming.get(index_of(cell),[])
	var up: Dictionary=previous if not previous.is_empty() else branches[0] if not branches.is_empty() else {}
	var down:=cell_at(cells,cell.riverTo) if cell.get("riverTo") is Dictionary else {}
	var here:=point(cell,graph.anchors)
	var prior:=point(up,graph.anchors) if not up.is_empty() else here
	var next:=point(down,graph.anchors) if not down.is_empty() and down.get("land",false) else marine_tip(cells,heights,cell,down,graph) if not down.is_empty() else here
	var diff:=next-prior if not up.is_empty() and not down.is_empty() else next-here if not down.is_empty() else here-prior if not up.is_empty() else Vector2.RIGHT
	return diff.normalized() if diff.length_squared()>0.000001 else Vector2.RIGHT

# Both adjoining reaches use the same normalized local derivative and station.
# Coordinates default to atlas space; detail callers subtract their tile origin.
# Flood eligibility is state and is deliberately never stored in sample_cache.
static func crossing_station(cells:Array, heights:PackedFloat32Array, cell:Dictionary, graph:Dictionary, include_submerged:=false) -> Dictionary:
	if cell.is_empty() or not (cell.get("bridge",false) or (cell.get("ford",false) and (include_submerged or not cell.get("floodedFord",false)))):return {}
	if not cell.get("riverTo") is Dictionary:return {}
	var site_points:=sample(cells,heights,cell,graph)
	if site_points.size()<2:return {}
	var at:=Vector2(site_points[0].x,site_points[0].z)
	var axis:=(Vector2(site_points[1].x,site_points[1].z)-at).normalized()
	return {"center":at,"tangent":axis,"deck":bool(cell.get("bridge",false)),"extent":.85*(float(site_points[0].width)*1.65+4.)}

static func hermite(a: Vector2,b: Vector2,m0: Vector2,m1: Vector2,t: float) -> Vector2:
	var t2:=t*t;var t3:=t2*t
	return (2*t3-3*t2+1)*a+(t3-2*t2+t)*m0+(-2*t3+3*t2)*b+(t3-t2)*m1

static func sample(cells: Array,heights: PackedFloat32Array,cell: Dictionary,graph: Dictionary,count:=12) -> Array:
	if not cell.get("riverTo") is Dictionary:return []
	if not graph.has("sample_cache"):graph.sample_cache={}
	var cache_key:=("spring" if cell.get("spring",false) else "")+str(index_of(cell))+":"+str(count)
	if graph.sample_cache.has(cache_key):return graph.sample_cache[cache_key]
	var target:=cell_at(cells,cell.riverTo)
	if target.is_empty():return []
	var a:=point(cell,graph.anchors)
	var b:=point(target,graph.anchors) if target.land else marine_tip(cells,heights,cell,target,graph)
	var length:=maxf(a.distance_to(b),0.0001)
	var m0:=tangent(cells,heights,cell,graph)*length;var m1:=tangent(cells,heights,target,graph,cell)*length
	var width0:=maxf(1.5,float(cell.get("riverWidth",3)))
	var width1:=maxf(width0,float(target.get("riverWidth",width0*1.18)))
	var lake0:=float(graph.lakes.get(index_of(cell),0));var lake1:=float(graph.lakes.get(index_of(target),0)) if target.land else 0.0
	# A side stream keeps its own width; only the main stem opens into a lake or a
	# broad river, otherwise the end of the stream lies across it as a square slab.
	if side_stream(cell,graph):
		lake1=0.0;width1=minf(width1,maxf(width0*1.15,width0+.6))
	# Fade the shorter coastal spread in over the neighbouring reach so the
	# same junction never has two widths. Preserve all other inland rivers.
	var after_target:=cell_at(cells,target.riverTo) if target.get("riverTo") is Dictionary else {}
	var enters_mouth: bool=bool(target.land) and not after_target.is_empty() and not after_target.get("land",false)
	# A brook gathers its water: it starts narrow and reaches its width downstream.
	var rises:bool=not graph.incoming.has(index_of(cell)) and not cell.get("spring",false) and not cell.get("ford",false) and not cell.get("bridge",false)
	var result: Array=[]
	var bend_axis:=(b-a).normalized().orthogonal()
	var bank_choice:=1. if posmod(hash([int(graph.get("seed",0)),index_of(cell)]),2)==0 else -1.
	var terminal_bend:=0. if target.land or cell.get("bridge",false) or cell.get("ford",false) else bank_choice*minf(4.6,minf(width0*.52,length*.16))
	var profiles: Dictionary=graph.get("reach_profiles",{})
	var reach_a:Vector2=profiles.get(index_of(cell),Vector2.ZERO)
	var reach_b:Vector2=profiles.get(index_of(target),Vector2.ZERO)
	for i in range(count+1):
		var t:=float(i)/count;var p:=hermite(a,b,m0,m1,t)
		var pulse:=4.*t*(1.-t)
		p+=bend_axis*(pulse*pulse*terminal_bend)
		var width:=lerpf(width0,width1,smooth(t))
		if lake0>0:width=maxf(width,width0+(lake0-width0)*(1.0-smooth(t/0.53)))
		if lake1>0:width=maxf(width,width1+(lake1-width1)*(1.0-smooth((1.0-t)/0.53)))
		if rises:width*=lerpf(.34,1.0,smooth(t/.75))
		var coastal:=1.0-smooth((Visual.smooth_atlas(heights,p.x,p.y)-0.30)/6.0)
		var transition:=1.0 if not target.land else smooth(t) if enters_mouth else 0.0
		width*=1.0+lerpf(1.5,0.65,transition)*coastal
		# Use distance in atlas metres, not percentage of a tile. The
		# remaining cove is drawn by the sea plane, not a capped river strip.
		var fade_length:=minf(length*.64,clampf(width0*1.12+9.0,12.0,28.0))
		var opacity:=1.0 if target.land else smooth(p.distance_to(b)/maxf(0.001,fade_length))
		result.append({"x":p.x,"z":p.y,"width":width,"opacity":opacity,"reach":reach_a.lerp(reach_b,smooth(t))})
	graph.sample_cache[cache_key]=result
	return result

static func side_stream(cell: Dictionary,graph: Dictionary) -> bool:
	if not cell.get("riverTo") is Dictionary:return false
	var into:Array=graph.incoming.get(int(cell.riverTo.r)*Grid.COLS+int(cell.riverTo.c),[])
	return into.size()>1 and (int(into[0].c)!=int(cell.c) or int(into[0].r)!=int(cell.r))

static func sea_share(heights: PackedFloat32Array,p: Dictionary) -> float:
	if Terrain.mouths!=null:
		var left:float=Terrain.mouths.strip(p.x,p.z)
		# The strip ends only where the sea surface really lies below it.
		if left<1.0:return lerpf(1.0,left,Terrain.mouths.open_water(p.x,p.z,Visual.base(heights,p.x,p.z,Terrain.mouth_seed)))
	return float(p.opacity)*smooth((Terrain.height_at(heights,p.x,p.z)-.1)/.8)

static func joint(shared: Vector2,own: Vector2) -> Vector2:
	shared=shared.normalized()
	return shared if shared.dot(own)>.35 else own

static func bank_vertex(p: Dictionary,side: Vector2,factor: float,terrain_samples: Variant,heights: PackedFloat32Array) -> Vector3:
	var x:=float(p.x)+side.x*float(p.width)*factor;var z:=float(p.z)+side.y*float(p.width)*factor
	var y:=Terrain.mesh_elevation(terrain_samples,x,z) if not terrain_samples.is_empty() else Terrain.elevation(heights,x,z)
	return Vector3((x-Grid.WORLD_CENTER_X)*WORLD_SCALE,y+0.075,(z-Grid.WORLD_CENTER_Z)*WORLD_SCALE)

static func bank_strip(surface: SurfaceTool,points: Array,colors: Array,ford_weights:Vector2,band:Vector2) -> void:
	for j in [0,1,2,2,1,3]:
		surface.set_normal(Vector3.UP);surface.set_color(colors[j]);surface.set_uv(Vector2(ford_weights.x if j<2 else ford_weights.y,band.x if j%2==0 else band.y));surface.add_vertex(points[j])

static func add_surface(mesh: ArrayMesh,cells: Array,heights: PackedFloat32Array,seed: int,graph: Dictionary={}) -> void:
	if graph.is_empty():graph=prepare(cells,seed)
	var terrain_samples: Variant=mesh.get_meta("atlas_sampler",mesh.get_meta("atlas_heights",PackedFloat32Array()))
	var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var banks:=SurfaceTool.new();banks.begin(Mesh.PRIMITIVE_TRIANGLES)
	var total:=0
	for cell in graph.sources+graph.get("springs",{}).values():
		var points:=sample(cells,heights,cell,graph,12)
		var headwater:bool=graph.incoming.get(index_of(cell),[]).is_empty()
		var target:=cell_at(cells,cell.riverTo)
		# A side stream fades into the water it joins instead of lying over it.
		var joins:=0.0;var junction:=Vector2.ZERO
		if side_stream(cell,graph) and target.get("land",false):
			var below:=sample(cells,heights,target,graph,12)
			if below.size()>1:joins=float(below[0].width);junction=Vector2(below[0].x,below[0].z)
		var start_ford:=crossing_station(cells,heights,cell,graph,true)
		var end_ford:=crossing_station(cells,heights,target,graph,true)
		for i in range(points.size()-1):
			var a: Dictionary=points[i];var b: Dictionary=points[i+1]
			var direction:=Vector2(float(b.x)-float(a.x),float(b.z)-float(a.z)).normalized()
			if direction.length_squared()<0.000001:continue
			# Adjacent strips share their corner positions even on sharp bends.
			var before: Dictionary=points[maxi(0,i-1)];var after: Dictionary=points[mini(points.size()-1,i+2)]
			var tangent_a:=Vector2(float(b.x)-float(before.x),float(b.z)-float(before.z)).normalized()
			var tangent_b:=Vector2(float(after.x)-float(a.x),float(after.z)-float(a.z)).normalized()
			if tangent_a.length_squared()<0.000001:tangent_a=direction
			if tangent_b.length_squared()<0.000001:tangent_b=direction
			# Two reaches meet with the one tangent of their spline, so no wedge of
			# bare ground opens on the outside of a bend.
			if i==0:tangent_a=joint(tangent(cells,heights,cell,graph),tangent_a)
			if i==points.size()-2 and target.get("land",false):tangent_b=joint(tangent(cells,heights,target,graph),tangent_b)
			var side_a:=Vector2(-tangent_a.y,tangent_a.x);var side_b:=Vector2(-tangent_b.y,tangent_b.x)
			var pa2:=Vector2(a.x,a.z);var pb2:=Vector2(b.x,b.z)
			var ca:Vector3=Vector3(a.reach.x,a.reach.y,0.);var cb:Vector3=Vector3(b.reach.x,b.reach.y,0.)
			if not start_ford.is_empty() and not start_ford.deck:
				ca.z=Reach.crossing_strength(pa2,start_ford.center,start_ford.tangent,a.width);cb.z=Reach.crossing_strength(pb2,start_ford.center,start_ford.tangent,b.width)
			if not end_ford.is_empty() and not end_ford.deck:
				ca.z=maxf(ca.z,Reach.crossing_strength(pa2,end_ford.center,end_ford.tangent,a.width));cb.z=maxf(cb.z,Reach.crossing_strength(pb2,end_ford.center,end_ford.tangent,b.width))
			var bank_a:=Reach.bank_color(Vector3(ca.x,ca.y,0.));var bank_b:=Reach.bank_color(Vector3(cb.x,cb.y,0.))
			var fade_a:=smooth((Terrain.height_at(heights,a.x,a.z)-0.3)/2.2)
			var fade_b:=smooth((Terrain.height_at(heights,b.x,b.z)-0.3)/2.2)
			if Terrain.mouths!=null:
				fade_a*=Terrain.mouths.strip(a.x,a.z,-48.0,-14.0);fade_b*=Terrain.mouths.strip(b.x,b.z,-48.0,-14.0)
			for side in [-1.0,1.0]:
				var sa2: Vector2=side_a*float(side);var sb2: Vector2=side_b*float(side)
				var inner_a:=bank_vertex(a,sa2,1.0,terrain_samples,heights);var inner_b:=bank_vertex(b,sb2,1.0,terrain_samples,heights)
				var wet_a:=bank_vertex(a,sa2,1.4,terrain_samples,heights);var wet_b:=bank_vertex(b,sb2,1.4,terrain_samples,heights)
				var outer_a:=bank_vertex(a,sa2,2.18,terrain_samples,heights);var outer_b:=bank_vertex(b,sb2,2.18,terrain_samples,heights)
				bank_strip(banks,[inner_a,wet_a,inner_b,wet_b],[Color(bank_a.darkened(.13),.79*fade_a),Color(bank_a,.28*fade_a),Color(bank_b.darkened(.13),.79*fade_b),Color(bank_b,.28*fade_b)],Vector2(ca.z,cb.z),Vector2(0.,.34))
				bank_strip(banks,[wet_a,outer_a,wet_b,outer_b],[Color(bank_a,.28*fade_a),Color(bank_a,0.),Color(bank_b,.28*fade_b),Color(bank_b,0.)],Vector2(ca.z,cb.z),Vector2(.34,1.))
			var pa:=Vector3((float(a.x)-Grid.WORLD_CENTER_X)*WORLD_SCALE,0,(float(a.z)-Grid.WORLD_CENTER_Z)*WORLD_SCALE)
			var pb:=Vector3((float(b.x)-Grid.WORLD_CENTER_X)*WORLD_SCALE,0,(float(b.z)-Grid.WORLD_CENTER_Z)*WORLD_SCALE)
			var sa:=Vector3(side_a.x,0,side_a.y)*float(a.width)*WORLD_SCALE
			var sb:=Vector3(side_b.x,0,side_b.y)*float(b.width)*WORLD_SCALE
			var left_a:=pa-sa;var right_a:=pa+sa;var left_b:=pb-sb;var right_b:=pb+sb
			if not terrain_samples.is_empty():
				left_a.y=Terrain.mesh_elevation(terrain_samples,float(a.x)-side_a.x*float(a.width),float(a.z)-side_a.y*float(a.width))+0.09
				right_a.y=Terrain.mesh_elevation(terrain_samples,float(a.x)+side_a.x*float(a.width),float(a.z)+side_a.y*float(a.width))+0.09
				left_b.y=Terrain.mesh_elevation(terrain_samples,float(b.x)-side_b.x*float(b.width),float(b.z)-side_b.y*float(b.width))+0.09
				right_b.y=Terrain.mesh_elevation(terrain_samples,float(b.x)+side_b.x*float(b.width),float(b.z)+side_b.y*float(b.width))+0.09
			else:
				left_a.y=Terrain.elevation(heights,a.x,a.z)+0.09;right_a.y=left_a.y
				left_b.y=Terrain.elevation(heights,b.x,b.z)+0.09;right_b.y=left_b.y
			var vertices: Array=[left_a,right_a,left_b,left_b,right_a,right_b]
			var uvs: Array=[Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(0,1),Vector2(1,0),Vector2(1,1)]
			# Over open water the lake or the sea shows its own surface.
			var spring_a:=smooth(float(i)/3.0) if headwater else 1.0;var spring_b:=smooth(float(i+1)/3.0) if headwater else 1.0
			if joins>0.0:
				spring_a*=smoothstep(joins*.30,joins*.95,pa2.distance_to(junction));spring_b*=smoothstep(joins*.30,joins*.95,pb2.distance_to(junction))
			var a_ink:=Color(ca.x,ca.y,ca.z,sea_share(heights,a)*spring_a);var b_ink:=Color(cb.x,cb.y,cb.z,sea_share(heights,b)*spring_b)
			var ink: Array=[a_ink,a_ink,b_ink,b_ink,a_ink,b_ink]
			for j in vertices.size():
				var flow:Vector2=tangent_a if j in [0,1,4] else tangent_b
				surface.set_tangent(Plane(Vector3(flow.x,0.,flow.y),1.));surface.set_color(ink[j]);surface.set_normal(Vector3.UP);surface.set_uv(uvs[j]);surface.set_uv2(Vector2(vertices[j].x,vertices[j].z)/WORLD_SCALE+Vector2(Grid.WORLD_CENTER_X,Grid.WORLD_CENTER_Z));surface.add_vertex(vertices[j]);total+=1
	if total>0:surface.commit(mesh);banks.commit(mesh)

# Floods change the whole watershed at once; no allocation or rebuild of the
# large overview mesh. The potential gravel station is carried by its vertices.
static func set_flood_appearance(terrain:MeshInstance3D, high:bool) -> void:
	if not is_instance_valid(terrain) or terrain.mesh==null:return
	for i in range(1,mini(terrain.mesh.get_surface_count(),3)):
		var material:=terrain.get_surface_override_material(i) as ShaderMaterial
		if material!=null:material.set_shader_parameter("high_water",high)
