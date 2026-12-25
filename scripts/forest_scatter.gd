class_name ForestScatter
extends RefCounted

# Original forest-placement-v330.js and forest-clumps-v270.js.
static func random_value(x: float,z: float,seed:=0,salt:=0) -> float:
	var n:=sin(x*127.1+z*311.7+seed*0.017+salt*53.79)*43758.5453
	return n-floorf(n)

static func value(x: float,z: float) -> float:
	var xi:=floori(x);var zi:=floori(z)
	var fx:=x-xi;var fz:=z-zi
	fx=fx*fx*(3-2*fx);fz=fz*fz*(3-2*fz)
	var a:=random_value(xi,zi);var b:=random_value(xi+1,zi)
	var c:=random_value(xi,zi+1);var d:=random_value(xi+1,zi+1)
	return (a*(1-fx)+b*fx)*(1-fz)+(c*(1-fx)+d*fx)*fz

static func clump(x: float,z: float) -> float:
	return value(x/20.0+13.7,z/20.0+5.1)*0.7+value(x/7.0+91.3,z/7.0+47.9)*0.3

# One map-space stand field is shared by the atlas, the decorative canopy and
# the floor below it. Resource trees and saved felling states are not rewritten.
static func stand_at(at:Vector2,seed:int)->float:
	var shift:=Vector2(posmod(seed,289)*.031,posmod(seed,211)*.037)
	var broad:=clump(at.x,at.y) # aligns with the long-established resource-tree distribution
	var edge:=value(at.x/5.6+shift.x+29.7,at.y/6.4+shift.y+37.1)
	return clampf(broad*.75+edge*.25,0.,1.)

static func canopy(x: float,z: float,seed: int) -> float:
	var origin:=preload("res://scripts/campaign_grid.gd").center(0,0)
	return stand_at(origin+Vector2(x/4.5,z/3.9),seed)

static func tree_keep(x:float,z:float,forest:bool,seed:=0)->float:
	var n:=stand_at(Vector2(x,z),seed)
	return .035+.965*smoothstep(.22,.61,n) if forest else .88*smoothstep(.40,.70,n)

# Young trees ring the lighter margins, mature crowns share the darker interior.
static func cohort_scale(cover:float,roll:float)->float:
	var mature:=smoothstep(.34,.66,cover)
	if roll<lerpf(.69,.14,mature): return lerpf(.38,.66,roll/.69)
	return lerpf(.74,1.30,mature)*lerpf(.88,1.12,roll)

# Reserve a narrow crescent where the cascade breaks over its shelf. The
# rear treeline and opposite bank remain wooded. These are decorative glades
# only: saved and harvestable trees are never removed or re-rolled.
static func lip_glades(item:Dictionary)->Array[Vector3]:
	var front:=Vector2(sin(float(item.yaw)),cos(float(item.yaw)));var side:=front.orthogonal()
	var lip:Vector2=item.at;var width:float=item.size.x
	var radius:=clampf(width*.45,2.7,4.35)
	var disks:Array[Vector3]=[]
	for s in [-1,0,1]:
		var p:=lip+side*float(s)*width*.42+front*(.35 if s==0 else -.40)
		disks.append(Vector3(p.x,radius,p.y))
	return disks

static func candidate(gx: int,gz: int,spacing: float,seed: int,salt:=31) -> Vector2:
	return Vector2((gx+0.12+0.76*random_value(gx,gz,seed,salt))*spacing,(gz+0.12+0.76*random_value(gx,gz,seed,salt+1))*spacing)

static func density(biome: String) -> float:
	return {"forest":18.0,"jungle":19.0,"taiga":17.0,"grassland":2.6,"lush_river":4.5,"steppe":0.8,"tundra":0.35,"mesa":0.5,"desert":3.6}.get(biome,0.0)

static func probability(biome: String,spacing:=7.0,factor:=0.29) -> float:
	var forest:=biome in ["forest","jungle","taiga"]
	var count:=density(biome)/(0.78 if forest else 0.28)
	count*=3.0*(1.8 if forest else 1.0)
	return minf(1.0,count*factor*spacing*spacing/2500.0)

## From here on cypresses, olives and pines stand where cooler land has birch and maple.
const WARM := .62

static func kind(biome: String,temperature: float,moisture: float,choice: float) -> String:
	if biome in ["sea","snow","snow_mountain","mesa","desert"]:return ""
	if biome=="oasis":return "palm" if choice<.84 else "olive"
	if biome=="jungle":return "fig" if choice<.56 else "palm"
	if biome in ["taiga","mountain"] or (biome=="forest" and temperature<0.42):
		return "spruce" if choice<0.5 else "pine" if choice<0.85 else "birch"
	if biome=="tundra":return "birch" if choice<0.55 else "spruce" if choice<0.9 else "pine"
	var warm:=temperature>=WARM
	if biome=="steppe" or (biome=="forest" and moisture<0.5):
		if warm:return "pine" if choice<.40 else "olive" if choice<.68 else "cypress" if choice<.86 else "oak"
		return "pine" if choice<.62 else "oak" if choice<.90 else "birch"
	if biome=="lush_river":
		if warm:return "willow" if choice<.42 else "lime" if choice<.66 else "oak" if choice<.86 else "cypress"
		return "willow" if choice<.34 else "birch" if choice<.56 else "lime" if choice<.78 else "oak"
	if warm:return "oak" if choice<.36 else "cypress" if choice<.52 else "olive" if choice<.68 else "pine" if choice<.82 else "lime"
	return "oak" if choice<.36 else "lime" if choice<.58 else "maple" if choice<.78 else "birch"
