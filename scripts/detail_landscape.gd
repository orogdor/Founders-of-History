extends RefCounted

const Aside=preload("res://scripts/aside.gd")
const Reach=preload("res://scripts/river_reach.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const Geography=preload("res://scripts/world_geography.gd")
const Rivers=preload("res://scripts/world_rivers.gd")
const VisualRiver=preload("res://scripts/visual_river.gd")
const Visual=preload("res://scripts/visual_elevation.gd")
const Ocean=preload("res://scripts/detail_ocean.gd")
const Painted=preload("res://scripts/painted_building_materials.gd")
const HALF:=Vector2(112.5,97.5)

static func clip(a: Vector3,b: Vector3,margin:=0.0) -> Array:
	var low:=0.0;var high:=1.0
	var dx:=b.x-a.x;var dz:=b.z-a.z
	for pair in [[-dx,a.x+HALF.x+margin],[dx,HALF.x+margin-a.x],[-dz,a.z+HALF.y+margin],[dz,HALF.y+margin-a.z]]:
		var p: float=pair[0];var q: float=pair[1]
		if absf(p)<0.000000001:
			if q<0:return []
			continue
		var t:=q/p
		if p<0:low=maxf(low,t)
		else:high=minf(high,t)
		if low>high:return []
	return [a.lerp(b,low),a.lerp(b,high)]

static func river_points(cell: Dictionary,target: Dictionary,tile: Dictionary,seed: int) -> Array:
	var origin:=Grid.center(int(cell.c),int(cell.r));var finish:=Grid.center(int(target.c),int(target.r));var tile_center:=Grid.center(int(tile.c),int(tile.r))
	var dx:=finish.x-origin.x;var dz:=finish.y-origin.y
	var length:=maxf(0.001,sqrt(dx*dx+dz*dz))
	var amplitude:=minf(7,length*0.12)*(Geography.noise(cell.c*31+405,cell.r*23+11,seed)-0.5)*2
	var width:=clampf(float(cell.get("riverWidth",3)),2.15,10)
	var points: Array=[]
	for i in 11:
		var t:=float(i)/10.0;var bend:=sin(PI*t)*amplitude+sin(TAU*t)*amplitude*0.25
		points.append(Vector3((origin.x+dx*t-dz/length*bend-tile_center.x)*4.5,width*(1+0.1*t),(origin.y+dz*t+dx/length*bend-tile_center.y)*3.9))
	return points

static func build(parent: Node3D,cells: Array,c: int,r: int,heights: Array,seed: int,world_heights:=PackedFloat32Array(),graph: Dictionary={},render:=true,visual:=PackedVector4Array()) -> Array:
	var tile: Dictionary=cells[r*Grid.COLS+c]
	var tile_center:=Grid.center(c,r)
	var segments: Array=[]
	for dr in range(-2,3):
		for dc in range(-2,3):
			var sc:=c+dc;var sr:=r+dr
			if sc<0 or sr<0 or sc>=Grid.COLS or sr>=Grid.ROWS:continue
			Aside.breathe()
			for source: Dictionary in Rivers.reaches_at(cells,graph,sr*Grid.COLS+sc):
				if not source.get("river",false) or not source.get("riverTo") is Dictionary:continue
				Aside.breathe()
				var to: Dictionary=source.riverTo;var tc:=int(to.c);var tr:=int(to.r)
				if tc<0 or tr<0 or tc>=Grid.COLS or tr>=Grid.ROWS:continue
				var target: Dictionary=cells[tr*Grid.COLS+tc]
				var source_center:=Grid.center(int(source.get("c",sc)),int(source.get("r",sr)));var target_center:=Grid.center(tc,tr)
				# A broad river near the sea reaches over the next tile as well.
				var spread:=20.0+3.0*float(source.get("riverWidth",3))
				if maxf(source_center.x,target_center.x)+spread<tile_center.x-25 or minf(source_center.x,target_center.x)-spread>tile_center.x+25 or maxf(source_center.y,target_center.y)+spread<tile_center.y-25 or minf(source_center.y,target_center.y)-spread>tile_center.y+25:continue
				var points: Array=[];var opacity: Array=[];var profile:=PackedVector2Array()
				if not graph.is_empty() and not world_heights.is_empty():
					for point in Rivers.sample(cells,world_heights,source,graph,12):
						points.append(Vector3((float(point.x)-tile_center.x)*4.5,float(point.width),(float(point.z)-tile_center.y)*3.9));opacity.append(float(point.get("opacity",1.0)));profile.append(point.get("reach",Vector2.ZERO))
				else:
					points=river_points(source,target,tile,seed)
					opacity.resize(points.size());opacity.fill(1.0);profile.resize(points.size())
				if points.size()<2:continue
				Aside.breathe()
				var first: Vector3=points[0];var second: Vector3=points[1]
				var ford:Dictionary={};var arriving:Dictionary={}
				if not graph.is_empty() and not world_heights.is_empty():
					ford=Rivers.crossing_station(cells,world_heights,source,graph)
					arriving=Rivers.crossing_station(cells,world_heights,target,graph)
					if not ford.is_empty():ford.center-=tile_center
					if not arriving.is_empty():arriving.center-=tile_center
				elif Reach.open_ford(source) or source.get("bridge",false):
					ford={"center":Vector2(first.x/4.5,first.z/3.9),"tangent":Vector2((second.x-first.x)/4.5,(second.z-first.z)/3.9).normalized(),"deck":bool(source.get("bridge",false)),"extent":.85*(first.y*1.65+4.)}
				for i in range(1,points.size()):
					var start: Vector3=points[i-1];var finish: Vector3=points[i]
					var part:=clip(start,finish,maxf(start.y,finish.y)*4.5*1.4)
					if part.is_empty():continue
					var a: Vector3=part[0];var b: Vector3=part[1]
					var distance:=Vector2(finish.x-start.x,finish.z-start.z).length()
					var ta:=Vector2(a.x-start.x,a.z-start.z).length()/maxf(0.00001,distance)
					var tb:=Vector2(b.x-start.x,b.z-start.z).length()/maxf(0.00001,distance)
					segments.append([Vector2(a.x,a.z),Vector2(b.x,b.z),a.y*4.2,b.y*4.2,ford,lerpf(opacity[i-1],opacity[i],ta),lerpf(opacity[i-1],opacity[i],tb),profile[i-1].lerp(profile[i],ta),profile[i-1].lerp(profile[i],tb),arriving])
				if render and (source.get("bridge",false) or (source.get("ford",false) and not source.get("floodedFord",false))):
					var p: Vector3=points[0]
					if absf(p.x)<HALF.x and absf(p.z)<HALF.y:
						if source.get("bridge",false):
							add_bridge(parent,points,heights,visual,Vector2i(sc,sr))
						else:
							var ground_at:=func(pos:Vector2)->float:
								return Terrain.visual_rendered_height(heights,visual,pos.x,pos.y)
							var level_at:=func(pos:Vector2)->float:
								if world_heights.is_empty():return ground_at.call(pos)+.19
								var at:=tile_center+pos/Vector2(4.5,3.9)
								var base:=maxf(.86,Visual.smooth_atlas(world_heights,at.x,at.y)-(2.4+minf(2.1,first.y*.20)))
								return (lerpf(.78,base,Visual.smooth((Visual.atlas(world_heights,at.x,at.y)-.30)/3.7))-.7)*.30+.01
							# Center of the crossing is the real spline station, not an arbitrary bank prop.
							var bar:=preload("res://scripts/river_ford_art.gd").build(Vector2i(sc,sr),Vector2(p.x,p.z),ford.tangent,p.y,ground_at,level_at)
							parent.add_child(bar)
	if render and not segments.is_empty():
		Aside.breathe()
		var visual_rivers:=VisualRiver.segments(cells,world_heights,c,r,graph) if visual.size()==17*17 else []
		var outlets:=Rivers.marine_outlets(cells,world_heights,c,r,graph)
		add_water(parent,segments,heights,visual,{"segments":visual_rivers,"world_heights":world_heights,"center":tile_center,"outlets":outlets})
	return segments

static func near_water(position: Vector2,segments: Array,margin:=1.35,extra:=0.0) -> bool:
	for segment in segments:
		var a: Vector2=segment[0];var b: Vector2=segment[1]
		var radius:=maxf(float(segment[2]),float(segment[3]))*margin+extra
		if position.x<minf(a.x,b.x)-radius or position.x>maxf(a.x,b.x)+radius or position.y<minf(a.y,b.y)-radius or position.y>maxf(a.y,b.y)+radius:continue
		var line:=b-a
		var t:=clampf((position-a).dot(line)/maxf(0.0001,line.length_squared()),0,1)
		if position.distance_to(a+line*t)<lerpf(float(segment[2]),float(segment[3]),t)*margin+extra:return true
	return false

# Measure color with the same cross-section as the clipped water mesh.
# xyz of style are the rapid/silt/gravel weights; if the request is geometry
# only, keep the old fast path without material work at each clipping node.
static func water_field(p: Vector2,segments: Array,style_out: Array=[]) -> Vector3:
	var inner:=INF;var outer:=INF;var closest:=INF;var opacity:=1.0;var reach:=Vector2.ZERO;var ford:=0.;var downstream:=Vector2.RIGHT
	for segment in segments:
		var a: Vector2=segment[0];var b: Vector2=segment[1];var line:=b-a
		var t:=clampf((p-a).dot(line)/maxf(0.0001,line.length_squared()),0,1)
		var distance:=p.distance_to(a+line*t);var width:=lerpf(float(segment[2]),float(segment[3]),t)
		var signed:=distance-width
		inner=minf(inner,signed);outer=minf(outer,distance-width*1.4)
		if not style_out.is_empty() and distance < width*1.5+2.:
			var local_at:=p/Vector2(4.5,3.9)
			var cross_section:Dictionary=segment[4]
			if not cross_section.is_empty() and not cross_section.get("deck",false):
				ford=maxf(ford,Reach.crossing_strength(local_at,cross_section.center,cross_section.tangent,width/4.2))
			if segment.size()>9 and not segment[9].is_empty() and not segment[9].get("deck",false):
				ford=maxf(ford,Reach.crossing_strength(local_at,segment[9].center,segment[9].tangent,width/4.2))
		if signed<closest:
			closest=signed
			opacity=lerpf(float(segment[5]),float(segment[6]),t) if segment.size()>6 else 1.0
			if not style_out.is_empty() and segment.size()>8:reach=Vector2(segment[7]).lerp(segment[8],t)
			if style_out.size()>1:downstream=(line/Vector2(4.5,3.9)).normalized()
	if not style_out.is_empty():style_out[0]=Vector3(reach.x,reach.y,ford)
	if style_out.size()>1:style_out[1]=downstream
	return Vector3(inner,outer,opacity)

static func water_opacity(p: Vector2,segments: Array) -> float:
	return water_field(p,segments).z

static func clip_field(poly: Array,field: int,invert:=false) -> Array:
	var out: Array=[]
	for i in poly.size():
		var a: Vector4=poly[i];var b: Vector4=poly[(i+1)%poly.size()]
		var va: float=(a.z if field==0 else a.w)*(-1 if invert else 1)
		var vb: float=(b.z if field==0 else b.w)*(-1 if invert else 1)
		if va<=0:out.append(a)
		if (va<=0)!=(vb<=0):out.append(a.lerp(b,va/(va-vb)))
	return out

# Clipped triangles share most positions; author indexed geometry directly
# instead of resampling elevation, shade and tangent for each triangle corner.
static func emit_polygon(poly:Array, mesh:Array, index:Dictionary, source:Dictionary, bank:bool)->void:
	if poly.size()<3:return
	var corners:=PackedInt32Array()
	for item:Vector4 in poly:
		var key:=Vector2(item.x,item.y)
		if index.has(key):
			corners.append(index[key]);continue
		var id:int=mesh[Mesh.ARRAY_VERTEX].size();index[key]=id;corners.append(id)
		var sampled:Dictionary=source.sampled;var style:Array=source.style
		if not sampled.has(key):
			var field:=water_field(key,source.segments,style);sampled[key]=[field,style[0],style[1]]
		var sample:Array=sampled[key];var d:Vector3=sample[0];var local_style:Vector3=sample[1]
		var atlas:Vector2=source.center+key/Vector2(4.5,3.9)
		var y:float
		if bank:
			y=Terrain.visual_rendered_height(source.heights,source.visual,key.x,key.y)+.07
			var width:=maxf(.001,(d.x-d.y)/.4)
			mesh[Mesh.ARRAY_COLOR].append(Color(Reach.bank_color(local_style),d.z))
			mesh[Mesh.ARRAY_TEX_UV].append(atlas);mesh[Mesh.ARRAY_TEX_UV2].append(Vector2(d.x/width,local_style.z))
		else:
			if not source.levels.is_empty():
				var level:=lerpf(.78,VisualRiver.nearest_level(atlas,source.levels),Visual.smooth((Visual.atlas(source.world_heights,atlas.x,atlas.y)-.30)/3.7))
				y=(level-.7)*.30+.01
			else:y=Terrain.visual_rendered_height(source.heights,source.visual,key.x,key.y)+.19
			var width:=maxf(.001,(d.x-d.y)/.4)
			mesh[Mesh.ARRAY_COLOR].append(Color(clampf(1.+d.x/width,0.,1.),local_style.z,1.,d.z))
			mesh[Mesh.ARRAY_TEX_UV].append(atlas);mesh[Mesh.ARRAY_TEX_UV2].append(Vector2(local_style.x,local_style.y))
			var flow:Vector2=sample[2];var tangents:PackedFloat32Array=mesh[Mesh.ARRAY_TANGENT]
			tangents.append(flow.x);tangents.append(0.);tangents.append(flow.y);tangents.append(1.)
			mesh[Mesh.ARRAY_NORMAL].append(Vector3.UP)
		mesh[Mesh.ARRAY_VERTEX].append(Vector3(key.x,y,key.y))
	for i in range(1,corners.size()-1):
		mesh[Mesh.ARRAY_INDEX].append(corners[0]);mesh[Mesh.ARRAY_INDEX].append(corners[i]);mesh[Mesh.ARRAY_INDEX].append(corners[i+1])

static func mesh_channels(bank:bool)->Array:
	var channels:Array=[];channels.resize(Mesh.ARRAY_MAX)
	channels[Mesh.ARRAY_VERTEX]=PackedVector3Array();channels[Mesh.ARRAY_COLOR]=PackedColorArray();channels[Mesh.ARRAY_INDEX]=PackedInt32Array()
	channels[Mesh.ARRAY_TEX_UV]=PackedVector2Array();channels[Mesh.ARRAY_TEX_UV2]=PackedVector2Array()
	if not bank:
		channels[Mesh.ARRAY_TANGENT]=PackedFloat32Array();channels[Mesh.ARRAY_NORMAL]=PackedVector3Array()
	return channels

static func add_water(parent: Node3D,segments: Array,heights: Array,visual:=PackedVector4Array(),water_context: Dictionary={}) -> void:
	var water:=mesh_channels(false);var banks:=mesh_channels(true);var nodes:=PackedVector4Array()
	var wi:Dictionary={};var bi:Dictionary={}
	var source:={"center":water_context.get("center",Vector2.ZERO),"levels":water_context.get("segments",[]),"world_heights":water_context.get("world_heights",PackedFloat32Array()),"segments":segments,"visual":visual,"heights":heights,"sampled":{},"style":[Vector3.ZERO,Vector2.RIGHT]}
	const NX:=32;const NZ:=28
	# Compute field values only in the covered part of the tile. The halo
	# supplies the original, positive clipping samples outside either bank.
	var start:=HALF;var end:=-HALF
	for segment:Array in segments:
		var a:Vector2=segment[0];var b:Vector2=segment[1]
		var margin:=Vector2.ONE*maxf(segment[2],segment[3])*1.4
		start=start.min(a.min(b)-margin);end=end.max(a.max(b)+margin)
	var scale:=Vector2(NX,NZ)/(2.*HALF)
	var lo:Vector2i=(Vector2i(((start+HALF)*scale).floor())-Vector2i.ONE).clamp(Vector2i.ZERO,Vector2i(NX,NZ))
	var hi:Vector2i=(Vector2i(((end+HALF)*scale).ceil())+Vector2i.ONE).clamp(Vector2i.ZERO,Vector2i(NX,NZ))
	var stride:=hi.x-lo.x+1
	for j in range(lo.y,hi.y+1):
		Aside.breathe()
		for i in range(lo.x,hi.x+1):
			var p:=Vector2(-HALF.x+2*HALF.x*i/NX,-HALF.y+2*HALF.y*j/NZ)
			var d:=water_field(p,segments);nodes.append(Vector4(p.x,p.y,d.x,d.y))
	for j in hi.y-lo.y:
		for i in hi.x-lo.x:
			if i%4==0:Aside.breathe()
			var k:=j*stride+i
			var a:Vector4=nodes[k];var b:Vector4=nodes[k+stride];var c:Vector4=nodes[k+1];var d:Vector4=nodes[k+stride+1]
			if minf(minf(a.w,b.w),minf(c.w,d.w))>0.:continue
			for poly:Array in [[a,b,c],[c,b,d]]:
				var inner_min:=minf(poly[0].z,minf(poly[1].z,poly[2].z));var inner_max:=maxf(poly[0].z,maxf(poly[1].z,poly[2].z))
				if inner_min<=0.:emit_polygon(poly if inner_max<=0. else clip_field(poly,0),water,wi,source,false)
				# Include the submerged shelf. The water and ground are at
				# different heights: cutting both meshes at the nominal width
				# exposes a ruler-straight strip of grass in first person.
				var shelf_poly:=clip_field(poly,1)
				if shelf_poly.size()>=3:
					for n in shelf_poly.size():
						var v:Vector4=shelf_poly[n];v.z+=1.25*(v.z-v.w);shelf_poly[n]=v
					emit_polygon(clip_field(shelf_poly,0,true),banks,bi,source,true)
	# Coastal tiles only: inland rivers retain the cheap shared material.
	var outlets:Array=water_context.get("outlets",[])
	Aside.breathe()
	var shore:=Ocean.height_field(heights,visual,not outlets.is_empty())
	for bank:bool in [true,false]:
		var data:Array=banks if bank else water
		if data[Mesh.ARRAY_INDEX].is_empty():continue
		var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		var instance:=MeshInstance3D.new();instance.name="RiverBanks" if bank else "RiverWater";instance.mesh=mesh
		if bank:
			instance.material_override=riverbank_material()
		else:instance.material_override=river_material()
		instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not shore.is_empty() or not (bank or outlets.is_empty()):
			var material: ShaderMaterial=instance.material_override.duplicate()
			if not shore.is_empty():
				material.set_shader_parameter("has_marine_shore",true)
				material.set_shader_parameter("marine_heights",shore.texture)
				material.set_shader_parameter("marine_grid",float(shore.size))
			if not bank:Ocean.bind_outlets(material,outlets)
			instance.material_override=material
		parent.add_child(instance)

static var bank_material:ShaderMaterial
static func riverbank_material()->ShaderMaterial:
	if bank_material==null:
		bank_material=ShaderMaterial.new();bank_material.shader=preload("res://scripts/detail_river_bank.gdshader")
		bank_material.render_priority=-2 # always below the water, on every tile
	return bank_material

static func river_material() -> ShaderMaterial:
	var water:=ShaderMaterial.new()
	water.shader=preload("res://scripts/detail_river.gdshader")
	Painted.add_water_texture(water)
	water.set_shader_parameter("river_climate",preload("res://scripts/coastal_habitats.gd").water_cells)
	return water

static func add_bridge(parent: Node3D,points: Array,heights: Array,visual:=PackedVector4Array(),tile:=Vector2i(-1,-1)) -> void:
	var path: String="res://assets/world/crossings/bridge.glb"
	if not ResourceLoader.exists(path):return
	var first: Vector3=points[0];var next: Vector3=points[1]
	var direction:=Vector2((next.x-first.x)/4.5,(next.z-first.z)/3.9).normalized()
	if direction.length_squared()<0.00001:return
	var normal:=Vector2(-direction.y,direction.x);var half_span:=first.y*1.65+4.0
	var left:=Vector2(first.x+normal.x*half_span*3,first.z+normal.y*half_span*2.6)
	var right:=Vector2(first.x-normal.x*half_span*3,first.z-normal.y*half_span*2.6)
	var lh:=Terrain.visual_rendered_height(heights,visual,left.x,left.y);var rh:=Terrain.visual_rendered_height(heights,visual,right.x,right.y)
	var crossing: Node3D=load(path).instantiate()
	crossing.name="BridgeCrossing";crossing.set_meta("crossing_tile",tile)
	var xaxis:=Vector3(normal.x*half_span*3,(lh-rh)*0.5,normal.y*half_span*2.6)
	# X already stretches between the two banks. Preserve a plausible deck
	# width independently; scaling Z by the map exaggeration made it ~18 m.
	var zaxis:=Vector3(-xaxis.z,0,xaxis.x).normalized()*5.65
	crossing.transform=Transform3D(Basis(xaxis,Vector3(0,0.3,0),zaxis),Vector3(first.x,(lh+rh)*0.5,first.z))
	parent.add_child(crossing)

static func material(color: Color,opacity: float) -> StandardMaterial3D:
	var result:=StandardMaterial3D.new();result.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	result.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;color.a=opacity;result.albedo_color=color
	result.cull_mode=BaseMaterial3D.CULL_DISABLED;result.no_depth_test=false
	return result

static func add_geometry(parent: Node3D,vertices: PackedVector3Array,primitive: Mesh.PrimitiveType,mat: Material) -> void:
	var surface:=SurfaceTool.new();surface.begin(primitive)
	for vertex in vertices:surface.add_vertex(vertex)
	var instance:=MeshInstance3D.new();instance.mesh=surface.commit();instance.material_override=mat;parent.add_child(instance)
