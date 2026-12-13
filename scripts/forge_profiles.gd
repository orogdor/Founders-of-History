extends RefCounted
## Style references, not replicas or technology unlocks. A shape can be
## borrowed only when the currently selected simulation cut supports it.
const RULES = preload("res://scripts/wardrobe_issue.gd")
const PROFILE_FILTERS := {"all":"All design templates","history":"Historical inspiration","myth":"Mythic inspiration"}
const MYTHIC: Array[String] = ["horned","winged","staghorn","tide","dawn_wing","night_oath"]
const HELMS := {
	"open_bronze":["Open bronze bowl","dome","cheeks",{"height":42,"neck":57}],
	"greek":["Corinthian-inspired","dome","corinthian",{"opening":62,"v_opening":62,"neck":72,"rounding":60}],
	"crested":["Crested bronze","dome","cheeks",{"ornament":"brush","size":48}],
	"peak":["Forward peaked bronze","phrygian","open",{"height":66}],
	"riveted":["Riveted iron bowl","dome","cheeks",{"height":42,"neck":67}],
	"spangen":["Segmented nasal helmet","segmented","nasal",{"height":56}],
	"nordic":["Nordic spectacle helmet","dome","spectacles",{"opening":58,"v_opening":56,"rounding":88}],
	"norman":["Conical nasal helmet","cone","nasal",{"height":69,"neck":39}],
	"brim":["Wide brim field helmet","brim","open",{"width":69,"neck":45}],
	"great":["Flat top great helm","barrel","slit",{"width":52,"opening":66,"v_opening":43}],
	"pointed":["Pointed visor helmet","bascinet","beak",{"height":65,"neck":58,"v_opening":48}],
	"swept":["Swept sallet","sallet","lower_mask",{"height":50,"neck":77}],
	"morion":["High comb morion","comb","open",{"height":60}],
	"attic_guard":["Attic guard","attic","aegis",{"brow":"meander","nape":"lames","height":55,"neck":52,"ornament":"brush","size":39}],
	"ember_watch":["Ember watch","fluted","arched",{"brow":"rope","nape":"mail","height":66,"metal_tone":"dark","opening":65,"nose_drop":64}],
	"north_wind":["North wind","fluted","arched",{"brow":"sunburst","nape":"scales","ornament":"tail","size":36}],
	"raven_guard":["Raven guard","dome","spectacles",{"brow":"raven","nape":"mail","ornament":"ridge","size":19,"angle":53,"opening":58,"rounding":83,"nose_drop":53,"neck":65,"polish":51,"metal_tone":"dark","trim_tone":"brass"}],
	"vault":["Vaulted knight","sugarloaf","bellows",{"brow":"laurel","nape":"lames","grille":"diamond","opening":58,"bevor":61}],
	"lobster":["Rider's neck plates","lobster","cheeks",{"brow":"rope","nape":"lames","height":47}],
	"tide":["Tide watcher (mythic)","sugarloaf","arched",{"brow":"sunburst","sides":"fins","ornament":"plume","metal_tone":"cool","size":43,"side_size":45}],
	"horned":["Horned guardian (mythic)","","",{"sides":"horns","size":47,"angle":53}],
	"winged":["Winged sentinel (mythic)","","",{"sides":"wings","size":41,"angle":69}],
	"staghorn":["Forest spirit (mythic)","","",{"sides":"antlers","size":43,"angle":54}],
}
const ARMOURS := {
	"light":["Travelling cut",{"chest_width":44,"chest_curve":43,"left_count":0,"hem_length":35,"hem_count":0}],
	"clean":["City watch coat",{"chest_width":49,"left_width":42,"left_angle":47,"left_count":1,"hem_length":44,"hem_count":1}],
	"wide":["Broad guard cut",{"chest_width":58,"chest_curve":61,"left_width":71,"left_height":65,"left_count":3,"hem_length":59,"hem_count":3}],
	"long":["Long layered cut",{"left_count":2,"left_width":54,"hem_length":78,"hem_flare":58,"hem_count":4,"hem_overlap":63}],
	"asym":["Asymmetric field kit",{"mirror":false,"left_width":63,"left_height":58,"left_count":3,"right_width":42,"right_count":1,"hem_length":50}],
	"forest_path":["Forest path",{"chest_style":"crosswrap","left_shape":"mantle","left_count":1,"left_width":39,"left_height":42,"hem_shape":"rider","hem_count":1,"hem_length":68,"collar_style":"shawl","buckle_style":"lozenge","border_style":"braid","cloth_tint":"forest","polish":33}],
	"sun_guard":["Sun guard",{"chest_style":"chevron","left_shape":"crested","left_count":3,"left_width":66,"left_height":70,"hem_shape":"pennon","hem_count":2,"hem_length":48,"collar_style":"gorget","buckle_style":"round","border_style":"frets","cloth_tint":"ochre","polish":66}],
	"town_livery":["Town retainer",{"chest_style":"brigandine","left_shape":"square","left_count":2,"left_width":40,"left_height":36,"hem_shape":"rider","hem_count":1,"hem_length":54,"buckle_style":"lozenge","border_style":"vine","cloth_tint":"navy","polish":48}],
	"dawn_wing":["Dawn wing (mythic)",{"left_shape":"gryphon","left_count":2,"left_width":62,"left_height":76,"hem_shape":"pointed","hem_count":3,"hem_length":64,"collar_style":"fan","buckle_style":"rose","border_style":"runes","cloth_tint":"forest","mythic":true,"polish":80}],
	"night_oath":["Night oath (mythic)",{"chest_style":"crosswrap","mirror":false,"left_shape":"gryphon","left_count":2,"left_width":76,"left_height":60,"right_shape":"crested","right_width":46,"right_count":1,"hem_shape":"pennon","hem_count":3,"hem_length":70,"collar_style":"gorget","border_style":"runes","cloth_tint":"charcoal","mythic":true,"polish":34}],
}
static func filter_match(id: String, filter_id: String) -> bool:
	return filter_id=="all" or (id in MYTHIC)==(filter_id=="myth")

static func armour_options(cut: String, filter_id: String="all") -> Array:
	if not RULES.ArmourForge.supports(cut):return []
	var result: Array=[]
	for id: String in ARMOURS:
		if not filter_match(id,filter_id):continue
		var shape: Dictionary=ARMOURS[id][1]
		if shape.has("chest_style") and shape.chest_style not in RULES.ArmourForge.chest_styles(cut):continue
		if shape.has("left_shape") and shape.left_shape not in RULES.ArmourForge.shoulder_shapes(cut):continue
		if shape.has("hem_shape") and shape.hem_shape not in RULES.ArmourForge.hem_shapes(cut):continue
		result.append(id)
	return result

static func helmet_options(cut: String, filter_id: String="all") -> Array:
	var result: Array=[]
	for id: String in HELMS:
		if not filter_match(id,filter_id):continue
		var recipe: Array=HELMS[id]
		var material: String=RULES.PATTERNS.data.items.get(cut,{}).get("f",{}).get("mat","")
		if id in ["open_bronze","greek","crested","peak"] and material!="bronze":continue
		if id=="riveted" and cut!="mil_iron_riveted_helm":continue
		if id in ["nordic","norman","spangen"] and cut=="mil_iron_riveted_helm":continue
		if id=="morion" and cut!="mil_morion":continue
		if id=="raven_guard" and cut!="mil_spangenhelm":continue
		if not str(recipe[1]).is_empty() and recipe[1] not in RULES.HelmetFront.crowns(cut):continue
		if not str(recipe[2]).is_empty() and recipe[2] not in RULES.HelmetFront.options(cut):continue
		if recipe[3].has("sides") and recipe[3].sides not in RULES.HelmetFront.ornaments(cut):continue
		result.append(id)
	return result

static func labels(table: Dictionary) -> Dictionary:
	var result: Dictionary={}
	for id: String in table:result[id]=table[id][0]
	return result

static func helmet(spec: Dictionary,cut: String,id: String) -> Dictionary:
	if id not in helmet_options(cut):return spec
	var next:=spec.duplicate(true)
	var recipe: Array=HELMS[id]
	var shape: Dictionary=recipe[3].duplicate(true)
	if not str(recipe[1]).is_empty():shape.crown=recipe[1]
	if str(recipe[1]).is_empty():
		# A mythological ornament can decorate a player's existing helmet
		# without replacing her authored face or crown profile.
		var old: Dictionary=next.get("forge_helmet",{}).duplicate(true)
		if old.get("ornament","none") in RULES.HelmetFront.MYTHIC:old.erase("ornament")
		old.merge(shape,true);shape=old
	if not str(recipe[2]).is_empty():next.helmet_front=recipe[2]
	next.head=cut
	next.forge_helmet=shape
	return next

static func armour(spec: Dictionary,cut: String,id: String) -> Dictionary:
	if id not in armour_options(cut):return spec
	var next:=spec.duplicate(true)
	var shape: Dictionary=RULES.ArmourForge.defaults(cut)
	for key: String in ["cloth_tint","edge_tint","polish"]:
		if key in spec.get("armour_forge",{}):shape[key]=spec.armour_forge[key]
	shape.merge(ARMOURS[id][1],true)
	var drapes: Dictionary={"sun_guard":["kite",35],"dawn_wing":["twin",48],"town_livery":["fork",65]}
	if drapes.has(id) and drapes[id][0] in RULES.ArmourForge.drape_styles(cut):
		shape.drape_style=drapes[id][0]
		shape.drape_length=drapes[id][1]
	if id=="dawn_wing":
		shape.chest_style="ribbed" if "ribbed" in RULES.ArmourForge.chest_styles(cut) else "lamellar"
	next.body=cut;next.armour_forge=shape
	return next
