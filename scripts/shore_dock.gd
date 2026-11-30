extends RefCounted

const HALF_WIDTH := 1.65
const HALF_LENGTH := 6.0
const DECK_HEIGHT := 0.48
static var deck: ArrayMesh

static func mesh() -> ArrayMesh:
	if deck != null:
		return deck
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = preload("res://assets/painted/wood.webp")
	wood.albedo_color = Color("c2a986")
	wood.roughness = 0.92
	var batch := SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	batch.set_material(wood)
	for i in 28:
		var spacing := 2.0 * HALF_LENGTH / 28
		var board := BoxMesh.new()
		board.size = Vector3(2.0 * HALF_WIDTH + sin(i * 4.7) * 0.09, 0.19, spacing - 0.025)
		batch.append_from(board, 0, Transform3D(Basis.IDENTITY, Vector3(0, DECK_HEIGHT - 0.095, (i + 0.5) * spacing - HALF_LENGTH)))
	for side in [-1.0, 1.0]:
		var x := float(side) * (HALF_WIDTH - 0.19)
		var stringer := BoxMesh.new()
		stringer.size = Vector3(0.25, 0.32, 2.0 * HALF_LENGTH)
		batch.append_from(stringer, 0, Transform3D(Basis.IDENTITY, Vector3(x, 0.13, 0)))
		for z in [-5.65, -2.0, 2.0, 5.65]:
			var pile := CylinderMesh.new()
			pile.radial_segments = 7
			pile.rings = 0
			pile.top_radius = 0.15
			pile.bottom_radius = 0.19
			pile.height = 4.8
			batch.append_from(pile, 0, Transform3D(Basis.IDENTITY, Vector3(x, -1.62, z)))
	deck = batch.commit()
	return deck
