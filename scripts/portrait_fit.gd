extends RefCounted

## Shared bind-pose adjustments. Keep the original material, bone weights,
## triangle order and distance levels. Nothing to update while walking.
const Layers = preload("res://scripts/garment_layers.gd")
const BRIMS := {"work_straw_hat":.055, "ind_bowler":.043, "mod_cap":.046,
	"ind_flat_cap":.046, "ren_flat_cap":.031, "work_hard_hat":.043}
static var meshes: Dictionary={}

static func refit(source: Mesh, key: String, lift: float, arch: int) -> Mesh:
	if source.get_surface_count()!=1 or source.get_blend_shape_count()>0:return source
	if meshes.has(key):return meshes[key]
	var arrays := source.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var secondary: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if arch>=0 and positions.size()!=secondary.size():return source
	for i in positions.size():
		var p := positions[i]
		if arch>=0:
			# Lashes occupy the lower half of the same painted sheet.
			if secondary[i].y>=.5:continue
			var x := smoothstep(.008,.060,absf(p.x))
			var peak := 1.-absf(2.*x-1.)
			var change := lift*(1.-x)-.0018*x
			if arch==1:change+=.0025*peak
			if arch==2:change+=.002*peak*signf(p.x)
			p.y+=change
			p.z+=change*.24
		else:
			# Pitch the projecting peak up at the front. The band still
			# meets the head at the temples and covers the nape.
			var rise := smoothstep(-.075,.159,p.z)
			p.y+=lift*rise
			p.z-=lift*.17*rise
		positions[i]=p
	arrays[Mesh.ARRAY_VERTEX]=positions
	var result:=ArrayMesh.new()
	var lods:=Layers.clipped_lods(source,0,indices,positions.size())
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
	result.surface_set_material(0,source.surface_get_material(0))
	meshes[key]=result
	return result

static func brows(source: Mesh, app: Dictionary) -> Mesh:
	var arch:=3 if app.child else posmod(hash([int(app.pick),"arch"]),3)
	return refit(source,"brow/%s/%d"%[app.sex,arch],[.009,.006,.007,.010][arch],arch)

static func hat(source: Mesh, id: String, sex: String) -> Mesh:
	var style:=id.trim_suffix("_"+sex)
	if not BRIMS.has(style):return source
	return refit(source,id,BRIMS[style],-1)
