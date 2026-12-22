extends RefCounted
## Every trade and every tool has its own work. Right hand holds the tool; "dr" is the direction of
## its shaft towards the head. Moments of impact are listed in HumanClips.IMPACT_CLIPS.
const M:=preload("res://tools/human_moves/motion.gd")
const Rest:=preload("res://tools/human_moves/rest.gd")

## Feet apart, left one ahead: the footing for swinging something heavy.
const BRACED:={"fl":Vector3(0.05,0,0.21),"fr":Vector3(-0.07,0,-0.19),"tl":Vector3(0,8,0),"tr":Vector3(0,-38,0),"hip":Vector3(0,-0.07,0),"gl":1.0,"gr":1.0,
	"el":Vector3(0.7,-0.8,-0.3),"er":Vector3(-0.7,-0.8,-0.3)}
## Standing at a bench.
const BENCH:={"fl":Vector3(0.02,0,0.06),"fr":Vector3(-0.02,0,-0.06),"tl":Vector3(0,9,0),"tr":Vector3(0,-14,0),"hip":Vector3(0,-0.02,-0.02),"tilt":Vector3(6,0,0),"sp":Vector3(12,0,0),"nk":Vector3(12,0,0),
	"el":Vector3(0.7,-0.8,-0.4),"er":Vector3(-0.7,-0.8,-0.4),"gl":0.5,"gr":0.5}
## One knee on the ground (right), the left foot flat.
const KNEEL:={"fl":Vector3(0.04,0,0.33),"fr":Vector3(-0.03,0.035,-0.27),"tl":Vector3(0,8,0),"tr":Vector3(62,-4,0),"kr":0.05,"hip":Vector3(0,-0.465,0.0),"tilt":Vector3(8,0,0),"sp":Vector3(14,0,0),"nk":Vector3(8,0,0),
	"el":Vector3(0.8,-0.7,-0.3),"er":Vector3(-0.8,-0.7,-0.3),"gl":0.5,"gr":0.5}
## Both knees on the ground, sitting back on the heels.
const KNEES:={"fl":Vector3(0.0,-0.02,-0.36),"fr":Vector3(0.0,-0.02,-0.36),"tl":Vector3(78,4,0),"tr":Vector3(78,-4,0),"kl":0.10,"kr":0.10,"hip":Vector3(0,-0.64,-0.16),"tilt":Vector3(12,0,0),"sp":Vector3(16,0,0),"nk":Vector3(6,0,0),
	"el":Vector3(0.8,-0.6,-0.3),"er":Vector3(-0.8,-0.6,-0.3),"gl":0.4,"gr":0.4}
## Deep squat on flat feet.
const SQUAT:={"fl":Vector3(0.10,0,0.06),"fr":Vector3(-0.10,0,0.06),"tl":Vector3(0,20,0),"tr":Vector3(0,-20,0),"kl":0.45,"kr":0.45,"hip":Vector3(0,-0.62,-0.16),"tilt":Vector3(24,0,0),"sp":Vector3(24,0,0),"nk":Vector3(-14,0,0),
	"el":Vector3(1,-0.3,0),"er":Vector3(-1,-0.3,0),"gl":0.35,"gr":0.35}
## Bent from the hips with soft knees, hands near the ground.
const STOOP:={"fl":Vector3(0.05,0,0.16),"fr":Vector3(-0.06,0,-0.14),"tl":Vector3(0,10,0),"tr":Vector3(0,-22,0),"hip":Vector3(0,-0.15,-0.12),"tilt":Vector3(44,0,0),"sp":Vector3(26,0,0),"nk":Vector3(-24,0,0),
	"el":Vector3(0.8,-0.3,-0.4),"er":Vector3(-0.8,-0.3,-0.4),"gl":0.35,"gr":0.35}

static func clip(length: float,base: Dictionary,keys: Array,more: Dictionary={}) -> Dictionary:
	var c:={"len":length,"loop":true,"base":base,"keys":keys};c.merge(more,true);return c

static func clips(_who: String) -> Dictionary:
	var c: Dictionary={}
	# ---- axe: across the body into a standing trunk; the hips turn first, the blade comes last
	c.chop=clip(1.5,BRACED,[
		[0.0,{"xr":Vector3(0.45,0.85,0),"xl":Vector3(0.45,0.85,0),"hr":Vector3(-0.10,1.05,0.36),"dr":Vector3(0.35,0.35,0.85),"two":0.17,"tilt":Vector3(5,-6,0),"sp":Vector3(8,-6,0),"nk":Vector3(6,8,0)}],
		[0.24,{"hr":Vector3(-0.38,1.32,0.02),"dr":Vector3(-0.35,0.80,-0.35),"tilt":Vector3(1,-24,0),"sp":Vector3(-2,-30,4),"nk":Vector3(4,38,0),"hip":Vector3(-0.045,-0.055,-0.035)}],
		[0.40,{"hr":Vector3(-0.36,1.46,-0.03),"dr":Vector3(-0.35,0.55,-0.75),"tilt":Vector3(0,-26,0),"sp":Vector3(-4,-34,5),"hip":Vector3(-0.05,-0.05,-0.045)}],
		[0.58,{"hr":Vector3(0.04,0.93,0.47),"dr":Vector3(0.62,-0.14,0.76),"tilt":Vector3(12,12,0),"sp":Vector3(21,20,-3),"nk":Vector3(-4,-16,0),"hip":Vector3(0.045,-0.115,0.05)},"hit"],
		[0.66,{"hr":Vector3(0.035,0.945,0.465),"dr":Vector3(0.60,-0.12,0.78)}],
		[0.80,{"hr":Vector3(-0.03,0.99,0.36),"dr":Vector3(0.50,0.10,0.85),"tilt":Vector3(6,4,0),"sp":Vector3(12,6,0),"hip":Vector3(0.0,-0.08,0.0),"nk":Vector3(5,-4,0)}]],{"arc":true,"lead":0.055})
	# downwards, into a log on the ground
	c.chop_low=clip(1.6,BRACED,[
		[0.0,{"xr":Vector3(1,0.1,0),"xl":Vector3(1,0.1,0),"hr":Vector3(-0.07,0.90,0.44),"dr":Vector3(0.05,0.25,1.0),"two":0.16,"tilt":Vector3(9,0,0),"sp":Vector3(14,0,0),"nk":Vector3(8,0,0),"fl":Vector3(0.09,0,0.10),"fr":Vector3(-0.09,0,-0.06)}],
		[0.30,{"hr":Vector3(-0.15,1.62,0.10),"dr":Vector3(-0.05,0.85,-0.45),"tilt":Vector3(-3,-6,0),"sp":Vector3(-11,-6,0),"nk":Vector3(14,4,0),"hip":Vector3(0,-0.03,-0.02)}],
		[0.42,{"hr":Vector3(-0.13,1.70,0.02),"dr":Vector3(-0.02,0.45,-0.9),"sp":Vector3(-14,-5,0)}],
		[0.60,{"hr":Vector3(-0.03,0.62,0.52),"dr":Vector3(0.05,-0.38,0.92),"tilt":Vector3(30,0,0),"sp":Vector3(31,0,0),"nk":Vector3(-14,0,0),"hip":Vector3(0,-0.21,-0.07)},"hit"],
		[0.70,{"hr":Vector3(-0.03,0.64,0.51),"dr":Vector3(0.05,-0.34,0.94)}],[0.84,{"hr":Vector3(-0.05,0.80,0.47),"dr":Vector3(0.05,0.0,1.0),"tilt":Vector3(18,0,0),"sp":Vector3(22,0,0),"nk":Vector3(-2,0,0),"hip":Vector3(0,-0.13,-0.03)}]],{"arc":true,"lead":0.05})
	# ---- pick: a high arc over the head into rock
	c.activity_mine=clip(1.9,BRACED,[
		[0.0,{"xr":Vector3(1,0.1,0),"xl":Vector3(1,0.1,0),"hr":Vector3(-0.09,0.90,0.40),"dr":Vector3(0.05,0.10,1.0),"two":0.19,"tilt":Vector3(12,0,0),"sp":Vector3(18,0,0),"nk":Vector3(2,0,0)}],
		[0.26,{"hr":Vector3(-0.24,1.40,0.14),"dr":Vector3(-0.15,0.95,0.05),"tilt":Vector3(0,-10,0),"sp":Vector3(-4,-10,3),"nk":Vector3(8,10,0),"hip":Vector3(-0.02,-0.04,-0.03)}],
		[0.44,{"hr":Vector3(-0.13,1.74,-0.02),"dr":Vector3(-0.03,0.25,-1.0),"tilt":Vector3(-5,-4,0),"sp":Vector3(-17,-5,0),"nk":Vector3(14,4,0),"hip":Vector3(0,-0.025,-0.04)}],
		[0.63,{"hr":Vector3(-0.03,0.80,0.53),"dr":Vector3(0.04,-0.32,0.95),"tilt":Vector3(24,0,0),"sp":Vector3(30,0,0),"nk":Vector3(-14,0,0),"hip":Vector3(0,-0.17,-0.03)},"hit"],
		[0.72,{"hr":Vector3(-0.04,0.83,0.51),"dr":Vector3(0.05,-0.26,0.96)}],[0.84,{"hr":Vector3(-0.06,0.86,0.40),"dr":Vector3(0.05,-0.12,1.0),"tilt":Vector3(17,-4,0),"sp":Vector3(22,-4,0),"nk":Vector3(-2,0,0)}]],{"arc":true,"lead":0.06})
	# prising a loosened block out
	c.pry=clip(2.4,BRACED,[[0.0,{"xr":Vector3(1,0.1,0),"xl":Vector3(1,0.1,0),"hr":Vector3(-0.08,0.76,0.42),"dr":Vector3(0.05,-0.45,0.9),"two":0.19,"tilt":Vector3(22,0,0),"sp":Vector3(24,0,0),"nk":Vector3(-8,0,0),"hip":Vector3(0,-0.15,0.02)}],
		[0.42,{"hr":Vector3(-0.08,0.66,0.26),"dr":Vector3(0.05,-0.12,1.0),"tilt":Vector3(16,0,0),"sp":Vector3(8,0,0),"hip":Vector3(0,-0.22,-0.17)}],[0.60,{"hr":Vector3(-0.07,0.62,0.22),"dr":Vector3(0.05,0.0,1.0),"hip":Vector3(0,-0.23,-0.2),"sp":Vector3(4,0,0)}],[0.82,{"hr":Vector3(-0.08,0.78,0.38),"dr":Vector3(0.05,-0.35,0.95),"sp":Vector3(20,0,0),"hip":Vector3(0,-0.15,0.0)}]])
	# picking up ore or stones with both hands, looking at them, throwing them on the heap
	c.lift_stone=clip(3.2,STOOP,[[0.0,{"hl":Vector3(0.13,0.92,0.33),"hr":Vector3(-0.13,0.92,0.33),"ul":-20.0,"ur":-20.0,"hip":Vector3(0,-0.04,0),"tilt":Vector3(5,0,0),"sp":Vector3(8,0,0),"nk":Vector3(8,0,0)}],
		[0.24,{"hl":Vector3(0.15,0.17,0.52),"hr":Vector3(-0.15,0.17,0.52),"hip":Vector3(0,-0.34,-0.20),"tilt":Vector3(48,0,0),"sp":Vector3(24,0,0),"nk":Vector3(-20,0,0)}],[0.32,{"hl":Vector3(0.12,0.17,0.50),"hr":Vector3(-0.12,0.17,0.50),"gl":0.55,"gr":0.55}],
		[0.58,{"hl":Vector3(0.12,1.04,0.30),"hr":Vector3(-0.12,1.02,0.30),"hip":Vector3(0,-0.05,-0.02),"tilt":Vector3(-3,0,0),"sp":Vector3(2,0,0),"nk":Vector3(14,0,0)}],
		[0.76,{"hl":Vector3(0.35,1.0,0.28),"hr":Vector3(0.14,0.99,0.36),"tilt":Vector3(4,18,0),"sp":Vector3(6,26,0),"nk":Vector3(6,18,0)}],[0.84,{"hl":Vector3(0.48,0.88,0.30),"hr":Vector3(0.25,0.88,0.42),"gl":0.1,"gr":0.1}]])
	# ---- spade: drive it in with the foot, lift, throw to the left
	c.activity_dig=clip(2.6,BRACED,[
		[0.0,{"hr":Vector3(-0.10,0.98,0.30),"dr":Vector3(0.05,-0.80,0.45),"two":0.36,"tilt":Vector3(10,0,0),"sp":Vector3(14,0,0),"nk":Vector3(4,0,0)}],
		[0.13,{"fl":Vector3(0.0,0.24,0.33),"tl":Vector3(6,4,0),"hip":Vector3(-0.05,-0.035,0.0)}],
		[0.24,{"fl":Vector3(0.0,0.11,0.35),"hr":Vector3(-0.10,0.83,0.34),"dr":Vector3(0.05,-0.88,0.38),"tilt":Vector3(17,0,0),"sp":Vector3(20,0,0),"hip":Vector3(0.01,-0.10,0.07)},"hit"],
		[0.36,{"fl":Vector3(0.05,0,0.22),"hr":Vector3(-0.09,0.62,0.18),"dr":Vector3(0.05,-0.42,0.9),"tilt":Vector3(26,0,0),"sp":Vector3(26,0,0),"nk":Vector3(-14,0,0),"hip":Vector3(0,-0.20,-0.10)}],
		[0.54,{"hr":Vector3(-0.10,0.93,0.20),"dr":Vector3(0.25,-0.10,0.95),"tilt":Vector3(4,4,0),"sp":Vector3(6,8,0),"nk":Vector3(6,4,0),"hip":Vector3(0,-0.06,-0.03)}],
		[0.68,{"hr":Vector3(0.10,1.02,0.30),"dr":Vector3(0.95,0.18,0.35),"tilt":Vector3(3,26,0),"sp":Vector3(4,30,0),"nk":Vector3(6,14,0),"hip":Vector3(0.05,-0.06,0.03)}],
		[0.76,{"hr":Vector3(0.09,1.0,0.31),"dr":Vector3(0.95,-0.25,0.35)}],[0.90,{"hr":Vector3(-0.08,1.0,0.28),"dr":Vector3(0.25,-0.6,0.7),"tilt":Vector3(7,6,0),"sp":Vector3(10,6,0),"hip":Vector3(0,-0.05,0)}]],{"lead":0.05})
	# ---- hammer: at the anvil, on an upright, on the ground
	c.activity_forge=clip(1.25,BENCH,[
		[0.0,{"xr":Vector3(1,0.1,0),"hr":Vector3(-0.17,1.18,0.36),"dr":Vector3(0.12,0.55,0.8),"gr":1.0,"hl":Vector3(0.17,0.98,0.36),"dl":Vector3(-0.28,-0.05,1.0),"gl":1.0,"fl":Vector3(0.06,0,0.16),"fr":Vector3(-0.05,0,-0.14),"hip":Vector3(0,-0.05,0)}],
		[0.34,{"hr":Vector3(-0.27,1.52,0.18),"dr":Vector3(-0.05,0.95,-0.25),"tilt":Vector3(2,-8,0),"sp":Vector3(3,-14,3),"nk":Vector3(18,14,0)}],
		[0.62,{"hr":Vector3(-0.10,0.985,0.41),"dr":Vector3(0.22,-0.10,0.97),"tilt":Vector3(10,3,0),"sp":Vector3(20,7,0),"nk":Vector3(9,-4,0),"hip":Vector3(0,-0.075,0.01)},"hit"],
		[0.72,{"hr":Vector3(-0.115,1.06,0.40),"dr":Vector3(0.2,0.15,0.95)}],[0.84,{"hr":Vector3(-0.11,1.03,0.41),"dr":Vector3(0.2,0.05,0.97),"hl":Vector3(0.175,0.995,0.35)}]],{"arc":true,"lead":0.03})
	# tongs: turning the piece in the coals, looking at its colour, cooling it in the trough
	c.tongs=clip(4.6,BENCH,[[0.0,{"hr":Vector3(-0.13,1.0,0.42),"dr":Vector3(0.10,-0.12,1.0),"gr":0.95,"hl":Vector3(0.25,0.98,0.30),"ul":40.0,"nk":Vector3(9,0,0)}],[0.12,{"hr":Vector3(-0.10,0.99,0.47),"tilt":Vector3(13,0,0)}],[0.22,{"hr":Vector3(-0.14,1.01,0.42),"wr":Vector3(0,14,0)}],
		[0.36,{"hr":Vector3(-0.20,1.24,0.34),"dr":Vector3(0.28,0.30,0.9),"wr":Vector3(0,0,0),"tilt":Vector3(3,0,0),"sp":Vector3(4,-4,0),"nk":Vector3(6,-10,5),"hl":Vector3(0.10,1.36,0.30),"ul":70.0,"gl":0.1}],[0.50,{"hr":Vector3(-0.20,1.26,0.33),"nk":Vector3(8,-12,6)}],
		[0.64,{"hr":Vector3(-0.27,0.86,0.42),"dr":Vector3(-0.05,-0.75,0.66),"tilt":Vector3(18,-6,0),"sp":Vector3(20,-9,0),"nk":Vector3(-2,-6,0),"hip":Vector3(0,-0.09,-0.05),"hl":Vector3(0.24,0.88,0.36),"ul":60.0}],[0.84,{"hr":Vector3(-0.27,0.84,0.42),"nk":Vector3(-13,10,0)}]])
	# chisel or gouge pushed along the wood, the left palm behind it
	c.carve=clip(1.7,BENCH,[[0.0,{"hr":Vector3(-0.12,1.04,0.34),"dr":Vector3(0.22,-0.22,0.95),"gr":1.0,"hl":Vector3(0.05,1.02,0.42),"ul":80.0,"gl":0.45,"er":Vector3(-0.7,-0.5,-0.9),"nk":Vector3(17,0,0)}],[0.45,{"hr":Vector3(-0.04,0.99,0.50),"tilt":Vector3(12,3,0),"sp":Vector3(17,5,0),"hip":Vector3(0,-0.035,0.03),"sr":Vector3(6,0,0)}],[0.62,{"hr":Vector3(-0.07,1.06,0.46),"dr":Vector3(0.2,0.05,0.97)}]],{"lead":0.04})
	# frame saw for two, worked from one end; engine saw; drill
	c.saw_two={"len":1.5,"loop":true,"at":func(t: float) -> Dictionary:
		var w:=cos(t*TAU)
		return M.with(BRACED,{"hr":Vector3(-0.05,0.90,0.36+0.17*w),"dr":Vector3(0,1.0,0.06),"two":0.115,"xr":Vector3(1,0,0),"tilt":Vector3(16+9*w,0,0),"sp":Vector3(17+5*w,3*w,0),"nk":Vector3(-7-6*w,0,0),"hip":Vector3(0,-0.13,0.05*w)})}
	c.engine_saw=clip(3.4,BRACED,[[0.0,{"hr":Vector3(-0.13,0.98,0.30),"dr":Vector3(0,1.0,0.1),"xr":Vector3(1,0,0),"hl":Vector3(0.05,1.09,0.44),"ul":85.0,"tilt":Vector3(10,-6,0),"sp":Vector3(11,-4,0),"nk":Vector3(8,6,0)}],[0.55,{"hr":Vector3(-0.12,0.76,0.36),"hl":Vector3(0.06,0.86,0.50),"tilt":Vector3(20,-6,0),"sp":Vector3(17,-4,0),"hip":Vector3(0,-0.17,-0.03),"nk":Vector3(1,6,0)}],[0.80,{"hr":Vector3(-0.13,1.0,0.28),"hl":Vector3(0.05,1.11,0.42),"tilt":Vector3(6,-6,0),"sp":Vector3(7,-4,0),"hip":Vector3(0,-0.06,0)}]])
	c.drill=clip(2.8,Rest.STAND,[[0.0,{"hr":Vector3(-0.09,1.34,0.34),"dr":Vector3(0,1.0,0.05),"xr":Vector3(1,0,0),"gr":0.9,"hl":Vector3(0.10,1.40,0.36),"ul":40.0,"el":Vector3(0.7,-1,0),"er":Vector3(-0.7,-1,-0.3),"fl":Vector3(0.03,0,0.16),"fr":Vector3(-0.03,0,-0.12),"nk":Vector3(2,-3,0)}],[0.5,{"hr":Vector3(-0.08,1.34,0.44),"hl":Vector3(0.10,1.40,0.45),"tilt":Vector3(7,0,0),"hip":Vector3(0,-0.03,0.05)}],[0.72,{"hr":Vector3(-0.10,1.32,0.28),"hl":Vector3(0.10,1.38,0.30),"nk":Vector3(-3,4,4),"tilt":Vector3(0,0,0),"hip":Vector3(0,-0.012,0)}]])
	c.bellows=clip(2.0,BRACED,[[0.0,{"hr":Vector3(-0.10,1.20,0.36),"dr":Vector3(1,0,0.1),"hl":Vector3(0.14,1.20,0.36),"dl":Vector3(-1,0,0.1),"tilt":Vector3(3,0,0),"sp":Vector3(3,0,0),"nk":Vector3(6,0,0)}],
		[0.46,{"hr":Vector3(-0.10,0.76,0.40),"hl":Vector3(0.14,0.76,0.40),"tilt":Vector3(20,0,0),"sp":Vector3(22,0,0),"nk":Vector3(-10,0,0),"hip":Vector3(0,-0.16,0.02)}]],{"lead":0.05})
	c.hammer_wall=clip(1.3,Rest.STAND,[[0.0,{"xr":Vector3(1,0.1,0),"hr":Vector3(-0.16,1.40,0.36),"dr":Vector3(0.12,0.65,0.7),"gr":1.0,"hl":Vector3(0.10,1.42,0.47),"ul":10.0,"gl":0.6,"el":Vector3(0.6,-1,0),"er":Vector3(-0.7,-0.9,-0.2),"fl":Vector3(0.03,0,0.14),"fr":Vector3(-0.03,0,-0.10),"nk":Vector3(-1,-4,0)}],
		[0.36,{"hr":Vector3(-0.27,1.55,0.13),"dr":Vector3(-0.1,0.9,-0.35),"sp":Vector3(-3,-12,3),"nk":Vector3(0,9,0)}],[0.60,{"hr":Vector3(-0.045,1.42,0.44),"dr":Vector3(0.22,0.18,0.95),"sp":Vector3(7,7,0),"nk":Vector3(0,-6,0),"hip":Vector3(0.01,-0.03,0.02)},"hit"],[0.72,{"hr":Vector3(-0.09,1.42,0.40),"dr":Vector3(0.18,0.40,0.88)}]],{"arc":true,"lead":0.03})
	c.hammer_kneel=clip(1.3,KNEEL,[[0.0,{"xr":Vector3(1,0.1,0),"hr":Vector3(-0.15,0.62,0.48),"dr":Vector3(0.12,0.55,0.8),"gr":1.0,"hl":Vector3(0.12,0.24,0.60),"ul":80.0,"gl":0.5}],
		[0.36,{"hr":Vector3(-0.27,1.0,0.26),"dr":Vector3(-0.05,0.95,-0.2),"sp":Vector3(8,-12,2),"nk":Vector3(16,10,0)}],[0.60,{"hr":Vector3(-0.07,0.34,0.55),"dr":Vector3(0.2,-0.05,0.98),"sp":Vector3(27,5,0),"tilt":Vector3(14,0,0),"nk":Vector3(-2,-4,0)},"hit"],[0.72,{"hr":Vector3(-0.10,0.43,0.53),"dr":Vector3(0.18,0.25,0.93)}]],{"arc":true,"lead":0.03})
	c.fit_beam=clip(4.0,Rest.STAND,[[0.0,{"hl":Vector3(0.27,1.12,0.40),"hr":Vector3(-0.27,1.12,0.40),"ul":-30.0,"ur":-30.0,"gl":0.7,"gr":0.7,"el":Vector3(0.7,-1,0),"er":Vector3(-0.7,-1,0),"sp":Vector3(0,0,0),"fl":Vector3(0.05,0,0.13),"fr":Vector3(-0.05,0,-0.13)}],
		[0.32,{"hl":Vector3(0.27,1.74,0.34),"hr":Vector3(-0.27,1.74,0.34),"nk":Vector3(-24,0,0),"sp":Vector3(-9,0,0),"hip":Vector3(0,-0.01,0.03)}],[0.45,{"hl":Vector3(0.28,1.77,0.36),"hr":Vector3(-0.28,1.72,0.36),"tilt":Vector3(0,0,3)}],[0.58,{"hl":Vector3(0.27,1.73,0.36),"hr":Vector3(-0.27,1.77,0.36),"tilt":Vector3(0,0,-3)}],
		[0.70,{"hl":Vector3(0.27,1.75,0.35),"hr":Vector3(-0.27,1.75,0.35),"tilt":Vector3(0,0,0)}],[0.88,{"hl":Vector3(0.27,1.05,0.35),"hr":Vector3(-0.27,1.05,0.35),"nk":Vector3(0,0,0),"sp":Vector3(3,0,0),"gl":0.3,"gr":0.3}]])
	c.plaster=clip(2.8,Rest.STAND,[[0.0,{"hr":Vector3(-0.22,0.98,0.42),"ur":35.0,"gr":0.55,"hl":Vector3(0.17,1.08,0.30),"ul":-85.0,"gl":0.4,"er":Vector3(-0.9,-0.7,0),"el":Vector3(0.6,-1,-0.1),"fl":Vector3(0.04,0,0.10),"fr":Vector3(-0.04,0,-0.08)}],
		[0.24,{"hr":Vector3(-0.10,1.60,0.46),"sp":Vector3(-3,4,-4),"nk":Vector3(-10,-3,0)}],[0.48,{"hr":Vector3(0.10,1.12,0.47),"sp":Vector3(5,9,0),"nk":Vector3(3,3,0)}],[0.70,{"hr":Vector3(-0.27,1.42,0.43),"sp":Vector3(-1,-9,0),"nk":Vector3(-4,-7,0)}],[0.87,{"hr":Vector3(0.13,1.08,0.31),"sp":Vector3(5,4,0),"nk":Vector3(12,8,0)}]])
	c.measure=clip(4.4,KNEEL,[[0.0,{"hl":Vector3(0.13,0.20,0.62),"hr":Vector3(-0.05,0.21,0.61),"ul":75.0,"ur":75.0,"sp":Vector3(24,0,0),"tilt":Vector3(16,0,0)}],[0.3,{"hr":Vector3(-0.40,0.20,0.54),"sp":Vector3(24,-14,4),"nk":Vector3(6,-14,0)}],[0.5,{"hr":Vector3(-0.40,0.20,0.54),"nk":Vector3(6,16,0)}],
		[0.75,{"hr":Vector3(-0.12,1.12,0.30),"ur":20.0,"sp":Vector3(4,0,0),"tilt":Vector3(4,0,0),"nk":Vector3(-9,-8,0)}]])
	# ---- saw at the workshop trestle: the blade follows sin(phase), see workshop_motion.gd
	c.activity_saw={"len":1.1,"loop":true,"at":func(t: float) -> Dictionary:
		var w:=sin(t*TAU);var v:=cos(t*TAU)
		return M.with(BRACED,{"hr":Vector3(-0.09+0.02*w,1.20,0.36+0.20*w),"dr":Vector3(0.04,0.95,0.18),"gr":1.0,"hl":Vector3(0.24,0.99,0.62),"ul":88.0,"gl":0.45,"tilt":Vector3(13+3*w,-5+4*w,0),"sp":Vector3(17+4*w,-7+9*w,0),"nk":Vector3(4,3-5*w,0),
			"hip":Vector3(0,-0.09,0.012*w),"sr":Vector3(9*w,0,0),"er":Vector3(-0.5,-0.7,-1.0),"wr":Vector3(0,3*v,0)})}
	# ---- mason: left hand on the chisel, short blows
	c.activity_dress_stone=clip(1.5,BENCH,[[0.0,{"xr":Vector3(1,0.1,0),"hr":Vector3(-0.17,1.15,0.34),"dr":Vector3(0.2,0.5,0.8),"gr":1.0,"hl":Vector3(0.10,1.05,0.44),"dl":Vector3(-0.15,0.92,-0.36),"gl":1.0}],
		[0.36,{"hr":Vector3(-0.27,1.33,0.20),"dr":Vector3(-0.02,0.95,0.0),"sp":Vector3(7,-9,2),"nk":Vector3(15,9,0)}],[0.61,{"hr":Vector3(-0.05,1.135,0.385),"dr":Vector3(0.45,-0.05,0.85),"sp":Vector3(17,5,0),"nk":Vector3(10,-3,0),"hl":Vector3(0.105,1.035,0.45)},"hit"],[0.71,{"hr":Vector3(-0.10,1.17,0.37),"dr":Vector3(0.35,0.2,0.9)}]],{"arc":true,"lead":0.03})
	c.brush_off=clip(2.6,BENCH,[[0.0,{"hr":Vector3(-0.23,1.0,0.22),"dr":Vector3(0.1,0.0,1.0),"gr":0.9,"hl":Vector3(0.27,0.97,0.46),"ul":88.0,"gl":0.15,"sp":Vector3(16,6,0),"nk":Vector3(10,4,0)}],[0.25,{"hl":Vector3(-0.06,0.97,0.52)}],[0.45,{"hl":Vector3(0.24,0.98,0.50)}],[0.65,{"hl":Vector3(-0.06,1.0,0.46),"tilt":Vector3(14,0,0),"nk":Vector3(18,0,0)}]])
	# ---- weaver: the shuttle crosses, then the beater packs the thread (phases of workshop_motion.gd)
	c.activity_weave={"len":2.4,"loop":true,"at":func(t: float) -> Dictionary:
		var slide:=smoothstep(.0,.30,t)-smoothstep(.58,.88,t)
		var pack:=smoothstep(.33,.45,t)*(1.0-smoothstep(.46,.58,t))
		var x:=-0.30+0.62*slide
		return M.with(BENCH,{"hr":Vector3(lerpf(-0.30,-0.04,slide),1.09,0.45),"hl":Vector3(lerpf(0.06,0.32,slide),1.09-0.03*pack,0.47-0.13*pack),"ur":78.0,"ul":78.0,"gr":0.35+0.25*(1.0-slide),"gl":0.35+0.25*slide,
			"sp":Vector3(13-6*pack,x*22.0,0),"nk":Vector3(15,x*24.0,0),"tilt":Vector3(6-3*pack,0,0),"hip":Vector3(x*0.05,-0.02,-0.02-0.02*pack)})}
	# distaff in the left hand, the spindle turned and let down by the right
	c.spin_thread=clip(3.4,Rest.weight(1.0),[[0.0,{"hl":Vector3(0.24,1.36,0.22),"dl":Vector3(0.05,1.0,0.1),"gl":0.8,"el":Vector3(0.7,-1,-0.2),"hr":Vector3(-0.09,1.30,0.33),"ur":5.0,"gr":0.55,"er":Vector3(-0.7,-0.9,-0.2),"nk":Vector3(8,3,2)}],
		[0.16,{"wr":Vector3(0,25,0),"gr":0.75}],[0.26,{"wr":Vector3(0,-20,0),"gr":0.3}],[0.62,{"hr":Vector3(-0.17,1.05,0.36),"wr":Vector3(0,0,0),"nk":Vector3(16,-7,2)}],[0.80,{"hr":Vector3(-0.20,0.99,0.35)}],[0.92,{"hr":Vector3(-0.12,1.24,0.33),"nk":Vector3(9,0,2),"gr":0.6}]])
	# ---- needle and thread
	c.activity_sew={"len":2.2,"loop":true,"at":func(t: float) -> Dictionary:
		var stitch:=smoothstep(.0,.28,t)*(1.0-smoothstep(.35,.60,t));var pull:=smoothstep(.40,.66,t)*(1.0-smoothstep(.76,.99,t))
		var hand:=Vector3(-0.13,1.20,0.29).lerp(Vector3(0.015,1.19,0.35),stitch).lerp(Vector3(-0.30,1.36,0.24),pull)
		return M.with(Rest.weight(1.0),{"hl":Vector3(0.09,1.18+0.012*stitch,0.34),"ul":-28.0,"gl":0.6,"el":Vector3(0.7,-1,-0.2),"hr":hand,"ur":12.0+30.0*stitch,"gr":0.62,"er":Vector3(-0.9,-0.7,-0.2),"wr":Vector3(0,18*stitch-10*pull,0),
			"nk":Vector3(23-7*pull,2-6*pull,3),"sp":Vector3(7,-3*pull,-5)})}
	# ---- quern and mill: two hands on the handle, the back goes round with the stone
	c.activity_mill={"len":1.7,"loop":true,"at":func(t: float) -> Dictionary:
		var x:=cos(t*TAU);var z:=sin(t*TAU)
		return M.with(BENCH,{"hr":Vector3(0.13*x-0.03,0.99,0.47+0.12*z),"hl":Vector3(0.13*x+0.05,1.05,0.47+0.12*z),"dr":Vector3(0,1,0),"dl":Vector3(0,1,0),"gl":1.0,"gr":1.0,"tilt":Vector3(12+4*z,4*x,0),"sp":Vector3(17+6*z,7*x,-3*x),"nk":Vector3(2-4*z,-4*x,0),
			"hip":Vector3(0.02*x,-0.055,-0.02+0.025*z),"fl":Vector3(0.05,0,0.15),"fr":Vector3(-0.05,0,-0.13)})}
	c.pour_grain=clip(3.4,BENCH,[[0.0,{"hl":Vector3(0.16,1.05,0.26),"hr":Vector3(-0.16,1.05,0.26),"ul":-40.0,"ur":-40.0,"tilt":Vector3(0,0,0),"sp":Vector3(2,0,0)}],[0.32,{"hl":Vector3(0.15,1.22,0.42),"hr":Vector3(-0.13,1.28,0.42),"ul":0.0,"ur":-70.0,"sp":Vector3(8,4,0),"nk":Vector3(12,0,0)}],
		[0.62,{"hl":Vector3(0.14,1.16,0.43),"hr":Vector3(-0.12,1.36,0.40),"sp":Vector3(9,6,5)}],[0.82,{"hl":Vector3(0.17,1.02,0.28),"hr":Vector3(-0.17,1.02,0.28),"sp":Vector3(3,0,0)}]])
	# ---- baker: heel of the hand into the dough, fold, turn; then the peel into the oven
	c.activity_bake={"len":2.0,"loop":true,"at":func(t: float) -> Dictionary:
		var push:=M.pulse(t,0.05,0.34,0.38,0.62);var fold:=M.pulse(t,0.60,0.76,0.80,0.98)
		return M.with(BENCH,{"hl":Vector3(0.08+0.05*fold,0.98+0.07*fold,0.36+0.17*push-0.03*fold),"hr":Vector3(-0.08+0.03*fold,0.98+0.12*fold,0.36+0.17*push-0.02*fold),"ul":85.0,"ur":85.0-40.0*fold,"gl":0.3+0.2*fold,"gr":0.3+0.3*fold,
			"tilt":Vector3(6+9*push,0,0),"sp":Vector3(11+9*push,-7*fold,0),"nk":Vector3(12-4*push,0,0),"hip":Vector3(0,-0.025-0.02*push,-0.05+0.06*push),"sl":Vector3(5*push,4*push,0),"sr":Vector3(5*push,4*push,0),"fl":Vector3(0.03,0,0.12),"fr":Vector3(-0.03,0,-0.12)})}
	c.oven=clip(4.2,BRACED,[[0.0,{"hr":Vector3(-0.18,0.98,0.10),"dr":Vector3(0.08,0.02,1.0),"two":0.42,"tilt":Vector3(4,-12,0),"sp":Vector3(8,-10,0),"nk":Vector3(4,16,0)}],[0.28,{"hr":Vector3(-0.13,0.94,0.42),"dr":Vector3(0.04,-0.05,1.0),"tilt":Vector3(18,4,0),"sp":Vector3(20,2,0),"nk":Vector3(-10,0,0),"hip":Vector3(0.02,-0.12,0.09)}],
		[0.36,{"dr":Vector3(0.04,-0.12,1.0)}],[0.50,{"hr":Vector3(-0.19,0.99,0.06),"dr":Vector3(0.08,0.0,1.0),"tilt":Vector3(3,-12,0),"sp":Vector3(4,-10,0),"nk":Vector3(5,16,0),"hip":Vector3(-0.02,-0.06,-0.04)}],[0.76,{"nk":Vector3(-4,2,0),"sp":Vector3(5,-6,0)}]])
	# ---- potter: both palms draw the clay up between them
	c.activity_pottery={"len":4.8,"loop":true,"at":func(t: float) -> Dictionary:
		var up:=M.pulse(t,0.06,0.44,0.50,0.60);var wet:=M.pulse(t,0.66,0.76,0.80,0.92);var tremble:=0.006*sin(t*TAU*9.0)
		return M.with(BENCH,{"hl":Vector3(0.115-0.025*up+tremble+0.20*wet,0.84+0.15*up-0.16*wet,0.55-0.12*wet),"hr":Vector3(-0.115+0.025*up-tremble,0.84+0.15*up,0.55),"ul":18.0,"ur":18.0,"gl":0.32,"gr":0.32,"wl":Vector3(-8,0,0),"wr":Vector3(-8,0,0),
			"hip":Vector3(0,-0.10,-0.10),"tilt":Vector3(20-3*up,6*wet,0),"sp":Vector3(26-6*up,8*wet,3*sin(t*TAU)),"nk":Vector3(4+4*up,14*wet-3*sin(t*TAU),0),"kl":0.12,"kr":0.12,"fl":Vector3(0.09,0,0.05),"fr":Vector3(-0.09,0,0.05)})}
	# ---- field: hoe, sickle, scythe, fork, sowing, planting, picking
	c.hoe=clip(1.7,BRACED,[[0.0,{"xr":Vector3(1,0.1,0),"xl":Vector3(1,0.1,0),"hr":Vector3(-0.10,1.0,0.36),"dr":Vector3(0.05,-0.15,1.0),"two":0.26,"tilt":Vector3(14,0,0),"sp":Vector3(18,0,0),"nk":Vector3(-2,0,0)}],[0.34,{"hr":Vector3(-0.15,1.24,0.24),"dr":Vector3(0.0,0.55,0.85),"tilt":Vector3(6,-6,0),"sp":Vector3(5,-6,0),"nk":Vector3(9,4,0)}],
		[0.55,{"hr":Vector3(-0.07,0.86,0.46),"dr":Vector3(0.05,-0.55,0.84),"tilt":Vector3(22,0,0),"sp":Vector3(25,0,0),"nk":Vector3(-12,0,0),"hip":Vector3(0,-0.12,0.0)},"hit"],[0.78,{"hr":Vector3(-0.09,0.88,0.24),"dr":Vector3(0.05,-0.60,0.80),"tilt":Vector3(18,-3,0),"sp":Vector3(18,-4,0),"hip":Vector3(0,-0.11,-0.06)}]],{"lead":0.04})
	c.reap=clip(2.5,STOOP,[[0.0,{"hr":Vector3(-0.38,0.50,0.42),"dr":Vector3(0.45,0.10,0.9),"gr":1.0,"hl":Vector3(0.05,0.60,0.56),"ul":10.0,"gl":0.25,"sp":Vector3(27,-12,0)}],[0.18,{"hl":Vector3(-0.06,0.58,0.58),"gl":0.85}],[0.30,{"hr":Vector3(-0.30,0.38,0.55),"dr":Vector3(0.65,0.05,0.75)}],
		[0.50,{"hr":Vector3(0.08,0.34,0.46),"dr":Vector3(0.95,0.0,0.15),"sp":Vector3(29,12,0),"tilt":Vector3(47,6,0)},"hit"],[0.66,{"hl":Vector3(0.10,0.74,0.50),"hr":Vector3(-0.08,0.50,0.42),"dr":Vector3(0.8,0.1,0.5),"sp":Vector3(21,8,0),"tilt":Vector3(38,3,0)}],
		[0.82,{"hl":Vector3(0.40,0.36,0.40),"gl":0.7,"sp":Vector3(24,20,0),"nk":Vector3(-14,14,0)}],[0.89,{"hl":Vector3(0.40,0.33,0.40),"gl":0.1}]])
	c.scythe=clip(2.3,BRACED,[[0.0,{"hr":Vector3(-0.34,0.82,0.22),"dr":Vector3(-0.45,-0.35,0.8),"two":0.34,"tilt":Vector3(16,-26,0),"sp":Vector3(16,-28,0),"nk":Vector3(-6,30,0),"fl":Vector3(0.12,0,0.05),"fr":Vector3(-0.12,0,0.02),"hip":Vector3(-0.05,-0.11,0)}],
		[0.46,{"hr":Vector3(0.16,0.80,0.30),"dr":Vector3(0.75,-0.35,0.55),"tilt":Vector3(16,24,0),"sp":Vector3(17,26,0),"nk":Vector3(-6,-24,0),"hip":Vector3(0.05,-0.12,0)}],[0.60,{"hr":Vector3(0.13,0.88,0.27),"dr":Vector3(0.72,-0.2,0.6)}]],{"lead":0.06})
	c.pitchfork=clip(2.6,BRACED,[[0.0,{"hr":Vector3(-0.16,0.90,0.18),"dr":Vector3(0.1,-0.45,0.9),"two":0.38,"tilt":Vector3(16,0,0),"sp":Vector3(18,0,0),"nk":Vector3(-4,0,0)}],[0.18,{"hr":Vector3(-0.12,0.74,0.38),"dr":Vector3(0.08,-0.48,0.88),"tilt":Vector3(26,0,0),"sp":Vector3(24,0,0),"hip":Vector3(0,-0.16,0.05)}],
		[0.50,{"hr":Vector3(-0.17,1.02,0.18),"dr":Vector3(0.2,0.55,0.8),"tilt":Vector3(0,0,0),"sp":Vector3(-2,4,0),"nk":Vector3(-9,0,0),"hip":Vector3(0,-0.05,-0.03)}],[0.64,{"hr":Vector3(-0.05,1.30,0.24),"dr":Vector3(0.45,0.80,0.45),"sp":Vector3(-7,16,-4),"nk":Vector3(-16,12,0)}],[0.72,{"dr":Vector3(0.65,0.45,0.62)}],[0.88,{"hr":Vector3(-0.15,1.0,0.18),"dr":Vector3(0.15,0.0,1.0),"sp":Vector3(6,2,0),"nk":Vector3(0,0,0)}]],{"lead":0.05})
	c.sow=clip(2.0,Rest.STAND,[[0.0,{"hl":Vector3(0.20,1.02,0.24),"ul":-60.0,"gl":0.5,"el":Vector3(0.7,-1,-0.2),"hr":Vector3(0.10,1.05,0.28),"ur":70.0,"gr":0.7,"er":Vector3(-0.8,-0.8,-0.1),"nk":Vector3(12,6,0),"fl":Vector3(0.03,0,0.14),"fr":Vector3(-0.03,0,-0.10)}],[0.18,{"hr":Vector3(0.08,1.09,0.33)}],
		[0.46,{"hr":Vector3(-0.60,1.13,0.42),"ur":-10.0,"gr":0.1,"sp":Vector3(2,-20,0),"tilt":Vector3(2,-10,0),"nk":Vector3(7,-4,0),"er":Vector3(-0.6,-1,0)}],[0.58,{"hr":Vector3(-0.66,1.05,0.28)}],[0.84,{"hr":Vector3(-0.06,0.98,0.34),"sp":Vector3(3,3,0),"tilt":Vector3(2,2,0),"ur":60.0,"gr":0.3}]],{"lead":0.05})
	c.plant=clip(3.6,KNEEL,[[0.0,{"hl":Vector3(0.12,0.40,0.52),"hr":Vector3(-0.14,0.42,0.50),"ul":50.0,"ur":50.0,"sp":Vector3(24,0,0),"tilt":Vector3(18,0,0),"nk":Vector3(2,0,0)}],[0.16,{"hr":Vector3(-0.05,0.10,0.62),"gr":0.6,"sp":Vector3(30,3,0),"tilt":Vector3(26,0,0)}],[0.26,{"hr":Vector3(-0.05,0.12,0.50)}],[0.36,{"hr":Vector3(-0.05,0.09,0.62)}],
		[0.52,{"hl":Vector3(0.02,0.11,0.61),"hr":Vector3(-0.16,0.22,0.55),"gl":0.6}],[0.66,{"hl":Vector3(0.10,0.09,0.60),"hr":Vector3(-0.10,0.09,0.60),"ul":88.0,"ur":88.0,"gl":0.15,"gr":0.15}],[0.76,{"hl":Vector3(0.08,0.07,0.60),"hr":Vector3(-0.08,0.07,0.60)}],[0.9,{"hl":Vector3(0.12,0.36,0.50),"hr":Vector3(-0.14,0.38,0.48),"sp":Vector3(20,0,0),"tilt":Vector3(14,0,0)}]])
	c.harvest=clip(2.8,Rest.weight(1.0),[[0.0,{"hl":Vector3(0.19,0.98,0.27),"ul":-65.0,"gl":0.5,"el":Vector3(0.8,-0.9,-0.2),"hr":Vector3(-0.14,1.12,0.42),"ur":35.0,"gr":0.2,"er":Vector3(-0.8,-0.8,-0.1),"nk":Vector3(8,-4,0),"sp":Vector3(6,-2,-3)}],[0.12,{"hr":Vector3(-0.20,1.20,0.56),"gr":0.35}],[0.20,{"gr":0.75}],
		[0.36,{"hr":Vector3(0.12,1.03,0.32),"ur":80.0,"nk":Vector3(14,9,0)}],[0.43,{"gr":0.15}],[0.60,{"hr":Vector3(0.02,0.86,0.58),"ur":40.0,"sp":Vector3(17,3,-3),"tilt":Vector3(8,0,3),"nk":Vector3(4,0,0)}],[0.68,{"gr":0.75}],[0.84,{"hr":Vector3(0.13,1.02,0.31),"ur":80.0,"sp":Vector3(8,2,-3),"tilt":Vector3(2,0,3),"nk":Vector3(13,8,0)}],[0.91,{"gr":0.15}]])
	c.pick_low=clip(3.0,SQUAT,[[0.0,{"hl":Vector3(0.26,0.40,0.38),"ul":-50.0,"gl":0.45,"hr":Vector3(-0.20,0.28,0.52),"ur":70.0,"gr":0.2}],[0.14,{"hr":Vector3(-0.24,0.14,0.62)}],[0.22,{"gr":0.7}],[0.40,{"hr":Vector3(0.16,0.42,0.42),"nk":Vector3(-8,10,0)}],[0.47,{"gr":0.15}],[0.64,{"hr":Vector3(0.0,0.13,0.66),"sp":Vector3(29,4,0),"nk":Vector3(-14,0,0)}],[0.72,{"gr":0.7}],[0.88,{"hr":Vector3(0.17,0.42,0.42),"sp":Vector3(24,0,0),"nk":Vector3(-8,10,0)}]])
	# with the basket or jug on the right arm the left hand does the picking
	c.pick_basket=M.holding(M.mirrored(c.harvest),{"dr":Vector3(0,1.0,0.05),"gr":1.0,"xr":Vector3(1,0,0)})
	c.pick_basket_low=M.holding(M.mirrored(c.pick_low),{"dr":Vector3(0,1.0,0.05),"gr":1.0,"xr":Vector3(1,0,0),"hr":Vector3(-0.30,0.46,0.34)})
	# jug: lowered to the water by the neck, filled, brought up against the hip
	c.fill_jug=clip(4.6,STOOP,[[0.0,M.with(Rest.weight(1.0),{"hr":Vector3(-0.20,1.12,0.20),"dr":Vector3(0,1.0,0.05),"gr":1.0,"hl":Vector3(-0.03,0.98,0.30),"ul":-30.0,"gl":0.4,"el":Vector3(0.8,-0.8,-0.2),"er":Vector3(-0.8,-0.7,-0.3)})],
		[0.26,M.with(STOOP,{"hr":Vector3(-0.10,0.52,0.50),"dr":Vector3(0,1.0,0.0),"hl":Vector3(0.22,0.60,0.34),"ul":70.0,"gl":0.3,"hip":Vector3(0,-0.26,-0.19)})],[0.36,{"hr":Vector3(-0.08,0.42,0.54),"dr":Vector3(0,0.55,-0.85)}],[0.54,{"hr":Vector3(-0.08,0.41,0.54),"dr":Vector3(0,0.7,-0.7),"nk":Vector3(-16,6,0)}],
		[0.66,{"hr":Vector3(-0.09,0.52,0.50),"dr":Vector3(0,1.0,0.0),"hl":Vector3(-0.02,0.40,0.50),"ul":-40.0}],[0.88,M.with(Rest.weight(1.0),{"hr":Vector3(-0.18,1.18,0.22),"dr":Vector3(0,1.0,0.05),"gr":1.0,"hl":Vector3(-0.02,1.02,0.30),"ul":-30.0,"el":Vector3(0.8,-0.8,-0.2),"er":Vector3(-0.8,-0.7,-0.3),"nk":Vector3(6,-6,0)})]])
	# ---- well: hand over hand on the rope, then the bucket over the edge
	c.water={"len":2.0,"loop":true,"at":func(t: float) -> Dictionary:
		var out:=M.with(BRACED,{"fl":Vector3(0.06,0,0.16),"fr":Vector3(-0.07,0,-0.12)})
		for s in ["r","l"]:
			var p:=fposmod(t+(0.0 if s=="r" else 0.5),1.0);var side:=1.0 if s=="l" else -1.0
			var down:=smoothstep(0.0,0.5,p)*(1.0-smoothstep(0.5,1.0,p))   # 0 high, 1 low
			var away:=sin(PI*clampf((p-0.5)*2.0,0.0,1.0))
			out["h"+s]=Vector3(side*(0.025+0.10*away),1.52-0.66*down,0.40-0.05*down+0.02*away);out["d"+s]=Vector3(0,1.0,-0.05);out["g"+s]=1.0-0.75*away
		var w:=sin(t*TAU)
		out.sp=Vector3(8+3*cos(t*TAU*2),7*w,3*w);out.tilt=Vector3(5,4*w,0);out.nk=Vector3(16,-5*w,0);out.hip=Vector3(0.015*w,-0.075-0.02*cos(t*TAU*2),0)
		return out}
	c.pour_water=clip(3.0,STOOP,[[0.0,{"hr":Vector3(-0.09,0.98,0.34),"dr":Vector3(1,0,0),"gr":1.0,"hl":Vector3(0.10,0.72,0.42),"ul":-60.0,"gl":0.4,"tilt":Vector3(8,0,0),"sp":Vector3(12,0,0),"nk":Vector3(8,0,0),"hip":Vector3(0,-0.05,0)}],[0.36,{"hr":Vector3(-0.09,0.76,0.46),"hl":Vector3(0.10,0.66,0.40),"tilt":Vector3(30,0,0),"sp":Vector3(22,0,0),"nk":Vector3(-8,0,0),"hip":Vector3(0,-0.12,-0.09)}],[0.66,{"hr":Vector3(-0.09,0.72,0.50),"hl":Vector3(0.10,0.78,0.36)}],[0.86,{"hr":Vector3(-0.10,0.95,0.34),"hl":Vector3(0.10,0.72,0.40),"tilt":Vector3(10,0,0),"sp":Vector3(13,0,0),"hip":Vector3(0,-0.06,0)}]])
	# ---- water's edge: rod, spear and net
	c.activity_fishing=clip(6.0,Rest.STAND,[[0.0,{"hr":Vector3(-0.12,1.06,0.27),"dr":Vector3(0.05,0.42,0.9),"gr":1.0,"two":0.24,"el":Vector3(0.7,-0.9,-0.2),"er":Vector3(-0.7,-0.9,-0.3),"fl":Vector3(0.04,0,0.14),"fr":Vector3(-0.05,0,-0.12),"nk":Vector3(6,0,0)}],
		[0.10,{"hr":Vector3(-0.22,1.40,0.02),"dr":Vector3(-0.05,0.85,-0.55),"sp":Vector3(-7,-10,0),"tilt":Vector3(-2,-7,0),"nk":Vector3(0,8,0)}],[0.18,{"hr":Vector3(-0.09,1.20,0.44),"dr":Vector3(0.05,0.18,1.0),"sp":Vector3(9,3,0),"tilt":Vector3(4,0,0),"hip":Vector3(0,-0.03,0.05)}],[0.30,{"hr":Vector3(-0.12,1.05,0.28),"dr":Vector3(0.05,0.36,0.93),"sp":Vector3(3,0,0),"hip":Vector3(0,-0.015,0)}],
		[0.52,{"nk":Vector3(9,7,0),"dr":Vector3(0.05,0.34,0.94)}],[0.64,{"dr":Vector3(0.05,0.40,0.92),"nk":Vector3(8,-5,0)}],[0.72,{"hr":Vector3(-0.16,1.26,0.16),"dr":Vector3(0.0,0.72,0.70),"sp":Vector3(-6,-3,0),"nk":Vector3(2,0,0)}],[0.80,{"hr":Vector3(-0.13,1.10,0.26),"dr":Vector3(0.05,0.45,0.9),"sp":Vector3(1,0,0)}]],{"life":0.8})
	c.spear_fish=clip(5.0,BRACED,[[0.0,{"hr":Vector3(-0.28,1.42,0.10),"dr":Vector3(0.12,-0.52,0.85),"hl":Vector3(0.25,1.10,0.38),"ul":60.0,"gl":0.15,"tilt":Vector3(14,-8,0),"sp":Vector3(17,-10,0),"nk":Vector3(10,12,0),"hip":Vector3(0,-0.12,0.0)}],[0.30,{"hr":Vector3(-0.29,1.44,0.08),"nk":Vector3(12,20,0)}],[0.52,{"hr":Vector3(-0.32,1.52,-0.03),"sp":Vector3(11,-16,0),"nk":Vector3(12,18,0)}],
		[0.58,{"hr":Vector3(-0.14,0.88,0.56),"dr":Vector3(0.10,-0.72,0.68),"tilt":Vector3(28,3,0),"sp":Vector3(28,8,0),"nk":Vector3(-8,-4,0),"hip":Vector3(0.02,-0.20,0.10)},"hit"],[0.68,{"hr":Vector3(-0.15,0.94,0.50)}],[0.84,{"hr":Vector3(-0.24,1.20,0.26),"dr":Vector3(0.1,0.25,0.95),"tilt":Vector3(6,0,0),"sp":Vector3(7,0,0),"nk":Vector3(12,0,0),"hip":Vector3(0,-0.07,0)}]],{"lead":0.04})
	# long-handled net: reach out, sweep it through the water, lift and look inside
	c.dip_net=clip(4.4,BRACED,[[0.0,{"hr":Vector3(-0.18,1.05,0.20),"dr":Vector3(0.10,0.10,1.0),"two":0.25,"tilt":Vector3(6,-4,0),"sp":Vector3(8,-4,0),"nk":Vector3(9,6,0)}],[0.20,{"hr":Vector3(-0.30,0.88,0.44),"dr":Vector3(-0.35,-0.45,0.82),"tilt":Vector3(20,-14,0),"sp":Vector3(20,-14,0),"nk":Vector3(-6,8,0),"hip":Vector3(-0.02,-0.14,0.04)}],
		[0.46,{"hr":Vector3(0.05,0.84,0.44),"dr":Vector3(0.45,-0.45,0.78),"tilt":Vector3(22,14,0),"sp":Vector3(20,14,0),"nk":Vector3(-6,-6,0),"hip":Vector3(0.03,-0.15,0.04)}],[0.62,{"hr":Vector3(-0.06,1.08,0.24),"dr":Vector3(0.20,0.30,0.93),"tilt":Vector3(2,3,0),"sp":Vector3(1,3,0),"nk":Vector3(8,-4,0),"hip":Vector3(0,-0.06,-0.03)}],[0.72,{"dr":Vector3(0.16,0.22,0.95)}],[0.80,{"dr":Vector3(0.16,0.34,0.92),"nk":Vector3(11,-6,4)}]],{"lead":0.04})
	c.hold_up=clip(2.6,Rest.STAND,[[0.0,{"hl":Vector3(0.10,1.30,0.42),"hr":Vector3(-0.10,1.28,0.42),"ul":-40.0,"ur":-40.0,"gl":0.6,"gr":0.6,"el":Vector3(0.7,-1,0),"er":Vector3(-0.7,-1,0),"sp":Vector3(-4,0,0),"nk":Vector3(2,0,0)}],[0.5,{"hl":Vector3(0.10,1.40,0.43),"hr":Vector3(-0.10,1.37,0.43),"nk":Vector3(-6,8,4),"sp":Vector3(-7,3,0)}]])
	# ---- hunter: spear thrown, bow drawn
	c.throw=clip(2.4,BRACED,[[0.0,{"hr":Vector3(-0.28,1.20,0.16),"dr":Vector3(0.05,0.10,1.0),"hl":Vector3(0.18,1.14,0.34),"ul":60.0,"gl":0.2,"sp":Vector3(6,-6,0),"nk":Vector3(-2,8,0)}],
		[0.34,{"hr":Vector3(-0.44,1.60,-0.22),"dr":Vector3(0.10,0.16,1.0),"hl":Vector3(0.22,1.50,0.46),"tilt":Vector3(-5,-34,3),"sp":Vector3(-12,-30,5),"nk":Vector3(6,58,0),"hip":Vector3(-0.07,-0.07,-0.11),"fl":Vector3(0.05,0,0.30),"tl":Vector3(-10,8,0)}],
		[0.50,{"hr":Vector3(-0.17,1.72,0.34),"dr":Vector3(0.05,-0.05,1.0),"hl":Vector3(0.36,1.12,0.10),"tilt":Vector3(8,16,-3),"sp":Vector3(13,20,-3),"nk":Vector3(-8,-28,0),"hip":Vector3(0.05,-0.12,0.17),"tl":Vector3(0,8,0),"tr":Vector3(34,-12,0),"gr":0.6},"hit"],
		[0.62,{"hr":Vector3(0.10,1.02,0.48),"dr":Vector3(0.3,-0.7,0.6),"gr":0.3,"tilt":Vector3(17,22,-3),"sp":Vector3(24,22,0),"nk":Vector3(-20,-30,0),"hip":Vector3(0.05,-0.15,0.20)}],[0.84,{"hr":Vector3(-0.24,0.98,0.20),"dr":Vector3(0.05,-0.1,1.0),"gr":0.9,"hl":Vector3(0.22,1.0,0.24),"tilt":Vector3(5,0,0),"sp":Vector3(7,0,0),"nk":Vector3(-4,0,0),"hip":Vector3(0,-0.07,0.02),"fl":Vector3(0.05,0,0.21),"tr":Vector3(4,-34,0)}]],{"arc":true,"lead":0.07})
	# ---- herder, scholar, merchant
	c.activity_herd=clip(5.2,Rest.weight(-1.0),[[0.0,{"hr":Vector3(-0.28,1.22,0.24),"dr":Vector3(0.0,1.0,0.0),"gr":0.95,"er":Vector3(-0.9,-0.8,-0.2),"nk":Vector3(-4,16,0)}],[0.22,{"hl":Vector3(0.10,1.60,0.22),"ul":-10.0,"gl":0.12,"el":Vector3(1,-0.6,0.2),"nk":Vector3(-13,-4,0),"sp":Vector3(-6,0,3)}],[0.42,{"hl":Vector3(0.11,1.61,0.23),"nk":Vector3(-14,-16,0)}],
		[0.58,{"hl":Vector3(0.42,1.38,0.46),"ul":30.0,"gl":0.1,"nk":Vector3(-4,20,0),"sp":Vector3(0,10,3)}],[0.68,{"hl":Vector3(0.50,1.52,0.42)}],[0.77,{"hl":Vector3(0.42,1.36,0.48)}],[0.90,{"hl":Vector3(0.28,0.95,0.06),"ul":28.0,"el":Vector3(0.42,-0.75,-0.5),"nk":Vector3(-3,14,0),"sp":Vector3(1.5,2,6)}]],{"life":0.7})
	c.activity_study=clip(4.6,Rest.weight(1.0),[[0.0,{"hl":Vector3(0.12,1.19,0.30),"dl":Vector3(-0.35,0.45,0.8),"gl":0.7,"el":Vector3(0.7,-1,-0.2),"hr":Vector3(-0.05,1.24,0.32),"ur":25.0,"gr":0.7,"er":Vector3(-0.8,-0.9,-0.2),"nk":Vector3(22,5,0),"sp":Vector3(6,0,-4)}],[0.10,{"hr":Vector3(0.0,1.23,0.33)}],[0.17,{"hr":Vector3(0.055,1.245,0.32)}],[0.22,{"hr":Vector3(-0.045,1.215,0.325)}],[0.33,{"hr":Vector3(0.0,1.205,0.335)}],[0.41,{"hr":Vector3(0.055,1.22,0.33)}],
		[0.56,{"hr":Vector3(-0.14,1.47,0.20),"ur":10.0,"nk":Vector3(-9,-13,4),"sp":Vector3(1,-3,-4)}],[0.76,{"hr":Vector3(-0.13,1.48,0.19),"nk":Vector3(-13,-19,5)}],[0.90,{"nk":Vector3(16,2,0),"hr":Vector3(-0.08,1.28,0.31)}]],{"life":0.6})
	c.read_scroll=clip(5.4,Rest.weight(-1.0),[[0.0,{"hl":Vector3(0.17,1.23,0.36),"hr":Vector3(-0.17,1.23,0.36),"dl":Vector3(0.05,1.0,-0.25),"dr":Vector3(-0.05,1.0,-0.25),"gl":0.85,"gr":0.85,"el":Vector3(0.7,-1,-0.1),"er":Vector3(-0.7,-1,-0.1),"nk":Vector3(17,9,0),"sp":Vector3(3,0,5)}],[0.30,{"nk":Vector3(17,-9,0)}],[0.34,{"nk":Vector3(19,9,0)}],[0.62,{"nk":Vector3(20,-9,0)}],[0.68,{"hl":Vector3(0.20,1.25,0.35),"nk":Vector3(16,8,0)}],[0.88,{"nk":Vector3(9,2,3),"hl":Vector3(0.17,1.23,0.36)}]],{"life":0.8})
	c.activity_trade=clip(4.2,Rest.weight(1.0),[[0.0,{"hl":Vector3(0.18,1.10,0.27),"hr":Vector3(-0.18,1.10,0.27),"ul":-60.0,"ur":-60.0,"gl":0.3,"gr":0.3,"el":Vector3(0.8,-0.9,-0.2),"er":Vector3(-0.8,-0.9,-0.2),"nk":Vector3(0,4,0)}],[0.20,{"hr":Vector3(-0.13,1.17,0.52),"ur":-85.0,"gr":0.1,"sp":Vector3(9,4,-3),"nk":Vector3(-2,-3,4)}],[0.36,{"hr":Vector3(-0.15,1.19,0.51),"nk":Vector3(5,-3,4)}],
		[0.50,{"hr":Vector3(-0.05,1.16,0.31),"hl":Vector3(0.05,1.13,0.30),"ur":30.0,"gr":0.7,"ul":-85.0,"nk":Vector3(14,3,0),"sp":Vector3(4,0,-4)}],[0.60,{"hr":Vector3(-0.02,1.22,0.32)}],[0.66,{"hr":Vector3(-0.02,1.17,0.32)}],[0.73,{"hr":Vector3(-0.02,1.22,0.32)}],[0.80,{"hr":Vector3(-0.03,1.17,0.32),"nk":Vector3(3,3,0)}]],{"life":0.5})
	# general handwork: sorting, tying, shifting things about on a surface
	c.interact=clip(3.0,BENCH,[[0.0,{"hl":Vector3(0.15,1.02,0.42),"hr":Vector3(-0.15,1.02,0.42),"ul":55.0,"ur":55.0}],[0.2,{"hr":Vector3(-0.28,1.0,0.50),"nk":Vector3(12,-12,0),"sp":Vector3(13,-8,0),"gr":0.2}],[0.28,{"gr":0.7}],[0.48,{"hr":Vector3(-0.03,1.05,0.42),"hl":Vector3(0.09,1.05,0.42),"nk":Vector3(17,0,0),"sp":Vector3(12,0,0)}],[0.58,{"hl":Vector3(0.05,1.10,0.40),"hr":Vector3(-0.05,1.03,0.44)}],[0.68,{"hl":Vector3(0.09,1.02,0.44),"hr":Vector3(-0.03,1.10,0.40)}],
		[0.84,{"hl":Vector3(0.30,1.0,0.48),"nk":Vector3(12,14,0),"sp":Vector3(13,9,0),"gl":0.6}],[0.92,{"gl":0.2}]])
	c.push=clip(1.9,BRACED,[[0.0,{"hl":Vector3(0.20,1.18,0.50),"hr":Vector3(-0.20,1.18,0.50),"ul":85.0,"ur":85.0,"wl":Vector3(-60,0,0),"wr":Vector3(-60,0,0),"gl":0.1,"gr":0.1,"tilt":Vector3(20,0,0),"sp":Vector3(8,0,0),"nk":Vector3(-12,0,0),"hip":Vector3(0,-0.13,-0.02),"fr":Vector3(-0.06,0,-0.36),"tr":Vector3(20,-14,0)}],[0.5,{"hl":Vector3(0.20,1.16,0.60),"hr":Vector3(-0.20,1.16,0.60),"tilt":Vector3(27,0,0),"hip":Vector3(0,-0.17,0.06),"nk":Vector3(-4,0,0),"tr":Vector3(30,-14,0)}]],{"lead":0.05})
	c.pick_up={"len":1.5,"loop":true,"base":STOOP,"keys":[[0.0,M.with(Rest.STAND,{"hl":Vector3(0.27,0.905,0.02),"hr":Vector3(-0.27,0.905,0.02)})],[0.42,M.with(STOOP,{"hip":Vector3(0,-0.32,-0.19),"hl":Vector3(0.13,0.20,0.48),"hr":Vector3(-0.13,0.18,0.50),"ul":10.0,"ur":10.0})],[0.52,{"gl":0.75,"gr":0.75}],[0.86,M.with(Rest.STAND,{"hl":Vector3(0.14,1.04,0.29),"hr":Vector3(-0.14,1.04,0.29),"gl":0.7,"gr":0.7,"nk":Vector3(10,0,0)})]]}
	# scraping a hide on the beam; stirring a vat; sweeping
	c.scrape=clip(1.5,BRACED,[[0.0,{"hl":Vector3(0.17,1.08,0.36),"hr":Vector3(-0.17,1.08,0.36),"dl":Vector3(-1,0,0.1),"dr":Vector3(1,0,0.1),"tilt":Vector3(12,0,0),"sp":Vector3(14,0,0),"nk":Vector3(6,0,0)}],[0.52,{"hl":Vector3(0.17,0.74,0.60),"hr":Vector3(-0.17,0.74,0.60),"tilt":Vector3(28,0,0),"sp":Vector3(20,0,0),"nk":Vector3(-6,0,0),"hip":Vector3(0,-0.12,0.0)}]],{"lead":0.05})
	c.stir_vat={"len":2.6,"loop":true,"at":func(t: float) -> Dictionary:
		var x:=cos(t*TAU);var z:=sin(t*TAU)
		return M.with(BRACED,{"hr":Vector3(-0.06+0.13*x,1.10,0.42+0.10*z),"dr":Vector3(-0.22*x,-1.0,0.22-0.18*z),"two":-0.24,"tws":1.0,"tilt":Vector3(9+3*z,5*x,0),"sp":Vector3(12+4*z,7*x,-2*x),"nk":Vector3(8,-5*x,0),"hip":Vector3(0.025*x,-0.06,0.02*z)})}
	return c
