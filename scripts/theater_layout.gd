extends RefCounted
## Model space. The open entrance and central aisle face +Z.
const STAGE := Vector3(0, .94, -2.5)
const FLOOR := .18
const ROWS := 3
const PLACES := [Vector2i(-1,0), Vector2i(1,0), Vector2i(-1,1), Vector2i(1,1), Vector2i(-1,2)]

static func bench(row:int, side:int) -> Vector3:
	return Vector3(side*(2.45+.22*row), FLOOR+.52+.22*row, .5+2.*row)

static func seat(index:int) -> Vector3:
	var place:Vector2i=PLACES[index]
	return bench(place.y,place.x)

# Root positions for the floor-seated listeners and the two raked stone benches.
const STONE_LISTENERS := [Vector3(-1.9,0,1.35), Vector3(-.75,0,2.1), Vector3(.65,0,2.05),
	Vector3(1.7,0,1.25), Vector3(2.1,0,.1)]
const BRONZE_LISTENERS := [Vector3(-1.9,.05,1.27), Vector3(-1.1,.05,1.37), Vector3(1.6,.05,1.27),
	Vector3(-1.7,.28,2.06), Vector3(1.85,.28,2.06)]

static func listener_position(index:int, period:int) -> Vector3:
	if period==0:return STONE_LISTENERS[index]
	if period==1:return BRONZE_LISTENERS[index]
	return seat(index)-Vector3.UP*.48

static func performer_position(period:int) -> Vector3:
	if period==0:return Vector3(0,.21,-1.)
	if period==1:return Vector3(0,.52,-1.)
	return STAGE

static func width_at(z:float) -> float:
	return lerpf(5.,6.35,clampf((z+3.)/9.,0.,1.))

static func blocked(p:Vector2) -> bool:
	if p.y < -7.7 or p.y > 7.:return false
	var half_width:=width_at(p.y)
	if absf(p.x)>half_width+.65:return false
	return p.y < -3.55 or absf(p.x)>half_width-.65 or (p.y>5.85 and absf(p.x)>1.45)
