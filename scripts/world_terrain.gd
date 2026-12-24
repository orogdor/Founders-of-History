class_name WorldTerrain
extends RefCounted

const Grid=preload("res://scripts/campaign_grid.gd")
const Detail=preload("res://scripts/detail_terrain.gd")
const Geography=preload("res://scripts/world_geography.gd")
const Visual=preload("res://scripts/visual_elevation.gd")
const SUBDIVISIONS:=3
const STRIP_ROWS := 12
const COAST_PATCH_SIZE := 1024
const OCEAN_Y:=0.018
const WATER:=Color("315d70")
const SHORE:=Color("b5a578")
static var light_sand := Color("dfcea0").srgb_to_linear()
static var default_ground := Color("92a365").srgb_to_linear()

## Shape of the river mouths of the current map (river_mouth.gd), or null.
static var mouths: RefCounted
static var mouth_seed:=0

static func samples(cells: Array) -> PackedFloat32Array:
	var result:=PackedFloat32Array();result.resize(cells.size())
	for i in cells.size():
		var cell: Dictionary=cells[i]
		if not cell.land:result[i]=minf(-6,float(cell.h))
		elif cell.get("river",false) and not cell.get("bridge",false):result[i]=maxf(4,float(cell.h)-3.5)
		else:result[i]=maxf(5,float(cell.h))
	return result

static func sample_at(heights: PackedFloat32Array,c: int,r: int) -> float:
	if c<0 or c>=Grid.COLS or r<0 or r>=Grid.ROWS:return -15.0
	return heights[r*Grid.COLS+c]

static func height_at(heights: PackedFloat32Array,x: float,z: float) -> float:
	var fx: float=(x-Grid.ORIGIN_X)/50.0-0.5
	var fz: float=(z-Grid.ORIGIN_Z)/50.0-0.5
	var c:=floori(fx);var r:=floori(fz)
	var a:=sample_at(heights,c,r);var b:=sample_at(heights,c+1,r)
	var d:=sample_at(heights,c,r+1);var e:=sample_at(heights,c+1,r+1)
	# Preserve the original shoreline domain warp near mixed land/water cells.
	if minf(minf(a,b),minf(d,e))<0 and maxf(maxf(a,b),maxf(d,e))>0:
		var wx: float=(Detail.value_noise(x/31+3.1,z/31+7.7)-0.5)*15+(Detail.value_noise(x/11+11.3,z/11+2.9)-0.5)*7
		var wz: float=(Detail.value_noise(x/31+19.4,z/31+5.2)-0.5)*15+(Detail.value_noise(x/11+4.6,z/11+17.1)-0.5)*7
		fx=(x+wx-Grid.ORIGIN_X)/50.0-0.5;fz=(z+wz-Grid.ORIGIN_Z)/50.0-0.5
		c=floori(fx);r=floori(fz)
		a=sample_at(heights,c,r);b=sample_at(heights,c+1,r)
		d=sample_at(heights,c,r+1);e=sample_at(heights,c+1,r+1)
	var u:=fx-c;var v:=fz-r
	u=u*u*(3-2*u);v=v*v*(3-2*v)
	return (a*(1-u)+b*u)*(1-v)+(d*(1-u)+e*u)*v

static func elevation(heights: PackedFloat32Array,x: float,z: float) -> float:
	return maxf(0.0,(height_at(heights,x,z)-0.7)*0.04)

# Match the actual triangles of the overview mesh, including interpolation.
static func mesh_elevation(samples: Variant,x: float,z: float) -> float:
	if samples is Dictionary:
		var sampler: Dictionary=samples
		var cell_width:=Grid.COLS*SUBDIVISIONS;var cell_depth:=Grid.ROWS*SUBDIVISIONS
		var fx:=clampf((x-Grid.ORIGIN_X)*SUBDIVISIONS/50.0,0.0,float(cell_width)-0.00001)
		var fz:=clampf((z-Grid.ORIGIN_Z)*SUBDIVISIONS/50.0,0.0,float(cell_depth)-0.00001)
		var c:=floori(fx);var r:=floori(fz);var key:=r*cell_width+c
		if sampler.cells.has(key):
			var triangles: PackedFloat32Array=sampler.cells[key];var u:=fx-c;var v:=fz-r
			for i in range(0,triangles.size(),9):
				var ax:=triangles[i];var az:=triangles[i+1];var bx:=triangles[i+3];var bz:=triangles[i+4];var cx:=triangles[i+6];var cz:=triangles[i+7]
				var denominator: float=(bz-cz)*(ax-cx)+(cx-bx)*(az-cz)
				if absf(denominator)<0.000001:continue
				var a: float=((bz-cz)*(u-cx)+(cx-bx)*(v-cz))/denominator
				var b: float=((cz-az)*(u-cx)+(ax-cx)*(v-cz))/denominator;var d:=1.0-a-b
				if minf(a,minf(b,d))>=-0.00001:return a*triangles[i+2]+b*triangles[i+5]+d*triangles[i+8]
		return mesh_elevation(sampler.base,x,z)
	var width:=Grid.COLS*SUBDIVISIONS+1;var depth:=Grid.ROWS*SUBDIVISIONS+1
	if samples.size()!=width*depth:return 0.0
	var fx:=clampf((x-Grid.ORIGIN_X)*SUBDIVISIONS/50.0,0.0,float(width-1)-0.00001)
	var fz:=clampf((z-Grid.ORIGIN_Z)*SUBDIVISIONS/50.0,0.0,float(depth-1)-0.00001)
	var c:=floori(fx);var r:=floori(fz);var u:=fx-c;var v:=fz-r
	var a:=maxf(0.0,(samples[r*width+c]-0.7)*0.04)
	var b:=maxf(0.0,(samples[r*width+c+1]-0.7)*0.04)
	var d:=maxf(0.0,(samples[(r+1)*width+c]-0.7)*0.04)
	var e:=maxf(0.0,(samples[(r+1)*width+c+1]-0.7)*0.04)
	return a*(1.0-u-v)+b*u+d*v if u+v<=1.0 else b*(1.0-v)+d*(1.0-u)+e*(u+v-1.0)

static func seeded_smooth(x: float,z: float,seed: int) -> float:
	var i:=floori(x);var j:=floori(z);var u:=x-i;var v:=z-j
	u=u*u*(3.0-2.0*u);v=v*v*(3.0-2.0*v)
	return (Geography.noise(i,j,seed)*(1.0-u)+Geography.noise(i+1,j,seed)*u)*(1.0-v)+(Geography.noise(i,j+1,seed)*(1.0-u)+Geography.noise(i+1,j+1,seed)*u)*v

static func linear_terrain_colors(colors: PackedColorArray) -> PackedColorArray:
	var prepared := colors.duplicate()
	for i in prepared.size():prepared[i]=colors[i].srgb_to_linear()
	return prepared

static func sample_color(cells: Array,linear_colors: PackedColorArray,x: float,z: float,height: float,seed:=0) -> Color:
	if height<=0.7:return WATER
	var wx:=x+(seeded_smooth(x/41.0+5.3,z/41.0+9.1,seed)-0.5)*46.0+(seeded_smooth(x/13.0+71.0,z/13.0+33.0,seed)-0.5)*12.0
	var wz:=z+(seeded_smooth(x/41.0+41.7,z/41.0+3.9,seed)-0.5)*46.0+(seeded_smooth(x/13.0+19.0,z/13.0+87.0,seed)-0.5)*12.0
	var fx: float=(wx-Grid.ORIGIN_X)/50.0-0.5;var fz: float=(wz-Grid.ORIGIN_Z)/50.0-0.5
	var c:=floori(fx);var r:=floori(fz);var u:=fx-c;var v:=fz-r
	u=u*u*(3.0-2.0*u);v=v*v*(3.0-2.0*v)
	var red:=0.0;var green:=0.0;var blue:=0.0;var weight:=0.0
	for j in 2:
		for i in 2:
			var cc:=clampi(c+i,0,Grid.COLS-1);var rr:=clampi(r+j,0,Grid.ROWS-1)
			var index:=rr*Grid.COLS+cc
			if not cells[index].land:continue
			var w: float=(u if i==1 else 1-u)*(v if j==1 else 1-v)
			var linear:=linear_colors[index]
			red+=linear.r*w;green+=linear.g*w;blue+=linear.b*w;weight+=w
	var ground := default_ground
	if weight>0.000001:
		ground=Color(red/weight,green/weight,blue/weight)
	else:
		var fallback_c:=clampi(floori((x-Grid.ORIGIN_X)/50.0),0,Grid.COLS-1);var fallback_r:=clampi(floori((z-Grid.ORIGIN_Z)/50.0),0,Grid.ROWS-1)
		var fallback_index:=fallback_r*Grid.COLS+fallback_c
		if cells[fallback_index].land:ground=linear_colors[fallback_index]
	if height<3.4 and weight<0.999:ground=ground.lerp(light_sand,clampf((3.4-height)/1.6,0,1)*(1.0-weight)*0.65)
	ground*=0.92+seeded_smooth(x/17.0+20.0,z/17.0+30.0,seed)*0.14
	return ground.linear_to_srgb()

static func coast_mask(cells: Array) -> PackedByteArray:
	var mask:=PackedByteArray();mask.resize(cells.size())
	var stride:=Grid.COLS+1
	var land_counts:=PackedInt32Array();land_counts.resize(stride*(Grid.ROWS+1))
	for r in Grid.ROWS:
		var count:=0
		for c in Grid.COLS:
			count+=int(cells[r*Grid.COLS+c].land)
			land_counts[(r+1)*stride+c+1]=land_counts[r*stride+c+1]+count
	for r in Grid.ROWS:
		var top:=maxi(0,r-2)
		var bottom:=mini(Grid.ROWS,r+3)
		for c in Grid.COLS:
			var left:=maxi(0,c-2)
			var right:=mini(Grid.COLS,c+3)
			var land:=land_counts[bottom*stride+right]-land_counts[bottom*stride+left]-land_counts[top*stride+right]+land_counts[top*stride+left]
			if land>0 and land<(bottom-top)*(right-left):mask[r*Grid.COLS+c]=1
	return mask

static func coast_height(heights: PackedFloat32Array,x: float,z: float,seed: int,mask: PackedByteArray) -> float:
	var h:=shore_height(heights,x,z,seed,mask)
	return h if mouths==null else mouths.shape(x,z,h)

## Folds in low ground may not sink below the sea far from any shore: the ocean surface
## would show through as angular puddles.
static func dry(h: float,original: float) -> float:
	return maxf(h,lerpf(h,.80,smoothstep(1.1,1.9,original)))

static func shore_height(heights: PackedFloat32Array,x: float,z: float,seed: int,mask: PackedByteArray) -> float:
	var c:=clampi(floori((x-Grid.ORIGIN_X)/50.0),0,Grid.COLS-1);var r:=clampi(floori((z-Grid.ORIGIN_Z)/50.0),0,Grid.ROWS-1)
	var original:=height_at(heights,x,z)
	if not mask[r*Grid.COLS+c] and original<16.0:
		# The fast interior path shares the same broad hills as the detail
		# surface. Near 16 the two paths blend instead of making a shelf.
		var interior:=dry(original+Visual.lowland_folds(x,z,original,seed),original)
		if original<=13.0:return interior
		return lerpf(interior,Visual.base(heights,x,z,seed),smoothstep(13.0,16.0,original))
	var h:=Visual.base(heights,x,z,seed)
	if h<34.0:return dry(h,original)
	var radius:=50.0/SUBDIVISIONS*0.55
	var average:=(Visual.base(heights,x+radius,z,seed)+Visual.base(heights,x-radius,z,seed)+Visual.base(heights,x,z+radius,seed)+Visual.base(heights,x,z-radius,seed))*0.25
	return lerpf(h,average,minf(1.0,(h-34.0)/20.0)*0.55)

static func build(cells: Array,heights: PackedFloat32Array,colors: PackedColorArray,adaptive:=true,seed:=0,prepared_mask:=PackedByteArray()) -> ArrayMesh:
	var width:=Grid.COLS*SUBDIVISIONS+1;var depth:=Grid.ROWS*SUBDIVISIONS+1
	var mask:=coast_mask(cells) if prepared_mask.is_empty() else prepared_mask
	var linear_colors:=linear_terrain_colors(colors)
	var count:=width*depth
	var vertices:=PackedVector3Array()
	var vertex_colors:=PackedColorArray()
	var elevation_uv:=PackedVector2Array()
	var sampled_heights:=PackedFloat32Array()
	var normals:=PackedVector3Array();normals.resize(count)
	var step:=2.0/SUBDIVISIONS
	var strips: Array=[];strips.resize(ceili(float(depth)/STRIP_ROWS))
	var build_strip:=sample_strip.bind(strips,cells,heights,linear_colors,mask,seed,width,depth)
	compute_batches(build_strip,strips.size())
	for strip in strips:
		vertices.append_array(strip[0]);vertex_colors.append_array(strip[1]);elevation_uv.append_array(strip[2]);sampled_heights.append_array(strip[3])
	for r in depth:
		for c in width:
			var left: float=vertices[r*width+maxi(c-1,0)].y
			var right: float=vertices[r*width+mini(c+1,width-1)].y
			var up: float=vertices[maxi(r-1,0)*width+c].y
			var down: float=vertices[mini(r+1,depth-1)*width+c].y
			normals[r*width+c]=Vector3(left-right,step*2.0,up-down).normalized()
	var index_count: int=(width-1)*(depth-1)*6
	var indices:=PackedInt32Array();indices.resize(index_count)
	var at:=0
	for r in depth-1:
		for c in width-1:
			var a:=r*width+c;var b:=a+1;var d:=a+width;var e:=d+1
			for index in [a,d,b,b,d,e]:indices[at]=index;at+=1
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_COLOR]=vertex_colors;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=elevation_uv;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.set_meta("atlas_heights",sampled_heights)
	return refine_coasts(mesh,cells,heights,colors,seed,mask) if adaptive else mesh

static func compute_batches(sample: Callable, count: int) -> void:
	# Jobs write only to their own slot in a pre-sized array. The scene and
	# GPU resources are assembled on the main thread in the original order.
	var threads:=mini(OS.get_processor_count()-1,6)
	if threads<2 or count<2 or OS.has_feature("web"):
		for index in count:sample.call(index)
		return
	var task:=WorkerThreadPool.add_group_task(sample,count,threads,true,"World terrain sampling")
	WorkerThreadPool.wait_for_group_task_completion(task)

static func sample_strip(strip: int, output: Array, cells: Array, heights: PackedFloat32Array, colors: PackedColorArray, mask: PackedByteArray, seed: int, width: int, depth: int) -> void:
	var start:=strip*STRIP_ROWS
	var rows:=mini(STRIP_ROWS,depth-start)
	var count:=rows*width
	var vertices:=PackedVector3Array();vertices.resize(count)
	var tints:=PackedColorArray();tints.resize(count)
	var uv:=PackedVector2Array();uv.resize(count)
	var elevations:=PackedFloat32Array();elevations.resize(count)
	for row in rows:
		var r:=start+row
		var z: float=Grid.ORIGIN_Z+float(r)*50.0/SUBDIVISIONS
		for c in width:
			var x: float=Grid.ORIGIN_X+float(c)*50.0/SUBDIVISIONS
			var h:=coast_height(heights,x,z,seed,mask)
			var i:=row*width+c
			elevations[i]=h
			uv[i]=Vector2(h,0)
			vertices[i]=Vector3((float(c)/SUBDIVISIONS-Grid.COLS/2.0)*2.0,maxf(0.0,(h-0.7)*0.04),(float(r)/SUBDIVISIONS-Grid.ROWS/2.0)*2.0)
			tints[i]=sample_color(cells,colors,x,z,h,seed)
	output[strip]=[vertices,tints,uv,elevations]

# Sea crossings and the backs of cliffs use half steps, the exposed rims
# use quarter steps. Adjacent quads share every boundary vertex.
static func refine_coasts(mesh: ArrayMesh,cells: Array,heights: PackedFloat32Array,colors: PackedColorArray,seed:=0,mask:=PackedByteArray(),shelves:RefCounted=null) -> ArrayMesh:
	var width:=Grid.COLS*SUBDIVISIONS+1;var depth:=Grid.ROWS*SUBDIVISIONS+1
	var cols:=width-1;var rows:=depth-1;var base: PackedFloat32Array=mesh.get_meta("atlas_heights")
	var arrays: Array=mesh.surface_get_arrays(0)
	var context: Dictionary={
		"width":width, "heights":heights, "cells":cells, "linear_colors":linear_terrain_colors(colors),
		"seed":seed, "mask":mask, "base_count":width*depth, "points":[], "cache":{},
		"height_stride":cols*8+9, "shelves":shelves, "base":base,
		"normals":arrays[Mesh.ARRAY_NORMAL], "tints":arrays[Mesh.ARRAY_COLOR],
	}
	var flags:=PackedByteArray();flags.resize(cols*rows)
	for r in rows:
		for c in cols:
			var a:=r*width+c;var low:=minf(minf(base[a],base[a+1]),minf(base[a+width],base[a+width+1]))
			var high:=maxf(maxf(base[a],base[a+1]),maxf(base[a+width],base[a+width+1]))
			if low<0.72 and high>0.72:flags[r*cols+c]=2
			# A narrow mouth can lie between two coarse vertices.
			elif mouths!=null and low<2.6 and high>0.3 and mouths.touches(Grid.ORIGIN_X+(c+.5)*50.0/SUBDIVISIONS,Grid.ORIGIN_Z+(r+.5)*50.0/SUBDIVISIONS):flags[r*cols+c]=2
	if shelves!=null:
		for key:Vector2i in shelves.buckets:
			if key.x>=0 and key.x<cols and key.y>=0 and key.y<rows:
				var index:=key.y*cols+key.x
				flags[index]=maxi(flags[index],2 if shelves.rims.has(key) else 1)
	var indices:=PackedInt32Array()
	var special:Dictionary={}
	for r in rows:
		for c in cols:
			var key:=r*cols+c
			var resolution:=1<<flags[key]
			var edges:=[1<<flags[key-1] if c>0 else 1,1<<flags[key+cols] if r+1<rows else 1,
				1<<flags[key+1] if c+1<cols else 1,1<<flags[key-cols] if r>0 else 1]
			if resolution==1 and edges.max()==1:
				var a:=r*width+c
				indices.append_array(PackedInt32Array([a,a+width,a+1,a+1,a+width,a+width+1]))
				continue
			var local:=PackedInt32Array()
			var step:=8/resolution
			for j in resolution:
				for i in resolution:
					var gx:=8*c+i*step
					var gz:=8*r+j*step
					var cuts:=[maxi(1,edges[0]/resolution) if i==0 else 1,
						maxi(1,edges[1]/resolution) if j==resolution-1 else 1,
						maxi(1,edges[2]/resolution) if i==resolution-1 else 1,
						maxi(1,edges[3]/resolution) if j==0 else 1]
					var a:=coast_vertex(context,gx,gz)
					var b:=coast_vertex(context,gx+step,gz)
					var d:=coast_vertex(context,gx,gz+step)
					var e:=coast_vertex(context,gx+step,gz+step)
					if cuts.max()==1:
						local.append_array(PackedInt32Array([a,d,b,b,d,e]))
						continue
					# Stitch unlike resolutions along their shared edge.
					var corners:=[Vector2i(gx,gz),Vector2i(gx,gz+step),Vector2i(gx+step,gz+step),Vector2i(gx+step,gz)]
					var mid:=coast_vertex(context,gx+step/2,gz+step/2)
					for side in 4:
						var first:Vector2i=corners[side]
						var last:Vector2i=corners[(side+1)%4]
						var stride:Vector2i=(last-first)/int(cuts[side])
						for n in int(cuts[side]):
							var left:=first+stride*n
							var right:=left+stride
							local.append_array(PackedInt32Array([mid,coast_vertex(context,left.x,left.y),coast_vertex(context,right.x,right.y)]))
			indices.append_array(local)
			special[key]=local
	var patches: Array=[];patches.resize(ceili(float(context.points.size())/COAST_PATCH_SIZE))
	compute_batches(sample_coast_patch.bind(patches,context),patches.size())
	var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var vertex_colors: PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL];var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	if shelves!=null:
		var changed:Dictionary={}
		for key:Vector2i in shelves.buckets:
			for corner:Vector2i in [key,key+Vector2i.RIGHT,key+Vector2i.DOWN,key+Vector2i.ONE]:
				if corner.x<0 or corner.x>=width or corner.y<0 or corner.y>=depth:continue
				var idx:=corner.y*width+corner.x
				if changed.has(idx):continue
				changed[idx]=true
				var p:=Vector2(Grid.ORIGIN_X,Grid.ORIGIN_Z)+Vector2(corner)*(50./SUBDIVISIONS)
				var profile:Vector3=shelves.terrace_sample(p)
				vertices[idx].y+=shelf_delta(shelves,base,p,profile)
				uv[idx].y=profile.z
				normals[idx]=shelf_normal(shelves,base,p,normals[idx])
	var raw:=base.duplicate()
	for patch in patches:
		vertices.append_array(patch[0]);vertex_colors.append_array(patch[1]);normals.append_array(patch[2]);uv.append_array(patch[3]);raw.append_array(patch[4])
	var sampled: Dictionary={};var step:=2.0/SUBDIVISIONS
	for key in special:
		var c:=int(key)%cols;var r:=floori(float(key)/cols);var ox: float=float(c)*step-Grid.COLS;var oz: float=float(r)*step-Grid.ROWS
		var triangles:=PackedFloat32Array()
		for index in special[key]:
			var p: Vector3=vertices[index]
			triangles.append((p.x-ox)/step);triangles.append((p.z-oz)/step);triangles.append(p.y)
		sampled[key]=triangles
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_COLOR]=vertex_colors;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TANGENT]=null;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=indices
	var result:=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.set_meta("atlas_heights",raw);result.set_meta("atlas_sampler",{"base":base,"cells":sampled})
	return result

static func refined_height(context: Dictionary,gx: int,gz: int) -> float:
	var key: int=(gz+4)*context.height_stride+gx+4
	var heights: Dictionary=context.height_cache
	if heights.has(key):return heights[key]
	var x := Grid.ORIGIN_X+float(gx)*6.25/SUBDIVISIONS
	var z := Grid.ORIGIN_Z+float(gz)*6.25/SUBDIVISIONS
	var height:=coast_height(context.heights,x,z,int(context.seed),context.mask)
	heights[key]=height
	return height

static func coast_vertex(context: Dictionary,gx: int,gz: int) -> int:
	var width:=int(context.width)
	if gx%8==0 and gz%8==0:return (gz/8)*width+gx/8
	var key:=gz*((width-1)*8+1)+gx
	if context.cache.has(key):return int(context.cache[key])
	var index: int=context.base_count+context.points.size()
	context.points.append(Vector2i(gx,gz))
	context.cache[key]=index
	return index

static func sample_coast_patch(patch: int, output: Array, input: Dictionary) -> void:
	var context:=input.duplicate()
	context.height_cache={}
	var vertices:=PackedVector3Array()
	var tints:=PackedColorArray()
	var normals:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var elevations:=PackedFloat32Array()
	var start:=patch*COAST_PATCH_SIZE
	for index in range(start,mini(start+COAST_PATCH_SIZE,input.points.size())):
		var point: Vector2i=input.points[index]
		var sample:=sample_coast_vertex(context,point.x,point.y)
		vertices.append(sample.position);tints.append(sample.color);normals.append(sample.normal);uv.append(Vector2(sample.height,sample.face));elevations.append(sample.height)
	output[patch]=[vertices,tints,normals,uv,elevations]

static func sample_coast_vertex(context: Dictionary,gx: int,gz: int) -> Dictionary:
	var width:=int(context.width)
	var x: float=Grid.ORIGIN_X+float(gx)*6.25/SUBDIVISIONS;var z: float=Grid.ORIGIN_Z+float(gz)*6.25/SUBDIVISIONS
	var col:=mini(gx/8,width-2)
	var row:=mini(gz/8,Grid.ROWS*SUBDIVISIONS-1)
	var a:=row*width+col
	var ids:=[a,a+1,a+width,a+width+1]
	var lo:=minf(minf(context.base[ids[0]],context.base[ids[1]]),minf(context.base[ids[2]],context.base[ids[3]]))
	var h:float
	var normal:Vector3
	var tint:Color
	if context.shelves!=null and lo>5.0:
		# Refined inland vertices inherit the original terrain triangle, so the
		# shelf is the only change to its height and pigment.
		var u:=float(gx-col*8)/8.
		var v:=float(gz-row*8)/8.
		var weights:=Vector3(1.-u-v,u,v) if u+v<=1. else Vector3(u+v-1.,1.-v,1.-u)
		var origin:int=ids[0] if u+v<=1. else ids[3]
		h=context.base[origin]*weights.x+context.base[ids[1]]*weights.y+context.base[ids[2]]*weights.z
		normal=(context.normals[origin]*weights.x+context.normals[ids[1]]*weights.y+context.normals[ids[2]]*weights.z).normalized()
		tint=context.tints[origin]*weights.x+context.tints[ids[1]]*weights.y+context.tints[ids[2]]*weights.z
	else:
		# Adjacent normals reuse these four terrain samples on the refinement grid.
		h=refined_height(context,gx,gz)
		var l:=maxf(0.0,(refined_height(context,gx-4,gz)-0.7)*0.04)
		var r:=maxf(0.0,(refined_height(context,gx+4,gz)-0.7)*0.04)
		var t:=maxf(0.0,(refined_height(context,gx,gz-4)-0.7)*0.04)
		var b:=maxf(0.0,(refined_height(context,gx,gz+4)-0.7)*0.04)
		normal=Vector3(l-r,2.0/SUBDIVISIONS,t-b).normalized()
		tint=sample_color(context.cells,context.linear_colors,x,z,h,int(context.seed))
	var y:=maxf(0.,(h-.7)*.04)
	var profile:=Vector3.ZERO
	if context.shelves!=null:
		var at:=Vector2(x,z)
		profile=context.shelves.terrace_sample(at)
		y+=shelf_delta(context.shelves,context.base,at,profile)
		normal=shelf_normal(context.shelves,context.base,at,normal)
	var position:=Vector3(float(gx)*.25/SUBDIVISIONS-Grid.COLS,y,float(gz)*.25/SUBDIVISIONS-Grid.ROWS)
	return {"position":position,"height":h,"face":profile.z,"normal":normal,"color":tint}


static func shelf_delta(shelves:RefCounted,base:PackedFloat32Array,p:Vector2,profile:Vector3) -> float:
	var delta:float=shelves.lift(p)*.04
	if profile.x!=0. or profile.y!=0.:
		delta+=mesh_elevation(base,p.x+profile.x,p.y+profile.y)-mesh_elevation(base,p.x,p.y)
	return delta

static func shelf_normal(shelves:RefCounted,base:PackedFloat32Array,at:Vector2,normal:Vector3) -> Vector3:
	var left:=at-Vector2.RIGHT;var right:=at+Vector2.RIGHT
	var up:=at-Vector2.DOWN;var down:=at+Vector2.DOWN
	var dx:=shelf_delta(shelves,base,right,shelves.terrace_sample(right))-shelf_delta(shelves,base,left,shelves.terrace_sample(left))
	var dz:=shelf_delta(shelves,base,down,shelves.terrace_sample(down))-shelf_delta(shelves,base,up,shelves.terrace_sample(up))
	return (normal/normal.y-Vector3(dx,0,dz)/.08).normalized()

static func build_ocean(terrain: ArrayMesh) -> ArrayMesh:
	var source: Array=terrain.surface_get_arrays(0)
	var heights: PackedFloat32Array=terrain.get_meta("atlas_heights")
	var vertices: PackedVector3Array=source[Mesh.ARRAY_VERTEX]
	var old_indices: PackedInt32Array=source[Mesh.ARRAY_INDEX]
	var shore_heights:=PackedVector2Array();shore_heights.resize(vertices.size())
	var normals:=PackedVector3Array();normals.resize(vertices.size())
	var currents:=PackedVector2Array();currents.resize(vertices.size())
	for i in vertices.size():
		var fresh:Vector3=mouths.water(vertices[i].x*25.0+Grid.WORLD_CENTER_X,vertices[i].z*25.0+Grid.WORLD_CENTER_Z) if mouths!=null else Vector3.ZERO
		shore_heights[i]=Vector2(heights[i],fresh.x);currents[i]=Vector2(fresh.y,fresh.z)
		vertices[i].y=OCEAN_Y;normals[i]=Vector3.UP
	var indices:=PackedInt32Array()
	for i in range(0,old_indices.size(),3):
		var a:=old_indices[i];var b:=old_indices[i+1];var c:=old_indices[i+2]
		if minf(heights[a],minf(heights[b],heights[c]))<=0.72:
			indices.append(a);indices.append(b);indices.append(c)
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=shore_heights;arrays[Mesh.ARRAY_TEX_UV2]=currents;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
