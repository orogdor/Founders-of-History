extends RefCounted
## Fighting: every family of weapons has its own footing, blows, parries and way of being carried.
## Clip names are "w_<family>_<move>". bake.gd writes them for the dressed people and, bone by bone,
## for the simple soldier figures seen from afar (assets/soldiers/arms_moves.res).
##
## Shafts and blades run along dr. Bows, crossbows and guns ("AIMED") are held like a pistol grip:
## dr is their upright and the shot leaves along the fingers.
const M:=preload("res://tools/human_moves/motion.gd")
const Rest:=preload("res://tools/human_moves/rest.gd")
const Gaits:=preload("res://tools/human_moves/gaits.gd")
const Battle:=preload("res://scripts/combat_moves.gd")
const AIMED:=["bow","crossbow","gun"]
const LEFT_HELD:=["bow"]
const FLAT:=Vector3(0,1,0)      # swung level
const DOWN:=Vector3(1,0.05,0)   # swung from above
const SLANT:=Vector3(0.7,0.7,0)

## Left foot and shield towards the enemy, weight between bent knees.
const GUARD:={"fl":Vector3(0.05,0,0.24),"fr":Vector3(-0.07,0,-0.20),"tl":Vector3(0,4,0),"tr":Vector3(0,-48,0),"hip":Vector3(0,-0.085,0),"tilt":Vector3(5,-12,0),"sp":Vector3(7,-8,0),"nk":Vector3(-5,18,0),"gl":0.95,"gr":1.0,
	"hl":Vector3(0.19,1.21,0.35),"dl":Vector3(0,1,0.05),"el":Vector3(0.8,-0.8,0),"er":Vector3(-0.7,-0.7,-0.6),"wrist":88.0}
const LUNGE:={"hip":Vector3(0.02,-0.20,0.17),"fl":Vector3(0.05,0,0.46),"tr":Vector3(22,-40,0),"tilt":Vector3(13,12,0),"sp":Vector3(13,14,0),"nk":Vector3(-14,-18,0)}
const DEEP:={"hip":Vector3(0.02,-0.30,0.20),"fl":Vector3(0.05,0,0.52),"tr":Vector3(30,-38,0),"tilt":Vector3(20,12,0),"sp":Vector3(18,14,0),"nk":Vector3(-24,-16,0)}
const COILED:={"hip":Vector3(-0.03,-0.10,-0.07),"tilt":Vector3(1,-26,0),"sp":Vector3(-2,-28,3),"nk":Vector3(-2,46,0)}
const KNEELING:={"hip":Vector3(0,-0.46,0.0),"fl":Vector3(0.05,0,0.33),"fr":Vector3(-0.05,0.035,-0.28),"tr":Vector3(62,-10,0),"tilt":Vector3(6,-10,0),"sp":Vector3(9,-6,0),"nk":Vector3(-8,14,0)}
## Side on to the target, for bows and guns.
const SHOOT:={"fl":Vector3(0.0,0,0.24),"fr":Vector3(0.0,0,-0.20),"tl":Vector3(0,-14,0),"tr":Vector3(0,-68,0),"hip":Vector3(0,-0.04,0),"tilt":Vector3(0,-34,0),"sp":Vector3(1,-22,0),"nk":Vector3(-1,46,0),"gl":1.0,"gr":0.7,"el":Vector3(0.8,-0.7,0),"er":Vector3(-1,-0.35,-0.3),"wrist":88.0}

## A gun or crossbow by its grip, its barrel and which way its top faces; the left hand lies "fore" along the stock.
static func piece(at: Vector3,barrel: Vector3,top: Vector3,fore: float,chest:=false) -> Dictionary:
	var x:=barrel.normalized();var y:=(top-x*top.dot(x)).normalized()
	var out:={"fore":fore,"dr":y,"xr":y.cross(x),"ul":-65.0,"gl":0.65,"gr":0.85,"er":Vector3(-0.45,-1.0,-0.45),"el":Vector3(0.45,-1.0,-0.1)}
	out["ar" if chest else "hr"]=at
	return out

static func W(a: Dictionary,b: Dictionary) -> Dictionary:return M.with(a,b)

## A blow in seconds: keys are changes from the stance; the clip begins and ends in the stance.
static func blow(length: float,stance: Dictionary,keys: Array,lead:=0.035) -> Dictionary:
	var list: Array=[[0.0,stance]]
	for k in keys:list.append([float(k[0])/length,W(stance,k[1]) if k.size()<3 or str(k[2])!="on" else k[1]]+(["hit"] if k.size()>2 and str(k[2])=="hit" else []))
	list.append([1.0,stance])
	return {"len":length,"loop":false,"keys":list,"lead":lead,"rate":30.0,"arc":true}

static func hold(length: float,pose: Dictionary,breath: Dictionary,life:=0.8) -> Dictionary:
	return {"len":length,"loop":true,"keys":[[0.0,pose],[0.5,breath]],"life":life,"rate":20.0}

## Overhead, level, rising and thrusting blows of a one-handed weapon. "weight" makes the wind-up longer and lower.
static func one_handed(st: Dictionary,weight: float,point: bool) -> Array:
	var w:=weight*0.04
	var over:=blow(0.72,st,[[0.13+w,W(COILED,{"xr":DOWN,"hr":Vector3(-0.31,1.60,0.02),"dr":Vector3(-0.10,0.70,-0.70)})],[0.19+w,W(COILED,{"xr":DOWN,"hr":Vector3(-0.26,1.74,-0.05),"dr":Vector3(0.0,0.15,-1.0),"sp":Vector3(-9,-26,3)})],
		[0.34+w,W(LUNGE if weight<0.5 else DEEP,{"xr":DOWN,"hr":Vector3(-0.04,1.14-0.10*weight,0.66),"dr":Vector3(0.10,-0.08,1.0)}),"hit"],[0.45+w,W(LUNGE,{"xr":DOWN,"hr":Vector3(0.10,0.86,0.50),"dr":Vector3(0.40,-0.55,0.72),"sp":Vector3(20,18,0)})],[0.60,{"hr":Vector3(-0.16,1.02,0.34),"dr":Vector3(0.10,0.40,0.9),"hip":Vector3(0,-0.11,0.05)}]])
	var level:=blow(0.72,st,[[0.17+w,W(COILED,{"xr":FLAT,"hr":Vector3(-0.54,1.36,0.0),"dr":Vector3(-0.80,0.25,-0.55),"tilt":Vector3(1,-32,0),"sp":Vector3(-1,-34,2),"nk":Vector3(-2,58,0)})],
		[0.35+w,W(LUNGE,{"xr":FLAT,"hr":Vector3(-0.02,1.27,0.66),"dr":Vector3(0.45,0.0,0.90)}),"hit"],[0.46+w,W(LUNGE,{"xr":FLAT,"hr":Vector3(0.33,1.20,0.40),"dr":Vector3(0.95,-0.05,-0.10),"tilt":Vector3(10,24,0),"sp":Vector3(10,28,0),"nk":Vector3(-10,-40,0)})],[0.60,{"hr":Vector3(-0.08,1.08,0.40),"dr":Vector3(0.35,0.55,0.75)}]])
	var third: Dictionary
	if point:
		third=blow(0.72,st,[[0.16,W(COILED,{"xr":DOWN,"hr":Vector3(-0.33,1.13,-0.12),"dr":Vector3(0.14,0.10,1.0),"hip":Vector3(-0.02,-0.13,-0.09)})],[0.32,W(DEEP,{"xr":DOWN,"hr":Vector3(-0.05,1.24,0.86),"dr":Vector3(0.0,0.02,1.0),"hip":Vector3(0.02,-0.26,0.24)}),"hit"],[0.40,W(DEEP,{"xr":DOWN,"hr":Vector3(-0.06,1.23,0.82),"dr":Vector3(0.0,0.02,1.0)})],[0.56,{"hr":Vector3(-0.24,1.10,0.18),"dr":Vector3(0.10,0.30,0.95)}]])
	else:
		# backhand, rising from the left hip
		third=blow(0.72,st,[[0.18,W(LUNGE,{"xr":Vector3(-0.35,-1,0),"hr":Vector3(0.20,0.96,0.26),"dr":Vector3(0.75,-0.25,-0.55),"tilt":Vector3(8,20,0),"sp":Vector3(14,26,0),"nk":Vector3(-8,-36,0),"hip":Vector3(0.03,-0.17,0.02),"fl":Vector3(0.05,0,0.30)})],[0.35,W(LUNGE,{"xr":Vector3(-0.35,-1,0),"hr":Vector3(-0.12,1.32,0.68),"dr":Vector3(-0.15,0.35,0.95),"tilt":Vector3(6,-4,0),"sp":Vector3(4,-6,0),"nk":Vector3(-6,8,0)}),"hit"],
			[0.46,W(COILED,{"xr":Vector3(-0.35,-1,0),"hr":Vector3(-0.50,1.56,0.28),"dr":Vector3(-0.80,0.62,0.10)})],[0.60,{"hr":Vector3(-0.32,1.24,0.24),"dr":Vector3(-0.10,0.9,0.4)}]])
	return [over,level,third]

static func shield_guards(st: Dictionary,weapon_high: bool) -> Array:
	return [
		# down behind the shield
		blow(0.62,st,[[0.14,{"hl":Vector3(0.05,1.36,0.36),"hip":Vector3(-0.02,-0.19,-0.09),"tilt":Vector3(9,8,0),"sp":Vector3(14,10,0),"nk":Vector3(4,-14,0),"hr":Vector3(-0.32,1.05,0.10),"dr":Vector3(0.05,0.65,0.75),"sl":Vector3(6,8,0),"fr":Vector3(-0.07,0,-0.30)},"hit"],[0.24,{"hl":Vector3(0.05,1.33,0.30),"hip":Vector3(-0.02,-0.20,-0.13),"tilt":Vector3(6,8,0),"sp":Vector3(12,10,0),"nk":Vector3(4,-14,0),"hr":Vector3(-0.32,1.05,0.08),"dr":Vector3(0.05,0.65,0.75),"fr":Vector3(-0.07,0,-0.30)}],[0.44,{"hip":Vector3(0,-0.13,-0.04)}]]),
		# meeting it with the weapon, stepping off the line
		blow(0.62,st,[[0.14,({"xr":Vector3(0,0,1),"hr":Vector3(-0.16,1.62,0.42),"dr":Vector3(0.92,0.30,0.10),"sp":Vector3(-5,-6,0),"tilt":Vector3(-3,-6,0),"nk":Vector3(-10,10,0),"hl":Vector3(0.14,1.38,0.32),"hip":Vector3(-0.05,-0.12,-0.07)} if weapon_high else {"xr":FLAT,"hr":Vector3(-0.18,1.20,0.50),"dr":Vector3(0.35,0.90,0.10),"sp":Vector3(4,-18,-4),"hip":Vector3(-0.07,-0.13,-0.05),"nk":Vector3(-4,26,0)}),"hit"],
			[0.28,({"xr":Vector3(0,0,1),"hr":Vector3(-0.28,1.52,0.36),"dr":Vector3(0.80,-0.45,0.20),"sp":Vector3(-2,-14,0),"hip":Vector3(-0.07,-0.13,-0.05)} if weapon_high else {"xr":FLAT,"hr":Vector3(-0.38,1.16,0.42),"dr":Vector3(-0.35,0.90,0.20),"sp":Vector3(4,-26,-4),"hip":Vector3(-0.08,-0.13,-0.05),"nk":Vector3(-4,34,0)})],[0.45,{"hip":Vector3(-0.03,-0.10,-0.02)}]])]

## Heavy blows of a hero: a leaping smash, a wide reaping turn and a rising strike or charge.
static func heavy(st: Dictionary,shaft: bool,two: float) -> Array:
	var pair:={"two":two} if two>0.0 else {}
	var reach:=0.12 if shaft else 0.0
	return [
		blow(0.98,st,[[0.22,W(W(COILED,pair),{"xr":DOWN,"hr":Vector3(-0.30,1.30,-0.05),"dr":Vector3(-0.15,0.75,-0.6),"hip":Vector3(-0.02,-0.27,-0.12),"sp":Vector3(13,-26,0)})],
			[0.36,W(pair,{"xr":DOWN,"hr":Vector3(-0.17,1.86,0.02),"dr":Vector3(0,0.25,-1),"hip":Vector3(0,0.10,0.10),"fl":Vector3(0.05,0.20,0.36),"fr":Vector3(-0.07,0.15,-0.20),"tl":Vector3(12,4,0),"tr":Vector3(46,-30,0),"tilt":Vector3(-6,-6,0),"sp":Vector3(-20,-6,0),"nk":Vector3(6,8,0),"hl":Vector3(0.40,1.46,0.24)})],
			[0.50,W(W(DEEP,pair),{"xr":DOWN,"hr":Vector3(-0.05,0.86+reach,0.68),"dr":Vector3(0.05,-0.40,0.92),"hip":Vector3(0.02,-0.36,0.22),"tilt":Vector3(28,6,0),"sp":Vector3(28,6,0),"nk":Vector3(-32,-6,0),"hl":Vector3(0.44,1.02,0.10)}),"hit"],[0.62,W(W(DEEP,pair),{"xr":DOWN,"hr":Vector3(-0.05,0.85+reach,0.62),"dr":Vector3(0.05,-0.40,0.92),"tilt":Vector3(26,6,0),"sp":Vector3(25,6,0)})],[0.82,{"hip":Vector3(0,-0.14,0.06),"hr":Vector3(-0.20,1.06,0.30)}]],0.05),
		blow(0.98,st,[[0.27,W(W(COILED,pair),{"xr":FLAT,"hr":Vector3(-0.50,1.24,-0.10),"dr":Vector3(-0.75,0.10,-0.65),"tilt":Vector3(4,-48,0),"sp":Vector3(3,-42,0),"nk":Vector3(-4,78,0),"hip":Vector3(-0.05,-0.20,-0.09)})],
			[0.47,W(W(DEEP,pair),{"xr":FLAT,"hr":Vector3(0.02,1.12,0.68),"dr":Vector3(0.45,-0.05,0.90),"tilt":Vector3(10,18,0),"sp":Vector3(11,20,0),"nk":Vector3(-10,-26,0)}),"hit"],[0.60,W(W(DEEP,pair),{"xr":FLAT,"hr":Vector3(0.38,1.16,0.28),"dr":Vector3(0.9,0.05,-0.45),"tilt":Vector3(8,44,0),"sp":Vector3(8,42,0),"nk":Vector3(-8,-70,0),"tr":Vector3(38,-10,0)})],[0.80,{"hr":Vector3(0.0,1.10,0.42),"dr":Vector3(0.5,0.45,0.7),"hip":Vector3(0,-0.13,0.04)}]],0.06),
		blow(0.98,st,[[0.26,W(W(COILED,pair),{"xr":DOWN,"hr":Vector3(-0.34,0.94,-0.22),"dr":Vector3(0.10,0.0,1.0),"hip":Vector3(-0.03,-0.33,-0.16),"tilt":Vector3(16,-26,0),"sp":Vector3(12,-30,0),"nk":Vector3(-16,50,0)})],
			[0.46,W(W(DEEP,pair),{"xr":DOWN,"hr":Vector3(-0.04,1.30,0.84-reach),"dr":Vector3(0.0,0.12,1.0),"hip":Vector3(0.02,-0.27,0.34),"fl":Vector3(0.05,0,0.62),"tilt":Vector3(16,20,0),"sp":Vector3(9,20,0),"nk":Vector3(-14,-30,0),"tr":Vector3(48,-20,0),"hl":Vector3(0.42,1.16,0.02)}),"hit"],[0.60,W(W(DEEP,pair),{"xr":DOWN,"hr":Vector3(-0.04,1.36,0.80-reach),"dr":Vector3(0.0,0.24,1.0),"hip":Vector3(0.02,-0.25,0.31),"fl":Vector3(0.05,0,0.62),"tr":Vector3(44,-20,0)})],[0.80,{"hip":Vector3(0,-0.14,0.08),"hr":Vector3(-0.24,1.06,0.12)}]],0.05)]

static func family(name: String) -> Dictionary:
	var f: Dictionary={}
	var st: Dictionary
	match name:
		"sword":
			st=W(GUARD,{"xr":DOWN,"hr":Vector3(-0.27,1.13,0.27),"dr":Vector3(0.12,0.72,0.68)});f.attack=one_handed(st,0.0,true);f.guard=shield_guards(st,true)
		"axe":
			st=W(GUARD,{"xr":DOWN,"hr":Vector3(-0.30,1.16,0.20),"dr":Vector3(0.02,0.92,0.38)});f.attack=one_handed(st,0.7,false);f.guard=shield_guards(st,false)
		"mace":
			st=W(GUARD,{"xr":DOWN,"hr":Vector3(-0.29,1.20,0.16),"dr":Vector3(-0.08,0.95,0.10)});f.attack=one_handed(st,1.0,false);f.guard=shield_guards(st,true)
		"spear":
			st=W(GUARD,{"hr":Vector3(-0.28,1.08,0.06),"dr":Vector3(0.10,0.12,1.0)})
			f.attack=[
				blow(0.72,st,[[0.17,W(COILED,{"hr":Vector3(-0.32,1.08,-0.22),"dr":Vector3(0.12,0.08,1.0)})],[0.33,W(LUNGE,{"hr":Vector3(-0.10,1.17,0.60),"dr":Vector3(0.03,0.04,1.0)}),"hit"],[0.41,W(LUNGE,{"hr":Vector3(-0.11,1.16,0.56),"dr":Vector3(0.03,0.04,1.0)})],[0.56,{"hr":Vector3(-0.27,1.09,0.0)}]]),
				blow(0.72,st,[[0.19,W(COILED,{"hr":Vector3(-0.34,1.62,-0.10),"dr":Vector3(0.10,-0.06,1.0),"sp":Vector3(-8,-28,3)})],[0.36,W(LUNGE,{"hr":Vector3(-0.13,1.50,0.54),"dr":Vector3(0.03,-0.30,0.95),"er":Vector3(-1,0.1,-0.2)}),"hit"],[0.44,W(LUNGE,{"hr":Vector3(-0.15,1.50,0.46),"dr":Vector3(0.03,-0.26,0.96)})],[0.58,{"hr":Vector3(-0.29,1.28,0.05),"dr":Vector3(0.1,0.05,1)}]]),
				blow(0.72,st,[[0.18,W(COILED,{"hr":Vector3(-0.33,0.96,-0.18),"dr":Vector3(0.14,-0.10,1.0),"hip":Vector3(-0.03,-0.24,-0.09)})],[0.34,W(DEEP,{"hr":Vector3(-0.12,0.82,0.54),"dr":Vector3(0.04,-0.32,0.95),"hip":Vector3(0.02,-0.36,0.20)}),"hit"],[0.42,W(DEEP,{"hr":Vector3(-0.13,0.84,0.48),"dr":Vector3(0.04,-0.30,0.95)})],[0.57,{"hr":Vector3(-0.27,1.0,0.02),"hip":Vector3(0,-0.15,0.02)}]])]
			f.guard=[shield_guards(W(st,{}),false)[0],blow(0.62,st,[[0.14,{"hr":Vector3(-0.26,1.24,0.16),"dr":Vector3(-0.50,0.35,0.80),"sp":Vector3(2,-20,0),"hip":Vector3(-0.04,-0.12,-0.07),"nk":Vector3(-4,30,0)}],[0.29,{"hr":Vector3(-0.14,1.20,0.24),"dr":Vector3(0.55,0.25,0.80),"sp":Vector3(4,8,0),"nk":Vector3(-4,2,0),"hip":Vector3(0.02,-0.11,-0.05)}],[0.45,{"hr":Vector3(-0.25,1.10,0.10)}]])]
			f.brace=W(KNEELING,{"hr":Vector3(-0.20,0.56,-0.02),"dr":Vector3(0.12,0.52,0.85),"gr":1.0,"hl":Vector3(0.12,0.86,0.36),"dl":Vector3(0,1,0.05),"gl":0.95,"el":Vector3(0.8,-0.8,0),"er":Vector3(-0.7,-0.5,-0.6),"wrist":88.0})
			f.wall=W(st,{"hl":Vector3(0.02,1.28,0.36),"hip":Vector3(0,-0.17,0),"hr":Vector3(-0.31,1.56,0.02),"dr":Vector3(0.10,-0.08,1.0),"nk":Vector3(-2,12,0),"er":Vector3(-1,-0.2,-0.4)})
			f.shaft=true
		"javelin":
			st=W(GUARD,{"hr":Vector3(-0.30,1.40,0.04),"dr":Vector3(0.10,0.16,1.0),"hl":Vector3(0.20,1.16,0.34)})
			var throw:=func(at: float,low: float,lean: float) -> Dictionary:
				return blow(0.72,st,[[at*0.58,{"hr":Vector3(-0.46,1.60-low,-0.26),"dr":Vector3(0.12,0.14+low*0.4,1.0),"hl":Vector3(0.24,1.46,0.52),"gl":0.3,"tilt":Vector3(-6,-38,lean),"sp":Vector3(-13,-32,5),"nk":Vector3(5,66,0),"hip":Vector3(-0.06,-0.11,-0.13),"fl":Vector3(0.05,0.03,0.34),"tl":Vector3(-12,4,0)}],
					[at,W(LUNGE,{"hr":Vector3(-0.18,1.72-low,0.36),"dr":Vector3(0.04,0.06,1.0),"hl":Vector3(0.38,1.10,0.06),"tilt":Vector3(10,18,-lean),"sp":Vector3(13,20,-4),"nk":Vector3(-10,-32,0),"tr":Vector3(46,-20,0)}),"hit"],[at+0.10,W(LUNGE,{"hr":Vector3(0.08,1.10-low*0.5,0.56),"dr":Vector3(0.30,-0.65,0.7),"gr":0.35,"tilt":Vector3(18,24,0),"sp":Vector3(22,24,0),"nk":Vector3(-20,-38,0),"hl":Vector3(0.36,0.98,-0.04),"tr":Vector3(44,-14,0)})],[0.60,{"hr":Vector3(-0.24,1.12,0.18),"gr":0.8,"hip":Vector3(0,-0.11,0.05)}]],0.06)
			var stab: Array=(family("spear").attack as Array)
			f.attack=[throw.call(0.40,0.0,3.0),restance(stab[0],st),throw.call(0.34,0.26,-6.0),throw.call(0.36,0.10,8.0),restance(stab[1],st),restance(stab[2],st)]
			f.guard=shield_guards(st,false);f.wall=W(st,{"hl":Vector3(0.02,1.28,0.36),"hip":Vector3(0,-0.17,0)});f.shaft=true
		"pike":
			st=W(GUARD,{"hr":Vector3(-0.24,1.03,-0.10),"dr":Vector3(0.12,0.05,1.0),"two":0.62,"tilt":Vector3(6,-24,0),"sp":Vector3(8,-14,0),"nk":Vector3(-6,36,0)})
			var push:=func(top: float,dy: float) -> Dictionary:
				return blow(0.72,st,[[0.19,{"hr":Vector3(-0.28,top,-0.30),"dr":Vector3(0.14,dy*0.5,1.0),"hip":Vector3(-0.02,-0.12,-0.12)}],[0.36,W(LUNGE,{"hr":Vector3(-0.12,top+0.03,0.20),"dr":Vector3(0.06,dy,1.0),"tilt":Vector3(14,-6,0),"sp":Vector3(14,-2,0),"nk":Vector3(-16,8,0)}),"hit"],[0.44,W(LUNGE,{"hr":Vector3(-0.13,top+0.03,0.16),"dr":Vector3(0.06,dy,1.0),"tilt":Vector3(13,-8,0),"sp":Vector3(13,-4,0),"nk":Vector3(-15,10,0)})],[0.58,{"hr":Vector3(-0.23,1.03,-0.06)}]])
			f.attack=[push.call(1.02,0.04),push.call(1.42,-0.10),push.call(0.80,-0.16)]
			f.guard=[blow(0.62,st,[[0.22,W(KNEELING,{"hr":Vector3(-0.20,0.42,-0.20),"dr":Vector3(0.12,0.46,0.9),"two":0.60})],[0.40,W(KNEELING,{"hr":Vector3(-0.20,0.42,-0.20),"dr":Vector3(0.12,0.46,0.9),"two":0.60})]]),blow(0.62,st,[[0.15,{"hr":Vector3(-0.26,1.10,0.0),"dr":Vector3(-0.35,0.45,0.85)}],[0.30,{"hr":Vector3(-0.16,1.12,0.02),"dr":Vector3(0.45,0.35,0.85)}],[0.45,{}]])]
			f.brace=W(KNEELING,{"hr":Vector3(-0.20,0.40,-0.20),"dr":Vector3(0.12,0.48,0.88),"two":0.60,"gl":1.0,"gr":1.0,"el":Vector3(0.8,-0.8,0),"er":Vector3(-0.7,-0.5,-0.6),"wrist":88.0});f.wall=W(st,{"hip":Vector3(0,-0.14,0),"hr":Vector3(-0.24,1.12,-0.10)});f.shaft=true;f.two=0.62
		"polearm":
			st=W(GUARD,{"xr":DOWN,"hr":Vector3(-0.20,0.98,0.06),"dr":Vector3(0.14,0.42,0.9),"two":0.46,"tilt":Vector3(5,-20,0),"sp":Vector3(7,-12,0),"nk":Vector3(-5,31,0)})
			f.attack=[
				blow(0.72,st,[[0.14,W(COILED,{"hr":Vector3(-0.24,1.14,0.14),"dr":Vector3(-0.05,0.98,0.0),"two":0.32})],[0.22,W(COILED,{"hr":Vector3(-0.20,1.50,0.02),"dr":Vector3(0.0,0.55,-0.85),"two":0.26,"sp":Vector3(-12,-18,0)})],[0.39,W(DEEP,{"hr":Vector3(-0.08,0.92,0.34),"dr":Vector3(0.08,-0.12,1.0)}),"hit"],[0.48,W(DEEP,{"hr":Vector3(-0.08,0.88,0.32),"dr":Vector3(0.08,-0.20,1.0)})],[0.60,{"hr":Vector3(-0.17,0.96,0.12),"dr":Vector3(0.12,0.2,1)}]]),
				blow(0.72,st,[[0.18,W(COILED,{"hr":Vector3(-0.28,1.05,-0.24),"dr":Vector3(0.14,0.10,1.0)})],[0.34,W(LUNGE,{"hr":Vector3(-0.10,1.14,0.36),"dr":Vector3(0.04,0.06,1.0)}),"hit"],[0.43,W(LUNGE,{"hr":Vector3(-0.11,1.13,0.30),"dr":Vector3(0.04,0.06,1.0)})],[0.58,{"hr":Vector3(-0.21,1.0,0.04),"dr":Vector3(0.12,0.3,0.95)}]]),
				blow(0.72,st,[[0.20,W(LUNGE,{"xr":FLAT,"hr":Vector3(-0.06,1.20,0.36),"dr":Vector3(0.10,0.20,1.0)})],[0.42,{"xr":FLAT,"hr":Vector3(-0.30,0.98,-0.18),"dr":Vector3(0.20,0.05,1.0),"hip":Vector3(-0.02,-0.22,-0.20),"tilt":Vector3(-6,-26,0),"sp":Vector3(-4,-20,0),"nk":Vector3(-2,42,0),"fr":Vector3(-0.07,0,-0.32)},"hit"],[0.55,{"hr":Vector3(-0.24,1.0,-0.04),"dr":Vector3(0.16,0.25,0.95)}]])]
			f.guard=[blow(0.62,st,[[0.15,{"xr":Vector3(0,0,1),"hr":Vector3(-0.27,1.62,0.34),"dr":Vector3(1.0,0.12,0.08),"two":0.54,"sp":Vector3(-7,0,0),"tilt":Vector3(-3,0,0),"nk":Vector3(-13,0,0),"hip":Vector3(0,-0.17,-0.05)},"hit"],[0.28,{"xr":Vector3(0,0,1),"hr":Vector3(-0.27,1.56,0.31),"dr":Vector3(1.0,0.06,0.05),"two":0.54,"hip":Vector3(0,-0.21,-0.06),"nk":Vector3(-13,0,0)}],[0.46,{}]]),blow(0.62,st,[[0.15,{"hr":Vector3(-0.28,1.06,0.10),"dr":Vector3(-0.55,0.20,0.8)}],[0.30,{"hr":Vector3(-0.10,1.0,0.16),"dr":Vector3(0.65,0.0,0.75)}],[0.45,{}]])]
			f.brace=W(st,{"hip":Vector3(0,-0.26,0.02),"fl":Vector3(0.06,0,0.36),"hr":Vector3(-0.20,0.80,-0.12),"dr":Vector3(0.12,0.32,0.95)});f.wall=W(st,{"hip":Vector3(0,-0.14,0),"dr":Vector3(0.12,0.22,1.0)});f.shaft=true;f.two=0.46
		"lance":
			st=W(GUARD,{"hr":Vector3(-0.27,1.12,0.10),"dr":Vector3(0.10,0.10,1.0),"tilt":Vector3(0,0,0),"sp":Vector3(5,-4,0),"nk":Vector3(-3,4,0),"hl":Vector3(0.12,1.12,0.36)})
			f.attack=[blow(0.72,st,[[0.16,{"hr":Vector3(-0.30,1.13,-0.06),"sp":Vector3(9,-12,0)}],[0.31,{"hr":Vector3(-0.20,1.18,0.38),"dr":Vector3(0.06,0.02,1.0),"sp":Vector3(20,12,0),"nk":Vector3(-12,-8,0)},"hit"],[0.44,{"hr":Vector3(-0.22,1.17,0.30),"sp":Vector3(17,8,0)}]]),
				blow(0.72,st,[[0.19,{"hr":Vector3(-0.33,1.66,-0.08),"dr":Vector3(0.10,-0.15,1.0),"sp":Vector3(-7,-18,0),"nk":Vector3(6,16,0)}],[0.36,{"hr":Vector3(-0.17,1.44,0.50),"dr":Vector3(0.05,-0.45,0.9),"sp":Vector3(20,16,0),"nk":Vector3(-6,-12,0)},"hit"],[0.47,{"hr":Vector3(-0.19,1.46,0.42),"dr":Vector3(0.05,-0.40,0.9),"sp":Vector3(16,12,0)}]]),
				blow(0.72,st,[[0.20,{"xr":FLAT,"hr":Vector3(-0.50,1.12,0.02),"dr":Vector3(-0.45,-0.25,0.9),"sp":Vector3(8,-30,0),"nk":Vector3(-2,26,0)}],[0.38,{"xr":FLAT,"hr":Vector3(-0.16,1.02,0.46),"dr":Vector3(0.20,-0.42,0.9),"sp":Vector3(20,16,-6),"nk":Vector3(-6,-12,0)},"hit"],[0.49,{"xr":FLAT,"hr":Vector3(-0.02,1.02,0.42),"dr":Vector3(0.45,-0.35,0.8),"sp":Vector3(17,24,-6)}]])]
			f.guard=[blow(0.62,st,[[0.15,{"hl":Vector3(0.03,1.40,0.34),"sp":Vector3(14,14,0),"nk":Vector3(4,-14,0)},"hit"],[0.40,{"hl":Vector3(0.05,1.36,0.34),"sp":Vector3(10,10,0)}]]),blow(0.62,st,[[0.15,{"sp":Vector3(-10,-20,-9),"nk":Vector3(4,16,8),"hr":Vector3(-0.34,1.20,0.02)}],[0.40,{"sp":Vector3(-5,-12,-5)}]])];f.shaft=true
		"sling":
			st=W(GUARD,{"xr":DOWN,"hr":Vector3(-0.30,0.98,0.10),"dr":Vector3(0,-1.0,0.12),"hl":Vector3(0.12,1.06,0.34),"gl":0.4,"wrist":100.0})
			var whirl:=func(level: bool,release: float) -> Dictionary:
				var keys: Array=[]
				for i in 9:
					var a:=TAU*(i/8.0)*2.0
					var ring:=Vector3(cos(a),0.12,sin(a)) if level else Vector3(0.10,cos(a),sin(a))
					keys.append([0.05+(release-0.14)*i/8.0,W(COILED,{"xr":FLAT if level else DOWN,"hr":(Vector3(-0.27,1.80,-0.02) if level else Vector3(-0.50,1.30,0.02))+ring*0.05,"dr":ring,"hl":Vector3(0.22,1.42,0.46),"nk":Vector3(-4,44,0)})])
				keys.append([release,W(LUNGE,{"hr":Vector3(-0.12,1.58,0.56),"dr":Vector3(0.05,0.25,1.0),"hl":Vector3(0.36,1.08,0.05)}),"hit"])
				keys.append([release+0.10,W(LUNGE,{"hr":Vector3(0.12,1.10,0.52),"dr":Vector3(0.4,-0.6,0.7),"sp":Vector3(20,20,0)})])
				return blow(0.72,st,keys,0.04)
			f.attack=[whirl.call(true,0.42),whirl.call(false,0.44),
				blow(0.72,st,[[0.17,W(COILED,{"hr":Vector3(-0.36,0.96,-0.36),"dr":Vector3(-0.05,-0.55,-0.85)})],[0.33,W(LUNGE,{"hr":Vector3(-0.14,1.30,0.62),"dr":Vector3(0.0,0.55,0.85)}),"hit"],[0.44,W(LUNGE,{"hr":Vector3(-0.10,1.62,0.42),"dr":Vector3(0.0,1.0,0.0)})],[0.58,{"hr":Vector3(-0.24,1.10,0.24),"dr":Vector3(0,-0.6,0.8)}]])]
			f.extra=true
			f.guard=[blow(0.62,st,[[0.15,{"hip":Vector3(0,-0.36,-0.04),"tilt":Vector3(22,0,0),"sp":Vector3(30,0,0),"nk":Vector3(16,0,0),"hl":Vector3(0.10,1.28,0.40),"hr":Vector3(-0.12,1.26,0.38),"dr":Vector3(0,-0.6,-0.5)}],[0.36,{"hip":Vector3(0,-0.36,-0.04),"tilt":Vector3(22,0,0),"sp":Vector3(28,0,0),"nk":Vector3(12,0,0),"hl":Vector3(0.10,1.26,0.40),"hr":Vector3(-0.12,1.24,0.38)}]]),blow(0.62,st,[[0.16,{"hip":Vector3(-0.17,-0.17,-0.04),"fr":Vector3(-0.26,0,-0.16),"tilt":Vector3(6,-10,-14),"sp":Vector3(8,-8,-14),"nk":Vector3(-4,16,12)}],[0.36,{"hip":Vector3(-0.15,-0.15,-0.04),"fr":Vector3(-0.26,0,-0.16),"sp":Vector3(6,-8,-8)}]])]
		"bow":
			st=W(SHOOT,{"xl":DOWN,"xr":DOWN,"hl":Vector3(0.24,1.04,0.34),"dl":Vector3(0.10,0.80,0.60),"hr":Vector3(-0.10,1.02,0.26),"dr":Vector3(0.2,0.9,0.2),"tilt":Vector3(3,-22,0),"sp":Vector3(5,-12,0),"nk":Vector3(-4,31,0)})
			var shot:=func(nock: float,full: float,loose: float,up: float,low: float) -> Dictionary:
				var y:=1.47-low;var aim:=Vector3(0,up,1.0).normalized();var upright:=Vector3(0.10,1.0,-up)
				var body:=W(SHOOT,{"hip":Vector3(0,-0.04-low*0.9,0),"sp":Vector3(1-22*up,-22,0),"nk":Vector3(-1-16*up,48,0)})
				var bow_at:=Vector3(-0.06,y,0.0)+aim*0.68
				return blow(0.72,st,[[nock,W(body,{"hl":bow_at-aim*0.12,"dl":upright,"hr":bow_at-aim*0.26+Vector3(-0.02,0,0),"dr":upright,"gr":0.75})],[full,W(body,{"hl":bow_at,"dl":upright,"hr":Vector3(-0.13,y+0.03,0.02)-aim*0.02,"dr":upright,"gr":0.75,"er":Vector3(-1,0.15,-0.6),"sr":Vector3(-9,2,0)})],
					[loose,W(body,{"hl":bow_at,"dl":upright,"hr":Vector3(-0.135,y+0.03,0.0)-aim*0.02,"dr":upright,"gr":0.7,"er":Vector3(-1,0.15,-0.6),"sr":Vector3(-9,2,0)})],[loose+0.05,W(body,{"hl":bow_at+aim*0.02,"dl":upright+Vector3(0,0,0.35),"hr":Vector3(-0.27,y+0.02,-0.12),"dr":upright,"gr":0.1,"er":Vector3(-1,0.1,-0.7),"sr":Vector3(-11,2,0)})]],0.0)
			f.attack=[shot.call(0.12,0.36,0.52,0.04,0.0),shot.call(0.08,0.23,0.285,0.02,0.10),shot.call(0.14,0.38,0.49,0.55,0.0)]
			f.reload=[blow(1.1,st,[[0.28,{"hr":Vector3(-0.20,1.62,-0.13),"dr":Vector3(0.1,-0.4,-0.9),"er":Vector3(-1,0.4,0.2),"gr":0.3,"nk":Vector3(-1,22,-5)}],[0.36,{"hr":Vector3(-0.20,1.60,-0.14),"dr":Vector3(0.1,-0.4,-0.9),"er":Vector3(-1,0.4,0.2),"gr":0.8}],[0.60,{"hr":Vector3(-0.22,1.50,0.26),"dr":Vector3(0.3,0.6,0.4),"er":Vector3(-1,-0.2,0),"gr":0.8}],[0.82,{"hr":Vector3(0.08,1.12,0.36),"dr":Vector3(0.1,0.9,0.2),"gr":0.8,"nk":Vector3(12,18,0),"hl":Vector3(0.18,1.12,0.40)}]],0.0)]
			f.guard=[blow(0.62,st,[[0.15,{"hl":Vector3(0.05,1.36,0.44),"dl":Vector3(-0.85,0.5,0.05),"hr":Vector3(-0.26,1.22,0.22),"hip":Vector3(0,-0.12,-0.13),"sp":Vector3(-6,-10,0),"fr":Vector3(0,0,-0.32)},"hit"],[0.40,{"hl":Vector3(0.10,1.26,0.42),"dl":Vector3(-0.5,0.8,0.1),"hip":Vector3(0,-0.09,-0.09)}]]),blow(0.62,st,[[0.16,{"hip":Vector3(0,-0.38,-0.04),"tilt":Vector3(18,-14,0),"sp":Vector3(24,-8,0),"nk":Vector3(-10,22,0)}],[0.40,{"hip":Vector3(0,-0.36,-0.04),"tilt":Vector3(18,-14,0),"sp":Vector3(22,-8,0)}]])]
			f.extra=true
		"crossbow","gun":
			var gun:=name=="gun"
			st=W(W(SHOOT,piece(Vector3(-0.17,1.02,0.22),Vector3(0.50,0.66,0.55),Vector3(0,0.2,1),0.33)),{"tilt":Vector3(2,-22,0),"sp":Vector3(4,-12,0),"nk":Vector3(-3,31,0),"el":Vector3(0.4,-1,0)})
			var fire:=func(base: Dictionary,y: float,at: float) -> Dictionary:
				var aim:=W(base,{"xr":DOWN,"hr":Vector3(-0.115,y,0.25),"dr":Vector3(0,1.0,-0.02),"fore":0.30,"ul":-75.0,"gl":0.65,"gr":0.8,"er":Vector3(-0.8,-0.7,-0.2),"el":Vector3(0.25,-1,0.1),"nk":Vector3(9,45,9)})
				return blow(0.72,st,[[at*0.55,aim],[at,aim],[at+0.045,W(aim,{"hr":Vector3(-0.12,y+0.025,0.185),"dr":Vector3(0,1.0,-0.16),"sp":Vector3(-6,-25,0),"hip":(base.get("hip",Vector3.ZERO) as Vector3)+Vector3(0,0,-0.025)}),"hit"],[at+0.15,W(aim,{"hr":Vector3(-0.12,y-0.02,0.235)})]],0.0)
			f.attack=[fire.call(SHOOT,1.415,0.42),fire.call(W(SHOOT,{"hip":Vector3(0,-0.46,0),"fl":Vector3(0,0,0.36),"fr":Vector3(0,0.035,-0.28),"tr":Vector3(62,-40,0)}),0.955,0.46),
				blow(0.72,st,([[0.18,W(COILED,{"xr":DOWN,"hr":Vector3(-0.28,1.06,-0.10),"dr":Vector3(-0.1,1.0,-0.1),"hl":Vector3(0.02,1.12,0.30),"ul":-70.0})],[0.34,W(LUNGE,{"xr":DOWN,"hr":Vector3(-0.12,1.16,0.42),"dr":Vector3(0,1.0,-0.05),"hl":Vector3(-0.05,1.20,0.76),"ul":-70.0}),"hit"],[0.44,W(LUNGE,{"xr":DOWN,"hr":Vector3(-0.13,1.15,0.36),"dr":Vector3(0,1.0,-0.05),"hl":Vector3(-0.05,1.19,0.70),"ul":-70.0})]] if gun else
					[[0.18,W(COILED,{"xr":DOWN,"hr":Vector3(-0.32,1.18,-0.06),"dr":Vector3(-0.2,0.9,0.3),"hl":Vector3(0.0,1.36,0.30),"ul":-70.0})],[0.34,W(LUNGE,{"xr":DOWN,"hr":Vector3(-0.02,1.42,0.52),"dr":Vector3(-0.75,0.25,-0.6),"hl":Vector3(-0.27,1.22,0.40),"ul":-70.0}),"hit"],[0.46,W(LUNGE,{"xr":DOWN,"hr":Vector3(0.0,1.36,0.46),"dr":Vector3(-0.75,0.25,-0.6),"hl":Vector3(-0.24,1.18,0.36),"ul":-70.0})]])),
				fire.call(W(SHOOT,{"hip":Vector3(0,-0.13,0.03),"sp":Vector3(9,-20,0)}),1.18,0.34),
				blow(0.72,st,[[0.17,W(COILED,{"xr":DOWN,"hr":Vector3(-0.30,1.30,-0.02),"dr":Vector3(-0.1,0.55,-0.8),"hl":Vector3(-0.12,1.60,0.18),"ul":-60.0})],[0.36,W(DEEP,{"xr":DOWN,"hr":Vector3(-0.10,1.02,0.50),"dr":Vector3(0.0,0.95,0.35),"hl":Vector3(-0.05,0.92,0.80),"ul":-60.0}),"hit"],[0.48,W(DEEP,{"xr":DOWN,"hr":Vector3(-0.11,1.0,0.44),"dr":Vector3(0.0,0.95,0.35),"hl":Vector3(-0.05,0.90,0.74),"ul":-60.0})]]),
				blow(0.72,st,[[0.18,W(COILED,{"xr":DOWN,"hr":Vector3(-0.36,1.02,-0.12),"dr":Vector3(0.2,0.9,0.4),"hl":Vector3(-0.20,1.12,0.26),"ul":-70.0})],[0.35,W(LUNGE,{"xr":DOWN,"hr":Vector3(0.02,1.18,0.50),"dr":Vector3(0.5,0.85,0),"hl":Vector3(0.24,1.10,0.70),"ul":-70.0}),"hit"],[0.47,W(LUNGE,{"xr":DOWN,"hr":Vector3(0.10,1.16,0.42),"dr":Vector3(0.5,0.85,0),"hl":Vector3(0.36,1.08,0.56),"ul":-70.0})]])]
			if gun:
				# butt on the ground, ramrod down the barrel twice, up and primed
				var barrel:=Vector3(0.22,0.80,0.55).normalized();var root:=Vector3(-0.16,0.86,0.26)
				var stood:=W(W(st,piece(root,barrel,Vector3(0,0.2,1),0.4)),{"nk":Vector3(10,24,0),"sp":Vector3(9,-10,0),"ul":60.0,"gl":0.8})
				f.reload=[blow(1.8,st,[[0.28,W(stood,{"fore":0.86})],[0.52,W(stood,{"fore":0.52,"sp":Vector3(14,-10,0)})],[0.72,W(stood,{"fore":0.88})],[0.96,W(stood,{"fore":0.50,"sp":Vector3(14,-10,0)})],[1.14,W(stood,{"fore":0.34})],[1.45,W(piece(Vector3(-0.15,1.12,0.22),Vector3(0.15,0.25,1),Vector3(0,1,0),0.32),{"nk":Vector3(14,30,0)})]],0.0)]
			else:
				# foot in the stirrup, back straightens and pulls the string, then the bolt
				var low:=W(st,{"fore":0.0,"xr":DOWN,"hr":Vector3(-0.10,0.62,0.40),"dr":Vector3(0,0.10,1.0),"hl":Vector3(0.10,0.52,0.42),"ul":85.0,"gl":0.85,"hip":Vector3(0,-0.17,-0.15),"tilt":Vector3(38,-10,0),"sp":Vector3(26,-6,0),"nk":Vector3(-14,12,0)})
				f.reload=[blow(1.5,st,[[0.30,low],[0.44,W(low,{"hl":Vector3(0.10,0.48,0.42)})],[0.80,W(low,{"hl":Vector3(0.08,0.80,0.34),"hr":Vector3(-0.10,0.62,0.38),"hip":Vector3(0,-0.07,-0.08),"tilt":Vector3(20,-10,0),"sp":Vector3(12,-6,0),"nk":Vector3(2,12,0)}),"hit"],[1.08,W(piece(Vector3(-0.15,1.06,0.20),Vector3(0.12,0.15,1),Vector3(0,1,0),0.22),{"ul":60.0,"nk":Vector3(16,30,0)})],[1.26,W(piece(Vector3(-0.15,1.06,0.20),Vector3(0.12,0.15,1),Vector3(0,1,0),0.32),{"nk":Vector3(8,30,0)})]],0.0)]
			f.guard=[blow(0.62,st,[[0.15,{"xr":Vector3(0,0,1),"hr":Vector3(-0.26,1.42,0.36),"dr":Vector3(0.0,0.35,-1.0),"hl":Vector3(0.18,1.50,0.40),"ul":80.0,"hip":Vector3(0,-0.15,-0.10),"sp":Vector3(-6,-6,0),"tilt":Vector3(-2,-10,0),"nk":Vector3(-8,16,0)},"hit"],[0.34,{"hr":Vector3(-0.25,1.36,0.32),"dr":Vector3(0.0,0.4,-1.0),"hl":Vector3(0.17,1.44,0.36),"ul":80.0,"hip":Vector3(0,-0.16,-0.12)}]]),blow(0.62,st,[[0.16,{"hip":Vector3(0,-0.38,-0.04),"tilt":Vector3(16,-16,0),"sp":Vector3(20,-10,0),"nk":Vector3(-8,26,0),"hr":Vector3(-0.15,0.78,0.20),"hl":Vector3(0.08,0.94,0.42)}],[0.40,{"hip":Vector3(0,-0.35,-0.04),"tilt":Vector3(16,-16,0),"sp":Vector3(18,-10,0),"hr":Vector3(-0.15,0.80,0.20),"hl":Vector3(0.08,0.96,0.42)}]])]
	if f.get("extra",false):
		# at arm's length a bow or a sling still strikes: a jab, a sweep and a kick
		f.attack.append_array([
			blow(0.72,st,[[0.17,W(COILED,{"hr":Vector3(-0.32,1.18,-0.06),"hl":Vector3(0.22,1.20,0.36)})],[0.33,W(LUNGE,{"hr":Vector3(-0.05,1.46,0.72),"dr":Vector3(0.3,0.9,0),"hl":Vector3(0.28,1.10,0.10)}),"hit"],[0.45,W(LUNGE,{"hr":Vector3(-0.10,1.38,0.54),"dr":Vector3(0.3,0.9,0),"hl":Vector3(0.26,1.12,0.14)})]]),
			blow(0.72,st,[[0.18,W(LUNGE,{"hl":Vector3(0.44,1.36,0.06),"dl":Vector3(0.4,0.8,-0.4),"tilt":Vector3(3,24,0),"sp":Vector3(2,26,0),"nk":Vector3(-3,-38,0),"hip":Vector3(0,-0.12,-0.03),"fl":Vector3(0.05,0,0.26)})],[0.35,W(LUNGE,{"hl":Vector3(0.02,1.26,0.68),"dl":Vector3(-0.35,0.9,0.2),"tilt":Vector3(9,-12,0),"sp":Vector3(9,-16,0),"nk":Vector3(-8,24,0)}),"hit"],[0.46,W(LUNGE,{"hl":Vector3(-0.22,1.18,0.50),"dl":Vector3(-0.6,0.7,0.2),"sp":Vector3(8,-28,0)})]]),
			blow(0.72,st,[[0.17,{"fr":Vector3(-0.05,0.34,0.06),"tr":Vector3(20,-10,0),"hip":Vector3(0.06,-0.06,-0.04),"tilt":Vector3(-4,-6,0)}],[0.33,{"fr":Vector3(-0.02,0.62,0.62),"tr":Vector3(-24,-6,0),"hip":Vector3(0.06,-0.05,0.04),"tilt":Vector3(-20,8,0),"sp":Vector3(10,-4,0),"nk":Vector3(8,10,0)},"hit"],[0.46,{"fr":Vector3(-0.05,0.28,0.20),"tr":Vector3(14,-16,0),"hip":Vector3(0.05,-0.07,0.0)}]])])
	if name in ["spear","javelin","pike","lance"]:
		# a round shaft has no edge to keep in line
		for clip in f.attack+f.guard:
			for key in clip["keys"]:(key[1] as Dictionary).erase("xr")
	f.stance=st
	return f

## The same blow, begun and ended in another stance.
static func restance(clip: Dictionary,st: Dictionary) -> Dictionary:
	var c:=clip.duplicate();c["keys"]=(c["keys"] as Array).duplicate()
	c["keys"][0]=[0.0,st];c["keys"][-1]=[1.0,st];return c

## How the weapon travels: arms for walking ("ar" and "al" stay with the chest).
static func carried(name: String,run: bool) -> Dictionary:
	var shield:={"al":Vector3(0.0,-0.30,0.31),"dl":Vector3(0,1,0.05),"gl":0.95,"el":Vector3(0.8,-0.8,0)}
	var low:={"ar":Vector3(-0.09,-0.50,0.10),"dr":Vector3(0.05,-0.05,1.0),"gr":1.0,"er":Vector3(-0.4,-0.4,-1),"wrist":88.0}
	match name:
		"sword","mace","axe":return W(shield,W(low,{"ar":Vector3(-0.09,-0.40,0.20),"dr":Vector3(0.06,0.55,0.8)} if run or name!="sword" else {"ar":Vector3(-0.08,-0.42,0.16),"dr":Vector3(0.0,0.95,0.35)}))
		"spear","javelin","lance":return W(shield,W(low,{"ar":Vector3(-0.10,-0.46,0.06),"dr":Vector3(0.05,0.10,1.0)} if run else {"ar":Vector3(-0.09,-0.34,0.24),"dr":Vector3(0,1.0,0.08)}))
		"pike":return {"ar":Vector3(0.0,-0.33,0.24),"dr":Vector3(0.05,0.92,-0.38),"gr":1.0,"wrist":88.0,"two":0.30,"gl":1.0} if not run else {"ar":Vector3(-0.06,-0.40,-0.02),"dr":Vector3(0.12,0.14,1.0),"wrist":88.0,"two":0.55,"gr":1.0,"gl":1.0}
		"polearm":return {"ar":Vector3(-0.02,-0.36,0.25),"dr":Vector3(0.05,0.96,-0.26),"gr":1.0,"xr":DOWN,"wrist":88.0,"al":Vector3(0.06,-0.55,0.06),"gl":0.3} if not run else {"ar":Vector3(-0.04,-0.42,0.06),"dr":Vector3(0.30,0.40,0.85),"xr":DOWN,"wrist":88.0,"two":0.44,"gr":1.0,"gl":1.0}
		"bow":return {"al":Vector3(0.07,-0.46,0.14),"dl":Vector3(0.05,0.35,0.95),"xl":DOWN,"gl":1.0,"wrist":88.0,"ar":Vector3(-0.06,-0.55,0.05),"gr":0.3}
		"crossbow","gun":return W(piece(Vector3(0.0,-0.40,0.24),Vector3(0.50,0.70,0.45),Vector3(0,0.2,1),0.33,true),{"wrist":88.0,"el":Vector3(0.5,-1,0)})
	return {"ar":Vector3(-0.09,-0.50,0.08),"dr":Vector3(0,-1,0.1),"gr":1.0,"wrist":100.0}

static func clips(who: String) -> Dictionary:
	var c: Dictionary={}
	if who!="man":return c   # soldiers and heroes share one build of skeleton
	for name: String in Battle.FAMILIES:
		var f:=family(name);var st: Dictionary=f.stance;var p:="w_"+name+"_"
		for i in f.attack.size():c[p+"attack_%d"%(i+1)]=f.attack[i]
		for i in f.guard.size():c[p+"guard_%d"%(i+1)]=f.guard[i]
		for i in f.get("reload",[]).size():c[p+"reload_%d"%(i+1)]=f.reload[i]
		var bend:=(st.hip as Vector3)
		c[p+"ready"]=hold(Battle.READY_LENGTH*1.5,st,{"hip":bend+Vector3(0.018,-0.018,0.012),"sp":(st.sp as Vector3)+Vector3(2,3,0),"hr":(st.hr as Vector3)+Vector3(0.0,-0.018,0.012),"hl":(st.get("hl",Vector3.ZERO) as Vector3)+Vector3(0,-0.012,0.008)})
		var wall: Dictionary=f.get("wall",W(st,{"hl":Vector3(0.02,1.28,0.36),"hip":Vector3(0,-0.18,0),"nk":Vector3(2,12,0),"sp":Vector3(13,2,0)}))
		if Battle.HOLDS.get(name,[]).has("wall"):c[p+"hold_wall"]=hold(2.2,wall,{"hip":(wall.hip as Vector3)+Vector3(0.01,-0.012,0)})
		if f.has("brace"):c[p+"hold_brace"]=hold(2.4,f.brace,{"hip":(f.brace.hip as Vector3)+Vector3(0,-0.008,0.006)})
		# spent: the weapon sinks, the chest heaves
		var one:=not name in ["pike","polearm","bow","crossbow","gun"]
		var spent:=W(st,{"hip":Vector3(0,-0.07,-0.02),"tilt":Vector3(14,-6,0),"sp":Vector3(20,-4,0),"nk":Vector3(6,8,0)})
		if one:spent.merge({"hr":Vector3(-0.30,0.90,0.16),"dr":Vector3(0.05,-0.50,0.86) if name!="sling" else Vector3(0,-1,0.1),"hl":Vector3(0.24,0.96,0.26)},true)
		elif f.has("two"):spent.merge({"hr":Vector3(-0.12,0.98,0.30),"dr":Vector3(0.02,1.0,0.05),"two":0.28},true)
		c[p+"tired"]=hold(Battle.TIRED_LENGTH,spent,{"sp":Vector3(13,-4,0),"nk":Vector3(-1,8,0),"sl":Vector3(0,7,0),"sr":Vector3(0,7,0)},0.0)
		# courage failing: glances over both shoulders, half a step back
		c[p+"waver"]={"len":Battle.WAVER_LENGTH,"loop":true,"rate":20.0,"keys":[[0.0,W(st,{"hip":Vector3(0,-0.10,-0.10)})],[0.24,{"nk":Vector3(-7,88,0),"sp":Vector3(1,16,0),"hip":Vector3(0.02,-0.11,-0.13)}],[0.34,{"nk":Vector3(-7,84,0)}],[0.48,{"nk":Vector3(-4,14,0),"sp":Vector3(5,-6,0),"hip":Vector3(0,-0.12,-0.09)}],[0.70,{"nk":Vector3(-7,-46,0),"sp":Vector3(1,-26,0),"hip":Vector3(-0.02,-0.11,-0.13)}],[0.80,{"nk":Vector3(-7,-42,0)}]]}
		var up:=W(Rest.STAND,{"wrist":88.0,"xr":DOWN,"nk":Vector3(-14,0,0),"sp":Vector3(-8,0,0),"gr":1.0,"gl":0.9,"el":Vector3(0.9,-0.5,0),"er":Vector3(-0.9,-0.5,0)})
		var low:=W(up,{"hip":Vector3(0,-0.09,0),"sp":Vector3(-2,0,0)})
		if name=="bow":
			up.merge({"xl":DOWN,"hl":Vector3(0.25,1.90,0.12),"dl":Vector3(0,1,0.1),"hr":Vector3(-0.28,1.72,0.16),"ur":0.0},true);low.merge({"xl":DOWN,"hl":Vector3(0.25,1.68,0.16),"dl":Vector3(0,1,0.1),"hr":Vector3(-0.27,1.50,0.22),"ur":0.0},true)
		elif name in AIMED:
			up.merge({"hr":Vector3(-0.27,1.86,0.12),"dr":Vector3(0,0.1,-1.0),"hl":Vector3(0.28,1.70,0.16),"ul":0.0},true);low.merge({"hr":Vector3(-0.27,1.62,0.18),"dr":Vector3(0,0.1,-1.0),"hl":Vector3(0.27,1.48,0.22),"ul":0.0},true)
		else:
			up.merge({"hr":Vector3(-0.26,1.88,0.12),"dr":Vector3(0.05,1.0,0.12) if name!="sling" else Vector3(0.6,0.7,0),"hl":Vector3(0.28,1.62,0.22),"dl":Vector3(0,1,0)},true);low.merge({"hr":Vector3(-0.27,1.62,0.18),"dr":Vector3(0.05,1.0,0.2) if name!="sling" else Vector3(-0.6,0.7,0),"hl":Vector3(0.26,1.36,0.28),"dl":Vector3(0,1,0)},true)
		c[p+"cheer"]={"len":Battle.CHEER_LENGTH,"loop":true,"rate":24.0,"keys":[[0.0,low],[0.42,W(up,{"fl":Vector3(0.0,0.05,0.03),"fr":Vector3(0.0,0.05,-0.03),"tl":Vector3(24,8,0),"tr":Vector3(24,-10,0),"hip":Vector3(0,0.05,0)})],[0.62,up]]}
		var walk:=carried(name,false)
		c[p+"stand"]={"len":5.6,"loop":true,"rate":15.0,"life":1.0,"keys":[[0.0,Rest.weight(1.0,walk)],[0.30,Rest.weight(1.0,W(walk,{"nk":Vector3(-2,19,0)}))],[0.55,Rest.weight(-1.0,walk)],[0.80,Rest.weight(-1.0,W(walk,{"nk":Vector3(-1,-20,0)}))]]}
		var sway:=func(arms: Dictionary,amount: float) -> Callable:
			return func(t: float,_o: Dictionary) -> Dictionary:
				var out:=arms.duplicate();var b:=cos(TAU*2.0*(t-0.31))*amount
				for k in ["al","ar"]:
					if out.has(k):out[k]=(out[k] as Vector3)+Vector3(0,b,0)
				if not out.has("dl") and not out.has("two") and out.has("al") and float(out.get("gl",0))<0.5:out.al=(out.al as Vector3)+Vector3(0,0.01,-0.14*cos(TAU*(t-0.04)))
				if name=="bow":out.ar=(out.ar as Vector3)+Vector3(0,0.01,0.14*cos(TAU*(t-0.04)))
				return out
		c[p+"carry"]=armed_gait(false,sway.call(walk,0.008));c[p+"run"]=armed_gait(true,sway.call(carried(name,true),0.014))
		c[p+"hit"]=blow(0.42,st,[[0.09,{"sp":Vector3(-14,8,-6),"nk":Vector3(-16,6,0),"hip":Vector3(-0.02,-0.13,-0.09),"tilt":Vector3(-7,-4,0)},"hit"],[0.22,{"sp":Vector3(-7,2,-3),"nk":Vector3(-8,14,0),"hip":Vector3(-0.01,-0.13,-0.07)}]],0.0)
		var heavies: Array=heavy(st,f.get("shaft",false),float(f.get("two",0.0))) if not name in AIMED else []
		if name in AIMED:
			for n in [0,2,1]:heavies.append(stretch(f.attack[n],0.98))
		if name in ["spear","javelin","pike","lance"]:
			for clip in heavies:
				for key in clip["keys"]:(key[1] as Dictionary).erase("xr")
		for i in 3:c[p+"power_%d"%(i+1)]=heavies[i]
	return c

static func stretch(clip: Dictionary,length: float) -> Dictionary:
	var out:=clip.duplicate();out.len=length;return out

static func armed_gait(run: bool,hold_: Callable) -> Dictionary:
	var S:=Gaits.STRIDE
	if run:return Gaits.gait({"stance":0.37,"stride":S.jog_armed,"lift":0.10,"kick":0.16,"land":-9.0,"push":50.0,"front":0.40,"heel_off":0.42,"toe_up":4.0,"len":0.74,"sway":0.012,"roll":3.5,"twist":6.0,"width":-0.04,"bob":-0.032,"sink":0.085,"lean":11.0,"back":5.0,"chin":-11.0,"toes":4.0,"hold":hold_})
	return Gaits.gait({"stance":0.62,"stride":S.walk_formal,"lift":0.06,"len":1.12,"sway":0.026,"roll":3.0,"twist":5.0,"width":-0.02,"toes":6.0,"back":-1.0,"lean":2.0,"chin":-2.0,"bob":0.018,"hold":hold_})
