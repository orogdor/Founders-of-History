extends RefCounted
## Reverse indexes built from the same requirements the city and the
## recruitment menus use. UI filters must never change those requirements.
const Rules=preload("res://scripts/research_rules.gd")
const Path=preload("res://scripts/research_path.gd")
const Econ=preload("res://data/economy.json")
const Placement=preload("res://scripts/city_build_rules.gd")
const Build=Placement.DATA
const Market=preload("res://scripts/market_access.gd")
const Exchange=preload("res://scripts/merchant_exchange.gd")
const Reforms=preload("res://data/production_reforms.json")
const Period=preload("res://scripts/house_period_styles.gd")
const Art=preload("res://scripts/envelope_cards.gd")
const DATA=Rules.DATA
const BRANCHES:={"era":"Milestones","town":"Housing & towns","food":"Food & farming","cloth":"Clothing","trade":"Trade & travel","learning":"Learning & culture","industry":"Materials & industry","security":"Defence"}
const AGE_NAMES:=["Stone Age","Bronze Age","Iron Age","Middle Ages","Renaissance","Industrial Age","Modern Age"]
const EXTRA:={
	"settlement":"Recruit settlers and found new cities. Families can build on offered plots.",
	"stone_tools":"Basic housing is available from the start. Timber joints improve building speed later.",
	"bronze":"New house plans, looms, tanneries and local exchanges.",
	"iron":"New urban homes, taverns, orchards and dye gardens. Trade and culture still depend on local buildings.",
	"iron_markets":"Merchant houses can supply households. Families may add a floor in a town of 24 or more if the plot, savings and materials allow it.",
	"philosophy":"A theater also needs a market. Staff it to host performances.",
	"commerce":"Markets connect households to supplies. Trade routes need accessible partners.",
	"shipbuilding":"Coastal travel requires access to the sea.",
	"navigation":"Sea routes may extend two tiles from land.",
	"ocean_sailing":"Open sea crossings become possible.",
	"stone_crafts":"National productivity gains 10 percentage points.",
	"bronze_crafts":"Workplaces advance to the bronze production level.",
	"iron_crafts":"Workplaces advance to the iron production level.",
	"medieval_crafts":"Workplaces advance to the medieval production level.",
}
const MATERIAL_NAMES:={"clay": "Clay", "weave": "Wattle", "stone": "Fieldstone", "wood": "Logs", "bamboo": "Bamboo", "turf": "Turf", "mudbrick": "Mud brick", "cutstone": "Dressed stone", "plank": "Boarding", "cyclopean": "Cyclopean masonry", "fresco": "Fresco", "limestone": "Limestone", "stave": "Staves", "prestigePlaster": "Palace plaster", "brick": "Brick", "plaster": "Plaster", "halftimber": "Half-timbering", "marble": "Marble", "reticulatum": "Reticulate masonry", "romanbrick": "Flat brick"}
const Portraits=preload("res://scripts/research_portraits.gd")
var buildings:Dictionary={}
var units:Dictionary={}
var children:Dictionary={}
var reforms:Dictionary={}
var initial:Array=[]
var market_goods:Dictionary={}
var recipes:Dictionary={}
var words:Dictionary={}
var indexed_locale:=""

func _init()->void:
	for id:String in DATA.data.techs:
		buildings[id]=[]
		units[id]=[]
		children[id]=[]
		market_goods[id]=[]
		recipes[id]=[]
	for id:String in DATA.data.techs:
		for parent:String in Path.parents(id)+DATA.data.techs[id].get("oneOf",[]):
			if id not in children[parent]:children[parent].append(id)
	for entry:Dictionary in Reforms.data:reforms[entry.id]=entry
	for kind:String in Econ.data.buildings:
		var age:=int(Build.data.age[kind])
		var key:String=DATA.data.build_tech.get(kind,"")
		if not key.is_empty():buildings[key].append(kind)
		if key.is_empty() or int(DATA.data.techs[key].age)<age:
			if age==0:initial.append(kind)
			else:buildings[DATA.data.era_ids[age]].append(kind)
	for kind:String in Econ.data.troops:
		# Early cavalry is retained only for old saves and cannot be recruited.
		if kind=="bronze_cavalry":continue
		var age:=int(Econ.data.troops[kind].get("age",0))
		var key:=Placement.Availability.unit_discovery(kind)
		if not key.is_empty():units[key].append(kind)
		if age>0 and (key.is_empty() or int(DATA.data.techs[key].age)<age):
			units[DATA.data.era_ids[age]].append(kind)

	# Market eligibility is an existing age rule, independent of building
	# unlocks. Group the first age with the other starting information.
	for product:String in Market.DATA.data.goods:
		var age:=int(Market.DATA.data.goods[product].age)
		var entry:String=DATA.data.era_ids[age] if age>0 else "stone_tools"
		market_goods[entry].append(product)
		if Market.LINES.has(product):recipes[entry].append(product)

static func affected(id:String)->Array:
	var t:Dictionary=DATA.data.techs[id]
	if t.has("venue"):return [t.venue]
	if t.has("upperBonus"):return ["house"]
	if t.has("hideBonus"):return ["tailor","tannery"]
	if t.has("exchangeSpace"):
		return Exchange.EXCHANGE_SITES.filter(func(k):return Build.data.age[k]<=t.age)
	if t.has("buildTargets"):return t.buildTargets
	return t.get("targets",[]) if t.has("portrait") or t.has("artBuilding") else []

# Reverse lookup for the building inspector. Cache only the immutable
# associations, never a particular owner's completion or queue state.
static var related:Dictionary={}

static func for_building(kind:String)->Array:
	if related.is_empty():
		for site:String in Econ.data.buildings:
			var topics:=[]
			var access:String=DATA.data.build_tech.get(site,"")
			var age:=int(Build.data.age[site])
			if age>0 and age<=Rules.MAX_AGE and (access.is_empty() or DATA.data.techs[access].age<age):
				topics.append(DATA.data.era_ids[age])
			if not access.is_empty() and int(DATA.data.techs[access].age)<=Rules.MAX_AGE:topics.append(access)
			related[site]=topics
		for id:String in DATA.data.techs:
			var t:Dictionary=DATA.data.techs[id]
			if int(t.age)>Rules.MAX_AGE:continue
			for site:String in affected(id)+t.get("targets",[]):
				if related.has(site) and id not in related[site]:related[site].append(id)
	return related.get(kind,[])

static func recipe_line(product:String)->String:
	var recipe:Array=Market.LINES[product]
	var sites:=PackedStringArray()
	for site:String in Market.works(product):
		var place:=name_of(site)
		var age:=int(Build.data.age[site])
		if age>int(Market.DATA.data.goods[product].age):place+=" ("+TranslationServer.translate(AGE_NAMES[age])+")"
		sites.append(place)
	return "%d × %s → %s  ·  %s"%[int(recipe[2]),good(recipe[0]),good(product)," / ".join(sites)]

static func wall_name(key:String)->String:
	return Rules.translated(MATERIAL_NAMES.get(key,Period.label_for(key)))

const IMPACT_NAMES:=["Local refinement","Practical improvement","Major advance","Far-reaching change","Historical turning point"]

static func importance(id:String)->String:
	var rank:=int(DATA.data.techs[id].importance)
	return TranslationServer.translate("Historical importance · %d/5")%rank+"  ·  "+TranslationServer.translate(IMPACT_NAMES[rank-1])

static func price_breakdown(t:Dictionary,game:Dictionary)->String:
	var adjustment:=roundi(Rules.base_cost(t)-float(t.points))
	var text:=TranslationServer.translate("Base %d  ·  Importance %+d")%[roundi(t.points),adjustment]
	var tempo:=float(Rules.TEMPO.get(game.get("tempo","normal"),1.))
	if not is_equal_approx(tempo,1.):text+="  ·  ×"+Rules.point_text(tempo)
	return text

static func art(id:String)->Texture2D:
	if not DATA.data.techs.has(id):return null
	var t:Dictionary=DATA.data.techs[id]
	if t.has("artBuilding"):return Portraits.get_image(t.artBuilding)
	if t.has("finish"):return Art.picture("wallStyle",t.finish)
	if t.has("portrait"):return Portraits.get_image(t.portrait)
	var path:="res://assets/ui/tech/"+id+".webp"
	return load(path) if ResourceLoader.exists(path) else null

static func title(id:String)->String:
	return Rules.translated(DATA.data.techs[id].name) if DATA.data.techs.has(id) else id

static func name_of(kind:String)->String:
	return Rules.translated(Econ.data.buildings[kind].name)

static func good(key:String)->String:
	return Rules.translated(Econ.data.resource_names.get(key,key))

func boost(id:String,r:Dictionary)->String:
	if id not in Rules.EUREKAS:return ""
	if id in r.get("boosted",[]):return tr("Already received")
	if id in r.known:return ""
	if Rules.BUILDING_DISCOVERIES.has(id):
		var places:=PackedStringArray()
		for place:String in Rules.BUILDING_DISCOVERIES[id]:places.append(name_of(place))
		return tr("Complete these buildings in your realm · %s")%" + ".join(places)
	match id:
		"settlement":return tr("Explore at least 45 world tiles.")
		"civics":return tr("Found a second city.")
		"hunting":return tr("Discover game near a town.")
		"fishing":return tr("Discover fish near a town.")
		"agriculture":return tr("Find a living berry patch near a town.")
		"iron":return tr("Find iron ore near a town.")
	return ""

func effects(id:String,paced:bool)->Array:
	var t:Dictionary=DATA.data.techs[id]
	var notes:=[]
	if EXTRA.has(id):notes.append(tr(EXTRA[id]))
	if t.has("unlocks") and (t.has("finish") or t.has("portrait") or t.has("artBuilding") or id in ["learning","writing","literacy","scholasticism"]):
		notes.append(tr(t.unlocks))
	if t.has("buildBonus") and not t.has("portrait") and not t.has("finish"):
		var sites:=PackedStringArray()
		for kind:String in t.buildTargets:sites.append(name_of(kind))
		notes.append(tr("+%d%% construction speed · %s")%[roundi(t.buildBonus*100.),", ".join(sites)])
	if t.has("workBonus") and not t.has("portrait"):
		var sites:=PackedStringArray()
		for kind:String in t.targets:
			if Econ.data.buildings.has(kind):sites.append(name_of(kind))
		notes.append(tr("+%d%% work speed · %s")%[roundi(t.workBonus*100.),", ".join(sites)])
	if Rules.KNOWLEDGE_BONUSES.has(id):notes.append(tr("+%d%% national research")%roundi(Rules.KNOWLEDGE_BONUSES[id]*100.))
	if reforms.has(id):
		var outputs:=PackedStringArray()
		for key:String in reforms[id].outputs:outputs.append(tr("Food") if key=="food" else good(key))
		if paced:notes.append(tr("+%d%% production · %s")%[roundi(reforms[id].bonus*100.),", ".join(outputs)])
		else:notes.append(tr("Production reforms are inactive in this older campaign."))
	if id in DATA.data.era_ids:
		var age:=int(t.age)
		notes.append(tr("House planner · %d wall finishes. Local resources and climate shape the roof.")%Period.wall_choices(age).size())
	if notes.is_empty() and buildings[id].is_empty() and units[id].is_empty():notes.append(Rules.translated(t.get("unlocks","")))
	return notes

static func site_requirement(kind:String)->String:
	match kind:
		"bridge":return TranslationServer.translate("River crossing")
		"harbor":return TranslationServer.translate("Sea coast")
		"dock","fisher":return TranslationServer.translate("Sea or river")
		"watermill":return TranslationServer.translate("Nearby river")
		"windmill":return TranslationServer.translate("Fertile land")
	var deposit:String=Placement.DEPOSIT_TYPES.get(kind,Build.data.good_buildings.get(kind,{}).get("deposit",""))
	if deposit.is_empty():return ""
	var terrain:={"wood":"Forest","ore":"Iron ore","grain":"Fertile land","water":"Fresh water","game":"Wild game"}
	return TranslationServer.translate(terrain[deposit]) if terrain.has(deposit) else good(deposit)

func unit_line(kind:String,id:String)->String:
	var troop:Dictionary=Econ.data.troops[kind]
	var required:=PackedStringArray()
	var age:=int(troop.age)
	if age>int(DATA.data.techs[id].age):required.append(tr(AGE_NAMES[age]))
	var tech:=Placement.Availability.unit_discovery(kind)
	if not tech.is_empty() and tech!=id:required.append(title(tech))
	for facility:String in troop.get("requires",[]):required.append(name_of(facility))
	return Rules.translated(troop.name)+("  ·  "+tr("also needs %s")%", ".join(required) if not required.is_empty() else "")

func building_line(kind:String,id:String,game:Dictionary={})->String:
	var required:=PackedStringArray()
	var age:=int(Build.data.age[kind])
	if age>int(DATA.data.techs[id].age):required.append(tr(AGE_NAMES[age]))
	var tech:String=DATA.data.build_tech.get(kind,"")
	if not tech.is_empty() and tech!=id:required.append(title(tech))
	for other:String in Econ.data.buildings[kind].get("requires",[]):
		if other!="hall" and Econ.data.buildings.has(other):required.append(name_of(other))
	var site:=site_requirement(kind)
	if not site.is_empty():required.append(site)
	if not game.is_empty():
		var successor=Placement.Availability.building_successor(game,0,kind)
		if successor!=null:return name_of(kind)+"  ·  "+tr("Replaced by %s")%name_of(successor)
	var benefit:=Rules.education_label(kind)
	return name_of(kind)+("  ·  "+benefit if not benefit.is_empty() else "")+("  ·  "+tr("also needs %s")%", ".join(required) if not required.is_empty() else "")

func index_terms()->void:
	if indexed_locale==TranslationServer.get_locale() and not words.is_empty():return
	indexed_locale=TranslationServer.get_locale()
	for id:String in DATA.data.techs:
		var t:Dictionary=DATA.data.techs[id]
		var terms:=[id.replace("_"," "),t.name,title(id),tr(BRANCHES[t.branch])]
		terms.append_array(effects(id,true))
		for product:String in market_goods[id]:terms.append(good(product))
		for product:String in recipes[id]:terms.append(recipe_line(product))
		for kind:String in buildings[id]+(initial if id=="stone_tools" else [])+t.get("targets",[])+affected(id):
			if not Econ.data.buildings.has(kind):continue
			terms.append_array([kind.replace("_"," "),name_of(kind),Econ.data.buildings[kind].name,site_requirement(kind)])
			if Econ.data.buildings[kind].has("out"):terms.append(good(Econ.data.buildings[kind].out))
			match kind:
				"weaver":terms.append_array([good("wool_cloth"),good("raw_wool")])
				"pasture":terms.append_array([good("raw_wool"),good("raw_hide")])
				"tailor","tannery":terms.append_array([good("tanned_hide"),good("raw_hide")])
		for kind:String in units[id]:terms.append(Rules.translated(Econ.data.troops[kind].name))
		if id in DATA.data.era_ids:
			for finish:String in Period.wall_choices(int(t.age)):terms.append(wall_name(finish))
		words[id]=" ".join(terms).to_lower()

func filter_ids(age:int,branch:String,query:String,r:Dictionary)->Array:
	var needle:=query.strip_edges().to_lower()
	if not needle.is_empty():index_terms()
	var ids:=[]
	var rank:=branch.trim_prefix("rank").to_int() if branch.begins_with("rank") else 0
	for id:String in DATA.data.techs:
		var t:Dictionary=DATA.data.techs[id]
		if branch!="timeline" and needle.is_empty() and int(t.age)!=age:continue
		if not needle.is_empty() and not words[id].contains(needle):continue
		if rank>0:
			if int(t.importance)!=rank:continue
		elif branch=="ready":
			if id==r.active or id in r.queue or not Rules.tech_block(r,id).is_empty():continue
		elif branch not in ["","timeline"] and t.branch!=branch:continue
		ids.append(id)
	return ids
