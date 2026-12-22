extends RefCounted
## Standing about: waiting, looking, leaning on a tool, small habits, getting tired, getting hurt.
const M:=preload("res://tools/human_moves/motion.gd")
const STAND:={"fl":Vector3(0.0,0,0.03),"fr":Vector3(0.0,0,-0.03),"tl":Vector3(0,9,0),"tr":Vector3(0,-12,0),"hip":Vector3(0,-0.012,0),
	"al":Vector3(0.055,-0.58,0.02),"ar":Vector3(-0.055,-0.58,0.02),"ul":28.0,"ur":28.0,"gl":0.27,"gr":0.27,"sp":Vector3(1,0,0),"nk":Vector3(-2,0,0)}

## Weight over the left (+1) or right (-1) leg; the free knee softens.
static func weight(side: float,more: Dictionary={}) -> Dictionary:
	var p:=STAND.duplicate()
	p.hip=Vector3(0.045*side,-0.022,0);p.tilt=Vector3(0,3.0*side,4.2*side);p.sp=Vector3(1.5,-2.0*side,-6.0*side);p.nk=Vector3(-2,0,2.0*side)
	if side>0.0:p.fr=Vector3(-0.035,0,0.05);p.tr=Vector3(0,-22,0)
	else:p.fl=Vector3(0.035,0,0.05);p.tl=Vector3(0,22,0)
	p.merge(more,true);return p

static func clip(length: float,keys: Array,more: Dictionary={}) -> Dictionary:
	var c:={"len":length,"loop":true,"keys":keys,"life":1.0};c.merge(more,true);return c

static func once(length: float,keys: Array,more: Dictionary={}) -> Dictionary:
	more=more.duplicate();more.loop=false;if not more.has("life"):more.life=0.0
	return clip(length,keys,more)

static func clips(who: String) -> Dictionary:
	var c: Dictionary={}
	var child:=who=="child";var female:=who=="woman"
	var hips_l:={"hl":Vector3(0.205,1.02,0.055),"el":Vector3(1.0,-0.15,-0.45),"ul":30.0,"wl":Vector3(-34,0,0),"gl":0.3}
	var hips_r:={"hr":Vector3(-0.205,1.02,0.055),"er":Vector3(-1.0,-0.15,-0.45),"ur":30.0,"wr":Vector3(-34,0,0),"gr":0.3}
	# the everyday stance: weight wanders from leg to leg
	c.idle=clip(7.2,[[0.0,weight(1.0)],[0.34,weight(1.0,{"nk":Vector3(-1,9,2),"al":Vector3(0.055,-0.58,0.045)})],[0.47,weight(-1.0,{"nk":Vector3(-3,2,-2)})],[0.84,weight(-1.0,{"nk":Vector3(0,-11,-3),"ar":Vector3(-0.055,-0.575,0.05)})]])
	if child:
		# children cannot stand still: rocking on the heels, arms swinging
		c.idle=clip(4.6,[[0.0,weight(1.0,{"al":Vector3(0.12,-0.52,-0.12),"ar":Vector3(-0.10,-0.52,0.15),"sp":Vector3(0,14,-5)})],[0.24,weight(-1.0,{"al":Vector3(0.10,-0.52,0.17),"ar":Vector3(-0.12,-0.52,-0.12),"sp":Vector3(0,-14,5)})],
			[0.5,weight(1.0,{"nk":Vector3(-9,16,3),"sp":Vector3(-3,5,-5)})],[0.66,M.with(STAND,{"fl":Vector3(0,0.045,0.03),"fr":Vector3(0,0.045,-0.03),"tl":Vector3(26,9,0),"tr":Vector3(26,-12,0),"hip":Vector3(0,0.03,0.02),"nk":Vector3(-12,0,0),"al":Vector3(0.16,-0.5,-0.05),"ar":Vector3(-0.16,-0.5,-0.05)})],[0.8,weight(-1.0)]])
	# arms folded
	var fold:={"hl":Vector3(-0.185,1.285,0.115),"hr":Vector3(0.185,1.20,0.125),"ul":62.0,"ur":70.0,"wl":Vector3(18,0,0),"wr":Vector3(18,0,0),"gl":0.35,"gr":0.35,"el":Vector3(0.55,-0.8,0.5),"er":Vector3(-0.55,-0.8,0.5)}
	c.idle_arms=clip(6.4,[[0.0,weight(-1.0,fold)],[0.4,weight(-1.0,M.with(fold,{"nk":Vector3(-2,-17,0)}))],[0.55,weight(1.0,M.with(fold,{"nk":Vector3(-1,3,0)}))],[0.86,weight(1.0,M.with(fold,{"nk":Vector3(2,16,0)}))]])
	# a slow look at everything around
	c.idle_no=clip(4.4,[[0.0,weight(1.0)],[0.24,weight(1.0,{"nk":Vector3(-3,38,-3),"sp":Vector3(1,12,-6),"tilt":Vector3(0,8,4)})],[0.42,weight(1.0,{"nk":Vector3(-4,34,-3),"sp":Vector3(1,11,-6),"tilt":Vector3(0,8,4)})],
		[0.68,weight(-1.0,{"nk":Vector3(-2,-40,3),"sp":Vector3(1,-13,6),"tilt":Vector3(0,-8,-4)})],[0.84,weight(-1.0,{"nk":Vector3(-6,-31,3),"sp":Vector3(1,-9,6)})]])
	c.idle_hip=clip(6.0,[[0.0,weight(1.0,hips_l)],[0.45,weight(1.0,M.with(hips_l,{"nk":Vector3(-2,20,3),"sp":Vector3(0,4,-6)}))],[0.8,weight(1.0,M.with(hips_l,{"nk":Vector3(1,-14,1)}))]])
	c.idle_hips=clip(5.6,[[0.0,M.with(M.with(STAND,hips_l),hips_r)],[0.35,M.with(M.with(STAND,hips_l),M.with(hips_r,{"nk":Vector3(-4,18,0),"sp":Vector3(-3,6,0),"hip":Vector3(0.02,-0.015,0)}))],[0.7,M.with(M.with(STAND,hips_l),M.with(hips_r,{"nk":Vector3(3,-18,0),"sp":Vector3(-1,-6,0),"hip":Vector3(-0.02,-0.015,0)}))]])
	# hands behind the back (men and elders) or folded in front (women)
	c.idle_back=clip(6.8,[[0.0,M.with(STAND,{"hl":Vector3(0.05,0.97,-0.235),"hr":Vector3(-0.045,0.94,-0.255),"ul":-40.0,"ur":-40.0,"gl":0.5,"gr":0.5,"el":Vector3(1,-0.3,-0.6),"er":Vector3(-1,-0.3,-0.6),"sp":Vector3(-4,0,0)})],
		[0.3,{"nk":Vector3(-3,17,0),"hip":Vector3(0.025,-0.014,0)}],[0.55,{"nk":Vector3(4,3,0),"hip":Vector3(0,-0.012,0.01)}],[0.8,{"nk":Vector3(-2,-19,0),"hip":Vector3(-0.025,-0.014,0)}]])
	c.idle_front=clip(6.8,[[0.0,weight(1.0,{"hl":Vector3(0.035,1.005,0.20),"hr":Vector3(-0.03,0.985,0.215),"ul":55.0,"ur":55.0,"gl":0.45,"gr":0.45,"el":Vector3(0.7,-0.8,-0.5),"er":Vector3(-0.7,-0.8,-0.5)})],
		[0.38,{"nk":Vector3(5,13,4)}],[0.55,{"hip":Vector3(-0.045,-0.022,0),"tilt":Vector3(0,-3,-4.2),"sp":Vector3(1.5,2,6),"nk":Vector3(-1,-4,0),"fl":Vector3(0.035,0,0.05),"fr":Vector3(0,0,-0.03)}],[0.85,{"nk":Vector3(-3,-17,-2)}]])
	# small habits, each played once inside a routine
	c.wipe_brow=once(2.3,[[0.0,STAND],[0.26,{"hr":Vector3(-0.10,1.70,0.155),"ur":60.0,"er":Vector3(-1,-0.1,0.2),"nk":Vector3(9,-5,0),"gr":0.2,"sp":Vector3(3,-3,0)}],[0.56,{"hr":Vector3(0.10,1.725,0.13),"nk":Vector3(2,9,0)}],
		[0.72,{"hr":Vector3(-0.23,1.27,0.27),"nk":Vector3(-7,0,0),"ur":20.0}],[1.0,{"hr":Vector3(-0.27,0.905,0.0),"ur":28.0,"gr":0.27,"nk":Vector3(-2,0,0),"sp":Vector3(1,0,0),"er":Vector3(-0.42,-0.75,-0.5)}]])
	c.stretch=once(3.4,[[0.0,STAND],[0.2,{"hl":Vector3(0.10,1.02,-0.13),"hr":Vector3(-0.10,1.02,-0.13),"el":Vector3(1,0,-0.7),"er":Vector3(-1,0,-0.7),"sp":Vector3(5,0,0),"ul":-10.0,"ur":-10.0}],
		[0.42,{"sp":Vector3(-19,0,0),"nk":Vector3(-13,0,0),"hip":Vector3(0,-0.03,0.055)}],[0.62,{"sp":Vector3(-21,7,3),"nk":Vector3(-15,6,0)}],[0.8,{"sp":Vector3(2,0,0),"nk":Vector3(3,0,0),"hip":Vector3(0,-0.012,0),"hl":Vector3(0.24,0.99,-0.02),"hr":Vector3(-0.24,0.99,-0.02)}],[1.0,{"hl":Vector3(0.27,0.905,0.0),"hr":Vector3(-0.27,0.905,0.0),"ul":28.0,"ur":28.0,"nk":Vector3(-2,0,0),"sp":Vector3(1,0,0)}]])
	c.scratch=once(2.4,[[0.0,STAND],[0.25,{"hl":Vector3(0.13,1.70,-0.02),"el":Vector3(1,-0.1,0.4),"ul":60.0,"nk":Vector3(6,-8,9),"gl":0.45}],[0.36,{"hl":Vector3(0.12,1.725,-0.05),"gl":0.6}],[0.47,{"hl":Vector3(0.13,1.695,-0.03),"gl":0.4}],[0.58,{"hl":Vector3(0.12,1.725,-0.05),"gl":0.6}],
		[0.68,{"hl":Vector3(0.13,1.70,-0.03),"gl":0.4}],[1.0,{"hl":Vector3(0.27,0.905,0.02),"el":Vector3(0.42,-0.75,-0.5),"ul":28.0,"gl":0.27,"nk":Vector3(-2,0,0)}]])
	c.rub_hands=clip(1.5,[[0.0,M.with(STAND,{"hl":Vector3(0.03,1.20,0.26),"hr":Vector3(-0.03,1.17,0.30),"ul":20.0,"ur":20.0,"gl":0.12,"gr":0.12,"el":Vector3(0.8,-0.8,-0.2),"er":Vector3(-0.8,-0.8,-0.2),"sp":Vector3(7,0,0),"nk":Vector3(3,0,0),"sl":Vector3(4,7,0),"sr":Vector3(4,7,0)})],[0.5,{"hl":Vector3(0.03,1.17,0.30),"hr":Vector3(-0.03,1.20,0.26)}]])
	c.rest_knees=clip(2.2,[[0.0,M.with(STAND,{"fl":Vector3(0.05,0,0.04),"fr":Vector3(-0.05,0,0.02),"hip":Vector3(0,-0.14,-0.13),"tilt":Vector3(26,0,0),"sp":Vector3(24,0,0),"nk":Vector3(-6,0,0),"hl":Vector3(0.20,0.575,0.17),"hr":Vector3(-0.20,0.575,0.17),"ul":60.0,"ur":60.0,"gl":0.4,"gr":0.4,"el":Vector3(1,0.1,-0.3),"er":Vector3(-1,0.1,-0.3)})],
		[0.45,{"sp":Vector3(19,0,0),"nk":Vector3(-13,0,0),"sl":Vector3(0,6,0),"sr":Vector3(0,6,0)}]])
	# axe or pick resting on the shoulder, the other hand on the hip
	c.idle_tool=clip(5.4,[[0.0,weight(-1.0,{"ar":Vector3(-0.05,-0.23,0.27),"dr":Vector3(0.10,0.62,-0.78),"gr":0.92,"er":Vector3(-0.35,-1.0,0.1),"hl":Vector3(0.205,1.02,0.055),"el":Vector3(1.0,-0.15,-0.45),"ul":30.0,"wl":Vector3(-34,0,0)})],
		[0.4,{"nk":Vector3(-4,24,0)}],[0.75,{"nk":Vector3(0,-19,0),"sp":Vector3(3,4,6)}]])
	# a small tool hanging in the hand while the work is looked over
	c.idle_look=clip(4.2,[[0.0,weight(1.0,{"ar":Vector3(-0.06,-0.55,0.08),"dr":Vector3(0.1,-0.35,1.0),"gr":0.9,"hl":Vector3(0.05,1.50,0.20),"ul":-20.0,"gl":0.55,"el":Vector3(0.6,-1,0.1),"nk":Vector3(9,0,6)})],[0.45,{"nk":Vector3(13,-9,2)}],[0.75,{"nk":Vector3(4,8,7)}]])
	c.lean_staff=clip(6.2,[[0.0,weight(1.0,{"hr":Vector3(-0.20,1.24,0.27),"dr":Vector3(0.03,1.0,-0.02),"gr":0.95,"er":Vector3(-1,-0.6,-0.1),"hl":Vector3(-0.17,1.12,0.28),"dl":Vector3(0.03,1.0,-0.02),"gl":0.9,"el":Vector3(0.8,-0.9,0.1),"tilt":Vector3(4,-4,4),"sp":Vector3(8,-6,-3),"nk":Vector3(-7,6,0)})],
		[0.36,{"nk":Vector3(-8,27,0)}],[0.62,{"nk":Vector3(1,2,0),"sp":Vector3(11,-5,-3)}],[0.84,{"nk":Vector3(-7,-19,0)}]])
	# sentry: the shaft upright on the ground, one hand on it
	c.stand_spear=clip(6.6,[[0.0,M.with(STAND,{"hr":Vector3(-0.30,1.17,0.15),"dr":Vector3(0.0,1.0,0.0),"gr":0.95,"er":Vector3(-0.8,-1,-0.4),"sp":Vector3(-3,0,0),"nk":Vector3(-1,0,0),"fl":Vector3(0.03,0,0.03),"fr":Vector3(-0.03,0,-0.02)})],[0.22,{"nk":Vector3(-2,34,0),"sp":Vector3(-3,6,0)}],[0.38,{"nk":Vector3(-3,31,0)}],
		[0.58,{"nk":Vector3(0,-3,0),"sp":Vector3(-3,0,0),"hip":Vector3(0.02,-0.013,0)}],[0.74,{"nk":Vector3(-2,-37,0),"sp":Vector3(-3,-7,0)}],[0.87,{"nk":Vector3(-4,-33,0)}]])
	# shading the eyes to look far
	c.look_far=clip(4.2,[[0.0,weight(-1.0,{"hl":Vector3(0.05,1.715,0.17),"dl":Vector3(0.1,0.25,-1.0),"el":Vector3(1,-0.25,0.1),"wrist":85.0,"gl":0.04,"nk":Vector3(-4,-9,0)})],[0.5,{"nk":Vector3(-6,19,0),"sp":Vector3(1.5,9,6),"hl":Vector3(0.10,1.715,0.145)}]])
	c.pray=clip(5.0,[[0.0,M.with(STAND,{"hl":Vector3(0.022,1.30,0.245),"hr":Vector3(-0.022,1.30,0.245),"dl":Vector3(0.0,0.35,-1.0),"dr":Vector3(0.0,0.35,-1.0),"gl":0.02,"gr":0.02,"el":Vector3(1,-0.8,0),"er":Vector3(-1,-0.8,0),"nk":Vector3(17,0,0),"sp":Vector3(5,0,0)})],[0.5,{"nk":Vector3(24,0,0),"sp":Vector3(9,0,0)}]])
	# taking a blow
	c.hit=once(0.42,[[0.0,STAND],[0.22,{"sp":Vector3(-17,14,-7),"nk":Vector3(-20,-18,0),"hip":Vector3(0,-0.05,-0.055),"tilt":Vector3(-8,8,0),"hl":Vector3(0.24,1.28,0.25),"hr":Vector3(-0.25,1.22,0.21),"gl":0.4,"gr":0.4}],[1.0,M.with(STAND,{"hl":Vector3(0.27,0.95,0.08),"hr":Vector3(-0.27,0.95,0.08)})]])
	c.hit_back=once(0.8,[[0.0,STAND],[0.2,{"sp":Vector3(21,-9,5),"nk":Vector3(-24,8,0),"hip":Vector3(0,-0.09,0.08),"tilt":Vector3(12,-6,0),"hl":Vector3(0.33,1.14,0.30),"hr":Vector3(-0.33,1.08,0.30),"fl":Vector3(0.0,0,0.24)}],[0.55,{"sp":Vector3(13,-4,2),"nk":Vector3(-9,4,0)}],[1.0,M.with(STAND,{"fl":Vector3(0,0,0.18),"hl":Vector3(0.27,0.93,0.12),"hr":Vector3(-0.27,0.93,0.12)})]])
	# knees give, the body turns and goes down on its side, one arm under it
	c.death=once(2.1,[[0.0,STAND],[0.14,{"sp":Vector3(-13,13,-5),"nk":Vector3(-22,-12,0),"hip":Vector3(0,-0.09,-0.06),"hl":Vector3(0.14,1.18,0.24),"hr":Vector3(-0.30,1.18,0.18)}],
		[0.34,{"sp":Vector3(24,6,-8),"nk":Vector3(20,8,0),"tilt":Vector3(9,12,-8),"hip":Vector3(-0.05,-0.47,-0.02),"fl":Vector3(0.03,0.03,-0.17),"fr":Vector3(-0.05,0.035,-0.23),"tl":Vector3(58,10,0),"tr":Vector3(62,-10,0),"hl":Vector3(0.05,0.72,0.27),"hr":Vector3(-0.38,0.55,0.28)}],
		[0.58,{"tilt":Vector3(38,24,28),"sp":Vector3(20,8,10),"hip":Vector3(-0.12,-0.70,0.10),"hr":Vector3(-0.56,0.10,0.55),"hl":Vector3(-0.05,0.33,0.50),"nk":Vector3(8,-4,10)}],
		[0.74,{"tilt":Vector3(74,33,42),"sp":Vector3(9,8,8),"hip":Vector3(-0.17,-0.815,0.22),"hr":Vector3(-0.60,0.05,0.80),"hl":Vector3(0.02,0.08,0.72),"nk":Vector3(-6,-9,8),"fl":Vector3(0.0,-0.02,-0.27),"fr":Vector3(-0.12,-0.01,-0.36),"tl":Vector3(82,30,0),"tr":Vector3(84,14,0),"gl":0.2,"gr":0.2},"hit"],
		[1.0,{"nk":Vector3(-2,-14,12),"tilt":Vector3(76,33,42)}]])
	c.get_up=once(1.7,[[0.0,M.with(STAND,{"tilt":Vector3(76,33,42),"sp":Vector3(9,8,8),"hip":Vector3(-0.17,-0.815,0.22),"hr":Vector3(-0.60,0.05,0.80),"hl":Vector3(0.02,0.08,0.72),"nk":Vector3(-2,-14,12),"fl":Vector3(0.0,-0.02,-0.27),"fr":Vector3(-0.12,-0.01,-0.36),"tl":Vector3(82,30,0),"tr":Vector3(84,14,0)})],
		[0.4,{"tilt":Vector3(40,10,8),"sp":Vector3(22,0,0),"hip":Vector3(0,-0.52,0.02),"hr":Vector3(-0.30,0.08,0.48),"hl":Vector3(0.24,0.50,0.30),"fl":Vector3(0.03,0,0.30),"tl":Vector3(0,10,0),"fr":Vector3(-0.03,0.03,-0.24),"tr":Vector3(60,-6,0),"nk":Vector3(-20,0,0)}],
		[0.7,{"tilt":Vector3(22,0,0),"sp":Vector3(14,0,0),"hip":Vector3(0,-0.24,0.05),"hr":Vector3(-0.27,0.85,0.20),"hl":Vector3(0.21,0.62,0.30),"tr":Vector3(24,-8,0),"fr":Vector3(0,0.02,-0.10)}],[1.0,M.with(STAND,{"hl":Vector3(0.27,0.905,0.02),"hr":Vector3(-0.27,0.905,0.0)})]])
	# the low "ready" legs that carry a soldier's own weapon arm
	c.sword_idle=clip(1.8,[[0.0,M.with(STAND,{"fl":Vector3(0.05,0,0.20),"fr":Vector3(-0.06,0,-0.17),"tr":Vector3(0,-34,0),"hip":Vector3(0,-0.075,0),"tilt":Vector3(5,-14,0),"hr":Vector3(-0.26,1.12,0.32),"dr":Vector3(0.1,0.75,0.6),"gr":1.0,"hl":Vector3(0.20,1.26,0.33),"ul":40.0,"gl":0.8,"nk":Vector3(-3,12,0)})],[0.5,{"hip":Vector3(0.012,-0.09,0.014),"hr":Vector3(-0.255,1.105,0.325)}]])
	c.shield_idle=c.stand_spear
	c.crouch=clip(4.0,[[0.0,M.with(STAND,{"fl":Vector3(0.06,0,0.22),"fr":Vector3(-0.05,0.03,-0.20),"tr":Vector3(40,-8,0),"hip":Vector3(0,-0.42,-0.02),"tilt":Vector3(16,0,0),"sp":Vector3(16,0,0),"nk":Vector3(-22,0,0),"hr":Vector3(-0.27,0.72,0.34),"dr":Vector3(0.1,0.25,1.0),"gr":0.9,"hl":Vector3(0.20,0.60,0.33),"ul":70.0})],[0.35,{"nk":Vector3(-22,25,0)}],[0.7,{"nk":Vector3(-24,-22,0),"hip":Vector3(0,-0.40,0)}]])
	return c
