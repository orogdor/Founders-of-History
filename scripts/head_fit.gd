extends RefCounted
## Helmets and hats were modelled to sit over a full head of hair. When a
## piece hides the hair, draw it in around the bare scalp: the brim height,
## the top and everything that depends on bind-space height stay put; only
## the width and depth come in, so the piece no longer looks oversized.
## Shared bind-pose adjustment, cached per piece; bone weights, UVs,
## triangle order and distance levels are kept.
const Layers=preload("res://scripts/garment_layers.gd")

## Leave this much room between scalp and the inside of the piece.
const CLEARANCE:=1.035
## Never pull a piece in by more than this.
const MIN_SCALE:=.80
const SECTORS:=24
const BANDS:=12
const LOW:=1.50
const HIGH:=1.86

static var scalps: Dictionary={}
static var meshes: Dictionary={}

## Scalp radius around the head axis, by height band and direction.
static func scalp(body: Mesh,key: String) -> Dictionary:
	if scalps.has(key):return scalps[key]
	var positions: PackedVector3Array=body.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var top:=-9.
	for p: Vector3 in positions:top=maxf(top,p.y)
	# Axis through the middle of the skull top, where no ear or shoulder intrudes.
	var cx:=0.;var cz:=0.;var n:=0
	for p: Vector3 in positions:
		if p.y>top-.06:cx+=p.x;cz+=p.z;n+=1
	cx/=maxf(1.,n);cz/=maxf(1.,n)
	var radius:=PackedFloat32Array();radius.resize(SECTORS*BANDS)
	for p: Vector3 in positions:
		if p.y<top-.30:continue
		var band:=clampi(int((top-p.y)/.30*BANDS),0,BANDS-1)
		var sector:=posmod(int(floor((atan2(p.z-cz,p.x-cx)+PI)/TAU*SECTORS)),SECTORS)
		var r:=Vector2(p.x-cx,p.z-cz).length()
		radius[band*SECTORS+sector]=maxf(radius[band*SECTORS+sector],r)
	var result:={"cx":cx,"cz":cz,"top":top,"radius":radius}
	scalps[key]=result
	return result

static func scalp_radius(profile: Dictionary,p: Vector3) -> float:
	var band:=int((float(profile.top)-p.y)/.30*BANDS)
	if band<0 or band>=BANDS:return 0.
	var sector:=posmod(int(floor((atan2(p.z-float(profile.cz),p.x-float(profile.cx))+PI)/TAU*SECTORS)),SECTORS)
	return float(profile.radius[band*SECTORS+sector])

## Per height band: how far the piece can come in and still clear the scalp.
static func band_scales(positions: PackedVector3Array,profile: Dictionary) -> PackedFloat32Array:
	var ratios: Array=[]
	for b in BANDS:ratios.append(PackedFloat32Array())
	for p: Vector3 in positions:
		var band:=int((float(profile.top)-p.y)/.30*BANDS)
		if band<0 or band>=BANDS:continue
		var scalp_r:=scalp_radius(profile,p)
		if scalp_r<.02:continue
		ratios[band].append(Vector2(p.x-float(profile.cx),p.z-float(profile.cz)).length()/scalp_r)
	var result:=PackedFloat32Array();result.resize(BANDS)
	for b in BANDS:
		var list: PackedFloat32Array=ratios[b]
		result[b]=-1.
		if list.size()<8:continue
		list.sort()
		# The tightest few vertices in the band are the inside of the piece.
		result[b]=clampf(CLEARANCE/maxf(list[int(list.size()*.03)],.01),MIN_SCALE,1.)
	return result

## One pull-in for the whole crown (the middle of the covered bands), full
## from the brow up and fading out over the ears, so a face guard, neck
## curtain or hood drape below keeps its shape.
static func crown_scale(scales: PackedFloat32Array) -> float:
	# The loosest band decides, so no height ends up inside the scalp.
	var k:=0.
	for b in range(1,5):k=maxf(k,scales[b])
	return k if k>0. else 1.

static func weight_at(profile: Dictionary,y: float) -> float:
	return smoothstep(float(profile.top)-.17,float(profile.top)-.115,y)

## Overall crown pull-in, for tests.
static func scale_for(positions: PackedVector3Array,profile: Dictionary) -> float:
	return crown_scale(band_scales(positions,profile))

static func fit(source: Mesh,key: String,body: Mesh,sex: String) -> Mesh:
	if source==null or body==null or source.get_blend_shape_count()>0:return source
	if meshes.has(key):return meshes[key]
	var profile:=scalp(body,sex)
	var all_points:=PackedVector3Array()
	for s in source.get_surface_count():all_points.append_array(source.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	var scales:=band_scales(all_points,profile)
	var crown:=crown_scale(scales) if not key.begins_with("mil_great_helm") else 1.
	if crown>.995:
		meshes[key]=source
		return source
	var result:=ArrayMesh.new()
	for s in source.get_surface_count():
		var arrays:=source.surface_get_arrays(s)
		var positions: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		for i in positions.size():
			var p:=positions[i]
			var k:=lerpf(1.,crown,weight_at(profile,p.y))
			p.x=float(profile.cx)+(p.x-float(profile.cx))*k
			p.z=float(profile.cz)+(p.z-float(profile.cz))*k
			positions[i]=p
		arrays[Mesh.ARRAY_VERTEX]=positions
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var lods:=Layers.clipped_lods(source,s,indices,positions.size()) if indices.size()>0 else {}
		result.add_surface_from_arrays(source.surface_get_primitive_type(s),arrays,[],lods)
		result.surface_set_material(s,source.surface_get_material(s))
		result.surface_set_name(s,source.surface_get_name(s))
	meshes[key]=result
	return result
