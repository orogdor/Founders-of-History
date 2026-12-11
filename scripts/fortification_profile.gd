extends RefCounted
## Shared dimensions for drawing, navigation, rendering and guards.
const WALLS=["palisade","stonewall","reinforced_wall"]
const TOWERS=["watchtower","stonetower"]
const GATES=["woodgate","gatehouse"]
const TYPES=WALLS+TOWERS+GATES
const TIMBER_SMALL=3
const ERA_NAMES=["Palktara","Pronksiaja kivikindlustus","Rooma kindlustus","Keskaegne kindlustus","Suurtükivall","Tööstusaja kaitserajatis","Moodne kaitserajatis"]

static func angle(b: Dictionary) -> float:
	return float(b.get("buildingRotationV228",b.get("wallAngleV175",PI/2 if b.get("wallAxis",false) else 0)))

static func span(b: Dictionary) -> float:
	# The gate model has a fixed passage even when a short wall was converted.
	if b.get("type","") in GATES:return 14.0 if b.get("extendedPalisadeV166",false) else 7.0
	return maxf(.1,float(b.get("palisadeSpanV167",14.0 if b.get("extendedPalisadeV166",false) else 7.0)))

static func depth(b: Dictionary) -> float:
	return 2.35 if b.get("type","")=="palisade" and int(b.get("woodFortTierV1757",1))==2 else 1.1

static func era(b: Dictionary,fallback:=0) -> int:
	return clampi(int(b.get("fortificationEra",fallback)),0,6)

static func small_timber(b:Dictionary) -> bool:
	return b.get("type","")=="palisade" and int(b.get("woodFortTierV1757",1))==TIMBER_SMALL and b.get("houseDesignV354",{}).is_empty()

static func small_tower(b:Dictionary) -> bool:
	return b.get("type","")=="watchtower" and int(b.get("woodFortTierV1757",1))==TIMBER_SMALL and b.get("houseDesignV354",{}).is_empty()

## Kiviajal ehitatakse ainult väikest puidust vahitorni; tavaline (suur) torn tuleb pronksiajal.
## Kehtib uutele tornidele (mängija ja AI); salvestustes olevad vanad tornid jäävad muutmata.
static func watchtower_tier(requested:int,age:int) -> int:
	return TIMBER_SMALL if age<=0 else requested

## Rakendab ajastu reegli äsja rajatud vahitornile: kiviajal väike ja ilma oma plaanita (mudelitorn).
static func apply_watchtower_era(b:Dictionary,age:int) -> void:
	if b.get("type","")!="watchtower" or age>0:return
	b.woodFortTierV1757=TIMBER_SMALL
	b.erase("houseDesignV354")

static func timber_tier_label(tier:int) -> String:
	return "Väike" if tier==TIMBER_SMALL else "Kõrge" if tier==2 else "Madal"

static func next_timber_tier(tier:int) -> int:
	return 2 if tier==1 else TIMBER_SMALL if tier==2 else 1

static func blocking_height(b:Dictionary,fallback:=0) -> float:
	return 1.7 if small_timber(b) else floor_height(b,fallback)

static func floor_height(b: Dictionary,fallback:=0) -> float:
	var age:=era(b,fallback);var type:=str(b.get("type",""))
	# A small stockade is ground-level cover, without a raised guard walk.
	if small_timber(b):return 0.0
	if not uses_model(b):
		# Retained custom plans keep the guard elevations of their legacy models.
		if type in ["palisade","woodgate"] and int(b.get("woodFortTierV1757",1))==2:return 7.25
		if type=="watchtower":return 4.85 if age==0 else 6.875
		if type=="stonetower":return 6.4 if b.get("bronzeWall",false) else 7.55
		return float({"palisade":2.4,"woodgate":3.1,"stonewall":3.8,"reinforced_wall":6.4,"gatehouse":3.8}.get(type,3.8))
	if type=="palisade":return 4.3 if int(b.get("woodFortTierV1757",1))==2 else 2.4
	if type=="woodgate":return 4.3 if int(b.get("woodFortTierV1757",1))==2 else 3.1
	if type=="watchtower":return 2.1 if small_tower(b) else 4.85
	if type=="stonetower":return [4.85,5.6,6.0,7.0,3.8,3.4,4.4][age]
	if type=="gatehouse":return [3.8,3.8,4.2,4.8,3.4,3.4,3.4][age]
	if type=="reinforced_wall":return [6.4,6.4,5.4,6.4,3.5,2.8,3.0][age]
	return [3.8,3.8,3.8,4.6,2.4,1.8,2.2][age]

static func finishes(b: Dictionary,fallback:=0) -> Array:
	if b.get("type","") in ["palisade","woodgate","watchtower"]:return ["Naturaalne puit","Tume puit","Pleekinud puit"]
	match era(b,fallback):
		0,1:return ["Hele maakivi","Soe maakivi","Hall maakivi"]
		2:return ["Lubjakivi","Liivakivi","Lubjatud kivi"]
		3:return ["Hall kivimüür","Liivakivi","Lubjatud kivi"]
		4:return ["Kivist vallikülg","Hele vallikülg","Tellistest vallikülg"]
		5:return ["Betoon ja muld","Kivikattega vall","Hele betoon"]
		_:return ["Hall betoon","Liivakarva betoon","Hele betoon"]

static func local_point(at: Vector2,b: Dictionary) -> Vector2:
	var delta:=at-Vector2(float(b.x),float(b.z));var a:=angle(b)
	return Vector2(delta.x*cos(a)-delta.y*sin(a),delta.x*sin(a)+delta.y*cos(a))

static func world_point(at: Vector2,b: Dictionary) -> Vector2:
	var a:=angle(b)
	return Vector2(float(b.x)+at.x*cos(a)+at.y*sin(a),float(b.z)-at.x*sin(a)+at.y*cos(a))

static func uses_model(b: Dictionary) -> bool:
	return b.get("type","") in TYPES and (b.get("houseDesignV354",{}).is_empty() or (b.type=="woodgate" and b.get("municipalGateShell",false) and b.get("ownerAuto",true)))

static func timber_tower_layout(small: bool) -> Dictionary:
	# Positive Z is the door; the hatch stays behind the guard positions.
	# Väike torn (ainus kiviaja torn): 2,8 × 2,6 m jalam, platvormil kuni kuus kaitsjat (3 × 2).
	if small:
		return {"base":Vector2(1.40,1.30),"rim":Vector2(1.28,1.15),"roof":Vector2(1.48,1.35),
			"door":0.52,"hatch":Rect2(-0.36,-1.10,0.72,0.44),"ladder_z":-1.0,"landing_z":-0.42}
	return {"base":Vector2(4.40,3.05),"rim":Vector2(4.08,2.61),"roof":Vector2(4.57,3.05),
		"door":0.83,"hatch":Rect2(-0.52,-2.36,1.04,0.93),"ladder_z":-2.23,"landing_z":-1.18}

static func tower_radius(b:Dictionary) -> float:
	if small_tower(b):return 1.2
	return 2.25 if b.get("bronzeWall",false) and b.get("type","")=="stonetower" else 4.35
