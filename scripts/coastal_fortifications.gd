extends RefCounted

const Profile=preload("res://scripts/fortification_profile.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const REACH:=6.0
const MAX_DEPTH:=2.0
# Visible sea is at Y=0, whereas the navigation mask uses a small
# positive tolerance. On gently sloping beaches these can be metres apart.
const WATERLINE:=0.
const DRY:=.05
const PLINTH:=.38

# Only the centreline of a curtain or the centre of a tower can reach
# this far. Callers still check ownership, coast, cliff and river rules.
static func shallow(at:Vector2,height:Callable)->bool:
	var y:=float(height.call(at.x,at.y))
	if y>WATERLINE:return true
	if y < -MAX_DEPTH:return false
	for i in 16:
		var p:=at+Vector2.RIGHT.rotated(TAU*i/16.)*REACH
		if float(height.call(p.x,p.y))>=WATERLINE:return true
	return false

static func tower(b:Dictionary,height:Callable,clear:Callable,nav:LocalNavigation,origin:Variant)->Dictionary:
	var center:=Vector2(b.x,b.z)
	var radius:=Profile.tower_radius(b)
	var highest:=-INF
	var lowest:=INF
	for x in range(-2,3):
		for z in range(-2,3):
			var p:=Profile.world_point(Vector2(x,z)*radius*.5,b)
			if not Terrain.contains_local(p) or not clear.call(p):return {"error":"Keep the tower clear of cliffs, rivers and tile boundaries."}
			var y:=float(height.call(p.x,p.y))
			highest=maxf(highest,y)
			lowest=minf(lowest,y)
	if lowest>DRY:return {}
	if lowest < -MAX_DEPTH or highest>PLINTH+1.8 or not shallow(center,height):
		return {"error":"Choose shallow water within six metres of the coast."}
	# The pier starts at the actual door. A side ramp also works at the
	# seaward end of a wall running perpendicular to the beach.
	var door:=Profile.world_point(Vector2(0,radius+.45),b)
	var base:=maxf(PLINTH,highest-.2)
	var best:=INF
	var result:Dictionary={}
	for i in range(-8,9):
		var direction:=Vector2.DOWN.rotated(i*PI/16.-Profile.angle(b))
		for step in range(2,17):
			var end:=door+direction*(step*.5)
			if not Terrain.contains_local(end) or not clear.call(end):break
			var y:=float(height.call(end.x,end.y))
			if y<=DRY:continue
			var at:=Vector2(roundf(end.x),roundf(end.y))
			var local:=Profile.local_point(at,b)
			if local.y<radius+.45 or maxf(absf(local.x),local.y)<radius+1.:continue
			if not nav.is_open(at.x,at.y) or not clear.call(at):continue
			var entry:={"x":at.x,"z":at.y}
			y=float(height.call(at.x,at.y))
			if y<=DRY or absf(y-base)>.42*door.distance_to(at):continue
			var score:=door.distance_to(at)+absf(i)*.45
			if score>=best:break
			if origin!=null and not nav.reachable(origin,entry):continue
			best=score
			result={"landEntry":entry,"baseY":base,"seaFooting":true,"pierY":y+.04}
			break
	if result.is_empty():return {"error":"Turn the tower door towards an accessible stretch of shore."}
	return result

static func wall(b:Dictionary,height:Callable)->bool:
	for x:float in [-.5,0.,.5]:
		for z:float in [-1.,0.,1.]:
			var p:=Profile.world_point(Vector2(x*Profile.span(b),z*Profile.depth(b)),b)
			if float(height.call(p.x,p.y))<=DRY:
				b.seaFooting=true
				b.baseY=maxf(PLINTH,float(height.call(b.x,b.z)))
				return true
	return false
