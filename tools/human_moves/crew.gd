extends RefCounted
## Crews: charioteers, rams, catapults, guns and motor vehicles, and drivers of carts and boats.
## A gun or siege crew stands on the right-hand side of its machine, so the machine is on their left (+x).
const M:=preload("res://tools/human_moves/motion.gd")
const Rest:=preload("res://tools/human_moves/rest.gd")
const Work:=preload("res://tools/human_moves/work.gd")
const Life:=preload("res://tools/human_moves/life.gd")
const Gaits:=preload("res://tools/human_moves/gaits.gd")

static func clip(length: float,base: Dictionary,keys: Array,more: Dictionary={}) -> Dictionary:
	var c:={"len":length,"loop":true,"base":base,"keys":keys,"life":0.8};c.merge(more,true);return c
static func S(a: Dictionary,b: Dictionary) -> Dictionary:return M.with(a,b)

static func clips(_who: String) -> Dictionary:
	var c: Dictionary={}
	var stand:=Rest.STAND
	var braced:=Work.BRACED
	# ---- reins: standing in a chariot, knees soft, both fists in front
	var car:=S(stand,{"fl":Vector3(0.10,0,0.10),"fr":Vector3(-0.10,0,-0.07),"hip":Vector3(0,-0.07,0),"hl":Vector3(0.09,1.07,0.36),"hr":Vector3(-0.09,1.07,0.36),"ul":0.0,"ur":0.0,"gl":0.95,"gr":0.95,"el":Vector3(0.7,-0.8,-0.4),"er":Vector3(-0.7,-0.8,-0.4),"tilt":Vector3(6,0,0),"sp":Vector3(5,0,0),"nk":Vector3(-6,0,0)})
	c.crew_reins=clip(2.6,car,[[0.0,{}],[0.22,{"hip":Vector3(0.01,-0.09,0),"hl":Vector3(0.10,1.05,0.33),"hr":Vector3(-0.09,1.09,0.38)}],[0.48,{"hip":Vector3(-0.012,-0.06,0),"nk":Vector3(-6,12,0)}],[0.74,{"hip":Vector3(0.0,-0.095,0.01),"hl":Vector3(0.09,1.09,0.38),"hr":Vector3(-0.10,1.05,0.33),"nk":Vector3(-6,-8,0)}]])
	c.crew_reins_fast=clip(0.9,car,[[0.0,{"hip":Vector3(0,-0.13,-0.02),"tilt":Vector3(15,0,0),"hl":Vector3(0.10,1.02,0.42),"hr":Vector3(-0.10,1.02,0.42),"nk":Vector3(-14,0,0)}],[0.30,{"hl":Vector3(0.12,1.19,0.36),"hr":Vector3(-0.12,1.19,0.36),"hip":Vector3(0,-0.09,0)}],[0.55,{"hl":Vector3(0.10,0.96,0.47),"hr":Vector3(-0.10,0.96,0.47),"hip":Vector3(0,-0.15,0)}]])
	# ---- a hand on the frame, shoulder into it, step by step
	c.crew_haul=Gaits.gait({"stance":0.66,"stride":Gaits.STRIDE.crew_haul,"lift":0.04,"len":1.3,"lean":19.0,"back":11.0,"chin":-20.0,"sink":0.10,"bob":0.012,"twist":4.0,"toes":10.0,"push":52.0,"hold":func(p: float,_o: Dictionary) -> Dictionary:
		var w:=cos(TAU*2.0*(p-0.2))
		return {"hl":Vector3(0.40,1.02+0.01*w,0.46+0.02*w),"ul":80.0,"wl":Vector3(-50,0,0),"gl":0.35,"el":Vector3(0.8,-0.7,-0.3),"hr":Vector3(0.08,1.06+0.01*w,0.55+0.02*w),"ur":80.0,"wr":Vector3(-50,0,0),"gr":0.35,"er":Vector3(-0.7,-0.9,-0.1)}})
	# ---- the ram: draw the rope back with the whole body, then let the beam run forward
	c.crew_ram=clip(2.4,braced,[[0.0,{"hl":Vector3(0.25,1.16,0.40),"hr":Vector3(0.06,1.10,0.34),"ul":70.0,"ur":70.0,"hip":Vector3(0,-0.10,0.02),"tilt":Vector3(12,0,0),"sp":Vector3(10,6,0),"nk":Vector3(-8,8,0)}],
		[0.44,{"hl":Vector3(0.22,1.10,0.02),"hr":Vector3(0.0,1.04,0.10),"hip":Vector3(0,-0.17,-0.15),"tilt":Vector3(-9,10,0),"sp":Vector3(2,12,0),"nk":Vector3(3,-10,0),"el":Vector3(0.8,-0.3,-0.9)}],
		[0.60,{"hl":Vector3(0.26,1.20,0.62),"hr":Vector3(0.08,1.12,0.58),"hip":Vector3(0,-0.14,0.13),"tilt":Vector3(24,-6,0),"sp":Vector3(13,-4,0),"nk":Vector3(-20,8,0),"tr":Vector3(36,-20,0),"hit":true}],[0.76,{"hl":Vector3(0.26,1.18,0.54),"hr":Vector3(0.08,1.11,0.50),"hip":Vector3(0,-0.10,0.07)}]])
	# ---- the catapult: three heaves on the windlass, then the catch is knocked off and he ducks aside
	var pull:={"hl":Vector3(0.24,0.78,0.40),"hr":Vector3(-0.02,0.76,0.40),"tilt":Vector3(28,0,0),"sp":Vector3(22,0,0),"nk":Vector3(-16,0,0),"hip":Vector3(0,-0.24,-0.02)}
	var up:={"hl":Vector3(0.24,1.34,0.42),"hr":Vector3(-0.02,1.32,0.42),"tilt":Vector3(6,0,0),"sp":Vector3(4,0,0),"nk":Vector3(4,0,0),"hip":Vector3(0,-0.06,0.0)}
	c.crew_wind=clip(6.0,S(braced,{"dl":Vector3(-1,0,0.1),"dr":Vector3(1,0,0.1)}),[[0.0,up],[0.10,pull],[0.20,up],[0.30,pull],[0.40,up],[0.50,pull],
		[0.60,{"hl":Vector3(0.28,1.0,0.10),"hr":Vector3(-0.24,1.30,0.20),"dr":Vector3(0.0,0.9,0.3),"dl":Vector3(0,0,1),"tilt":Vector3(4,-14,0),"sp":Vector3(6,-10,0),"nk":Vector3(2,26,0),"hip":Vector3(0,-0.06,0)}],
		[0.66,{"hr":Vector3(0.12,0.92,0.52),"dr":Vector3(0.6,0.1,0.8),"tilt":Vector3(16,10,0),"sp":Vector3(12,14,0),"nk":Vector3(-6,0,0),"hit":true}],
		[0.76,{"hl":Vector3(0.18,1.30,0.24),"hr":Vector3(-0.18,1.10,0.26),"tilt":Vector3(12,-8,-6),"sp":Vector3(16,-10,-6),"hip":Vector3(-0.05,-0.25,-0.05),"nk":Vector3(-8,24,0)}],[0.88,{"hl":Vector3(0.24,1.0,0.16),"hr":Vector3(-0.22,1.0,0.14),"tilt":Vector3(2,0,0),"sp":Vector3(2,0,0),"hip":Vector3(0,-0.04,0),"nk":Vector3(-10,18,0)}]],{"life":0.4})
	# ---- the gun: ram the charge home twice, bring the match, turn away with a hand over the ear
	c.crew_gun=clip(7.0,S(braced,{"nk":Vector3(-2,10,0)}),[[0.0,{"hr":Vector3(-0.02,1.22,0.24),"hl":Vector3(0.22,1.24,0.52),"ul":-10.0,"ur":-10.0,"tilt":Vector3(6,8,0),"sp":Vector3(6,8,0)}],
		[0.09,{"hr":Vector3(0.06,1.20,0.50),"hl":Vector3(0.26,1.22,0.72),"tilt":Vector3(20,8,0),"sp":Vector3(12,8,0),"hip":Vector3(0,-0.12,0.10)}],[0.17,{"hr":Vector3(-0.02,1.22,0.22),"hl":Vector3(0.22,1.24,0.50),"tilt":Vector3(3,8,0),"sp":Vector3(4,8,0),"hip":Vector3(0,-0.07,-0.04)}],
		[0.26,{"hr":Vector3(0.06,1.20,0.50),"hl":Vector3(0.26,1.22,0.72),"tilt":Vector3(20,8,0),"sp":Vector3(12,8,0),"hip":Vector3(0,-0.12,0.10)}],[0.36,{"hr":Vector3(-0.22,1.0,0.16),"hl":Vector3(0.24,1.0,0.16),"tilt":Vector3(2,0,0),"sp":Vector3(3,0,0),"hip":Vector3(0,-0.04,0)}],
		[0.48,{"hr":Vector3(0.12,1.16,0.46),"ur":40.0,"hl":Vector3(0.24,1.0,0.12),"tilt":Vector3(12,16,0),"sp":Vector3(10,16,0),"nk":Vector3(6,6,0),"gr":0.8}],
		[0.56,{"hr":Vector3(0.10,1.12,0.48),"tilt":Vector3(14,16,0)}],[0.63,{"hl":Vector3(0.03,1.37,0.16),"ul":0.0,"gl":0.1,"el":Vector3(1.0,-0.1,0.3),"hr":Vector3(-0.16,1.10,0.26),"tilt":Vector3(12,-22,-6),"sp":Vector3(16,-22,-4),"nk":Vector3(12,-22,0),"hip":Vector3(-0.03,-0.22,-0.05)}],
		[0.76,{"hl":Vector3(0.05,1.37,0.17),"nk":Vector3(6,-10,0)}],[0.88,{"hl":Vector3(0.24,1.0,0.20),"ul":10.0,"el":Vector3(0.8,-0.6,-0.4),"hr":Vector3(-0.16,1.05,0.24),"tilt":Vector3(3,0,0),"sp":Vector3(4,0,0),"nk":Vector3(-4,14,0),"hip":Vector3(0,-0.05,0)}]],{"life":0.3})
	# ---- the machine gun: on one knee, feeding the belt
	c.crew_belt=clip(1.6,Work.KNEES,[[0.0,{"fl":Vector3(0.04,0,0.22),"tl":Vector3(0,8,0),"hip":Vector3(0,-0.47,-0.12),"hl":Vector3(0.34,0.98,0.34),"hr":Vector3(0.12,0.86,0.36),"ul":60.0,"ur":60.0,"gl":0.6,"gr":0.7,"tilt":Vector3(10,12,0),"sp":Vector3(16,12,0),"nk":Vector3(-10,-6,0)}],
		[0.5,{"hl":Vector3(0.36,1.01,0.36),"hr":Vector3(0.20,0.93,0.38),"hip":Vector3(0,-0.475,-0.11),"nk":Vector3(-4,-10,0)}]],{"life":0.4})
	# ---- at the wheel
	c.crew_drive=clip(4.0,S(Life.SEAT,{"hl":Vector3(0.17,0.98,0.42),"hr":Vector3(-0.17,0.98,0.42),"dl":Vector3(-0.3,0.8,0.3),"dr":Vector3(0.3,0.8,0.3),"gl":0.85,"gr":0.85,"tilt":Vector3(-8,0,0),"sp":Vector3(9,0,0),"nk":Vector3(-4,0,0)}),[[0.0,{}],[0.25,{"hl":Vector3(0.14,1.04,0.42),"hr":Vector3(-0.19,0.92,0.42),"nk":Vector3(-4,9,0)}],[0.5,{"nk":Vector3(-2,0,0)}],[0.75,{"hl":Vector3(0.19,0.92,0.42),"hr":Vector3(-0.14,1.04,0.42),"nk":Vector3(-4,-10,0)}]])
	# ---- a driver walking at the head of his ox or horse, one hand on the halter (the animal is on his left)
	c.walk_lead=Gaits.gait({"stance":0.62,"stride":Gaits.STRIDE.walk_lead,"lift":0.045,"len":1.2,"width":-0.02,"toes":8.0,"hold":func(p: float,_o: Dictionary) -> Dictionary:
		var w:=cos(TAU*2.0*(p-0.31))
		return {"hl":Vector3(0.44,1.18+0.012*w,0.22),"ul":60.0,"gl":0.9,"el":Vector3(0.7,-0.9,-0.4)}})
	return c
