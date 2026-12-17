extends RefCounted
## Detail-map presentation of an active commissioned kit. The garments and
## their dyes come from the recruit's saved pattern, mounted on a wooden form.
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Workshop=preload("res://scripts/workshop_motion.gd")
const MatchSetup=preload("res://scripts/match_setup.gd")
const Layers=preload("res://scripts/wardrobe_issue.gd")
const STAND:=&"equipment_fitting_stand"
static var timber: Mesh
static var items: Dictionary={}

static func wooden_form() -> Mesh:
	if timber==null:
		var frame:=Workshop.new()
		frame.box("oak",Vector3(0,.82,0),Vector3(.09,1.58,.075))
		frame.box("oak",Vector3(0,.048,0),Vector3(.65,.069,.11))
		frame.box("oak",Vector3(0,.046,0),Vector3(.11,.072,.46))
		frame.box("oak",Vector3(0,1.40,0),Vector3(.47,.081,.083))
		frame.round_piece("endgrain",Vector3(0,1.66,0),.081,.067,.12)
		timber=frame.bake()
	return timber

## Sleeves hang from the form's shoulders. The static result is shared by
## every workshop; the original skinned uniform remains on the recruit.
static func hanging_mesh(source: Mesh) -> Mesh:
	if source.get_aabb().size.x<.72 or source.get_surface_count()!=1:return source
	var arrays:=source.surface_get_arrays(0)
	var positions: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	for i in positions.size():
		var vertex:=positions[i]
		var side:=signf(vertex.x)
		var drop:=smoothstep(.19,.42,absf(vertex.x))*smoothstep(1.13,1.30,vertex.y)
		var turn:=Basis(Vector3.BACK,-side*drop*.99)
		var shoulder:=Vector3(side*.19,1.46,0.)
		positions[i]=shoulder+turn*(vertex-shoulder)
		normals[i]=(turn*normals[i]).normalized()
	arrays[Mesh.ARRAY_VERTEX]=positions
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_BONES]=null
	arrays[Mesh.ARRAY_WEIGHTS]=null
	arrays[Mesh.ARRAY_TANGENT]=null
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

static func item_mesh(piece: Dictionary,era: int) -> Mesh:
	var id:=str(piece.id)
	if not items.has(id):
		var variant:=Tailor.variant(era,"male",id)
		if variant.is_empty():return null
		var scene:=Tailor.HC.packed(Tailor.DIR+str(variant.file))
		if scene==null:return null
		var source:=scene.instantiate()
		var meshes:=source.find_children("*","MeshInstance3D",true,false)
		items[id]=hanging_mesh(meshes[0].mesh) if not meshes.is_empty() else null
		source.free()
	return items[id]

static func add_piece(parent: Node3D,piece: Dictionary,era: int) -> void:
	var mesh:=item_mesh(piece,era)
	if mesh==null:return
	var part:=MeshInstance3D.new()
	part.name=str(piece.id)
	part.mesh=mesh
	part.material_override=Tailor.material_for(piece.f,"main",null,Tailor.brush_plate(Tailor.variant(era,"male",piece.id)))
	parent.add_child(part)
	if piece.f.has("crest") or piece.f.has("helmet_front"):Tailor.Relief.fit(part,piece.f)
	if piece.f.has("armour_forge"):Layers.ArmourForge.fit(part,piece.f)

static func show(figure: Node3D,job: Dictionary,working: bool) -> void:
	var stand: Node3D=figure.get_meta(STAND) if figure.has_meta(STAND) else null
	if not working or not Workshop.near_camera(figure,Vector3.UP*.15):
		if stand!=null:stand.hide()
		return
	var ratio:=float(job.get("progress",0.))/maxf(.001,float(job.get("equipmentWork",0.)))
	var stage:=0 if ratio<.45 else 1 if ratio<.80 else 2
	if stand!=null:
		stand.show()
		if is_same(stand.get_meta("order"),job) and int(stand.get_meta("stage"))==stage:return
		for child in stand.get_children():child.free()
	else:
		stand=Node3D.new()
		stand.name="FittingStand"
		figure.add_child(stand)
		stand.scale=Vector3.ONE/maxf(.01,figure.scale.x)
		stand.position=Vector3(.52,0,.28)
		stand.rotation.y=-.22
		figure.set_meta(STAND,stand)
	stand.set_meta("order",job)
	stand.set_meta("stage",stage)
	var base:=MeshInstance3D.new()
	base.mesh=wooden_form()
	stand.add_child(base)
	var kind:=str(job.kind)
	var era:=Layers.era_of(kind)
	Tailor.data()
	var outfit:=Tailor.Wardrobe.military(kind,era,MatchSetup.tint(int(job.team)),str(job.get("kitIssue","standard")),str(job.get("grade","standard")),job.get("kitPattern",{}))
	# Only the outer visible body piece belongs on the form. A full inner
	# mannequin would intersect the ordered jacket at collars and sleeves.
	var body: Dictionary={}
	var head: Dictionary={}
	for slot: String in ["shirt","torso","outer","armor","cuirass"]:
		for item: String in outfit.pieces:
			if Tailor.Wardrobe.BOOK.data.items.get(item,{}).get("slot","")==slot:body=outfit.pieces[item]
		if stage==0 and not body.is_empty():break
	for item: String in outfit.pieces:
		if Tailor.Wardrobe.BOOK.data.items.get(item,{}).get("slot","")=="head":head=outfit.pieces[item]
	if not body.is_empty():add_piece(stand,body,era)
	if stage==2 and not head.is_empty():add_piece(stand,head,era)
