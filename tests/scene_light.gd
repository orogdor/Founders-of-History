extends SceneTree
## Rules of the Forward+ light: scene_light.gd, renderer_settings.gd.
## godot --headless --path . -s tests/scene_light.gd
const Light=preload("res://scripts/scene_light.gd")
const Look=preload("res://scripts/landscape_lighting.gd")
const Renderer=preload("res://scripts/renderer_settings.gd")
var failures:=0
var checks:=0

func expect(pass_:bool,reason:String)->void:
	checks+=1
	if not pass_:failures+=1;printerr("SCENE_LIGHT_FAIL ",reason)

func _initialize()->void:run.call_deferred()

func sky(hour:float,cloud:=0.,wet:=0.,wood:=0.)->Dictionary:
	var elevation:=sin((hour-6.)*PI/12.)
	return {"hour":hour,"daylight":Look.daylight(elevation),"elevation":elevation,"cloud":cloud,"wet":wet,"wood":wood,"ground":Color("6b7a4c"),"snow":0.}

func depth(view:int,focus:float,hour:float,cloud:=0.,wet:=0.,wood:=0.)->float:
	var s:=sky(hour,cloud,wet,wood)
	var air:=Light.haze(view,focus,hour,s.daylight,s.elevation,cloud,wet,wood)
	return air.density*(46. if view==Light.WALK else focus)

## Shade has direction, keeps its brightness, and never turns black.
func node_shade()->void:
	for hour in [0.,4.8,7.,12.,17.5]:
		for wood in [0.,1.]:
			for snow in [0.,1.]:
				var s:=sky(hour)
				var ambient:=Look.ambient_color(s.daylight,s.elevation);var energy:=Look.ambient_energy(s.daylight,0.,"normal")
				var toward:=Look.direction((hour-6.)*PI/12.,s.elevation)
				var c:=Light.shade_colors(ambient,energy,Look.key_energy(s.elevation,s.daylight,0.),Look.key_color(s.elevation),toward.y,Color("6b7a4c"),wood,snow)
				var flat:=ambient.srgb_to_linear().get_luminance()
				var wall:float=(c.above.get_luminance()+c.below.get_luminance())*.5/flat
				expect(wall>(.62 if wood>0. else .70) and wall<1.16,"a wall in the shade changes brightness at %.1f: %.2f"%[hour,wall])
				expect(c.below.r/maxf(.001,c.below.b)>c.above.r/maxf(.001,c.above.b),"ground light is not warmer than sky light at %.1f"%hour)
	var noon:=Light.shade_colors(Color("b6cce4"),.42,1.,Color("fff0da"),.7,Color("6b7a4c"),0.,0.)
	var woods:=Light.shade_colors(Color("b6cce4"),.42,1.,Color("fff0da"),.7,Color("6b7a4c"),1.,0.)
	expect(woods.below.get_luminance()<noon.below.get_luminance()*.85 and woods.above.get_luminance()<noon.above.get_luminance(),"a forest floor is as bright as a square")
	var env:=Environment.new();var sun:=DirectionalLight3D.new();root.add_child(sun)
	var look:=preload("res://scripts/detail_period_sky.gd").new()
	Light.bounce=Light.BOUNCE_FULL
	look.apply(env,1,12.,1.,1.,Vector3.UP);Light.apply(env,sun,Light.WALK,60.,sky(12.))
	expect(env.ambient_light_source==Environment.AMBIENT_SOURCE_SKY,"the open sky must light the shade")
	Light.bounce=Light.BOUNCE_OFF;Light.apply(env,sun,Light.WALK,60.,sky(12.))
	expect(env.ambient_light_source==Environment.AMBIENT_SOURCE_COLOR,"flat shade must come back when the bounce is off")
	Light.bounce=Light.BOUNCE_FULL;look.apply(env,-1,12.,1.,1.,Vector3.UP);Light.apply(env,sun,Light.TOWN,60.,sky(12.))
	expect(env.ambient_light_source==Environment.AMBIENT_SOURCE_COLOR,"a battle without a sky keeps its flat shade")

func run()->void:
	# Air
	for i in 97:
		for view in [Light.TOWN,Light.WALK]:
			for focus in [45.,120.,240.]:
				for wet in [0.,1.]:
					var d:=depth(view,focus,i/4.,.5,wet,1.)
					expect(is_finite(d) and d>0. and d<(.9 if view==Light.WALK else .30),"haze hides the picture at %.2f view %d: %.3f"%[i/4.,view,d])
	expect(depth(Light.TOWN,60.,12.)<.04,"a clear noon town is hazy")
	expect(depth(Light.TOWN,60.,7.)>depth(Light.TOWN,60.,12.)*3.,"no morning mist over the town")
	expect(depth(Light.WALK,0.,12.,0.,0.,1.)>depth(Light.WALK,0.,12.)*3.,"forest air shows no light")
	expect(is_equal_approx(depth(Light.TOWN,60.,14.),depth(Light.TOWN,180.,14.)),"zooming out thickens the air")
	expect(is_zero_approx(Light.mist(3.)) and is_equal_approx(Light.mist(7.),1.) and is_zero_approx(Light.mist(12.)),"mist belongs to the morning")

	# Without Forward+ nothing changes.
	var env:=Environment.new();var sun:=DirectionalLight3D.new();root.add_child(sun)
	Light._rich=0
	Light.apply(env,sun,Light.WALK,60.,sky(7.))
	expect(not env.ssao_enabled and not env.volumetric_fog_enabled and not env.ssil_enabled,"the simple renderers were given Forward+ effects")
	var plain:=OmniLight3D.new();root.add_child(plain);Light.flame(plain)
	Light.share_shadows(self,Vector3.ZERO,Light.WALK,1.)
	expect(not plain.shadow_enabled and is_equal_approx(Light.flame_gain(),1.),"the simple renderers draw flame shadows")
	plain.free()

	Light._rich=1
	var settle:=func(view:int)->void:
		for f in 4:Light.apply(env,sun,view,60.,sky(7.))
	settle.call(Light.TOWN)
	expect(env.ssao_enabled and env.ssil_enabled and env.volumetric_fog_enabled,"town view")
	Light.apply(env,sun,Light.WALK,60.,sky(7.))
	expect(not env.volumetric_fog_enabled,"the town's mist is carried into the walk")
	settle.call(Light.WALK)
	expect(env.volumetric_fog_enabled and env.ssao_enabled and env.ssil_enabled,"walking view")
	Light.bounce=Light.BOUNCE_GROUND;Light.apply(env,sun,Light.WALK,60.,sky(7.))
	expect(not env.ssil_enabled,"medium bounce")
	Light.bounce=Light.BOUNCE_OFF;Light.corners=false;Light.shafts=false;Light.apply(env,sun,Light.WALK,60.,sky(7.))
	expect(not (env.ssil_enabled or env.ssao_enabled or env.volumetric_fog_enabled),"every effect can be switched off")
	Light.bounce=Light.BOUNCE_FULL;Light.corners=true;Light.shafts=true
	Light.apply(env,sun,Light.MAP,60.,sky(7.))
	expect(not (env.ssil_enabled or env.ssao_enabled or env.volumetric_fog_enabled),"the world map keeps its chart light")

	# Flames
	var lamps:=[]
	for i in 14:
		var lamp:=OmniLight3D.new();lamp.position=Vector3(i*3.,0,0);lamp.light_energy=1.;root.add_child(lamp);Light.flame(lamp);lamps.append(lamp)
	var held:=func()->Array:return range(14).filter(func(i):return lamps[i].shadow_enabled)
	for f in 30:Light.share_shadows(self,Vector3.ZERO,Light.WALK,.1)
	expect(held.call()==range(8),"the eight nearest flames cast shadows: "+str(held.call()))
	expect(lamps[0].shadow_opacity>=.999,"a shadow never fades in fully")
	lamps[1].visible=false
	for f in 30:Light.share_shadows(self,Vector3.ZERO,Light.WALK,.1)
	expect(not lamps[1].shadow_enabled and lamps[8].shadow_enabled,"a flame that is out still holds a shadow")
	lamps[1].visible=true
	Light.share_shadows(self,Vector3(39,0,0),Light.WALK,.25)
	expect(held.call().size()>8 and lamps[0].shadow_opacity<1. and lamps[0].shadow_opacity>0.,"shadows switch instead of fading")
	for f in 30:Light.share_shadows(self,Vector3(39,0,0),Light.WALK,.1)
	expect(held.call()==range(6,14),"shadows follow the walker: "+str(held.call()))
	Light.lamp_level=1
	for f in 30:Light.share_shadows(self,Vector3.ZERO,Light.WALK,.1)
	expect(held.call()==range(4),"medium keeps four: "+str(held.call()))
	Light.lamp_level=0
	for f in 30:Light.share_shadows(self,Vector3.ZERO,Light.WALK,.1)
	expect(held.call().is_empty(),"flame shadows cannot be switched off")
	Light.lamp_level=2
	var stand:=Node3D.new();var pole:=MeshInstance3D.new();pole.mesh=BoxMesh.new();stand.add_child(pole);root.add_child(stand);Light.post(stand)
	expect(pole.layers&lamps[0].shadow_caster_mask==0 and pole.layers&sun.shadow_caster_mask!=0,"a torch pole blocks its own flame, or misses the sun")
	expect(pole.layers&0xFFFFF!=0,"cameras do not see the torch pole")

	# Shade
	node_shade()
	var trees:={"oak:0":[]}
	for i in 24:trees["oak:0"].append(Transform3D(Basis(),Vector3(cos(i)*12.,0,sin(i)*12.)))
	expect(Light.woodland(trees,Vector3.ZERO)>.6 and is_zero_approx(Light.woodland(trees,Vector3(90,0,0))),"woodland is measured where the walker stands")

	# Start-up
	var forward:=Renderer.restart_arguments(Renderer.VULKAN);var basic:=Renderer.restart_arguments(Renderer.VULKAN_BASIC);var gl:=Renderer.restart_arguments(Renderer.OPENGL)
	expect("forward_plus" in forward and Renderer.ATTEMPT in forward,"advanced lighting needs Forward+")
	expect("mobile" in basic and Renderer.ATTEMPT in basic,"basic Vulkan is guarded too")
	expect("gl_compatibility" in gl and not Renderer.ATTEMPT in gl,"OpenGL needs no guard")
	expect(Renderer.DEFAULT_RENDERER==Renderer.VULKAN,"new players start with the full light")
	print("SCENE_LIGHT checks=",checks," failures=",failures)
	quit(1 if failures else 0)
