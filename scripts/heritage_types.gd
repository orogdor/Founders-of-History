extends RefCounted
## Resolves the house type for a plan: the trade and period give the default,
## climate and the builder's material shift it, and the player's own choices
## in the designer (house type, wall, roof) come last.
const Data=preload("res://data/heritage_houses.json")
const Period=preload("res://scripts/house_period_styles.gd")
const LAST_AGE:=3
## The town with the former shells: --classic-houses
static var active:=not OS.get_cmdline_user_args().has("--classic-houses")

const CONSTRUCTIONS:={
	"clay":"daub","weave":"wattle","stone":"fieldstone","wood":"log","bamboo":"boards","turf":"turf",
	"mudbrick":"mudbrick","cutstone":"ashlar","limestone":"ashlar","marble":"ashlar","plank":"boards","stave":"stave",
	"cyclopean":"fieldstone","fresco":"aegean","prestigePlaster":"aegean","brick":"brick","plaster":"limewash",
	"halftimber":"timberframe","reticulatum":"romanstone","romanbrick":"romanbrick","aegeanStone":"aegeanstone",
	"aegeanPlaster":"aegean","aegeanBlue":"aegean","aegeanFrieze":"aegean","aegeanRed":"aegean","aegeanSlab":"mudplaster",
	"romanBrick":"romanbrick","romanTravertine":"ashlar","romanStucco":"romanplaster","romanRed":"romanplaster","romanMosaic":"romanplaster",
	"norseTimber":"stave","medievalMasonry":"rubble","medievalLime":"limewash","norsePaint":"timberframe"
}
const COVERS:={
	"reed":"reed","thatch":"thatch","bark":"bark","sod":"turf","turf":"turf","plank":"boards","roofplank":"boards","shingle":"shingle",
	"norseShingle":"shingle","tile":"claytile","romanTile":"romantile","slate":"slate"
}

## Controls of the designer that override what the house type brings.
const CHOICES:=["wallStyle","roofForm","roofMat","roofHeight","porch","columns","base"]

static func covers(plan:Dictionary)->bool:
	if not active or plan.get("rooms",[]).is_empty():return false
	var id:=str(plan.get("id",""))
	if id.is_empty() or plan.get("build","wall")=="tower" or plan.get("classicShell",false):return false
	if plan.get("openSite",false) and not plan.has("proportionsV1"):return false
	return age_of(plan)<=LAST_AGE and kind_of(plan) not in ["quay","breakwater","harborcrane","lighthouse","standing_stones","great_fountain","triumphal_arch","dock","palisade","woodgate","gatehouse","stonewall","reinforced_wall","stonetower","watchtower","bridge","field","quarry","claypit","well","theater","story_circle","observatory"]

static func age_of(plan:Dictionary)->int:
	return int(plan.get("proportionsV1",{}).get("age",Period.age_of(str(plan.get("id","")))))

static func kind_of(plan:Dictionary)->String:
	return str(plan.get("proportionsV1",{}).get("kind",str(plan.get("id","")).get_slice("@",0)))

## House types a player can pick in the designer for this period.
static func choices(age:int)->Array:
	var result:=[]
	for name:String in Data.data.types:
		var t:Dictionary=Data.data.types[name]
		if int(t.era)<=age and int(t.era)>=maxi(0,age-1):result.append([name,t.label,int(t.era)])
	# The types of the period itself come before those handed down.
	return result.filter(func(e):return e[2]==age)+result.filter(func(e):return e[2]<age)

## Houses of one street differ, yet a given plan always yields the same type:
## its eaves are part of the plot it was measured for.
static func tone(plan:Dictionary)->int:
	var sum:=int(plan.get("proportionsV1",{}).get("variant",0))
	if plan.get("yard") is Array and plan.has("lotOrigin"):
		for p in plan.yard:sum+=int(roundf(float(p.x)))*3+int(roundf(float(p.y)))*5
	return sum

static func default_type(plan:Dictionary,age:int,variant:int)->String:
	if plan.has("shellType"):return str(plan.shellType)
	var entry:Dictionary=Data.data.buildings[age].get(kind_of(plan),{})
	var name:Variant=entry.get("type",Data.data.fallback[age])
	if name is Array:
		# Two full storeys belong to a town house; huts, cabins and cottages have one.
		if plan.get("upper") is Dictionary and kind_of(plan)=="house":
			var tall:Array=name.filter(func(n):return Data.data.types[n].has("storeys") or Data.data.types[n].roof=="flat")
			if not tall.is_empty():name=tall
		name=name[posmod(tone(plan),name.size())]
	var region:Dictionary=plan.get("regionalArchitectureV1",{})
	return str(Data.data.climates.get(str(region.get("climate","")),{}).get(name,name))

static func chosen_type(plan:Dictionary)->String:
	return str(plan.get("houseType",default_type(plan,age_of(plan),0)))

## Picture of the baked covering or the rendered type for a designer card.
static func card(plan:Dictionary,field:String,value:String)->Texture2D:
	if not covers(plan):return null
	var path:=""
	match field:
		"houseType":path="res://assets/house_designer/types/"+value+".webp"
		"wallStyle","brush":
			var kind:=construction(value,age_of(plan),"")
			if kind!="":path="res://assets/heritage/"+str(preload("res://scripts/heritage_walls.gd").KINDS[kind].outer)+".webp"
		"roofMat":
			var name:=str(COVERS.get(value,"claydeck" if value in ["earth","aegeanSlab"] else ""))
			if name!="":path="res://assets/heritage/"+str(preload("res://scripts/heritage_roofs.gd").COVERS.get(name,{"mat":name}).mat)+".webp"
	return load(path) if path!="" and ResourceLoader.exists(path) else null

static func construction(style:String,age:int,fallback:String)->String:
	if style=="norseTimber" and age<3:return "boards"
	return CONSTRUCTIONS.get(style,fallback)

static func partition(age:int,wall:String)->String:
	if age==0:return "wattle"
	if age==3:return "daub"
	return "daub" if wall in ["daub","split","log","boards"] else "mudplaster" if age==1 else "craticium"

## A wall or roof set by hand, as opposed to the one that came with the plan.
static func picked(plan:Dictionary,field:String)->bool:
	return field in plan.get("shellChoices",[])

static func resolve(plan:Dictionary,age:int,variant:int)->Dictionary:
	age=clampi(age,0,LAST_AGE)
	var data:Dictionary=Data.data
	var entry:Dictionary=data.buildings[age].get(kind_of(plan),{})
	var usual:=default_type(plan,age,variant)
	var name:=str(plan.get("houseType",usual))
	if not data.types.has(name):name=usual
	var spec:Dictionary=data.types[name].duplicate(true)
	# Trade marks belong to the workplace whichever house it moves into.
	if name==usual:
		if name==first(entry.get("type","")) or entry.get("type","") is String:spec.merge(entry,true)
		elif entry.has("marks"):spec.marks=spec.get("marks",[])+entry.marks
	else:
		var kept:=[]
		for mark in entry.get("marks",[]):
			if mark is Dictionary and mark.mark in ["sign","cloths","oven","awning","banner","hoist","chimney","cross"]:kept.append(mark)
		if spec.roof=="flat":kept=kept.filter(func(x):return x.mark not in ["hoist","chimney","cross"])
		spec.marks=spec.get("marks",[])+kept
		for key in ["shop","wares"]:
			if entry.has(key):spec[key]=entry[key]
	spec.name=name
	spec.marks=spec.get("marks",[])
	var region:Dictionary=plan.get("regionalArchitectureV1",{})
	var good:Dictionary=data.goods.get(name,{}).get(str(region.get("wallGood","")),{})
	spec.merge(good,true)
	if not plan.has("houseType") and kind_of(plan)=="house":
		spec.braces=posmod(variant,4)
		if age==3 and spec.has("jetty") and spec.has("storeys") and posmod(variant,5)==3:spec.storeys=[2.4,2.25]
	# Ring walls were daubed wattle or dry stone under thatch, also in the
	# Roman provinces. Sawn frames and tiles belong to straight walls.
	if age>0 and str(plan.rooms[0].get("type","rect"))=="round" and kind_of(plan)!="windmill" and not plan.has("houseType"):
		spec.wall="fieldstone" if region.get("wallGood","")=="stone" else "daub"
		spec.infill=["ffffff","ead5b0","e0c79a"]
		spec.cover="thatch"
		spec.pitch=47.
		spec.roof="pitched"
		spec.storeys=[]
		spec.marks=spec.marks.filter(func(e):return (e.mark if e is Dictionary else e) in ["sign","banner","cloths"])
	if picked(plan,"wallStyle"):
		spec.wall=construction(str(plan.get("wallStyle","")),age,spec.wall)
		spec.upper=spec.wall
		spec.erase("gable")
		spec.wall_picked=plan.get("wallFinishes",[]).is_empty()
	elif not plan.get("wallFinishes",[]).is_empty():spec.wall_picked=false
	if picked(plan,"roofMat"):
		var cover:Variant=COVERS.get(str(plan.get("roofMat","")),null)
		if cover!=null:
			spec.cover=cover
			spec.erase("pitch")
			if spec.roof=="flat":spec.roof="pitched"
		elif plan.get("roofMat","") in ["earth","aegeanSlab"]:spec.roof="flat"
	if picked(plan,"roofForm"):
		match str(plan.get("roofForm","")):
			"flat","earthenShed","roofTerrace":spec.roof="flat"
			"hip":
				spec.roof="pitched"
				spec.ends=["hip","hip"]
				spec.erase("wing_ends")
			"terrace":
				spec.roof="pitched"
				spec.pitch=24.
			"pediment":
				spec.roof="pitched"
				spec.pitch=19.
				spec.ends=["gable","gable"]
			"norse","gable":
				spec.roof="pitched"
				spec.ends=["gable","gable"]
	if spec.roof!="flat" and picked(plan,"roofHeight"):
		var base:float=spec.get("pitch",preload("res://scripts/heritage_roofs.gd").COVERS[spec.cover].pitch)
		spec.pitch=clampf(rad_to_deg(atan(tan(deg_to_rad(base))*float(plan.roofHeight)*.01)),14.,64.)
	if picked(plan,"porch") and not plan.get("upperLevel",false):
		spec.marks=spec.marks.filter(func(e):return str(e.mark if e is Dictionary else e) not in ["portico","pentice"])
		if plan.get("porch","none")!="none":
			var kind:String={"minoan":"minoan","tuscan":"tuscan","doric":"tuscan","ionic":"tuscan"}.get(str(plan.get("columns","post")),"timber")
			spec.marks.append({"mark":"portico","column":kind,"top":"flat" if spec.roof=="flat" else "pent","n":4,"share":1.,"reach":1.5,"cover":"boards" if spec.roof=="flat" else spec.cover})
			if plan.porch=="all":spec.marks.append({"mark":"veranda","column":kind})
	if picked(plan,"base") and not plan.get("upperLevel",false) and plan.get("base","none")!="none":spec.marks.append({"mark":"plinth","steps":plan.base=="steps"})
	if plan.get("upperLevel",false):
		spec.wall=spec.get("upper",spec.wall)
		spec.window="lattice" if spec.get("window","")=="slit" and age==3 and kind_of(plan)!="keep" else spec.get("window","")
	if plan.get("upperLevel",false) or plan.get("upper") is Dictionary:spec.storeys=[]
	var tints:={}
	for cover:String in spec.get("covers_tint",{}):
		var list:Array=spec.covers_tint[cover]
		tints[cover]=Color(str(list[posmod(variant*3+1,list.size())]))
	if not tints.has(spec.cover):tints[spec.cover]=[Color(1,1,1),Color(.95,.92,.86),Color(1.04,1.,.94)][posmod(variant,3)]
	spec.tints=tints
	return spec

static func first(v:Variant)->String:
	return str(v[0]) if v is Array else str(v)
