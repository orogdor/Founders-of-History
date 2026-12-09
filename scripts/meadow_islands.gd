extends RefCounted
## Mid-distance meadow silhouettes. A tuft includes stems, seed heads and leaves
## in one surface; it is not a flat flower card or a new simulation object.
const Flora=preload("res://scripts/coastal_flora.gd")
const NAMES:=["meadow_bloom","meadow_gold","meadow_scrub"]
const PALETTES:=[["fff0bf","f6df82","fff7de"],["df9e4b","edca71","e8b44d"],["9a8951","b39a60","c6ae73"]]
static var meshes:Dictionary={}
static var paint:ShaderMaterial

static func mesh_for(kind:String)->Mesh:
	if meshes.has(kind):return meshes[kind]
	var idx:=NAMES.find(kind)
	var builder:=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	if paint==null:
		paint=ShaderMaterial.new()
		paint.shader=Flora.PAINT
		paint.set_shader_parameter("sway",.057)
	builder.set_material(paint)
	var rng:=RandomNumberGenerator.new()
	rng.seed=12371+idx*7829
	for i in 28:
		var theta:=i*2.39996+rng.randf_range(-.21,.21)
		var d:=Vector3(cos(theta),0.,sin(theta))
		var p:=d*sqrt(rng.randf())*Vector3(1.22,0.,.77)
		var ink:=Color("627b37").lerp(Color("ac9b55") if idx>0 else Color("8ba84d"),rng.randf())
		var h:=rng.randf_range(.27,.96)
		var tip:=p+d*(h*.31)+Vector3.UP*h
		Flora.blade(builder,p-Vector3.UP*.15,tip,rng.randf_range(.071,.145),ink)
		if i%2==0:
			Flora.blade(builder,p,tip*.62+p*.38-d*.34, .12, ink.darkened(.16))
	for i in 17:
		var theta:=i*2.39996
		var d:=Vector3(cos(theta),0.,sin(theta))
		var p:=d*sqrt(rng.randf())*Vector3(.96,0.,.70)
		var tip:=p+d*.27+Vector3.UP*rng.randf_range(.74,1.52)
		var gold:=Color(PALETTES[idx][i%3])
		Flora.blade(builder,p-Vector3.UP*.16,tip,.037,Color("858345"))
		if idx==2:
			Flora.reed_plume(builder,tip,d,gold)
		else:
			Flora.head(builder,tip,rng.randf_range(.105,.175),.068,gold)
			if i%3==0:Flora.head(builder,tip-d*.18-Vector3.UP*.10,.088,.048,gold.darkened(.07))
	# A few broken leaves and seed husks sit below the taller silhouettes.
	# Part of the existing mesh surface, so it adds no second draw batch.
	for j in 9:
		var offset:=Vector3(cos(j*2.39996),0.,sin(j*2.39996))
		var at:=offset*sqrt(rng.randf())*Vector3(1.34,0.,.86)+Vector3.UP*.075
		var forward:=offset.rotated(Vector3.UP,rng.randf_range(-.7,.7))*rng.randf_range(.075,.16)
		var flap:=forward.rotated(Vector3.UP,PI*.5)*.37
		var crease:=at+Vector3.UP*.034
		var tint:=Color("8e8050").lerp(Color("b4a171"),rng.randf())
		Flora.triangle(builder, at-forward,at+flap,crease,tint.darkened(.13))
		Flora.triangle(builder, crease,at+flap,at+forward,tint)
		Flora.triangle(builder, at-forward,crease,at-flap,tint)
		Flora.triangle(builder, crease,at+forward,at-flap,tint.lightened(.10))
	var mesh:=builder.commit()
	meshes[kind]=mesh
	return mesh
