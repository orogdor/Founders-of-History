extends RefCounted

## Additional, species-specific curves sampled once per imported skeleton.
## +Z faces the work. Angles are in the same rest-space axes as creature_motion.
const SHARED:={
	"hone":["idle",1.94,"stand"],
	"tell":["idle",5.2,"sit"],
	"water_walk":["walk",0.0,"stand"],
	"pour":["idle",2.5,"stand"],
	"listen":["idle",3.4,"stand"],
}
const LOCAL:={
	"orc":{
		"brace":["idle",3.1,"stand"],
		"cast_stone":["idle",2.15,"stand"],
		"cleave":["idle",2.15,"stand"],
		"signal":["idle",3.5,"stand"],
		"parry":["idle",2.4,"stand"],
		"harvest":["idle",3.9,"kneel"],
		"pick":["idle",3.6,"kneel"],
	},
	"goblin":{
		"show_find":["idle",3.9,"sit"],
		"feint":["idle",2.7,"stand"],
		"lunge":["idle",1.65,"stand"],
		"saw":["idle",1.32,"stand"],
		"wind":["idle",3.2,"crouch"],
		"inspect":["idle",3.8,"crouch"],
		"pilfer":["idle",2.1,"crouch"],
		"snatch":["run",1.58,"stand"],
		"startled":["run",1.58,"stand"],
		"escape":["run",0.0,"stand"],
		"skulk":["walk",0.0,"stand"],
	},
	"troll":{
		"stomp":["idle",2.6,"stand"],
		"sniff":["idle",4.2,"kneel"],
		"slumber":["idle",6.4,"stand"],
		"rumble":["idle",3.4,"stand"],
		"feast":["idle",3.6,"sit"],
	},
}

static func weight(t:float,a:float,b:float,c:float,d:float)->float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

static func height(name:String,t:float)->float:
	match name:
		"brace":return -.12
		"cleave":return -.26*weight(t,.23,.49,.59,.9)
		"cast_stone":return -.20*weight(t,.0,.14,.21,.4)
		"feint":return -.33+.066*sin(t*TAU*2.)
		"lunge":return -.28+.18*weight(t,.16,.44,.49,.76)
		"stomp":return .14*weight(t,.02,.22,.38,.53)-.36*weight(t,.42,.55,.63,.94)
		"slumber":return -1.30+.032*sin(TAU*t)
		"snatch":return -.42*weight(t,.0,.22,.33,.68)
		"startled":return .29*weight(t,.0,.16,.28,.46)-.18*weight(t,.36,.48,.53,.73)
		"skulk":return -.18-.04*absf(sin(TAU*t))
		"listen":return -.20*weight(t,.03,.24,.8,.99)
		"parry":return -.17*weight(t,.09,.24,.58,.9)
		"rumble":return -.24*weight(t,.0,.20,.27,.39)
		"sniff":return -.08*weight(t,.01,.35,.55,.80)
	return 0.

static func pose(name:String,bone:String,t:float)->Vector3:
	var side:=1. if bone.ends_with("_L") else -1.
	var s:=sin(t*TAU)
	var c:=cos(t*TAU)
	match name:
		"hone":
			match bone:
				"spine":return Vector3(.20+.048*c,.095*s,0.)
				"head":return Vector3(.34,-.16*s,.06*c)
				"arm_upper_L","arm_upper_R":return Vector3(-.69+.14*s*side,0.,-.19*side)
				"arm_lower_L","arm_lower_R":return Vector3(-1.06,-.41*side,0.)
		"show_find":
			var show:=weight(t,.03,.35,.72,.95)
			match bone:
				"spine":return Vector3(.41-.53*show,.38*s,.05*c)
				"head":return Vector3(.22-.51*show,-.37*s,.15*c)
				"arm_upper_R":return Vector3(-.69-1.42*show,.09,.19)
				"arm_lower_R":return Vector3(-1.46+.76*show,0.,0.)
				"arm_upper_L":return Vector3(-.69+.41*show,.18,.38*show)
				"arm_lower_L":return Vector3(-1.22+.78*show,0.,0.)
		"brace":
			match bone:
				"leg_upper_L","leg_upper_R":return Vector3(-.25-side*.21,0.,side*.12)
				"leg_lower_L","leg_lower_R":return Vector3(.51,0.,0.)
				"chest":return Vector3(.08,-.28+.09*s,0.)
				"head":return Vector3(-.07,.23+.24*c,0.)
				"arm_upper_R":return Vector3(-.52,.23,-.26)
				"arm_lower_R":return Vector3(-1.04-.16*s,.06,0.)
				"arm_upper_L":return Vector3(-.89+.08*c,.15,.23)
				"arm_lower_L":return Vector3(-.46-.18*s,-.31,0.)
		"cleave","cast_stone":
			var throw_:bool=name=="cast_stone"
			var wind:=weight(t,.01,.30,.34,.51)
			var strike:=weight(t,.34,.51,.59,.92)
			match bone:
				"leg_upper_L","leg_upper_R":return Vector3(-.1-.39*strike-side*.18,0.,side*.15)
				"leg_lower_L","leg_lower_R":return Vector3(.22+.63*strike,0.,0.)
				"chest":return Vector3(-.23*wind+.27*strike,-.64*wind+.72*strike,.14*strike)
				"spine":return Vector3(.24*strike,-.31*wind+.31*strike,.04)
				"head":return Vector3(-.13*strike,.64*wind-.66*strike,0.)
				"arm_upper_L":return Vector3(-.48-.94*wind,.44*wind,.2+.39*strike)
				"arm_lower_L":return Vector3(-.56-.55*strike,0.,0.)
				"arm_upper_R":return Vector3(-.64-1.82*wind-.49*strike,-.58*strike,-.26-.47*wind)
				"arm_lower_R":return Vector3(-.63-.93*wind+.49*strike,.4*strike if throw_ else -.27*strike,0.)
		"feint","lunge":
			var lunge:=weight(t,.19,.41,.55,.91) if name=="lunge" else 0.
			var dodge:=s if name=="feint" else .45*c
			match bone:
				"leg_upper_L","leg_upper_R":return Vector3(-.65-side*.23+.14*lunge,0.,side*.24)
				"leg_lower_L","leg_lower_R":return Vector3(1.05-.35*lunge,0.,0.)
				"spine":return Vector3(.29+.29*lunge,.45*lunge,.26*dodge)
				"chest":return Vector3(.1,.32*dodge,-.045*dodge)
				"head":return Vector3(-.25,-.2*dodge-.28*lunge,-.19*dodge)
				"arm_upper_R":return Vector3(-.36-1.55*lunge,.59*lunge,-.51+.65*lunge)
				"arm_upper_L":return Vector3(-1.13+1.4*lunge,-.18,.44)
				"arm_lower_R":return Vector3(-1.32+1.21*lunge,-.2,0.)
				"arm_lower_L":return Vector3(-.58,.04,0.)
		"stomp":
			var knee:=weight(t,.04,.27,.39,.53)
			var hit:=weight(t,.42,.53,.64,.94)
			match bone:
				"leg_upper_L":return Vector3(-1.86*knee-.74*hit,0.,.16)
				"leg_lower_L":return Vector3(1.72*knee+.91*hit,0.,0.)
				"leg_upper_R":return Vector3(-.45*hit,0.,-.12)
				"leg_lower_R":return Vector3(.75*hit,0.,0.)
				"spine":return Vector3(-.18*knee+.47*hit,.19*s,-.15*knee)
				"head":return Vector3(.21*knee-.15*hit,.1*s,0.)
				"arm_upper_L","arm_upper_R":return Vector3(-.25-1.45*knee+.24*hit,.08*s,side*(.21+.53*knee))
				"arm_lower_L","arm_lower_R":return Vector3(-.33-.96*knee,0.,0.)
		"slumber":
			# Lie back inside the cave, knees drawn up and head turned to
			# one side. The imported "sleep" only bows a standing head.
			match bone:
				"root":return Vector3(-1.43,0.,.04)
				"leg_upper_L","leg_upper_R":return Vector3(-.84+side*.16,0.,side*.29)
				"leg_lower_L","leg_lower_R":return Vector3(1.86-side*.22,0.,0.)
				"foot_L","foot_R":return Vector3(-.3,0.,0.)
				"spine":return Vector3(.055+.035*s,0.,0.)
				"chest":return Vector3(-.045+.04*s,0.,0.)
				"head":return Vector3(.18+.05*c,.38,.12)
				"arm_upper_R":return Vector3(.08,-.13,-.39)
				"arm_upper_L":return Vector3(.05,.0,-.2)
				"arm_lower_R":return Vector3(-.12,.14,0.)
				"arm_lower_L":return Vector3(-.32,-.23,0.)
		"sniff":
			var low:=weight(t,.02,.28,.57,.79)
			var snuff:=sin(t*TAU*5.)*low
			match bone:
				"spine":return Vector3(.22+.66*low,.17*s,.11)
				"chest":return Vector3(.21*low,.18*s,0.)
				"head":return Vector3(.32*low+.09*snuff-.23,.48*s,.07*c)
				"arm_upper_L","arm_upper_R":return Vector3(-.74*low-.48,.16*side,-.23*side)
				"arm_lower_R":return Vector3(-1.5+1.15*low,0.,0.)
		"rumble":
			var back:=weight(t,.22,.38,.63,.94)
			var hit:=weight(t,.01,.2,.26,.4)
			match bone:
				"spine":return Vector3(.48*hit-.2*back,.06*s,0.)
				"chest":return Vector3(.24*hit-.1*back,0.,.08*s)
				"head":return Vector3(.12*hit-.48*back,.18*s,.055*sin(18.*t)*back)
				"arm_upper_L","arm_upper_R":return Vector3(-.85*hit,-side*.1,side*(.8*back-.22*hit))
				"leg_upper_L","leg_upper_R":return Vector3(-.58*hit,0.,side*.05)
				"leg_lower_L","leg_lower_R":return Vector3(1.1*hit,0.,0.)
		"tell":
			var beat:=weight(t,.03,.17,.34,.47)+weight(t,.45,.6,.81,.95)*.89
			match bone:
				"spine":return Vector3(.21-.12*beat,.22*s,0.)
				"chest":return Vector3(.04*c,.14*s,0.)
				"head":return Vector3(.12+.09*sin(t*TAU*3.),0.,-.11*s)
				"arm_upper_L":return Vector3(-.51-.8*beat,.19,.28*beat)
				"arm_upper_R":return Vector3(-.72-.33*beat,-.08,-.14)
				"arm_lower_L","arm_lower_R":return Vector3(-.59-.31*beat+.22*s*side,side*.18,0.)
		"feast":
			var bite:=weight(t,.14,.36,.53,.76)
			match bone:
				"spine":return Vector3(.23-.21*bite,0.,0.)
				"head":return Vector3(.24-.45*bite+.09*sin(TAU*7.*t)*bite,.09*s,.08*c)
				"arm_upper_L","arm_upper_R":return Vector3(-.7-.41*bite,0.,-side*.32)
				"arm_lower_L","arm_lower_R":return Vector3(-.7-.96*bite,-.29*side,0.)
		"signal":
			var up:=weight(t,.05,.29,.75,.98)
			match bone:
				"spine":return Vector3(-.12*up,-.18*s,0.)
				"head":return Vector3(-.28*up,.11*s,0.)
				"arm_upper_R":return Vector3(-1.2*up,0.,-.3)
				"arm_lower_R":return Vector3(-1.35*up,0.,0.)
				"arm_upper_L":return Vector3(-1.48*up,0.,.4*up)
		"parry":
			var block:=weight(t,.03,.21,.38,.61)
			var riposte:=weight(t,.53,.66,.72,.92)
			match bone:
				"spine":return Vector3(.11+.24*riposte,-.46*block+.58*riposte,.13*s)
				"head":return Vector3(-.09,.29*block-.35*riposte,0.)
				"arm_upper_L":return Vector3(-.58-.88*block,-.28,0.)
				"arm_upper_R":return Vector3(-.54-1.11*riposte,.29,-.16)
				"arm_lower_L","arm_lower_R":return Vector3(-1.14+.62*riposte,-.32*side,0.)
				"leg_upper_L","leg_upper_R":return Vector3(-.38-.2*block,0.,side*.13)
				"leg_lower_L","leg_lower_R":return Vector3(.75+.4*block,0.,0.)
		"saw":
			match bone:
				"spine":return Vector3(.35+.13*s,.1*s,0.)
				"head":return Vector3(.19-.1*s,.06*c,.11)
				"arm_upper_R":return Vector3(-.69-.35*s,0.,-.2)
				"arm_lower_R":return Vector3(-.65+.43*s,0.,0.)
				"arm_upper_L":return Vector3(-.89,0.,.04)
				"arm_lower_L":return Vector3(-.44,0.,0.)
				"leg_upper_L","leg_upper_R":return Vector3(-.22-.21*side,0.,side*.1)
				"leg_lower_L","leg_lower_R":return Vector3(.38,0.,0.)
		"pick","pilfer","harvest":
			var reach:=weight(t,.02,.30,.45,.75)
			match bone:
				"spine":return Vector3(.2+.42*reach,.37*s,0.)
				"head":return Vector3(.13+.14*c,.28*s,0.)
				"arm_upper_R":return Vector3(-.83-.36*reach,.3*s,.18)
				"arm_lower_R":return Vector3(-1.1+.8*reach,0.,0.)
				"arm_upper_L":return Vector3(-.63,0.,-.06)
				"arm_lower_L":return Vector3(-.97,0.,0.)
		"listen":
			var dip:=weight(t,.03,.24,.8,.99)
			match bone:
				"spine":return Vector3(.28*dip,.24*s,-.11*dip)
				"head":return Vector3(-.23*dip,.56*s,.17*dip)
				"leg_upper_L","leg_upper_R":return Vector3(-.55*dip,0.,0.)
				"leg_lower_L","leg_lower_R":return Vector3(1.03*dip,0.,0.)
				"arm_upper_L":return Vector3(-.53*dip,0.,.73*dip)
				"arm_lower_L":return Vector3(-1.89*dip,0.,0.)
		"snatch":
			var grab:=weight(t,.0,.23,.33,.65)
			var tuck:=weight(t,.29,.54,.79,.96)
			match bone:
				"spine":return Vector3(.65*grab+.12*tuck,-.47*grab+.33*tuck,.23*grab)
				"head":return Vector3(-.2*grab,-.21*grab-.68*tuck,.06)
				"arm_upper_R":return Vector3(-1.28*grab-.4*tuck,.52*grab,.18)
				"arm_lower_R":return Vector3(-.23-1.42*tuck,-.53*tuck,0.)
				"arm_upper_L":return Vector3(.81*grab-.44*tuck,.0,.51*grab)
				"arm_lower_L":return Vector3(-.74*tuck,0.,0.)
		"startled":
			var flinch:=weight(t,.0,.14,.24,.63)
			var flee:=weight(t,.39,.61,.8,1.)
			match bone:
				"spine":return Vector3(-.53*flinch+.41*flee,-.48*flee,.13*flinch)
				"head":return Vector3(-.16*flinch,.32*flinch-.57*flee,.24*flinch)
				"arm_upper_R","arm_upper_L":return Vector3(-1.27*flinch,.14,side*(.21+.75*flinch))
				"arm_lower_R","arm_lower_L":return Vector3(-.98*flinch-.75*flee,0.,0.)
				"leg_upper_L","leg_upper_R":return Vector3(-.46*flinch,0.,side*.08)
				"leg_lower_L","leg_lower_R":return Vector3(.53*flinch,0.,0.)
		"skulk","escape":
			var creep:=name=="skulk"
			match bone:
				"spine":return Vector3(.34 if creep else .14,.13*s,.08*c)
				"head":return Vector3(-.28 if creep else -.11,.22*s,0.)
				"leg_upper_L","leg_upper_R":return Vector3(-.36 if creep else 0.,0.,0.)
				"leg_lower_L","leg_lower_R":return Vector3(.66 if creep else 0.,0.,0.)
				"arm_lower_L","arm_lower_R":return Vector3(-.87 if creep else -.56,0.,0.)
				"arm_upper_R":return Vector3(-.72 if creep else -1.43,0.,-.23)
		"wind","inspect":
			var lift:=weight(t,.1,.4,.7,.95) if name=="inspect" else 0.
			match bone:
				"spine":return Vector3(.55-.48*lift,.13*s,-.06*c)
				"head":return Vector3(.15-.12*lift,.16*s,.23*c)
				"arm_upper_R","arm_upper_L":return Vector3(-1.0-.17*side*s,0.,-.25*side)
				"arm_lower_L","arm_lower_R":return Vector3(-.68-.71*lift+.21*c*side,0.,0.)
		"water_walk":
			match bone:
				"arm_upper_R":return Vector3(-.12*s,0.,-.2)
				"arm_lower_R":return Vector3(-.15,0.,0.)
				"spine":return Vector3(0.,0.,.07)
		"pour":
			var tilt:=weight(t,.04,.32,.6,.96)
			match bone:
				"arm_upper_L","arm_upper_R":return Vector3(-.38-1.1*tilt,0.,-.2*side)
				"arm_lower_L","arm_lower_R":return Vector3(-.55,0.,0.)
				"spine":return Vector3(.26*tilt,.25*s,0.)
				"head":return Vector3(.19,0.,-.09*s)
	return Vector3.ZERO
