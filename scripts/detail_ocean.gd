extends RefCounted

const SHADER=preload("res://scripts/detail_ocean.gdshader")
const Terrain=preload("res://scripts/detail_terrain.gd")
const Painted=preload("res://scripts/painted_building_materials.gd")

# One shared mesh for wet hero tiles, explored neighbours and battle ground.
# The topology samples only the broad swell; finer crests are shader paint.
const TILE_SIZE:=Vector2(225.,195.)
static var wet_plane:PlaneMesh

static func surface_mesh()->PlaneMesh:
	if wet_plane==null:
		wet_plane=PlaneMesh.new()
		wet_plane.size=TILE_SIZE
		# 16 by 16 quads; vertices coincide on every streamed tile edge.
		wet_plane.subdivide_width=15
		wet_plane.subdivide_depth=15
	return wet_plane

static func add_surface(parent:Node3D,material:ShaderMaterial,offset:=Vector3.ZERO)->MeshInstance3D:
	if material==null:return null # The entire signed height field is dry.
	var water:=MeshInstance3D.new()
	water.name="SeaSurface"
	water.mesh=surface_mesh()
	water.material_override=material
	water.position=offset
	water.extra_cull_margin=.55
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(water)
	return water

static func make_material(heights: Array,visual_heights:=PackedVector4Array(),atlas_origin:=Vector2.ZERO) -> ShaderMaterial:
	var n:=33 if visual_heights.size()==17*17 else 9
	# Linear interpolation cannot dip below the smallest input. Avoid both the
	# height texture and a transparent water draw entirely on purely dry tiles.
	var wet:=false
	if n==33:
		for v in visual_heights:
			if v.w<0.:wet=true;break
	elif heights.size()==81:
		for h:float in heights:
			if h<0.:wet=true;break
	if not wet:return null
	var image:=Image.create(n,n,false,Image.FORMAT_RF)
	for z in n:
		for x in n:
			var y: float=Terrain.visual_sample(visual_heights,(float(x)/(n-1)-0.5)*225.0,(float(z)/(n-1)-0.5)*195.0).w if n==33 else float(heights[z*9+x]) if heights.size()==81 else 0.0
			image.set_pixel(x,z,Color(y,0,0,1))
	var material:=ShaderMaterial.new();material.shader=SHADER
	Painted.add_water_texture(material)
	material.set_shader_parameter("ground_heights",ImageTexture.create_from_image(image))
	material.set_shader_parameter("grid_size",float(n))
	material.set_shader_parameter("atlas_origin",atlas_origin)
	return material
