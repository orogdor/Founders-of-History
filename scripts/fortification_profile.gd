extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Shared dimensions for drawing, navigation, rendering and guards.
const WALLS=["palisade","stonewall","reinforced_wall"]
const TOWERS=["watchtower","stonetower"]
const GATES=["woodgate","gatehouse"]
const TYPES=WALLS+TOWERS+GATES
const TIMBER_SMALL=3
const ERA_NAMES=["Log fence","Bronze Age stone fortification","Roman fortification","Medieval fortification","Cannon rampart","Industrial-age defence works","Modern defence works"]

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

static func timber_tier_label(tier:int) -> String:
	return "Small" if tier==TIMBER_SMALL else "Tall" if tier==2 else "Low"

static func next_timber_tier(tier:int) -> int:
	return 2 if tier==1 else TIMBER_SMALL if tier==2 else 1

static func blocking_height(b:Dictionary,fallback:=0) -> float:
	return 1.7 if small_timber(b) else floor_height(b,fallback)

static func floor_height(b: Dictionary,fallback:=0) -> float:
	Aside.breathe()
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

# As individual segments are refaced, neighbouring walks can temporarily
# have different heights. A short connecting stair keeps both decks usable.
static func level_steps(a:Dictionary,b:Dictionary,rise:float)->bool:
	return a.get("type") in WALLS+GATES and b.get("type") in WALLS+GATES and a.type!=b.type and rise>.49 and rise<=4.2

static func finishes(b: Dictionary,fallback:=0) -> Array:
	if b.get("type","") in ["palisade","woodgate","watchtower"]:return ["Natural wood","Dark wood","Weathered wood"]
	match era(b,fallback):
		0,1:return ["Light fieldstone","Warm fieldstone","Grey fieldstone"]
		2:return ["Limestone","Sandstone","Limewashed stone"]
		3:return ["Grey stone wall","Sandstone","Limewashed stone"]
		4:return ["Stone rampart face","Light rampart face","Brick rampart face"]
		5:return ["Concrete and earth","Stone-faced rampart","Light concrete"]
		_:return ["Grey concrete","Sand-coloured concrete","Light concrete"]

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
	if small:
		return {"base":Vector2(1.79,1.79),"rim":Vector2(1.59,1.59),"roof":Vector2(1.87,1.87),
			"door":0.62,"hatch":Rect2(-0.45,-1.34,0.90,0.72),"ladder_z":-1.24,"landing_z":-0.44}
	return {"base":Vector2(3.05,3.05),"rim":Vector2(2.61,2.61),"roof":Vector2(3.05,3.05),
		"door":0.83,"hatch":Rect2(-0.52,-2.36,1.04,0.93),"ladder_z":-2.23,"landing_z":-1.18}

static func tower_radius(b:Dictionary) -> float:
	if b.has("towerRadius"):return float(b.towerRadius)
	if b.get("type")=="watchtower" and uses_model(b):return 1.79 if small_tower(b) else 3.05
	return 2.25 if b.get("bronzeWall",false) and b.get("type","")=="stonetower" else 4.35
