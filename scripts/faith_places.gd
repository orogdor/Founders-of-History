extends RefCounted
## Original civic landmarks. As with the Story Circle, +Z is the public approach.
## Build once per type and LOD; a whole distant building is one draw surface.
const Mason = preload("res://scripts/culture_venues.gd")
const TYPES := ["sacred_site", "shrine", "faith_school"]
static var cache := {}

static func create(kind: String) -> Node3D:
	var root := Node3D.new()
	var model := MeshInstance3D.new()
	model.name = "Faith_" + kind
	model.mesh = mesh_for(kind, false)
	root.add_child(model)
	return root

static func mesh_for(kind: String, miniature: bool) -> ArrayMesh:
	var key := kind + ("_map" if miniature else "")
	if not cache.has(key):
		var b := Mason.new()
		b.material_age = TYPES.find(kind)
		b.map_scale = miniature
		match kind:
			"sacred_site": stone_ring(b)
			"shrine": sun_shrine(b)
			"faith_school": scribes(b)
			_: return null
		cache[key] = b.bake()
	return cache[key]

static func stone_ring(b: Mason) -> void:
	# Leave the opening facing the procession. A forked oak and ochre bands
	# sit behind the offering fire, not in the road to the front of the site.
	b.disk("soil", Vector3.ZERO, 3.67, .10, .45, 12, 1., 1., .04)
	for i in range(1,10):
		var angle := TAU * i / 10.
		var p := Vector3(sin(angle), 0, cos(angle)) * 3.02
		var h := 1.45 + .22 * cos(i * 3.6) + .58 * (1. - cos(angle))
		b.disk("raw", p, .57, h, h + .32, 5, .82, .64, .09)
		if not b.map_scale:
			b.disk("clay", p, .45, h*.73, .13, 5, .82, .98, .09)
			b.disk("ashlar", p, .43, h*.8, .065, 5, .82, .98, .09)
	b.bar("oak", Vector3(0, -.18, -.85), Vector3(0, 3.65, -1.02), .64, .56)
	for side: float in [-1,1]:
		var elbow := Vector3(side * 1.13, 3.12, -1.)
		b.bar("oak", Vector3(0, 2.25, -1.), elbow, .27, .33)
		b.bar("beam", elbow, elbow + Vector3(side*.31,1.19,.13), .19, .23)
		if not b.map_scale:
			b.bar("oak", elbow, elbow+Vector3(-side*.16,.71,-.25), .14, .14)
			b.banner("cloth", elbow.x, 3., -.91, .42, .94)
			for i in 3:
				b.box("reed", Vector3(0, 1.24 + i*.12, -.87), Vector3(.69,.065,.63))
	b.disk("raw", Vector3(0,0,.92), .92, .35, .59, 8, 1., .91)
	b.disk("dark", Vector3(0,0,.92), .72, .41, .07, 8)
	b.disk("ember", Vector3(0,0,.92), .51, .87, .49, 7, .83, .21)
	if not b.map_scale:
		b.arc("ashlar", Vector3(0,0,.92), .92, .20, .33, .54, 0, TAU, 15)
		for i in 7:
			var a := TAU * i / 7.
			b.disk("light", Vector3(cos(a)*.3,0,.92+sin(a)*.3), .16, .86+.12*cos(3*a), .40, 4, .94, .05)

static func sun_shrine(b: Mason) -> void:
	# A stepped Bronze Age terrace with an open, four-post canopy.
	b.box("raw", Vector3(0,-.07,-.24), Vector3(7.86,.82,6.36))
	b.box("clay", Vector3(0,.47,-.24), Vector3(7.43,.30,5.92))
	b.box("ashlar", Vector3(0,.71,-.24), Vector3(7.11,.22,5.57))
	b.stairs("raw", 0, 4.1, 3.06, 4, .205, .42)
	for side: float in [-1,1]:
		for z: float in [-2.08,1.48]:
			var p := Vector3(side*2.53,0,z)
			b.disk("raw", p, .57, 1.18, .43, 6)
			b.disk("cloth", p, .32, 3.87, 2.74, 8, 1., 1.12)
			b.disk("gold", p, .5, 3.86, .28, 8, 1., 1.12)
			if not b.map_scale:
				b.disk("beam", p, .39, 1.35, .2, 8)
				b.disk("gold", p, .40, 1.46, .10, 8)
		if not b.map_scale:
			b.banner("blue", side*2.52, 3.66, 1.94, .83, 1.69)
			b.disk("dark", Vector3(side*2.59,0,2.44), .28, 1.47, .69, 6, 1., .65)
			b.disk("gold", Vector3(side*2.59,0,2.44), .33, 1.61, .19, 8, 1., 1.35)
			b.disk("ember", Vector3(side*2.59,0,2.44), .29, 1.96, .37, 6, 1., .08)
	b.box("oak", Vector3(0,3.98,-.28), Vector3(6.52,.38,4.83))
	b.box("blue", Vector3(0,4.11,-.28), Vector3(6.65,.18,4.96))
	b.hip("reed", Vector3(0,4.25,-.28), 7.41, 5.85, 1.52, 2 if b.map_scale else 6)
	b.box("gold", Vector3(0,5.84,-.28), Vector3(2.13,.14,.31))
	b.disk("gold", Vector3(0,0,-.28), .26, 6.62, .75, 6, 1., .12)
	b.box("clay", Vector3(0,1.35,-1.47), Vector3(2.31,1.10,1.14))
	b.box("gold", Vector3(0,1.99,-1.47), Vector3(2.47,.19,1.37))
	if not b.map_scale:
		b.rosette("gold", Vector3(0,3.73,2.31), .54, 12, 1.05)
		b.rosette("light", Vector3(0,3.73,2.33), .26, 8, 1.0)

static func scribes(b: Mason) -> void:
	# A longer tile roof, writing portico and raised lantern distinguish the
	# school from the bronze shrine even on the campaign map.
	b.box("raw", Vector3(0,-.07,-.64), Vector3(9.30,.78,6.89))
	b.box("ashlar", Vector3(0,.41,-.64), Vector3(9.04,.21,6.67))
	b.stairs("ashlar", 0, 4.23, 3.85, 3, .17, .54)
	b.box("ashlar", Vector3(0,2.12,-1.58), Vector3(8.06,3.28,4.42))
	b.box("brick", Vector3(0,.92,-1.58), Vector3(8.12,.76,4.5))
	b.box("dark", Vector3(0,1.71,.69), Vector3(1.7,2.42,.16))
	b.box("oak", Vector3(0,1.66,.79), Vector3(1.47,2.21,.09))
	for side: float in [-1,1]:
		for x: float in [1.73,3.81]:
			var p:=Vector3(side*x,0,2.27)
			b.disk("raw", p, .4, .82, .33, 8)
			b.disk("ashlar", p, .27, 3.58, 2.8, 8, 1., .84)
			b.disk("gold", p, .31, 3.47, .15, 8)
			b.box("ashlar", p+Vector3.UP*3.62, Vector3(.8,.22,.78))
		if b.map_scale:continue
		b.banner("blue", side*2.8, 3.71, 2.34, 1.03, 1.31)
		b.bar("gold", Vector3(side*.045,.65,.85), Vector3(side*.045,2.74,.85), .05,.04)
		for z: float in [-2.85,-1.53,-.21]:
			b.box("beam", Vector3(side*4.05,2.47,z), Vector3(.12,1.52,.84))
			b.box("glass", Vector3(side*4.13,2.47,z), Vector3(.07,1.25,.62))
			b.box("gold", Vector3(side*4.17,2.47,z), Vector3(.06,1.28,.05))
		for y: float in [1.15,1.74,2.33]:
			b.box("oak", Vector3(side*2.66,y,.83), Vector3(1.86,.13,.44))
			for j in 6:
				b.box("reed" if j%2 else "clay", Vector3(side*(2.02+j*.24),y+.23,.83), Vector3(.17,.33,.31))
	b.box("brick", Vector3(0,3.83,-.59), Vector3(9.03,.29,6.87))
	b.box("gold", Vector3(0,4.,-.59), Vector3(9.13,.09,7.00))
	b.gable("roof", Vector3(0,4.15,-.59), 9.32, 7.42, 1.64, 2 if b.map_scale else 7)
	b.box("blue", Vector3(0,5.83,-.59), Vector3(2.90,1.29,1.75))
	b.hip("slate", Vector3(0,6.48,-.59), 3.45, 2.26, .85, 2 if b.map_scale else 4)
	if not b.map_scale:
		for x: float in [-.91,0.,.91]:
			b.box("light", Vector3(x,5.96,.31), Vector3(.47,.67,.06))
			b.box("ashlar", Vector3(x,6.32,.37), Vector3(.65,.09,.19))
		b.rosette("gold", Vector3(0,3.77,2.94), .43, 8, 1.)
