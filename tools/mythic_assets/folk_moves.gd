extends RefCounted
## What orcs, goblins and trolls do that people do not, and which human movement serves the rest.
## Postures use the channels of tools/human_moves/solver.gd in human measure; moves.gd carries them to each body.
const M:=preload("res://tools/human_moves/motion.gd")
const Rest:=preload("res://tools/human_moves/rest.gd")
const Life:=preload("res://tools/human_moves/life.gd")
const STAND:=Rest.STAND
## name in the village plan -> [human movement, seconds (0 = its own)]
const ALIAS:={"idle":["idle",0.],"idle_2":["idle_no",0.],"idle_3":["idle_arms",0.],"stretch":["stretch",0.],"dance":["dance",0.],"scratch":["scratch",0.],
	"sit":["activity_relax",0.],"sit_rest":["activity_relax",0.],"tell":["sit_talk",0.],"listen_sit":["activity_fire_chat",0.],"sit_down":["sit_down",0.],"sit_up":["sit_up",0.],
	"sleep":["sleep_side",0.],"slumber":["sleep_side",0.],"death":["death",0.],"get_up":["get_up",0.],"hit":["hit",0.],"hit_back":["hit_back",0.],
	"tend":["plant",0.],"forage":["pick_low",0.],"loot":["pick_low",0.],"work":["activity_forge",0.],"throw":["throw",0.],"talk":["talk",0.],"talk_point":["talk_point",0.],"greet":["greet",0.],"yes":["yes",0.],"cheer":["cheer_up",0.],"clap":["activity_clap",0.],"warm":["activity_sit_warm",0.],"stir":["stir_vat",0.],"butcher":["carve",0.],"lookout":["look_far",0.],"wash":["wash",0.],"lean_staff":["lean_staff",0.],"stand_spear":["stand_spear",0.],"pray":["pray_kneel",0.]}
## Gaits are timed so that the feet hold the ground at the village's own pace (metres a second).
const PACE:={"orc":1.45,"goblin":1.75,"troll":1.15}
const GAITS:={"walk":"walk","carry":"walk_carry","haul":"walk_carry","shoulder":"walk_shoulder","water_walk":"walk_water","prowl":"sneak","skulk":"sneak","patrol":"walk_patrol","staff":"walk_staff","hurt":"walk_hurt","march":"walk_tool"}
## How a people carries itself: knees and elbows out, stoop, crouch, longer steps.
const STYLE:={"orc":{"wide":.045,"elbow":.10,"stoop":3.,"dip":.02,"step":1.},"goblin":{"wide":.030,"elbow":.05,"stoop":9.,"dip":.055,"step":1.28},"troll":{"wide":.060,"elbow":.13,"stoop":6.,"dip":.03,"step":1.}}
const FAMILIES:={"orc":["axe","mace","spear","sword","polearm","javelin"],"goblin":["sword","spear","axe","mace","bow","sling"],"troll":["mace","polearm","axe"]}
const ACTIONS:=["attack_1","attack_2","attack_3","power_1","power_2","guard_1","hit","ready","stand","run","carry","cheer","tired","hold_wall"]

static func w(t: float,a: float,b: float,c: float,d: float) -> float:return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))
static func raise(t: float) -> float:
	if t<.55:return smoothstep(0.,.55,t)
	return 1.-smoothstep(.55,.68,t) if t<.68 else 0.
static func strike(t: float) -> float:return smoothstep(.58,.68,t)*(1.-smoothstep(.72,.98,t))
static func bow(t: float) -> float:return smoothstep(.05,.35,t)*(1.-smoothstep(.6,.9,t))
static func at(length: float,f: Callable,more: Dictionary={}) -> Dictionary:
	var c:={"len":length,"loop":true,"at":f};c.merge(more,true);return c
static func P(base: Dictionary,more: Dictionary) -> Dictionary:return M.with(base,more)
static func V(x: float,y: float,z: float) -> Vector3:return Vector3(x,y,z)
const WIDE:={"fl":Vector3(.07,0,.13),"fr":Vector3(-.07,0,-.12),"tl":Vector3(0,14,0),"tr":Vector3(0,-28,0)}
## Seated on a log, kneeling on one knee, squatting.
const SEAT:=Life.SEAT
const KNEEL:={"hip":Vector3(0,-.40,-.02),"fl":Vector3(.03,0,.34),"fr":Vector3(-.04,.02,-.38),"tl":Vector3(0,6,0),"tr":Vector3(58,0,0),"kl":.12,"kr":.10,"tilt":Vector3(4,0,0),"sp":Vector3(14,0,0),"nk":Vector3(2,0,0),"gl":.3,"gr":.3}
const SQUAT:={"hip":Vector3(0,-.58,-.06),"fl":Vector3(.10,0,.12),"fr":Vector3(-.10,0,.04),"tl":Vector3(16,24,0),"tr":Vector3(16,-24,0),"kl":.55,"kr":.55,"tilt":Vector3(10,0,0),"sp":Vector3(22,0,0),"nk":Vector3(-10,0,0),"gl":.3,"gr":.3}

## Movements that meet a prop of scripts/mythic_work_pose.gd: the body here, the hands on its handles.
static func with_props(kind: String) -> Dictionary:
	var c: Dictionary={}
	var fist:={"gl":1.,"gr":1.}
	c.chop=at(1.5,func(t):
		var r:=raise(t);var h:=strike(t)
		return P(P(STAND,WIDE),P(fist,{"hip":V(0,-.03-.09*h+.01*r,-.03*r+.05*h),"tilt":V(-5.*r+13.*h,0,0),"sp":V(-13.*r+27.*h+4.,6.*r,0),"nk":V(7.*r-12.*h+6.,-4.*r,0)})))
	c.smash=at(2.1,func(t):
		var r:=raise(t);var h:=strike(t)
		return P(P(STAND,WIDE),P(fist,{"hip":V(0,-.05-.16*h+.015*r,-.04*r+.08*h),"tilt":V(-7.*r+20.*h,0,0),"sp":V(-16.*r+36.*h+4.,0,0),"nk":V(9.*r-20.*h+6.,0,0)})))
	c.hammer=at(1.15,func(t):
		var r:=raise(t);var h:=strike(t)
		return P(P(STAND,{"fl":V(.05,0,.10),"fr":V(-.05,0,-.08)}),P(fist,{"hip":V(0,-.03-.02*h,.02),"tilt":V(5.+2.*h,0,0),"sp":V(13.+7.*h-4.*r,-7.*r+4.*h,0),"nk":V(12.-3.*r,3.*r,0)})))
	for name: String in ["sharpen","hone"]:
		var standing:=name=="hone"
		c[name]=at(1.94 if standing else 1.7,func(t):
			var s:=sin(t*TAU);var k:=cos(t*TAU);var base: Dictionary=P(STAND,{"fl":V(.04,0,.06),"fr":V(-.04,0,-.04)}) if standing else SEAT.duplicate()
			return P(base,P(fist,{"sp":(base.get("sp",Vector3.ZERO) as Vector3)+V(9.+1.6*k,4.*s,0),"nk":V(17.,-5.*s,2.*k)})))
	c.scrape=at(1.7,func(t):
		var s:=sin(t*TAU);return P(P(STAND,WIDE),P(fist,{"hip":V(0,-.05+.02*s,.03),"tilt":V(5.,0,0),"sp":V(8.-7.*s,0,0),"nk":V(4.+4.*s,0,0)})))
	c.show_find=at(3.9,func(t):
		var l:=w(t,.03,.35,.72,.95);var s:=sin(t*TAU);return P(SEAT,{"sp":V(13.-9.*l,-6.*s,0),"nk":V(10.-22.*l,-8.+10.*s,3.*s),"gr":.8,"hl":V(.16,.60,.36),"ul":70.,"gl":.3}))
	c.cast_stone=at(2.15,func(t):
		var wind:=w(t,.03,.29,.34,.51);var go:=w(t,.34,.51,.56,.91);return P(P(STAND,{"fl":V(.05,0,.10+.30*go+.16*wind),"fr":V(-.05,0,-.14),"tl":V(0,8,0),"tr":V(18.*go,-30,0)}),{"hip":V(0,-.04-.06*wind-.08*go,-.08*wind+.20*go),"tilt":V(-6.*wind+12.*go,-14.*wind+16.*go,0),"sp":V(-10.*wind+18.*go,-22.*wind+26.*go,0),"nk":V(2.*wind-14.*go,18.*wind-20.*go,0),"gr":1. if t<.51 or t>.9 else .1,"al":V(.16,-.18-.25*go,.40-.34*go),"gl":.1}))
	c.stomp=at(2.6,func(t):
		var up:=w(t,.05,.34,.44,.55);var hit:=w(t,.46,.55,.66,.97);return P(P(STAND,{"fl":V(.10,0,.04),"fr":V(-.12,.34*up,.16*up+.02),"tl":V(0,18,0),"tr":V(-12.*up,-20,0)}),{"hip":V(.09*up,-.05-.06*up-.13*hit,.03*hit),"tilt":V(-8.*up+12.*hit,0,-9.*up),"sp":V(-12.*up+26.*hit,0,8.*up),"nk":V(8.*up-24.*hit,0,0),"al":V(.30,-.30+.22*up-.10*hit,.20+.10*up),"ar":V(-.30,-.30+.22*up-.10*hit,.20+.10*up),"gl":.9,"gr":.9}))
	c.push=at(2.2,func(t):
		var p:=w(t,.05,.54,.67,.98);var s:=sin(t*TAU);return P(P(STAND,{"fl":V(.05,0,.30+.12*p),"fr":V(-.05,0,-.42+.10*p),"tl":V(0,8,0),"tr":V(34.,-10,0)}),{"hip":V(0,-.20,.06+.14*p),"tilt":V(26.+4.*s,0,0),"sp":V(12.,0,0),"nk":V(-26.,0,0),"gl":.1,"gr":.1}))
	for name: String in ["tinker","inspect"]:
		c[name]=at(2.4 if name=="tinker" else 3.8,func(t):
			var l:=w(t,.1,.4,.7,.95) if name=="inspect" else 0.;var s:=sin(t*TAU);return P(SQUAT,{"sp":V(20.-11.*l,4.*s,0),"nk":V(8.-12.*l,-6.*s,7.*l),"gl":.7,"gr":.7}))
	c.wind=at(3.2,func(t):var s:=sin(t*TAU);return P(SQUAT,{"sp":V(26.+3.*s,0,0),"nk":V(4.,5.*s,0),"gl":.8,"gr":.8}))
	c.drum=at(1.,func(t):var s:=sin(t*TAU);return P(SEAT,P(fist,{"sp":V(10.,5.*s,0),"nk":V(-2.+5.*absf(s),0,4.*s)})))
	for name: String in ["eat_bowl","feast"]:
		c[name]=at(2.2 if name=="eat_bowl" else 3.6,func(t):var k:=w(t,.1,.39,.55,.88);return P(SEAT,{"sp":V(15.-3.*k,3.*k,0),"nk":V(4.+4.*k,-4.*k,0),"gr":.7,"gl":.25}))
	c.signal=at(3.5,func(t):
		var b:=w(t,.05,.25,.74,.96);return P(P(STAND,WIDE),{"hip":V(0,-.03,-.02*b),"tilt":V(-4.*b,0,0),"sp":V(4.-15.*b,8.*b,0),"nk":V(2.-12.*b,8.*b,0),"gr":.9,"hl":V(.205,1.02,.055),"el":V(1.,-.15,-.45),"ul":30.,"wl":V(-34,0,0)}))
	c.saw=at(1.32,func(t):var s:=sin(t*TAU);return P(P(STAND,WIDE),P(fist,{"hip":V(0,-.06,.02*s),"tilt":V(14.+2.*s,0,0),"sp":V(12.+3.*s,-6.*s,0),"nk":V(-2.,0,0)})))
	c.harvest=at(3.9,func(t):var s:=sin(t*TAU);return P(KNEEL,{"sp":V(18.+3.*s,-6.,0),"nk":V(8.,-6.+4.*s,0),"gr":.6,"gl":.7}))
	c.pick=at(3.6,func(t):var s:=sin(t*TAU);return P(KNEEL,{"sp":V(22.+4.*s,0,0),"nk":V(8.,4.*s,0),"gr":.6,"gl":.6}))
	c.lift=at(2.4,func(t):var b:=bow(t);return P(P(STAND,{"fl":V(.09,0,.06),"fr":V(-.09,0,-.02),"kl":.2,"kr":.2}),{"hip":V(0,-.03-.33*b,-.16*b),"tilt":V(28.*b,0,0),"sp":V(26.*b-3.*(1.-b),0,0),"nk":V(-16.*b,0,0),"gl":.45,"gr":.45}))
	c.scoop=at(2.6,func(t):var b:=bow(t);return P(P(STAND,{"fl":V(.05,0,.16),"fr":V(-.06,0,-.10),"kl":.1,"kr":.1}),{"hip":V(0,-.03-.24*b,-.06*b),"tilt":V(30.*b,-8.*b,0),"sp":V(26.*b,-8.*b,0),"nk":V(-10.*b,0,0),"gr":1.,"al":V(.12,-.50+.10*b,.05+.16*b)}))
	c.pour=at(2.5,func(t):var b:=w(t,.12,.43,.65,.95);return P(P(STAND,{"fl":V(.05,0,.10),"fr":V(-.05,0,-.06)}),{"hip":V(0,-.03,0),"tilt":V(4.*b,-6.*b,0),"sp":V(8.*b,-10.*b,-4.*b),"nk":V(8.*b,0,0),"gr":1.,"gl":.5}))
	return c

## Movements without props.
static func own(kind: String) -> Dictionary:
	var c: Dictionary={}
	var seat:=func(length: float,keys: Array) -> Dictionary:return Rest.clip(length,[[keys[0][0],P(SEAT,keys[0][1])]]+keys.slice(1))
	# the watch: head turning, weight shifting, chin up
	c.alert=Rest.clip(4.6,[[0.,P(P(STAND,WIDE),{"nk":V(-4,26,0),"sp":V(-1,8,0),"al":V(.12,-.54,.06),"ar":V(-.12,-.54,.06),"gl":.55,"gr":.55})],[.3,{"nk":V(-7,31,0),"hip":V(.03,-.03,0)}],[.55,{"nk":V(-3,-24,0),"sp":V(1,-8,0),"hip":V(-.03,-.03,0)}],[.8,{"nk":V(-7,-30,0)}]])
	c.gnaw=seat.call(2.6,[[0.,{"hr":V(-.05,1.02,.30),"dr":V(1,.15,.2),"gr":.9,"hl":V(.12,1.02,.30),"dl":V(1,.15,.2),"gl":.9,"nk":V(8,0,0)}],[.3,{"hr":V(-.09,1.20,.235),"hl":V(.09,1.20,.235),"nk":V(3,0,-7)}],[.42,{"hr":V(-.10,1.17,.27),"hl":V(.08,1.18,.28),"nk":V(-8,8,9)}],[.55,{"hr":V(-.09,1.20,.235),"hl":V(.09,1.20,.235),"nk":V(3,0,6)}],[.68,{"hr":V(-.10,1.16,.27),"hl":V(.08,1.18,.28),"nk":V(-9,-9,-8)}]])
	c.drink=seat.call(3.4,[[0.,{"hr":V(-.15,.80,.34),"dr":V(0,1,.1),"gr":.8,"hl":V(.18,.60,.34),"ul":70.}],[.25,{"hr":V(-.05,1.17,.25),"dr":V(0,.9,-.3),"nk":V(-6,0,0)}],[.4,{"hr":V(-.04,1.24,.22),"dr":V(0,.35,-.95),"nk":V(-27,0,0),"sp":V(2,0,0)}],[.62,{"nk":V(-30,0,0),"hr":V(-.04,1.25,.21)}],[.8,{"hr":V(-.15,.84,.34),"dr":V(0,1,.1),"nk":V(2,8,0),"sp":V(12,0,0)}]])
	c.eat=c.gnaw
	c.roast=seat.call(3.2,[[0.,{"hr":V(-.10,.72,.42),"dr":V(.10,.30,1.),"gr":1.,"hl":V(.20,.60,.32),"ul":70.,"nk":V(9,0,0)}],[.5,{"hr":V(-.10,.76,.45),"dr":V(.0,.38,1.),"nk":V(4,-8,3)}]])
	c.laugh=seat.call(2.,[[0.,{"hl":V(.19,.62,.33),"hr":V(-.10,.92,.20),"ul":70.,"ur":60.,"gl":.35,"gr":.3,"sp":V(-4,0,0),"nk":V(-19,0,0)}],[.12,{"sp":V(3,0,0),"nk":V(-13,0,0),"sl":V(0,6,0),"sr":V(0,6,0)}],[.24,{"sp":V(-5,0,0),"nk":V(-21,4,0),"sl":V(0,0,0),"sr":V(0,0,0)}],[.36,{"sp":V(3,0,0),"nk":V(-14,0,0),"sl":V(0,6,0),"sr":V(0,6,0)}],[.48,{"sp":V(-4,0,0),"nk":V(-22,-4,0),"sl":V(0,0,0),"sr":V(0,0,0)}],[.72,{"sp":V(24,0,0),"nk":V(6,0,0),"hr":V(-.18,.62,.34)}]])
	c.count=at(2.8,func(t):
		var k:=.5-.5*cos(t*TAU*2.);return P(SEAT,{"sp":V(18,0,0),"nk":V(14,-4,0),"hl":V(.10,.78,.33),"ul":100.,"gl":.25,"hr":V(-.06-.10*k,.88-.02*k+.05*sin(t*TAU*4.),.33),"ur":30.,"gr":.75}))
	c.dig=at(1.4,func(t):
		var s:=sin(t*TAU);return P(KNEEL,{"sp":V(34,8.*s,0),"nk":V(2,0,0),"hl":V(.13,.13+.13*maxf(0.,s),.46-.16*s),"hr":V(-.13,.13+.13*maxf(0.,-s),.46+.16*s),"gl":.6,"gr":.6}))
	c.rummage=at(2.6,func(t):
		var look:=w(t,.60,.72,.88,.98);var s:=sin(t*TAU*3.);return P(SQUAT,{"sp":V(30.-14.*look,5.*s*(1.-look),0),"nk":V(2.-6.*look,10.*look,9.*look),"hl":V(.16,.30+.10*maxf(0.,s),.44-.07*s).lerp(V(.12,.70,.30),look),"hr":V(-.16,.30+.10*maxf(0.,-s),.44+.07*s).lerp(V(-.02,1.00,.30),look),"gl":.6,"gr":.7}))
	# hand behind the ear, body low
	c.listen=Rest.clip(3.4,[[0.,P(P(STAND,WIDE),{"hip":V(0,-.10,0),"sp":V(12,-10,0),"nk":V(-6,-18,-8),"hr":V(-.155,1.60,.02),"er":V(-1,-.1,.3),"ur":70.,"gr":.2,"al":V(.14,-.46,.12),"gl":.15})],[.4,{"nk":V(-7,-24,-12),"hip":V(0,-.13,.02)}],[.7,{"nk":V(-5,16,-6),"sp":V(12,8,0)}]])
	c.startled=Rest.once(1.6,[[0.,STAND],[.12,{"hip":V(0,.03,-.08),"fl":V(.06,.10,-.02),"fr":V(-.06,.12,-.16),"sp":V(-12,0,0),"nk":V(-8,0,0),"al":V(.36,.05,.18),"ar":V(-.36,.05,.18),"gl":.05,"gr":.05}],[.3,{"hip":V(0,-.12,-.14),"fl":V(.08,0,-.02),"fr":V(-.08,0,-.26),"sp":V(14,0,0),"nk":V(-16,0,0),"al":V(.24,-.22,.26),"ar":V(-.24,-.22,.26)}],[1.,P(STAND,{"hip":V(0,-.05,-.10),"fl":V(.03,0,-.04),"fr":V(-.03,0,-.18),"al":V(.12,-.44,.14),"ar":V(-.12,-.44,.14)})]])
	c.snatch=Rest.once(1.6,[[0.,P(STAND,WIDE)],[.3,{"hip":V(0,-.30,.02),"tilt":V(24,0,0),"sp":V(26,-10,0),"nk":V(-16,14,0),"hr":V(-.06,.24,.52),"gr":.1,"al":V(.26,-.34,-.10)}],[.42,{"hr":V(-.04,.20,.50),"gr":1.}],[.7,{"hip":V(0,-.05,-.06),"tilt":V(0,0,0),"sp":V(6,14,0),"hr":V(-.12,1.10,.20),"nk":V(-2,-26,0)}],[1.,{"hr":V(-.14,1.06,.18),"sp":V(4,0,0),"nk":V(0,0,0),"al":V(.055,-.56,.03)}]])
	c.pilfer=c.rummage
	# war cry: chest out, arms thrown wide, then a beat on the chest
	c.brace=Rest.clip(3.1,[[0.,P(P(STAND,WIDE),{"hip":V(0,-.08,0),"sp":V(9,0,0),"nk":V(-10,0,0),"al":V(.26,-.40,.16),"ar":V(-.26,-.40,.16),"gl":1.,"gr":1.})],[.22,{"hip":V(0,-.05,-.03),"sp":V(-15,0,0),"nk":V(-17,0,0),"al":V(.46,-.12,.02),"ar":V(-.46,-.10,.02),"sl":V(-6,6,0),"sr":V(-6,6,0)}],[.52,{"nk":V(-21,9,0),"sp":V(-16,5,0)}],[.60,{"nk":V(-19,-9,0),"sp":V(-15,-5,0)}],[.74,{"hip":V(0,-.12,.03),"sp":V(14,0,0),"nk":V(-15,0,0),"al":V(.24,-.36,.22),"ar":V(-.24,-.36,.22)}]])
	c.rumble=Rest.clip(3.4,[[0.,P(P(STAND,WIDE),{"hip":V(0,-.09,0),"sp":V(16,0,0),"nk":V(-10,0,0),"al":V(.24,-.40,.20),"ar":V(-.24,-.40,.20),"gl":.95,"gr":.95})],[.16,{"sp":V(-13,0,0),"nk":V(-24,0,0),"al":V(.40,-.14,.10),"ar":V(-.40,-.14,.10),"hip":V(0,-.04,-.04)}],[.30,{"hl":V(.09,1.30,.22),"hr":V(-.24,1.26,.30),"ul":60.,"ur":60.,"sp":V(-4,8,0)}],[.38,{"hl":V(.24,1.26,.30),"hr":V(-.09,1.30,.22),"sp":V(-4,-8,0)}],[.46,{"hl":V(.09,1.30,.22),"hr":V(-.24,1.26,.30),"sp":V(-4,8,0)}],[.54,{"hl":V(.24,1.26,.30),"hr":V(-.09,1.30,.22),"sp":V(-4,-8,0)}],[.70,{"hl":V(.42,1.12,.24),"hr":V(-.42,1.12,.24),"sp":V(-16,0,0),"nk":V(-28,0,0)}],[.84,{"nk":V(-26,7,0)}]])
	c.sniff=Rest.clip(4.2,[[0.,P(P(STAND,WIDE),{"hip":V(0,-.16,0),"tilt":V(16,0,0),"sp":V(26,0,0),"nk":V(4,0,0),"al":V(.16,-.42,.26),"ar":V(-.16,-.42,.26),"gl":.4,"gr":.4})],[.25,{"hip":V(0,-.34,-.04),"tilt":V(32,8,0),"sp":V(34,8,0),"nk":V(-6,10,0),"hr":V(-.18,.10,.50)}],[.34,{"nk":V(-1,14,0)}],[.42,{"nk":V(-8,8,0)}],[.50,{"nk":V(-1,-6,0)}],[.72,{"hip":V(0,-.05,0),"tilt":V(0,0,0),"sp":V(4,14,0),"nk":V(-22,20,0),"hr":V(-.30,.98,.18)}],[.82,{"nk":V(-26,-14,0),"sp":V(4,-8,0)}]])
	# the families of the camps: doubled up with laughter, washing on the line, a word with the young ones
	c.kin_giggle=Rest.clip(2.2,[[0.,P(P(STAND,WIDE),{"hip":V(0,-.06,-.03),"tilt":V(8,0,0),"sp":V(16,0,0),"nk":V(-14,0,0),"hl":V(.08,1.02,.20),"hr":V(-.08,.98,.20),"ul":50.,"ur":50.,"gl":.3,"gr":.3})],[.14,{"sp":V(22,0,0),"nk":V(-8,6,0),"hip":V(0,-.09,-.05),"sl":V(0,6,0),"sr":V(0,6,0)}],[.28,{"sp":V(13,0,0),"nk":V(-20,0,0),"sl":V(0,0,0),"sr":V(0,0,0)}],[.42,{"sp":V(24,6,0),"nk":V(-8,-6,0),"sl":V(0,6,0),"sr":V(0,6,0)}],[.56,{"sp":V(10,0,0),"nk":V(-24,0,0),"sl":V(0,0,0),"sr":V(0,0,0)}],[.74,{"sp":V(-6,0,0),"nk":V(-26,0,0),"hip":V(0,-.04,-.02)}],[.88,{"sp":V(8,0,0),"nk":V(-16,4,0)}]])
	c.kin_hang=at(4.4,func(t):
		var low:=w(t,.02,.16,.24,.40);var up:=w(t,.32,.48,.84,.97);var s:=sin(t*TAU*6.)*up
		return P(P(STAND,WIDE),{"hip":V(0,-.04-.26*low+.01*up,-.10*low+.03*up),"tilt":V(26.*low-2.*up,0,0),"sp":V(5.+24.*low-10.*up,0,0),"nk":V(4.-10.*low-16.*up,3.*s,0),"hl":V(.16,1.00,.30).lerp(V(.14,.36,.50),low).lerp(V(.17+.012*s,1.64,.34),up),"hr":V(-.16,1.00,.30).lerp(V(-.14,.36,.50),low).lerp(V(-.15-.012*s,1.66,.34),up),"gl":.7,"gr":.7}))
	c.kin_scold=at(2.4,func(t):
		var k:=sin(t*TAU*3.);var s:=sin(t*TAU);return P(P(STAND,WIDE),{"hip":V(.02,-.03,0),"sp":V(8.+2.*k,-6.+4.*s,0),"nk":V(4.+3.*k,-4.*s,3.*s),"hl":V(.235,.98,.03),"el":V(1.,-.1,-.4),"gl":.8,"hr":V(-.16+.03*k,1.26+.04*absf(k),.36),"ur":40.,"gr":.55}))
	if kind=="goblin":
		c.feint=at(2.7,func(t):
			var s:=sin(t*TAU);var k:=sin(t*TAU*2.);return P(P(STAND,{"fl":V(.10,.05*maxf(0.,k),.16),"fr":V(-.10,.05*maxf(0.,-k),-.14),"tl":V(0,16,0),"tr":V(0,-34,0)}),{"hip":V(.07*s,-.20+.02*absf(k),.03*k),"tilt":V(8,6.*s,0),"sp":V(20,-10.*s,0),"nk":V(-22,6.*s,0),"ar":V(-.12+.06*s,-.26,.32+.10*k),"dr":V(.1,.35,1.),"gr":1.,"al":V(.30,-.22+.06*s,.22),"gl":.15}))
		c.escape=M.with(c.startled,{})
	return c
