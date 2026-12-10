extends RefCounted

static var particle_material: StandardMaterial3D
static var particle_mesh: QuadMesh

static func prepare() -> void:
	if particle_material:return
	var fade:=Gradient.new();fade.offsets=PackedFloat32Array([0,.28,1]);fade.colors=PackedColorArray([Color(1,1,1,.95),Color(1,1,1,.55),Color(1,1,1,0)])
	var image:=GradientTexture2D.new();image.width=64;image.height=64;image.gradient=fade;image.fill=GradientTexture2D.FILL_RADIAL;image.fill_from=Vector2(.5,.5);image.fill_to=Vector2(1,.5)
	particle_material=StandardMaterial3D.new();particle_material.albedo_texture=image;particle_material.vertex_color_use_as_albedo=true
	particle_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;particle_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	particle_material.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;particle_material.no_depth_test=false;particle_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	particle_mesh=QuadMesh.new();particle_mesh.size=Vector2(.45,.45);particle_mesh.material=particle_material

static func particles(smoke:=false) -> CPUParticles3D:
	prepare()
	var node:=CPUParticles3D.new();node.name="MythicSmoke" if smoke else "MythicFlame";node.mesh=particle_mesh
	node.amount=12 if smoke else 24;node.lifetime=2.8 if smoke else .85;node.preprocess=node.lifetime
	node.direction=Vector3.UP;node.spread=24;node.gravity=Vector3(0,.25,0)
	node.initial_velocity_min=.9 if smoke else 1.0;node.initial_velocity_max=1.6 if smoke else 2.8
	node.scale_amount_min=1.5 if smoke else .45;node.scale_amount_max=3.0 if smoke else 1.3
	node.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE;node.emission_sphere_radius=.3
	var ramp:=Gradient.new();ramp.offsets=PackedFloat32Array([0,.22,.75,1])
	ramp.colors=PackedColorArray([Color(.23,.22,.20,0),Color(.25,.24,.22,.30),Color(.31,.30,.28,.14),Color(.34,.33,.31,0)]) if smoke else PackedColorArray([Color(1,.77,.24,0),Color(1,.57,.10,.9),Color(.78,.20,.035,.65),Color(.38,.09,.025,0)])
	node.color_ramp=ramp;node.add_to_group("mythic_particles");return node

static func fire(size:=1.0) -> Node3D:
	var root:=Node3D.new();root.name="MythicFire";root.scale=Vector3.ONE*size
	root.add_child(particles());var smoke:=particles(true);smoke.position.y=.6;root.add_child(smoke)
	# tule valgus ümbrusele (öösel tugevam) ja hõõguv kuma maapinnal
	var light: OmniLight3D=preload("res://scripts/campfire_light.gd").new();light.name="FireLight";light.position.y=.9;root.add_child(light)
	return root

static func breath(model: Node3D) -> CPUParticles3D:
	var node:=particles();node.name="DragonBreath";node.amount=48;node.lifetime=1.05;node.preprocess=0
	node.position=Vector3(0,4.2,1.3);node.direction=Vector3(0,-.75,1);node.spread=12
	node.initial_velocity_min=12;node.initial_velocity_max=17;node.scale_amount_min=1.3;node.scale_amount_max=3.0
	node.emission_sphere_radius=.12;node.emitting=false;model.add_child(node);return node
