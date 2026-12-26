class_name DetailTerrain
extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const Grid = preload("res://scripts/campaign_grid.gd")
const MESH_DIVISIONS:=32

static func hash_value(x: int, z: int) -> float:
	var n := sin(x*127.1+z*311.7)*43758.5453
	return n-floor(n)

static func value_noise(x: float, z: float) -> float:
	var xi := floori(x); var zi := floori(z)
	var fx := x-xi; var fz := z-zi
	var u := fx*fx*(3-2*fx); var v := fz*fz*(3-2*fz)
	var a := hash_value(xi,zi); var b := hash_value(xi+1,zi)
	var c := hash_value(xi,zi+1); var d := hash_value(xi+1,zi+1)
	return (a*(1-u)+b*u)*(1-v)+(c*(1-u)+d*u)*v

static func shore_warp(x: float, z: float) -> Vector2:
	var wx := (value_noise(x/31+3.1,z/31+7.7)-0.5)*15+(value_noise(x/11+11.3,z/11+2.9)-0.5)*7
	var wz := (value_noise(x/31+19.4,z/31+5.2)-0.5)*15+(value_noise(x/11+4.6,z/11+17.1)-0.5)*7
	return Vector2(wx,wz)

static func sample(cells: Array, c: int, r: int) -> float:
	if c < 0 or c >= Grid.COLS or r < 0 or r >= Grid.ROWS: return -15.0
	var cell: Dictionary = cells[r*Grid.COLS+c]
	if not cell.land: return minf(-6,cell.h)
	if cell.get("river",false) and not cell.get("bridge",false): return maxf(4,cell.h-3.5)
	return maxf(5,cell.h)

static func atlas_height(cells: Array, x: float, z: float, natural_shore := true) -> float:
	Aside.breathe()
	if not is_finite(x) or not is_finite(z): return -15.0
	if natural_shore:
		# Compute as scalars: Vector2 may use single precision in non-double Godot builds.
		var wx := (value_noise(x/31+3.1,z/31+7.7)-0.5)*15+(value_noise(x/11+11.3,z/11+2.9)-0.5)*7
		var wz := (value_noise(x/31+19.4,z/31+5.2)-0.5)*15+(value_noise(x/11+4.6,z/11+17.1)-0.5)*7
		x += wx; z += wz
	var fx := (x-Grid.ORIGIN_X)/50.0-0.5
	var fz := (z-Grid.ORIGIN_Z)/50.0-0.5
	var c := floori(fx); var r := floori(fz)
	var u := fx-c; var v := fz-r
	u = u*u*(3-2*u); v = v*v*(3-2*v)
	return (sample(cells,c,r)*(1-u)+sample(cells,c+1,r)*u)*(1-v)+(sample(cells,c,r+1)*(1-u)+sample(cells,c+1,r+1)*u)*v

static func tile_has_coast(cells: Array, c: int, r: int) -> bool:
	Aside.breathe()
	var center: Dictionary = cells[r*Grid.COLS+c]
	if center.get("webGeneratedV331",false):
		var imported: Array = center.get("detail",{}).get("heights",[])
		if imported.size() == 81:return imported.min()<0 and imported.max()>0
	# Shore warp moves a sample by at most 11 atlas units on a 50-unit tile.
	# Its four interpolation points therefore stay within the surrounding 3x3.
	for row in range(r-1,r+2):
		for col in range(c-1,c+2):
			if col<0 or row<0 or col>=Grid.COLS or row>=Grid.ROWS or not cells[row*Grid.COLS+col].land:
				var sampled := tile_heights(cells,c,r)
				return sampled.min()<0 and sampled.max()>0
	return false

static func tile_heights(cells: Array, c: int, r: int) -> Array:
	Aside.breathe()
	var index:=r*Grid.COLS+c
	if index>=0 and index<cells.size():
		var cell:Dictionary=cells[index]
		if cell.get("webGeneratedV331",false) and cell.get("detail",{}).get("heights",[]).size()==81:return cell.detail.heights
	var result: Array = []
	var x: float = Grid.ORIGIN_X+(c+0.5)*Grid.TILE
	var z: float = Grid.ORIGIN_Z+(r+0.5)*Grid.TILE
	for j in 9:
		for i in 9:
			var sampled := atlas_height(cells,x+(i/8.0-0.5)*50,z+(j/8.0-0.5)*50)
			result.append(floor((sampled-0.7)*30+0.5)/100.0)
	return result

static func detail_height(heights: Array, x: float, z: float) -> float:
	if heights.size() != 81: return 0.3
	var fx := clampf((x/225.0+0.5)*8,0,8)
	var fz := clampf((z/195.0+0.5)*8,0,8)
	var i := mini(7,floori(fx)); var j := mini(7,floori(fz))
	var u := fx-i; var v := fz-j
	return (heights[j*9+i]*(1-u)+heights[j*9+i+1]*u)*(1-v)+(heights[(j+1)*9+i]*(1-u)+heights[(j+1)*9+i+1]*u)*v

# The base navigation mask samples the same piecewise terrain as gameplay.
# Column interpolation is shared across rows when a city runtime is created.
static func dry_ground(heights: Array,visual: PackedVector4Array,x: float,z: float) -> bool:
	if visual.size()==17*17:return visual_sample(visual,x,z).z>0.05
	return detail_height(heights,x,z)>0.2

static func walkable_mask(heights: Array, visual: PackedVector4Array, x: int, z: int, width: int, depth: int, river: RefCounted) -> PackedByteArray:
	Aside.breathe()
	var result := PackedByteArray()
	result.resize(width * depth)
	var has_river: bool = river != null and not river.buckets.is_empty()
	if visual.size() != 17 * 17:
		for j in depth:
			for i in width:
				if dry_ground(heights,visual,x+i,z+j) and (not has_river or river.passable(x+i,z+j)):
					result[j*width+i]=1
		return result
	# All interpolated points are dry when the visible surface clears the waterline.
	# Leave a margin for float interpolation at the waterline.
	if not has_river:
		var dry := true
		for point in visual:
			if point.z <= 0.051:
				dry = false
				break
		if dry:
			result.fill(1)
			return result
	var visual_x := PackedInt32Array()
	var visual_fraction := PackedFloat64Array()
	for i in width:
		var position := float(x + i) / 225.0 + 0.5
		var second := clampf(position * 16.0, 0.0, 16.0)
		var visual_cell := mini(15, floori(second))
		visual_x.append(visual_cell)
		visual_fraction.append(second - visual_cell)
	for j in depth:
		Aside.breathe()
		var position := float(z + j) / 195.0 + 0.5
		var second := clampf(position * 16.0, 0.0, 16.0)
		var visual_cell := mini(15, floori(second))
		var surface_weight := second - visual_cell
		var surface_row := visual_cell * 17
		for i in width:
			var b := surface_row + visual_x[i]
			var u := visual_fraction[i]
			var near := visual[b].lerp(visual[b+1], u)
			var far := visual[b+17].lerp(visual[b+18], u)
			if near.lerp(far, surface_weight).z <= 0.05:continue
			if has_river and not river.passable(x + i, z + j):continue
			result[j * width + i] = 1
	return result

# Match the two triangles actually drawn for each terrain cell. Gameplay uses
# the original bilinear detail_height; pointer rays must hit the visible mesh.
static func rendered_height(heights: Array,x: float,z: float) -> float:
	if heights.size()!=81:return 0.3
	var fx:=clampf((x/225.0+0.5)*MESH_DIVISIONS,0,MESH_DIVISIONS);var fz:=clampf((z/195.0+0.5)*MESH_DIVISIONS,0,MESH_DIVISIONS)
	var i:=mini(MESH_DIVISIONS-1,floori(fx));var j:=mini(MESH_DIVISIONS-1,floori(fz));var u:=fx-i;var v:=fz-j
	var x0:=-112.5+float(i)*225.0/MESH_DIVISIONS;var z0:=-97.5+float(j)*195.0/MESH_DIVISIONS
	var x1:=x0+225.0/MESH_DIVISIONS;var z1:=z0+195.0/MESH_DIVISIONS
	var a:=detail_height(heights,x0,z0);var b:=detail_height(heights,x1,z0);var c:=detail_height(heights,x0,z1);var d:=detail_height(heights,x1,z1)
	return a+u*(b-a)+v*(c-a) if u+v<=1.0 else d+(1-u)*(c-d)+(1-v)*(b-d)

static func contains_local(point: Vector2) -> bool:
	return point.x>=-112.5 and point.x<112.5 and point.y>=-97.5 and point.y<97.5

static func visual_sample(values: PackedVector4Array,x: float,z: float) -> Vector4:
	if values.size()!=17*17:return Vector4.ZERO
	var fx:=clampf((x/225.0+0.5)*16.0,0,16);var fz:=clampf((z/195.0+0.5)*16.0,0,16)
	var i:=mini(15,floori(fx));var j:=mini(15,floori(fz));var u:=fx-i;var v:=fz-j
	return values[j*17+i].lerp(values[j*17+i+1],u).lerp(values[(j+1)*17+i].lerp(values[(j+1)*17+i+1],u),v)

static func visual_rendered_height(heights: Array,values: PackedVector4Array,x: float,z: float) -> float:
	if values.size()!=17*17:return rendered_height(heights,x,z)
	var fx:=clampf((x/225.0+0.5)*MESH_DIVISIONS,0,MESH_DIVISIONS);var fz:=clampf((z/195.0+0.5)*MESH_DIVISIONS,0,MESH_DIVISIONS)
	var i:=mini(MESH_DIVISIONS-1,int(fx));var j:=mini(MESH_DIVISIONS-1,int(fz));var u:=fx-i;var v:=fz-j
	# All four corners of a mesh cell lie in one cell of the coarser samples. This is asked
	# hundreds of thousands of times while a town is laid out, so nothing is called here.
	var at:=(j/FINE)*17+i/FINE
	var a:=values[at].z;var b:=values[at+1].z;var c:=values[at+17].z;var d:=values[at+18].z
	var s0:=float(i%FINE)/FINE;var t0:=float(j%FINE)/FINE;var s1:=s0+1.0/FINE;var t1:=t0+1.0/FINE
	var west:=a+(c-a)*t0;var east:=b+(d-b)*t0
	var west_far:=a+(c-a)*t1;var east_far:=b+(d-b)*t1
	if u+v<=1.0:
		var near_:=west+(east-west)*s0
		return near_+u*(east-west)/FINE+v*(west_far+(east_far-west_far)*s0-near_)
	var far_:=west_far+(east_far-west_far)*s1
	return far_-(1.0-u)*(east_far-west_far)/FINE+(1.0-v)*(west+(east-west)*s1-far_)

## Mesh cells in one cell of the samples, on each side.
const FINE:=MESH_DIVISIONS/16


static func rendered_height_grid(values: PackedVector4Array) -> PackedFloat32Array:
	Aside.breathe()
	var samples:=PackedFloat32Array()
	var size:=MESH_DIVISIONS+1
	samples.resize(size*size)
	for j in size:
		var z:=-97.5+float(j)*195.0/MESH_DIVISIONS
		for i in size:
			var x:=-112.5+float(i)*225.0/MESH_DIVISIONS
			samples[j*size+i]=visual_sample(values,x,z).z
	return samples

static func rendered_height_on_grid(samples: PackedFloat32Array,x: float,z: float) -> float:
	Aside.breathe()
	var fx:=clampf((x/225.0+0.5)*MESH_DIVISIONS,0,MESH_DIVISIONS);var fz:=clampf((z/195.0+0.5)*MESH_DIVISIONS,0,MESH_DIVISIONS)
	var i:=mini(MESH_DIVISIONS-1,floori(fx));var j:=mini(MESH_DIVISIONS-1,floori(fz));var u:=fx-i;var v:=fz-j
	var size:=MESH_DIVISIONS+1
	var index:=j*size+i
	var b:=samples[index+1];var c:=samples[index+size]
	if u+v<=1.0:
		var a:=samples[index]
		return a+u*(b-a)+v*(c-a)
	var d:=samples[index+size+1]
	return d+(1-u)*(c-d)+(1-v)*(b-d)

# Sample only when building a visible detail mesh. The seed and projection
# are exactly the ones used by forest_scatter on the same atlas terrain.
static func stand_field(c:int,r:int,seed:int)->PackedFloat32Array:
	var stand:=PackedFloat32Array();stand.resize(289)
	var corner:=Grid.center(c,r)-Vector2(25.,25.)
	for j in 17:
		for i in 17:
			stand[j*17+i]=preload("res://scripts/forest_scatter.gd").stand_at(corner+Vector2(i,j)*(50./16.),seed)
	return stand

static func build_mesh(heights: Array,uv_offset:=Vector2.ZERO,color_heights:=PackedVector4Array(),face_mask:=PackedFloat32Array(),stand:=PackedFloat32Array()) -> ArrayMesh:
	Aside.breathe()
	# Interpolate surface attributes at each unique corner once, not for each
	# of the six triangle references, before preserving the exact face order.
	var size:=MESH_DIVISIONS+1;var count:=size*size
	var points:=PackedVector3Array();points.resize(count)
	var paint:=PackedColorArray();paint.resize(count)
	var uv2:=PackedVector2Array();uv2.resize(count)
	var has_visual:=color_heights.size()==289
	var has_face:=has_visual and face_mask.size()==289
	var has_stand:=stand.size()==289
	for j in size:
		var z:=-97.5+float(j)*195.0/MESH_DIVISIONS
		var row:=mini(15,j/2);var v:float=(j-row*2)*.5
		for i in size:
			var x:=-112.5+float(i)*225.0/MESH_DIVISIONS
			var col:=mini(15,i/2);var u:float=(i-col*2)*.5
			var at:=row*17+col;var k:=j*size+i
			var y:=0.
			if has_visual:
				var p:=color_heights[at].lerp(color_heights[at+1],u).lerp(color_heights[at+17].lerp(color_heights[at+18],u),v)
				y=p.z;uv2[k]=Vector2(p.x,p.y)
			else:
				y=detail_height(heights,x,z);uv2[k]=Vector2(y,0.)
			var canopy:=lerpf(lerpf(stand[at],stand[at+1],u),lerpf(stand[at+17],stand[at+18],u),v) if has_stand else .5
			var face:=lerpf(lerpf(face_mask[at],face_mask[at+1],u),lerpf(face_mask[at+17],face_mask[at+18],u),v) if has_face else 0.
			paint[k]=Color(canopy,1.,1.,face);points[k]=Vector3(x,y,z)
	var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in MESH_DIVISIONS:
		for i in MESH_DIVISIONS:
			var a:=j*size+i;var b:=a+1;var c:=a+size;var d:=c+1
			for index in [a,b,c,b,d,c]:
				var vertex:=points[index]
				surface.set_color(paint[index]);surface.set_uv(Vector2(vertex.x,vertex.z)+uv_offset)
				surface.set_uv2(uv2[index]);surface.add_vertex(vertex)
	surface.index();surface.generate_normals();surface.generate_tangents()
	return surface.commit()

const TREE_COUNTS := {"forest":300,"jungle":320,"taiga":290,"lush_river":110,"grassland":75,"steppe":24,"tundra":10,"mesa":3,"desert":0,"snow":0,"snow_mountain":0,"mountain":30}

static func seeded_random(a: float, b: float, seed: int) -> float:
	var n := sin(a*127.1+b*311.7+seed*0.017)*43758.5453
	return n-floor(n)

static func tree_keep(x: float, z: float, forest: bool) -> float:
	var n := value_noise(x/20+13.7,z/20+5.1)*0.7+value_noise(x/7+91.3,z/7+47.9)*0.3
	return clampf(0.15+1.25*n,0,1) if forest else clampf((n-0.42)*2.6,0,1)

static func raw_resources(c: int, r: int, biome: String, heights: Array, seed: int,legacy_biome:="") -> Array:
	Aside.breathe()
	var count := (176 if legacy_biome=="forest" else 65 if legacy_biome=="hills" else 45) if not legacy_biome.is_empty() else floori(float(TREE_COUNTS.get(biome,45))*1.25+0.5)
	var forest := biome in ["forest","jungle","taiga"]
	var oversample := count if not legacy_biome.is_empty() else floori(count/(0.78 if forest else 0.28)+0.5)
	var world_x: float = Grid.ORIGIN_X+(c+0.5)*Grid.TILE
	var world_z: float = Grid.ORIGIN_Z+(r+0.5)*Grid.TILE
	var resources: Array = []
	for i in oversample:
		var x: float = floor((seeded_random(c*200+i,r+91,seed)*225*0.94-225*0.47)*10+0.5)/10.0
		var z: float = floor((seeded_random(c*200+i,r+779,seed)*195*0.92-195*0.46)*10+0.5)/10.0
		if legacy_biome.is_empty() and seeded_random(c*313+i,r*7+3,seed) > tree_keep(world_x+x/4.5,world_z+z/3.9,forest): continue
		if detail_height(heights,x,z) > 0.4 and absf(z) > 16:
			resources.append([1 if i%5 == 0 else 0,x,z])
	return resources

