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

# The sea, river and sediment shelf use exactly this signed shore mask.
# It is world-derived, so two streamed tiles agree at their touching edge.
static func height_field(heights: Array,visual_heights:=PackedVector4Array(),join_river:=false) -> Dictionary:
	var n:=33 if visual_heights.size()==17*17 else 9
	# Linear interpolation cannot dip below the smallest input. Avoid both the
	# height texture and a transparent water draw entirely on purely dry tiles.
	var wet:=false
	if n==33:
		for v in visual_heights:
			if (maxf(v.w,v.z) if join_river else v.w)<0.:wet=true;break
	elif heights.size()==81:
		for h:float in heights:
			if h<0.:wet=true;break
	if not wet:return {}
	var image:=Image.create(n,n,false,Image.FORMAT_RF)
	for z in n:
		for x in n:
			var y:float
			if n==33:
				var rendered:=Terrain.visual_sample(visual_heights,(float(x)/(n-1)-0.5)*225.0,(float(z)/(n-1)-0.5)*195.0)
				# Water must be both in the marine basin and below the visible
				# terrain. Otherwise the shore shader lights triangles that
				# the mesh itself occludes, leaving a hard polygon in the surf.
				y=maxf(rendered.w,rendered.z) if join_river else rendered.w
			else:y=float(heights[z*9+x]) if heights.size()==81 else 0.
			image.set_pixel(x,z,Color(y,0,0,1))
	return {"texture":ImageTexture.create_from_image(image),"size":n}

static func make_material(heights: Array,visual_heights:=PackedVector4Array(),atlas_origin:=Vector2.ZERO,outlets:Array=[]) -> ShaderMaterial:
	var field:=height_field(heights,visual_heights,not outlets.is_empty())
	if field.is_empty():return null
	var material:=ShaderMaterial.new();material.shader=SHADER
	if not outlets.is_empty():material.render_priority=-1
	Painted.add_water_texture(material)
	material.set_shader_parameter("ground_heights",field.texture)
	material.set_shader_parameter("grid_size",float(field.size))
	material.set_shader_parameter("atlas_origin",atlas_origin)
	bind_outlets(material,outlets)
	return material

## Ships lie in deep water: darken the sea along the strokes [a, b] of a harbour.
static func dredge(material:ShaderMaterial,strokes:Array)->void:
	if material==null or (strokes.is_empty() and int(material.get_shader_parameter("pool_count") if material.get_shader_parameter("pool_count")!=null else 0)==0):return
	var packed:=PackedVector4Array();packed.resize(32)
	var count:=mini(strokes.size(),32)
	for i in count:packed[i]=Vector4(strokes[i][0].x,strokes[i][0].y,strokes[i][1].x,strokes[i][1].y)
	material.set_shader_parameter("pools",packed)
	material.set_shader_parameter("pool_count",count)

static func bind_outlets(material:ShaderMaterial,outlets:Array) -> void:
	if not outlets.is_empty():
		var axes:=PackedVector4Array();axes.resize(4)
		var sizes:=PackedVector2Array();sizes.resize(4)
		var forms:=PackedVector4Array();forms.resize(4)
		var banks:=PackedVector4Array();banks.resize(4)
		var count:=mini(outlets.size(),4)
		for i in count:
			var outlet:Dictionary=outlets[i]
			var origin:Vector2=outlet.origin
			var axis:Vector2=outlet.axis
			axes[i]=Vector4(origin.x,origin.y,axis.x,axis.y)
			sizes[i]=Vector2(outlet.width,outlet.length)
			forms[i]=Vector4(outlet.bend,outlet.spread,outlet.silt,outlet.speed)
			banks[i]=Vector4(outlet.approach,outlet.phase,outlet.shape,outlet.side)
		material.set_shader_parameter("outlet_axes",axes)
		material.set_shader_parameter("outlet_sizes",sizes)
		material.set_shader_parameter("outlet_form",forms)
		material.set_shader_parameter("outlet_banks",banks)
		material.set_shader_parameter("outlet_count",count)
