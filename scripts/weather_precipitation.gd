extends MeshInstance3D
## Two overlapping volumes in one mesh. The shader wraps the same world-space
## trajectories through both, with no per-frame CPU particle work.
const COUNT:=3200
const NEAR_COUNT:=1360
const SHADER:=preload("res://scripts/weather_precipitation.gdshader")
var amount:=0.0
var snow:=0.0
var material: ShaderMaterial

func _ready() -> void:
	mesh=build_mesh()
	material=ShaderMaterial.new()
	material.shader=SHADER
	material_override=material
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible=false

static func build_mesh() -> ArrayMesh:
	var rng:=RandomNumberGenerator.new()
	rng.seed=73421
	var verts:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var uv2:=PackedVector2Array()
	var colors:=PackedColorArray()
	var index:=PackedInt32Array()
	for i in COUNT:
		# Independent samples keep the full range of sizes in light showers.
		var spot:=Vector3(rng.randf(),rng.randf(),rng.randf())
		var variety:=Vector2(rng.randf(),rng.randf())
		var traits:=Color(rng.randf(),rng.randf(),rng.randf(),float(i>=NEAR_COUNT))
		var base:=verts.size()
		for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			verts.append(spot)
			uv.append(corner)
			uv2.append(variety)
			colors.append(traits)
		index.append_array([base,base+1,base+2,base,base+2,base+3])
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=uv2
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=index
	var out:=ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	# Farthest point is 26 m ahead plus half the far box diagonal.
	out.custom_aabb=AABB(Vector3.ONE*-76.,Vector3.ONE*152.)
	return out

func apply_sample(weather:Dictionary,camera:Camera3D,local_view:bool)->void:
	amount=weather.amount if local_view else 0.
	snow=weather.snow if local_view else 0.
	RenderingServer.global_shader_parameter_set(&"founders_rain",amount*(1.-snow))
	RenderingServer.global_shader_parameter_set(&"founders_snow",weather.cover if local_view else 0.)
	visible=amount>0.01 and camera!=null and local_view
	if not visible:return
	global_position=camera.global_position
	material.set_shader_parameter("amount",amount)
	material.set_shader_parameter("snow",snow)
	material.set_shader_parameter("clock",weather.clock)
