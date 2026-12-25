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
		paint.set_shader_parameter("screen_ink",1.)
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
		# Three slim leaves in place of one broad flap keep the same silhouette.
		var wide:=rng.randf_range(.016,.030)
		for k in 3:
			var lean:=d.rotated(Vector3.UP,(k-1)*.55)*(.05+.10*absf(k-1))
			Flora.ribbon(builder,p-Vector3.UP*.15+lean*.4,tip+lean-Vector3.UP*h*.16*absf(k-1),wide,ink.lightened(.04*k),h*.10)
		if i%2==0:
			for k in 2:Flora.ribbon(builder,p,tip*.62+p*.38-d.rotated(Vector3.UP,k*.7-.35)*.34,.026,ink.darkened(.16),h*.12)
	for i in 17:
		var theta:=i*2.39996
		var d:=Vector3(cos(theta),0.,sin(theta))
		var p:=d*sqrt(rng.randf())*Vector3(.96,0.,.70)
		var tip:=p+d*.27+Vector3.UP*rng.randf_range(.74,1.52)
		var gold:=Color(PALETTES[idx][i%3])
		Flora.ribbon(builder,p-Vector3.UP*.16,tip,.0085,Color("858345"),0.0,2,false)
		if idx==2:
			Flora.reed_plume(builder,tip,d,gold)
		else:
			# Several flowers share a stem instead of one wide disc.
			for k in 4:
				var arm:=d.rotated(Vector3.UP,k*2.1)*(.0 if k==0 else rng.randf_range(.06,.13))
				var at:=tip+arm-Vector3.UP*arm.length()*.55
				if k>0:Flora.ribbon(builder,tip-d*.03-Vector3.UP*.14,at,.0055,Color("7d8445"),0.0,2,false)
				Flora.bloom(builder,at,rng.randf_range(.042,.066),gold,Color("a97a2b") if idx==0 else Color("6f4a22"),theta+k)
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
