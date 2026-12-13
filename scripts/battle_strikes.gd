extends RefCounted
## Pure event and facing rules shared by battle simulation and animation.
const HEAVY_DAMAGE:=[1.30,1.42,1.54]
const HEAVY_RECOVERY:=[.18,.24,.31]
const HEAVY_DURATION:=.98
const HERO_AIM:=.35

# A visible regular attack completes a three-variant cycle before repeating.
# Offset and reverse the cycle per actor so formations are not mirrored.
static func variant(ids: Array, ordinal: int, seed: int) -> int:
 var direction:=1 if posmod(seed,2)==0 else -1
 return int(ids[posmod(floori(seed/2.0)+ordinal*direction,ids.size())])

static func heavy_number(attempt: int) -> int:
 return posmod(floori(attempt/3.0)-1,3)+1 if attempt>0 and attempt%3==0 else 0

static func damage_factor(number: int) -> float:
 return float(HEAVY_DAMAGE[number-1]) if number in [1,2,3] else 1.0

static func recovery(number: int) -> float:
 return float(HEAVY_RECOVERY[number-1]) if number in [1,2,3] else 0.0

static func lock_angle(man: Dictionary, target: Dictionary, now: float, ranged: bool) -> void:
 var dx:=float(target.x)-float(man.x);var dz:=float(target.z)-float(man.z)
 man.strikeAimV1=atan2(dx,dz) if dx*dx+dz*dz>.0001 else float(man.get("heading",0))
 man.strikeAtV1=now
 man.strikeRangedV1=ranged

static func locked(man: Dictionary,now: float,duration: float) -> bool:
 var elapsed:=now-float(man.get("strikeAtV1",-100.))
 return elapsed>=0.0 and elapsed<duration and is_equal_approx(float(man.get("strikeAtV1",-100.)),float(man.get("attackTime",-99.)))
