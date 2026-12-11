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

static func width_at(z:float) -> float:
	return lerpf(5.,6.35,clampf((z+3.)/9.,0.,1.))

static func blocked(p:Vector2) -> bool:
	if p.y < -7.7 or p.y > 7.:return false
	var half_width:=width_at(p.y)
	if absf(p.x)>half_width+.65:return false
	return p.y < -3.55 or absf(p.x)>half_width-.65 or (p.y>5.85 and absf(p.x)>1.45)
