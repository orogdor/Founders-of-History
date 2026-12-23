extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Section catalogue, not a plan generator. Dimensions are measured about
## the centreline of each drawn wall. Roads, rooms and collision never move.
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Finishes = preload("res://scripts/envelope_finishes.gd")
const Painted = preload("res://scripts/painted_building_materials.gd")
const Joints = preload("res://scripts/house_wall_joints.gd")

class Section:
	var joint:String
	var foot:float       # total thickness in metres
	var head:float       # total thickness at the wall plate
	var reach:float      # overhang for a detached roof
	var pitch:float      # modifier to the era, roof material and user slider
	var module:float     # painted repeat in model metres
	var lintel:String
	func _init(style:String,a:float,b:float,eave:float,slope:float,repeat:float,cap:String) -> void:
		joint=style
		foot=a
		head=b
		reach=eave
		pitch=slope
		module=repeat
		lintel=cap

	# A wider base needs more frontage for the same clear bay. A long
	# timber return, by contrast, can run further back from the street.
	# Keep the stock notched log house at the original surveyed width.
	func frontage() -> float:
		if joint=="notch":return 1.
		var factor:=1.+(foot-.21)*.51+(.32-reach)*.15+(1.-pitch)*.12
		if joint in ["trestle","jetty","batten","stave"]:factor-=.048
		if joint in ["bay","frame","order","palace"]:factor+=.026
		return clampf(factor,.886,1.128)

	# Proportions of the rear wing of a new, automatically fitted street
	# house. Deep masonry returns stay broader, framed bays can be slender.
	func wing() -> Vector2:
		var breadth:=clampf(.545+foot*.54+(foot-head)*.12,.608,.785)
		var setback:=clampf(.51+(pitch-1.)*.21-(reach-.27)*.11,.45,.56)
		return Vector2(breadth,setback)

# Keep simple and period finishes distinct even when they share the same
# pigment. For example, Roman flat brick has narrow bonded returns while
# industrial brick has recessed bays and a segmental head.
static var sections := {
	"clay":Section.new("cob",.36,.205,.41,.92,1.73,"BeamCap"),
	"weave":Section.new("hurdle",.078,.078,.43,1.06,1.2,"OakRail"),
	"stone":Section.new("rubble",.26,.21,.23,1.04,1.67,"Fieldstone"),
	"wood":Section.new("notch",.071,.071,.39,1.12,1.38,"BeamCap"),
	"bamboo":Section.new("lash",.036,.036,.53,1.18,1.55,"OakRail"),
	"turf":Section.new("bank",.54,.255,.19,.76,1.36,"Heartwood"),
	"mudbrick":Section.new("adobe",.38,.257,.185,.88,2.1,"BeamCap"),
	"cutstone":Section.new("ashlar",.28,.25,.215,.96,2.03,"CaenStone"),
	"plank":Section.new("batten",.156,.156,.35,1.1,1.61,"Heartwood"),
	"cyclopean":Section.new("megalith",.44,.325,.16,.89,2.68,"HewnQuoin"),
	"fresco":Section.new("painted",.233,.21,.31,.93,2.35,"OxidePaint"),
	"limestone":Section.new("dressed",.305,.24,.21,1.01,2.28,"DripSill"),
	"stave":Section.new("stave",.083,.083,.46,1.235,1.3,"BeamCap"),
	"prestigePlaster":Section.new("palace",.31,.27,.325,.86,1.97,"Cornice"),
	"brick":Section.new("bond",.243,.225,.245,1.05,1.84,"Brick"),
	"plaster":Section.new("render",.242,.21,.33,.95,1.91,"Whitewash"),
	"halftimber":Section.new("truss",.19,.224,.44,1.19,1.9,"Heartwood"),
	"marble":Section.new("order",.29,.29,.26,.81,2.62,"Cornice"),
	"reticulatum":Section.new("net",.286,.26,.19,.95,1.83,"Brick"),
	"romanbrick":Section.new("flattile",.273,.26,.205,.92,1.92,"CaenStone"),
	"aegeanStone":Section.new("megalith",.39,.31,.205,.98,1.91,"HewnQuoin"),
	"aegeanSlab":Section.new("ashlar",.32,.27,.23,.90,2.23,"DripSill"),
	"aegeanPlaster":Section.new("bondbeam",.28,.28,.315,.96,2.16,"BeamCap"),
	"aegeanBlue":Section.new("painted",.276,.216,.33,1.03,1.93,"VerdigrisPaint"),
	"aegeanRed":Section.new("palace",.24,.249,.36,1.04,1.55,"OxidePaint"),
	"aegeanFrieze":Section.new("frieze",.282,.262,.275,.93,1.8,"Cornice"),
	"romanTravertine":Section.new("dressed",.24,.217,.22,.91,2.29,"Cornice"),
	"romanBrick":Section.new("flattile",.23,.20,.20,.94,1.72,"Brick"),
	"romanStucco":Section.new("dado",.19,.19,.25,1.,2.08,"CaenStone"),
	"romanRed":Section.new("panel",.208,.19,.30,.88,1.7,"Whitewash"),
	"romanMosaic":Section.new("order",.214,.196,.24,.87,1.6,"DripSill"),
	"norseTimber":Section.new("trestle",.222,.206,.42,1.02,1.79,"BeamCap"),
	"medievalMasonry":Section.new("buttress",.365,.254,.265,1.14,1.8,"HewnQuoin"),
	"medievalLime":Section.new("jetty",.19,.247,.405,1.17,1.76,"Heartwood"),
	"norsePaint":Section.new("stave",.205,.19,.47,1.15,1.47,"OxidePaint"),
	"lappedPine":Section.new("lap",.181,.175,.365,1.055,1.44,"BeamCap"),
	"navalPlank":Section.new("batten",.20,.19,.42,1.06,1.62,"OakRail"),
	"maritimePaint":Section.new("lap",.175,.17,.405,.99,1.55,"VerdigrisPaint"),
	"portBrick":Section.new("quoin",.257,.244,.24,1.115,1.62,"Cornice"),
	"millBrick":Section.new("bay",.273,.262,.216,1.07,1.56,"Brick"),
	"sootBrick":Section.new("bay",.322,.27,.201,.94,1.62,"PressedSteel"),
	"corrugation":Section.new("rib",.15,.15,.29,.90,1.37,"Steel"),
	"castIron":Section.new("cast",.212,.212,.205,.84,1.43,"Iron"),
	"khakiCanvas":Section.new("canopy",.08,.055,.375,1.14,1.75,"OakRail"),
	"boardConcrete":Section.new("slab",.25,.25,.22,.86,2.3,"Whitewash"),
	"darkCladding":Section.new("reveal",.176,.192,.28,.91,1.94,"PressedSteel"),
	"metalTrim":Section.new("frame",.158,.158,.236,.82,1.94,"Steel"),
	"modernCedar":Section.new("fins",.19,.20,.48,1.,1.78,"OakRail"),
}

static func get_section(finish:String) -> Section:
	return sections.get(finish,sections.plaster)

static func residential(plan:Dictionary) -> bool:
	return str(plan.get("id","")).get_slice("@",0) in ["house","courtyard_house","bronze_noble_house","merchant_house","inn","farm","hunter","fisher","dairy"] and plan.get("build","wall")=="wall" and not plan.get("openSite",false)

static func shared(plan:Dictionary,normal:Vector2) -> bool:
	return (absf(normal.x)>.65 and (plan.get("partyFrontage",false) or plan.get("denseRow",false))) or normal.x*float(plan.get("partyWallSide",0))>.65

# Resolve a roof only on automatic plans. A material substitution or an
# extra storey can change the visible wall after the plot was drawn.
const LOW_ROOFS := ["roofTerrace","terrace","flat","earthenShed"]
const ORDINARY_ROOFS := LOW_ROOFS+["gable","hip","norse"]
const ROOF_RISE := {"cold":128., "wet":115., "monsoon":124., "temperate":100., "dry":88.}

static func ordinary_roof(plan:Dictionary) -> bool:
	return not plan.has("courtRoof") and plan.get("roofForm","gable") in ORDINARY_ROOFS

static func needs_pitch(plan:Dictionary,age:int,zone:String) -> bool:
	if age<=0 or not ordinary_roof(plan):return false
	var low:bool=plan.get("roofForm") in LOW_ROOFS
	if plan.get("upper") is Dictionary:
		low=low or plan.upper.get("roofForm") in LOW_ROOFS
	return low and low_form(plan,age,zone).is_empty()

static func low_form(plan:Dictionary,age:int,zone:String) -> String:
	Aside.breathe()
	# A flat deck must suit both the main range and its upper storey.
	if zone!="dry" and not (zone=="temperate" and age==6):return ""
	var walls := [plan.get("wallStyle","")]
	if plan.get("upper") is Dictionary:
		walls.append(plan.upper.get("wallStyle",walls[0]))
	if age in [1,2,3]:
		for wall in walls:
			if wall not in ["clay","mudbrick","aegeanPlaster"]:return ""
		return "earthenShed"
	if age==6:
		for wall in walls:
			if wall not in ["boardConcrete","brick","portBrick","millBrick","sootBrick"]:return ""
		return "roofTerrace"
	return ""

static func fit_cover(plan:Dictionary,age:int,zone:String) -> void:
	Aside.breathe()
	if age in [1,2,3] and preload("res://scripts/historical_roof_profiles.gd").choose(plan,zone):return
	if age<=0 or not ordinary_roof(plan):return
	var form:=low_form(plan,age,zone)
	var cover:String
	var rise:float
	if form=="earthenShed":
		cover="earth"
		rise=55.
	elif form=="roofTerrace":
		cover="membrane"
		rise=75.
	else:
		var wall:=str(plan.get("wallStyle",""))
		var joint:=get_section(wall).joint
		var timber:=joint in ["notch","batten","stave","trestle","truss","jetty","lash","hurdle","lap","fins","reveal"] or wall=="aegeanRed"
		var masonry:=joint in ["megalith","ashlar","dressed","rubble","buttress","slab"]
		var site:=int(plan.get("siteShape",1))
		var wing:bool=site==2 and not plan.get("plotRoof",false)
		if age==3 and zone in ["cold","temperate"] and timber and not plan.get("plotRoof",false) and not attached_row(plan):
			form="norse"
		else:
			form="hip" if zone=="monsoon" or (zone!="cold" and (wing or age==4) and not attached_row(plan)) else "gable"
		rise=float(ROOF_RISE.get(zone,100.))+clampi(site-1,-1,1)*3.
		match age:
			1:cover="roofplank" if timber and zone!="dry" else "reed"
			2:cover="roofplank" if timber else "romanTile"
			3:cover="norseShingle" if timber else "slate" if masonry else "tile"
			4:cover="shingle" if timber else "slate" if masonry else "tile"
			5:cover="corrugation" if zone=="monsoon" or timber else "slate" if masonry else "tile"
			6:cover="metalTrim"
	# A preset or a restored home may have no regional purchase record.
	# Its eaves still need the local rainfall without inventing a wall bill.
	if zone!="temperate" and not plan.has("regionalArchitectureV1"):plan.roofClimate=zone
	else:plan.erase("roofClimate")
	plan.roofForm=form
	plan.roofHeight=rise
	plan.roofMat=cover
	if zone=="temperate":stock_cover(plan,age)
	if plan.roofMat not in ["romanTile","tile"]:plan.erase("renewedTileRoof")
	if plan.get("upper") is Dictionary:
		for key in ["roofForm","roofMat","roofHeight"]:plan.upper[key]=plan[key]

# Local architectural variants of a temperate town house.
static func stock_cover(plan:Dictionary,age:int) -> void:
	Aside.breathe()
	if age<3 or not str(plan.get("id","")).begins_with("house@") or not plan.has("siteShape"):return
	if plan.get("roofForm") not in ["gable","hip","norse","roofTerrace"]:return
	var joint:=get_section(str(plan.get("wallStyle",""))).joint
	var cover:=str(plan.get("roofMat",""))
	var form:=str(plan.get("roofForm",""))
	var rise:=float(plan.get("roofHeight",100.))
	match age:
		3:
			if joint in ["buttress","ashlar","rubble","dressed"]:
				form="gable"
				cover="slate"
				rise=107.
			elif joint in ["jetty","truss","bond"]:
				form="gable"
				cover="tile" if joint=="bond" else "norseShingle"
				rise=114.
			elif plan.get("streetWing",0)!=0 or attached_row(plan):
				form="gable"
				cover="norseShingle"
				rise=104.
		4:
			if joint=="quoin":
				form="gable"
				cover="tile"
				rise=132.
			elif joint in ["batten","notch"]:
				form="gable" if attached_row(plan) else "hip"
				cover="shingle"
				rise=92.
			elif joint in ["dressed","ashlar","rubble"]:
				form="hip"
				cover="slate"
				rise=89.
		5:
			if joint in ["cast","rib","batten","canopy"]:
				form="gable"
				cover="corrugation"
				rise=87.
			elif joint in ["rubble","dressed","ashlar"] and not attached_row(plan):
				form="hip"
				cover="slate"
				rise=103.
		6:
			if joint in ["fins","reveal","frame"]:
				form="gable" if joint!="reveal" else "hip"
				cover="metalTrim"
				rise=84.
	if form==plan.get("roofForm") and cover==plan.get("roofMat") and is_equal_approx(rise,float(plan.get("roofHeight",100.))):return
	plan.roofForm=form
	plan.roofMat=cover
	plan.roofHeight=rise
	if plan.get("upper") is Dictionary:
		for key in ["roofForm","roofMat","roofHeight"]:plan.upper[key]=plan[key]

static func attached_row(plan:Dictionary) -> bool:
	return plan.get("denseRow",false) or plan.get("partyFrontage",false) or not is_zero_approx(float(plan.get("partyWallSide",0.)))


# Select actual authored height maps even for old save palettes which
# otherwise collapse several stone bonds or wall paints to a single finish.
const EXPLICIT := {
	"clay":"designer_atlas-clay","cutstone":"designer_proc-cutstone","bamboo":"designer_atlas-wood",
	"fresco":"designer_proc-fresco","marble":"designer_proc-marble",
	"limestone":"designer_proc-limestone","reticulatum":"designer_proc-reticulatum",
	"romanbrick":"designer_proc-romanbrick","turf":"designer_proc-sod","plank":"designer_proc-plank",
	"prestigePlaster":"plaster","halftimber":"plaster","brick":"designer_proc-brick"
}
static var finishes := {}

static func material(source:StandardMaterial3D,style:String,variation:int) -> StandardMaterial3D:
	Aside.breathe()
	if Finishes.WALLS.has(style):return Finishes.pigment(Finishes.WALLS[style],variation)
	var i := posmod(variation,8)
	var key := [style,i,source.albedo_texture,source.albedo_color,source.vertex_color_use_as_albedo]
	if finishes.has(key):return finishes[key]
	var finish:StandardMaterial3D = source.duplicate()
	# The same UV at every sill and corner, in the editor and after batching.
	finish.uv1_scale = Vector3.ONE
	finish.uv1_offset = Vector3(.173*i,0.,0.)
	finish.uv1_triplanar = false
	if EXPLICIT.has(style):
		finish.albedo_texture = Painted.texture(EXPLICIT[style],i)
		Painted.apply_height(finish,EXPLICIT[style],i)
		finish.albedo_color = Color.WHITE
	if style=="cyclopean":
		finish.albedo_texture = Painted.texture("period_aegeanStone",i)
		Painted.apply_height(finish,"period_aegeanStone",i)
		finish.albedo_color = Color("d9c8b1")
	finish.heightmap_enabled = finish.heightmap_texture!=null
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	if finish.metallic>0.:finish.set_meta("envelope_metal",true)
	finish.resource_name = "Envelope_"+style
	finishes[key] = finish
	return finish


# Apply the batter from the whole storey, including to short wall pieces
# below windows. Otherwise every opening resets the taper and brick bond.
static func mesh(box:BoxMesh,cut:Vector2,pose:Transform3D,span:Dictionary) -> ArrayMesh:
	Aside.breathe()
	var arrays := Joints.miter_arrays(box,cut)
	var vertices:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var section := get_section(span.finish)
	var storey := maxf(.1,span.top)
	var taper := 1. if span.get("flush",false) else section.head/section.foot
	var across := pose.basis.x
	var along := pose.origin.dot(across)
	var slope := box.size.z*.5*(1.-taper)/storey
	for i in vertices.size():
		var vertex := vertices[i]
		var y := vertex.y + pose.origin.y
		var scale := lerpf(1.,taper,clampf(y/storey,0.,1.))
		var n := normals[i]
		var shift := cut.x if vertex.x<0. else cut.y
		vertex.x += shift*signf(vertex.z)*(scale-1.)
		vertex.z *= scale
		vertices[i] = vertex
		var coord := Vector2(along+vertex.x,-y)
		if absf(n.y)>.9:
			coord.y = vertex.z
		elif absf(n.x)>.7:
			coord.x = vertex.z
		else:
			normals[i] = Vector3(n.x,slope,n.z).normalized()
		uv[i] = coord/section.module
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result

# A timber bill does not imply a vertical board facade. Keep boards on
# service bays only. The construction bill and covering stay unchanged.
static func facade(plan:Dictionary,age:int,finish:String,edge:Dictionary={})->String:
	Aside.breathe()
	if age not in [1,2,3] or finish not in ["norseTimber","plank","norsePaint"]:return finish
	var brief:Dictionary=plan.get("proportionsV1",{})
	if not residential(plan) and not plan.get("upperLevel",false):
		if brief.get("form")=="shed" and float(brief.get("area",INF))<=40.:return finish
		if not edge.is_empty() and Plan.workshop(plan):
			if Plan.has_workshop_front(plan,edge):return finish
			var mid:Vector2=edge.a.lerp(edge.b,.5)
			for room in plan.get("rooms",[]).slice(1):
				if not Plan.nearest_wall(mid,Plan.edges(Plan.room_polygon(room)),.5).is_empty():return finish
	var zone:String=plan.get("regionalArchitectureV1",{}).get("climate",plan.get("roofClimate","source"))
	if zone=="cold" or zone=="source" and finish.begins_with("norse"):return "wood"
	if age==3:return "medievalLime"
	return "aegeanPlaster" if age==1 else "romanStucco"
