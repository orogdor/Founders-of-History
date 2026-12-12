extends RefCounted

const ShaderSource=preload("res://scripts/detail_period_sky.gdshader")
const ZENITH:=["4d82ac","447ba6","5a80a7","536f97","486b8c","5d728b","4d80a8"]
const HORIZON:=["aec8cb","bbccc1","d3c7b8","aabec1","bdc9ca","c6babc","c2d5d5"]
const CLOUD_FLOOR:=[0.63,0.61,0.55,0.50,0.52,0.56,0.57]
var material: ShaderMaterial
var age_previous:=-1
var time_previous:=-1
var weather_previous:=Vector3i(-1,-1,-1)

func apply(environment: Environment,age: int,hour: float,daylight: float,elevation: float,sun_vector: Vector3,cloud:=0.0,wet:=0.,flakes:=0.) -> void:
	# A negative stage is the atlas or tactical UI, not the Stone Age.
	if age<0:
		if age_previous>=0:
			environment.background_mode=Environment.BG_COLOR
			environment.reflected_light_source=Environment.REFLECTION_SOURCE_BG
			age_previous=-1
		return
	if material==null:
		configure(environment)
	var time:=roundi(hour*30.0)
	var weather:=Vector3i(roundi(cloud*24.),roundi(wet*32.),roundi(flakes*32.))
	if time==time_previous and age==age_previous and weather==weather_previous:
		return
	if age_previous<0:
		environment.background_mode=Environment.BG_SKY
		environment.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	age_previous=age
	time_previous=time
	weather_previous=weather
	var dusk:=clampf(1.0-absf(elevation)*4.2,0.0,1.0)*clampf(daylight+0.26,0.0,1.0)
	var horizon:=Color("1e2c47").lerp(Color(HORIZON[age]).lerp(Color("7e9ca4"),.23),daylight)
	var high:=Color(ZENITH[age]).darkened(.12).lerp(Color("52647a"),wet).lerp(Color("879eb8"),flakes)
	horizon=horizon.lerp(Color("8198ac"),wet*daylight).lerp(Color("c3d6e6"),flakes*daylight)
	material.set_shader_parameter("upper_sky",Color("0e1b34").lerp(high,daylight))
	material.set_shader_parameter("horizon_sky",horizon.lerp(Color("dca47e"),dusk*.59))
	material.set_shader_parameter("soft_cloud",Color("26364c").lerp(Color("8d9eaa").lerp(Color("475972"),wet).lerp(Color("8298ab"),flakes),daylight))
	material.set_shader_parameter("bright_cloud",Color("404e68").lerp(Color("dcdcd3").lerp(Color("a9c1d2"),wet).lerp(Color("e5edf1"),flakes),daylight).lerp(Color("e1a98a"),dusk*.56))
	material.set_shader_parameter("sunlight",Color("fff1ce").lerp(Color("ffc79c"),dusk))
	material.set_shader_parameter("sun_direction",sun_vector.normalized())
	material.set_shader_parameter("daylight",daylight*(1.-wet*.93))
	material.set_shader_parameter("cloud_floor",float(CLOUD_FLOOR[age])-cloud*.14-wet*.145)
	material.set_shader_parameter("drift",float(age)*0.131+hour*0.008)

func configure(environment: Environment) -> void:
	var noise:=FastNoiseLite.new()
	noise.seed=21961
	noise.frequency=0.037
	noise.fractal_octaves=4
	var shape:=NoiseTexture2D.new()
	shape.width=384
	shape.height=384
	shape.seamless=true
	shape.seamless_blend_skirt=0.24
	shape.noise=noise
	material=ShaderMaterial.new()
	material.shader=ShaderSource
	material.set_shader_parameter("cloud_shape",shape)
	var sky:=Sky.new()
	sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size=Sky.RADIANCE_SIZE_32
	sky.sky_material=material
	environment.sky=sky
