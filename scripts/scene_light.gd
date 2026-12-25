extends RefCounted
## Light that only the Forward+ renderer can draw: light that bounces off ground
## and walls, darker corners, visible light shafts, and shadows from torches, lamps and
## fires. With the two simpler renderers rich() is false and every call here leaves the
## scene as landscape_lighting.gd made it.

## What the picture is showing. The atlas keeps its painted chart light.
const MAP:=0
const TOWN:=1
const WALK:=2

const BOUNCE_OFF:=0
const BOUNCE_GROUND:=1  ## Sunlit ground lights the shade from below, the sky from above.
const BOUNCE_FULL:=2    ## Also walls, roofs and people give their colour to what is near.
const LAMPS:=[0,4,8]  ## Shadow-casting flames: off, medium, high.
## Beyond this a flame's shadow is a few pixels.
const LAMP_REACH:=[0.0,150.0,46.0]
const LAMP_GROUP:=&"flame_lights"
## Lamp posts and torch poles stand on this layer. Their own flame does not see them, or
## each torch would put a black disc on the ground below itself. The sun still does.
const POST_LAYER:=1<<18
const DUST:=Color("9a7c54")
const SNOW:=Color("dfe8f2")

static var bounce:=BOUNCE_FULL
static var corners:=true
static var shafts:=true
static var lamp_level:=2
static var _rich:=-1
static var _prepared:=false
static var _lamp_clock:=0.0
static var _above:=Color.BLACK
static var _below:=Color.BLACK
static var _side:=Vector3.ZERO
static var _view:=-1
static var _hour:=0.
static var _clear_air:=0
static var _moved:=0

static func rich()->bool:
	if _rich<0:_rich=int(RenderingServer.get_current_rendering_method()=="forward_plus")
	return _rich==1

static func prepare()->void:
	if _prepared or not rich():return
	_prepared=true
	# The defaults fade contact shade out at 50 m, but the town camera itself hangs 50 to
	# 200 m above the streets.
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM,true,.5,2,220.,480.)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM,true,.5,4,200.,420.)
	RenderingServer.environment_set_volumetric_fog_volume_size(112,96)
	RenderingServer.environment_set_volumetric_fog_filter_active(true)

## Morning mist, 0..1. The hour is the visual one: the sun rises at 6.
static func mist(hour:float)->float:
	return smoothstep(4.6,6.1,hour)*(1.-smoothstep(7.6,9.8,hour))

## Haze that light can be seen in. "depth" is how much of the picture's middle distance it
## covers: a strategy camera looks through far more air than a walker, so the same look
## needs much thinner air there.
static func haze(view:int,focus:float,hour:float,daylight:float,elevation:float,cloud:float,wet:float,wood:float)->Dictionary:
	var golden:=smoothstep(-.02,.08,elevation)*(1.-smoothstep(.25,.50,elevation))
	var reach:=88. if view==WALK else clampf(focus*1.75,90.,340.)
	var morning:=mist(hour)*(1.-.75*wet)
	var depth:=.008+.085*morning+.040*golden+.016*(1.-daylight)+.065*wet+.014*cloud
	# Leaves hold damp air and cut the sun into separate beams.
	if view==WALK:depth=.040+.170*morning+.070*golden+.040*(1.-daylight)+.130*wet+.030*cloud+wood*(.42+.24*golden+.20*morning)
	# However damp the morning, the next clearing stays visible.
	depth=minf(depth,.88)
	var length:=46. if view==WALK else maxf(40.,focus)
	return {"density":depth/length,"length":reach,"spread":1.7 if view==WALK else 1.0,"golden":golden}

## Shade is not one flat colour. What faces up sees the sky, what faces down sees the ground
## in the sun, and a wall sees half of each. Colours are linear and relative to the ambient
## light that landscape_lighting.gd chose, so a town keeps its brightness.
##
## Godot's own full bounce (SDFGI) was tried here and turned rooms black behind walls thinner
## than its cells, with bands of light leaking in below. This way a room keeps its light.
static func shade_colors(ambient:Color,energy:float,sun_energy:float,sun_color:Color,sun_height:float,ground:Color,wood:float,snow:float)->Dictionary:
	var sky:=ambient.srgb_to_linear()
	var land:=ground.lerp(DUST,.42).lerp(SNOW,snow*.85).srgb_to_linear()
	var lit:=sun_energy*maxf(0.,sun_height)*(1.-.72*wood)
	var warm:=sun_color.srgb_to_linear()
	var tint:=Color(land.r*warm.r,land.g*warm.g,land.b*warm.b)
	tint=tint/maxf(.001,tint.get_luminance())
	tint=tint.lerp(Color.WHITE,.50).lerp(sky/maxf(.001,sky.get_luminance()),clampf(.62-lit,0.,.62))
	var share:=clampf(.46+.62*lit/maxf(.2,energy*2.2)+.30*snow,.46,1.15)
	var below:=tint*(sky.get_luminance()*share)
	var above:=sky*(1.07-.17*wood)
	above.a=1.;below.a=1.
	return {"above":above,"below":below}

static func light_shade(environment:Environment,sun:DirectionalLight3D,wanted:bool,sky:Dictionary)->void:
	var on:=wanted and sun!=null and environment.background_mode==Environment.BG_SKY and environment.sky!=null
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY if on else Environment.AMBIENT_SOURCE_COLOR
	if not on:return
	environment.ambient_light_sky_contribution=1.
	var toward:=sun.global_basis.z
	var colors:=shade_colors(environment.ambient_light_color,environment.ambient_light_energy,sun.light_energy,sun.light_color,toward.y,sky.ground,sky.wood,sky.snow)
	# Walls on the sunny side of a street see brighter surroundings than those behind it.
	var side:=Vector3(toward.x,0.,toward.z)*.26*clampf(sun.light_energy,0.,1.)
	var above:Color=colors.above;var below:Color=colors.below
	# Every change makes the sky light its shade anew, so tiny ones wait.
	if absf(above.r-_above.r)+absf(above.g-_above.g)+absf(above.b-_above.b)+absf(below.r-_below.r)+absf(below.g-_below.g)+absf(below.b-_below.b)+side.distance_to(_side)<.012:return
	_above=above;_below=below;_side=side
	var paint:=environment.sky.sky_material as ShaderMaterial
	paint.set_shader_parameter("shade_above",Vector3(above.r,above.g,above.b))
	paint.set_shader_parameter("shade_below",Vector3(below.r,below.g,below.b))
	paint.set_shader_parameter("shade_side",side)

static func apply(environment:Environment,sun:DirectionalLight3D,view:int,focus:float,sky:Dictionary)->void:
	if not rich():return
	prepare()
	var local:=view!=MAP
	var walking:=view==WALK
	environment.ssao_enabled=local and corners
	if environment.ssao_enabled:
		environment.ssao_radius=.95 if walking else clampf(focus*.026,1.3,4.2)
		environment.ssao_intensity=1.8 if walking else 2.1
		environment.ssao_power=1.45
		environment.ssao_detail=.55
		environment.ssao_horizon=.07
		# Mostly the shade: in direct light more than a trace makes a sunny town look dull.
		environment.ssao_light_affect=.05
	environment.ssil_enabled=local and bounce==BOUNCE_FULL
	if environment.ssil_enabled:
		environment.ssil_radius=3.4 if walking else clampf(focus*.11,5.,18.)
		environment.ssil_intensity=1.05 if walking else 1.6
		environment.ssil_sharpness=.96
		environment.ssil_normal_rejection=1.
	light_shade(environment,sun,local and bounce>=BOUNCE_GROUND,sky)
	var air:=haze(view,focus,sky.hour,sky.daylight,sky.elevation,sky.cloud,sky.wet,sky.wood)
	# Mist is blended over many frames. A jump between walking and the town camera must not
	# carry the old mist along, nor a jump to another time of day, so the store is dropped
	# for a moment.
	if view!=_view or absf(float(sky.hour)-_hour)>.4:_clear_air=2
	_view=view;_hour=sky.hour
	environment.volumetric_fog_enabled=local and shafts and _clear_air<=0
	_clear_air=maxi(0,_clear_air-1);_moved=maxi(0,_moved-1)
	if environment.volumetric_fog_enabled:
		environment.volumetric_fog_density=air.density
		environment.volumetric_fog_length=air.length
		environment.volumetric_fog_detail_spread=air.spread
		environment.volumetric_fog_anisotropy=.62
		environment.volumetric_fog_albedo=Color("dfe6ea").lerp(Color("c3d0dc"),float(sky.wet))
		# Mist in the shade still sees the sky. A town camera looks through so much of it that
		# unlit mist would only darken the streets.
		environment.volumetric_fog_ambient_inject=.24 if walking else .8
		environment.volumetric_fog_sky_affect=.35
		environment.volumetric_fog_temporal_reprojection_enabled=_moved<=0
		environment.volumetric_fog_temporal_reprojection_amount=.90
	if sun!=null:sun.light_volumetric_fog_energy=(3.2+1.6*float(air.golden))*(1.-.75*float(sky.wet))*(1.-.35*float(sky.cloud))

## The middle of the scene has moved to another tile: the mist of the last frame lies in the
## wrong place, so the next few frames do without it.
static func scene_moved()->void:_moved=3

## Share of the ground around a walker that stands under trees, 0..1.
static func woodland(trees:Dictionary,at:Vector3)->float:
	var near:=0.
	for key in trees:
		for tree:Transform3D in trees[key]:
			var dx:=tree.origin.x-at.x;var dz:=tree.origin.z-at.z
			var d:=dx*dx+dz*dz
			if d<676. and tree.basis.y.y>.35:near+=1.-d/676.
	return smoothstep(2.0,11.,near)

static func flame(light:OmniLight3D)->OmniLight3D:
	light.add_to_group(LAMP_GROUP)
	light.shadow_enabled=false
	if rich():
		light.shadow_caster_mask=0xFFFFFFFF&~POST_LAYER
		light.shadow_blur=1.6
		light.shadow_bias=.06
		light.shadow_normal_bias=1.2
		light.light_volumetric_fog_energy=1.1
	return light

## A flame that draws its own shadows carries the light the painted glow used to fake.
static func flame_gain()->float:
	return 2.1 if rich() else 1.

static func post(root:Node)->void:
	if not rich():return
	if root is GeometryInstance3D:root.layers=POST_LAYER
	for node in root.find_children("*","GeometryInstance3D",true,false):node.layers=POST_LAYER

## Gives shadows to the flames nearest to what the player looks at. A shadow fades in and
## out, so walking down a street does not switch them.
static func share_shadows(tree:SceneTree,focus:Vector3,view:int,delta:float)->void:
	if not rich():return
	_lamp_clock+=delta
	var rows:Array[Dictionary]=[]
	var limit:int=LAMPS[clampi(lamp_level,0,2)] if view!=MAP else 0
	var reach:float=LAMP_REACH[view]
	var choose:=_lamp_clock>=.2
	if choose:_lamp_clock=0.
	for light:OmniLight3D in tree.get_nodes_in_group(LAMP_GROUP):
		if choose:
			var wanted:=light.is_visible_in_tree() and light.light_energy>.05 and limit>0
			var distance:=light.global_position.distance_to(focus) if wanted else INF
			# A holder keeps its place until another flame is clearly nearer.
			if light.get_meta("casts",false):distance*=.88
			light.set_meta("casts",false)
			if wanted and distance<reach:rows.append({"light":light,"distance":distance})
	if choose:
		rows.sort_custom(func(a,b):return a.distance<b.distance)
		for i in mini(limit,rows.size()):rows[i].light.set_meta("casts",true)
	for light:OmniLight3D in tree.get_nodes_in_group(LAMP_GROUP):
		var target:=1. if light.get_meta("casts",false) else 0.
		if light.shadow_enabled:
			light.shadow_opacity=move_toward(light.shadow_opacity,target,delta*2.8)
			if light.shadow_opacity<=.001:light.shadow_enabled=false
		elif target>0.:
			light.shadow_opacity=.002
			light.shadow_enabled=true
