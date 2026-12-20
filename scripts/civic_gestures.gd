extends RefCounted
## Normalised time and canonical HumanRig bones. Hands, feet and held objects
## share one phase, even when AnimationPlayer advances in larger LOD steps.
const SECONDS:={"fire_chat":5.6,"relax":6.2,"play_table":4.3,"show_goods":5.1,"shopping":4.8,"drum":1.34,
	"lyre":2.68,"psaltery":2.68,"dulcimer":1.34,"piano":2.68,"clap":1.34,"cheer":2.7,"garden_visit":4.6,"hoop_toss":3.35,"skittles":3.18,
	"ball_kick":2.75,"watch_scan":5.4,"read_board":5.9}
const SEATED:=["fire_chat","relax","play_table"]
const THROWS:=["hoop_toss","skittles","ball_kick"]
const RELEASE:=.41
const LAND:=.69

static func pulse(t:float,a:float,b:float,c:float,d:float)->float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

static func pose(action:String,t:float)->Dictionary:
	var w:=t*TAU
	var sway:=sin(w)
	var look:=sin(w*2.+.35)
	var hip:=.5
	var p:={"spine":Vector3(.022+.018*sway,.048*sway,.017*sway),
		"head":Vector3(-.031+.021*look,.117*sway,0.),
		"upperArm_L":Vector3(.07,0.,.04),"upperArm_R":Vector3(.06,0.,-.04),
		"forearm_L":Vector3(-.23,0,0),"forearm_R":Vector3(-.21,0,0)}
	if action in SEATED:
		hip=.294
		for side in ["L","R"]:
			var signum:=1 if side=="L" else -1
			p["thigh_"+side]=Vector3(-1.57,0.,.122*signum)
			p["shin_"+side]=Vector3(1.43,0.,0.)
			p["foot_"+side]=Vector3(.14,0.,0.)
			p["upperArm_"+side]=Vector3(-.25,0.,.02*signum)
			p["forearm_"+side]=Vector3(-.83,0.,-.16*signum)
	match action:
		"relax":
			p.spine=Vector3(-.085+.035*sway,.028*look,0.)
			p.head=Vector3(.06+.054*sway,.57*sway,-.062*look)
			p.upperArm_R=Vector3(-.194,0.,-.02)
			p.upperArm_L=Vector3(-.18,0.,.02)
			p.forearm_L=Vector3(-.69,0.,-.248)
			p.forearm_R=Vector3(-.69,0.,.248)
			p.shin_R=Vector3(1.34,0,0)
			p.foot_R=Vector3(.23,0,0)
		"fire_chat":
			var telling:=pulse(t,.08,.28,.59,.78)
			p.spine=Vector3(.13-.18*telling,.19*look,0.)
			p.head=Vector3(-.08+.063*look,.45*sway,-.05*look)
			p.upperArm_R=Vector3(-.43-.78*telling,0.,-.055-.27*telling)
			p.forearm_R=Vector3(-.875-.44*telling-.17*look,0.,.202*telling)
			p.hand_R=Vector3(.25*telling,.57*telling,0.)
		"play_table":
			var reach:=pulse(t,.113,.39,.61,.812)
			var pinch:=pulse(t,.33,.41,.536,.616)
			p.spine=Vector3(.075+.305*reach,-.155*reach,0.)
			p.head=Vector3(.29+.132*reach,.12*look,0.)
			p.upperArm_R=Vector3(-.46-.61*reach+.138*pinch,0.,-.056)
			p.forearm_R=Vector3(-1.26+.54*reach+.12*pinch,0.,.18)
			p.hand_R=Vector3(.51*pinch,0.,.22*reach)
		"show_goods":
			var offer:=pulse(t,.13,.31,.52,.744)
			var point:=pulse(t,.451,.66,.778,.938)
			p.spine=Vector3(.191+.184*offer,-.176*look,.021*sway)
			p.head=Vector3(.066+.129*look,.358*sway,0.)
			p.upperArm_R=Vector3(-.368-.623*offer,0.,-.23-.41*offer)
			p.forearm_R=Vector3(-.689-.329*offer,0.,.22)
			p.hand_R=Vector3(.17,-1.126*offer,0.)
			p.upperArm_L=Vector3(-.27-.42*point,0.,.288)
			p.forearm_L=Vector3(-.767-.17*point,0.,-.25*point)
		"shopping":
			var choose:=pulse(t,.08,.31,.52,.76)
			var nod:=pulse(t,.64,.76,.799,.94)
			p.spine=Vector3(.18*choose,-.19*choose,.036*sway)
			p.head=Vector3(.11+.19*nod,.35*sway,0.)
			p.upperArm_L=Vector3(-.078,0.,.222)
			p.forearm_L=Vector3(-.48+.071*sway,0.,0.)
			p.upperArm_R=Vector3(.034-1.153*choose,0.,-.15*choose)
			p.forearm_R=Vector3(-.372-.386*choose-.721*nod,0.,.17*choose)
			p.hand_R=Vector3(.21*choose,.419*nod,0.)
		"drum":
			p.spine=Vector3(.182+.038*cos(w*2.),.083*sway,0.)
			p.head=Vector3(.137+.068*sin(w*2.),0.,0.)
			for side in ["L","R"]:
				var signum:=1 if side=="L" else -1
				var hit:=pow(.5+.5*signum*cos(w),2.6)
				p["upperArm_"+side]=Vector3(-.73+.29*hit,0.,-.127*signum)
				p["forearm_"+side]=Vector3(-1.38+1.037*hit,0.,-.132*signum)
				p["hand_"+side]=Vector3(.35*hit,0.,0.)
		"lyre":
			p.spine=Vector3(.092+.044*look,.062*sway,.017*sway)
			p.head=Vector3(.135+.04*look,.172*sway,0.)
			for side in ["L","R"]:
				var signum:=1 if side=="L" else -1
				var note:=sin(w*4.+signum*1.3)
				var hand:=.5+.5*signum*sway
				p["upperArm_"+side]=Vector3(-.73-.11*hand,0.,-.11*signum)
				p["forearm_"+side]=Vector3(-1.06-.36*hand+.071*note,0.,(-.149-.27*hand)*signum)
				p["hand_"+side]=Vector3(.39*note,.61*signum,-.27*signum)
		"psaltery","dulcimer","piano":
			var strike:=action=="dulcimer"
			var keys:=action=="piano"
			p.spine=Vector3(.182+.037*look,.058*sway,.085*sway)
			p.head=Vector3(.246+.055*look,.22*sway,0.)
			for side in ["L","R"]:
				var signum:=1 if side=="L" else -1
				var hit:=pow(.5+.5*signum*cos(w*(2 if strike else 4)),2.)
				var scan:=signum*sin(w+signum*1.12)
				p["upperArm_"+side]=Vector3(-.382+.087*hit,0.,(-.069+.18*scan)*signum)
				p["forearm_"+side]=Vector3(-1.316+.56*hit if strike else -1.134+.179*hit,0.,-.127*signum)
				p["hand_"+side]=Vector3(.31+.21*hit if keys else .317+.414*hit,0.,.109*scan)
		"clap","cheer":
			var close:=pow(.5-.5*cos(w*2.),.74)
			var wave:=pulse(t,.08,.32,.61,.89) if action=="cheer" else 0.
			p.spine=Vector3(.041*look,.035*sway,.08*sway)
			p.head=Vector3(-.07+.117*look,.21*sway,0.)
			for side in ["L","R"]:
				var signum:=1 if side=="L" else -1
				p["upperArm_"+side]=Vector3(-.44-1.621*wave,0.,(.42-.505*close+.4*wave)*signum)
				p["forearm_"+side]=Vector3(-1.76+.098*sway,0.,(-.37-.303*close)*signum)
				p["hand_"+side]=Vector3(.012,.916*signum,0.)
		"garden_visit":
			var bend:=pulse(t,.04,.32,.69,.938)
			var pick:=bend*sin(w*3.)
			p.spine=Vector3(.12+.839*bend,.102*sway,0.)
			p.head=Vector3(.16-.439*bend,0.,0.)
			p.upperArm_R=Vector3(-.35-1.10*bend+.14*pick,0.,.135*bend)
			p.forearm_R=Vector3(-.95+.61*bend+.117*pick,0.,0.)
			hip-=.042*bend
			for side in ["L","R"]:
				p["thigh_"+side]=Vector3(-.44*bend,0.,0.)
				p["shin_"+side]=Vector3(.83*bend,0.,0.)
				p["foot_"+side]=Vector3(-.39*bend,0.,0.)
		"hoop_toss","skittles":
			var draw:=pulse(t,.03,.256,.268,.409)
			var release:=pulse(t,.251,.455,.493,.702)
			var lean:=pulse(t,.051,.323,.431,.641)
			p.spine=Vector3(.061+(.55 if action=="skittles" else .23)*lean,.36*draw-.31*release,0.)
			p.head=Vector3(-.27*lean,-.2*draw,.04*sway)
			p.upperArm_R=Vector3(-.15+1.025*draw-1.31*release,0.,-.20)
			p.forearm_R=Vector3(-.49+.339*draw-.327*release,0.,0.)
			p.upperArm_L=Vector3(-.75*draw+.31*release,0.,.343)
			p.thigh_L=Vector3(-.296*lean,0.,0.)
			p.shin_L=Vector3(.358*lean,0.,0.)
		"ball_kick":
			var draw:=pulse(t,.038,.201,.272,.39)
			var kick:=pulse(t,.287,.46,.481,.674)
			p.spine=Vector3(.281*draw-.27*kick,.306*sway,-.094*look)
			p.thigh_R=Vector3(.513*draw-.994*kick,0.,-.064)
			p.shin_R=Vector3(.98*draw+.083*kick,0.,0.)
			p.foot_R=Vector3(.327*kick,0.,0.)
			p.upperArm_L=Vector3(-.76*draw,.1,.521*kick)
			p.upperArm_R=Vector3(-.44*kick,0.,-.47*draw)
		"watch_scan":
			p.spine=Vector3(.022,.231*sway,0.)
			p.head=Vector3(-.042+.051*look,.672*sway,0.)
			p.upperArm_L=Vector3(-.22,0.,.339)
			p.forearm_L=Vector3(-.721+.096*look,0.,0.)
			p.upperArm_R=Vector3(-.317,0.,-.071)
			p.forearm_R=Vector3(-1.1,0.,0.)
		"read_board":
			var trace:=pulse(t,.141,.32,.61,.811)
			p.head=Vector3(.079+.151*look,.36*sway,0.)
			p.upperArm_R=Vector3(.055-1.31*trace,0.,-.123+.264*trace)
			p.forearm_R=Vector3(-.33-.56*trace,0.,0.)
	return {"poses":p,"hip_y":hip}
