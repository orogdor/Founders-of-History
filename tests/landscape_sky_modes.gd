extends SceneTree
# Detailed view gains the Stone Age sky; switching back to the atlas still
# removes it, while all original ages keep the same existing sky material.
const SkyMode=preload("res://scripts/detail_period_sky.gd")
func _initialize()->void:
	var sky:=SkyMode.new()
	var environment:=Environment.new()
	var direction:=Vector3(-.2,.7,.5)
	environment.background_mode=Environment.BG_COLOR
	sky.apply(environment,-1,12.,1.,1.,direction,.35)
	if environment.background_mode!=Environment.BG_COLOR or sky.material!=null:quit(1);return
	sky.apply(environment,0,12.,1.,1.,direction,.35)
	if environment.background_mode!=Environment.BG_SKY or environment.sky==null:quit(2);return
	var original:=environment.sky
	var horizon0:Color=sky.material.get_shader_parameter("horizon_sky")
	sky.apply(environment,1,12.,1.,1.,direction,.35)
	if environment.sky!=original or sky.material.get_shader_parameter("horizon_sky")==horizon0:quit(3);return
	sky.apply(environment,-1,12.,1.,1.,direction,.35)
	if environment.background_mode!=Environment.BG_COLOR:quit(4);return
	sky.apply(environment,0,12.,1.,1.,direction,.35)
	if environment.background_mode!=Environment.BG_SKY or sky.material.get_shader_parameter("horizon_sky")!=horizon0:quit(5);return
	# Cloud cover alone does not distinguish an overcast sky, rain and snow.
	sky.apply(environment,0,12.,1.,1.,direction,1.)
	var overcast:Color=sky.material.get_shader_parameter("upper_sky")
	sky.apply(environment,0,12.,1.,1.,direction,1.,1.,0.)
	var storm:Color=sky.material.get_shader_parameter("upper_sky")
	if storm==overcast or sky.material.get_shader_parameter("daylight")>.1:quit(6);return
	sky.apply(environment,0,12.,1.,1.,direction,1.,1.,1.)
	var winter:Color=sky.material.get_shader_parameter("upper_sky")
	if winter.get_luminance()<=storm.get_luminance():quit(7);return
	sky.apply(environment,0,12.,1.,1.,direction,.35)
	if sky.material.get_shader_parameter("horizon_sky")!=horizon0 or sky.material.get_shader_parameter("daylight")!=1.:quit(8);return
	print("LANDSCAPE_SKY_MODES_OK atlas→Stone Age→Bronze Age→atlas→Stone Age")
	quit()
