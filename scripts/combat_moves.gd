extends RefCounted
const Strikes=preload("res://scripts/battle_strikes.gd")
## Relvatüüpide võitlusliigutused: igal relvatüübil 3 rünnakut ja 2 kaitset (ainult välimus).
##
## Liigutused kirjeldatakse võtmeasenditena (luu -> Euleri nurgad kraadides, YXZ, luu enda
## vanema suhtes) ja küpsetatakse sõduri AnimationPlayerisse teeki "arms"
## (nt "arms/spear_attack_2"). Sama kirjeldus sobib nii jagatud sõdurimudelile (body, chest …)
## kui ka kiviaja sõdalasele (hips …), sest mõlema luude teljed on samad: käsi ripub -Y suunas,
## X-pööre viib jäseme ette (miinus) või taha (pluss), keha vaatab +Z suunas, vasak pool on +X.
## Reie nurgad on maailma suhtes (keha kalle lahutatakse), et jalad jääksid maha.
##
## Lühendid: B keha, C rind, H pea, UR/FR/HR parem õlavars/küünarvars/käsi, UL/FL/HL vasak,
## TL/SL TR/SR reis ja säär, dy keha langus meetrites, legs: jalgade eelasend.

const BONES:={"B":["body","hips"],"C":["chest"],"H":["head"],"UR":["upperArm_R"],"FR":["forearm_R"],"HR":["hand_R"],
	"UL":["upperArm_L"],"FL":["forearm_L"],"HL":["hand_L"],"TL":["thigh_L"],"SL":["shin_L"],"TR":["thigh_R"],"SR":["shin_R"]}
const UPPER:=["C","H","UR","FR","HR","UL","FL","HL"]
const ATTACK_LENGTH:=0.72
const GUARD_LENGTH:=0.62
## Pikkade relvade kandmine kõndides (käte asend; jalad ja keha mudeli enda kõnnist):
## piik ja hellebard püsti õlal, oda püsti, püss õlal.
const CARRY:={
	"pike":{"aim":[Vector3(-0.16,0.02,0.12),Vector3(0.0,1.0,-0.1)],"twohand":-0.32},
	"polearm":{"aim":[Vector3(-0.16,0.0,0.14),Vector3(0.0,1.0,-0.04)],"twohand":-0.3},
	"spear":{"aim":[Vector3(-0.14,-0.1,0.16),Vector3(0.0,1.0,0.12)]},
	"gun":{"aim":[Vector3(-0.2,0.24,0.02),Vector3(0.0,0.72,-0.7)]},
}
## Rivi hoiakud: "wall" (kilbimüür) ja "brace" (odasein ratsaväe vastu), relvatüübi kaupa.
const HOLDS:={
	"spear":{
		"wall":{"legs":"ready","dy":-0.12,"B":Vector3(8,0,0),"C":Vector3(6,14,0),"H":Vector3(10,0,0),"UL":Vector3(-84,8,6),"FL":Vector3(-62,0,0),"HL":Vector3(0,0,0),"UR":Vector3(-150,0,-14),"FR":Vector3(-40,0,0),"HR":Vector3(100,0,0)},
		"brace":{"legs":"kneel","B":Vector3(6,0,0),"UL":Vector3(-70,8,10),"FL":Vector3(-70,0,0),"UR":Vector3(4,0,-16),"FR":Vector3(-58,0,0),"HR":Vector3(36,0,0)},
	},
	"javelin":{
		"wall":{"legs":"ready","dy":-0.12,"B":Vector3(8,0,0),"C":Vector3(6,14,0),"H":Vector3(10,0,0),"UL":Vector3(-84,8,6),"FL":Vector3(-62,0,0),"HL":Vector3(0,0,0),"UR":Vector3(-30,0,-16),"FR":Vector3(-90,0,0),"HR":Vector3(-10,0,0)},
	},
	"pike":{
		"brace":{"legs":"kneel","B":Vector3(8,0,0),"C":Vector3(6,-12,0),"UR":Vector3(10,0,-14),"FR":Vector3(-50,0,0),"HR":Vector3(40,0,0)},
		"wall":{"legs":"ready","dy":-0.06,"C":Vector3(4,-16,0),"UR":Vector3(-14,0,-12),"FR":Vector3(-78,0,0),"HR":Vector3(8,0,0)},
	},
	"polearm":{
		"brace":{"legs":"deep","B":Vector3(10,0,0),"UR":Vector3(-6,0,-12),"FR":Vector3(-78,0,0),"HR":Vector3(10,0,0)},
		"wall":{"legs":"ready","dy":-0.06,"UR":Vector3(-20,0,-10),"FR":Vector3(-74,0,0),"HR":Vector3(-6,0,0)},
	},
	"sword":{"wall":{"legs":"ready","dy":-0.13,"B":Vector3(8,0,0),"C":Vector3(6,14,0),"H":Vector3(12,0,0),"UL":Vector3(-84,8,6),"FL":Vector3(-62,0,0),"HL":Vector3(0,0,0),"UR":Vector3(-26,0,-18),"FR":Vector3(-100,0,0),"HR":Vector3(-30,0,0)}},
	"axe":{"wall":{"legs":"ready","dy":-0.13,"B":Vector3(8,0,0),"C":Vector3(6,14,0),"H":Vector3(12,0,0),"UL":Vector3(-84,8,6),"FL":Vector3(-62,0,0),"HL":Vector3(0,0,0),"UR":Vector3(-40,0,-20),"FR":Vector3(-96,0,0),"HR":Vector3(-50,0,0)}},
	"mace":{"wall":{"legs":"ready","dy":-0.13,"B":Vector3(8,0,0),"C":Vector3(6,14,0),"H":Vector3(12,0,0),"UL":Vector3(-84,8,6),"FL":Vector3(-62,0,0),"HL":Vector3(0,0,0),"UR":Vector3(-36,0,-20),"FR":Vector3(-100,0,0),"HR":Vector3(-50,0,0)}},
}
## Kaugrelva uuesti laadimine pärast lasku (vibu: uus nool, amb: vinnastamine, püss: laadimisvarras).
const RELOAD_LENGTHS:={"bow":1.1,"crossbow":1.5,"gun":1.8}
const FPS:=30.0

const LEGS:={
	"stand":{"TL":Vector3(-4,0,3),"SL":Vector3(6,0,0),"TR":Vector3(4,0,-3),"SR":Vector3(6,0,0),"dy":0.0},
	"ready":{"TL":Vector3(-18,0,4),"SL":Vector3(24,0,0),"TR":Vector3(12,0,-4),"SR":Vector3(14,0,0),"dy":-0.03},
	"lunge":{"TL":Vector3(-40,0,4),"SL":Vector3(42,0,0),"TR":Vector3(26,0,-4),"SR":Vector3(10,0,0),"dy":-0.09},
	"deep":{"TL":Vector3(-52,0,5),"SL":Vector3(60,0,0),"TR":Vector3(30,0,-4),"SR":Vector3(22,0,0),"dy":-0.15},
	"back":{"TL":Vector3(-22,0,4),"SL":Vector3(34,0,0),"TR":Vector3(20,0,-4),"SR":Vector3(4,0,0),"dy":-0.05},
	"crouch":{"TL":Vector3(-50,0,6),"SL":Vector3(80,0,0),"TR":Vector3(-20,0,-6),"SR":Vector3(70,0,0),"dy":-0.2},
	"kneel":{"TL":Vector3(-80,0,4),"SL":Vector3(85,0,0),"TR":Vector3(20,0,-4),"SR":Vector3(105,0,0),"dy":-0.36},
	"side":{"TL":Vector3(-6,0,16),"SL":Vector3(18,0,0),"TR":Vector3(8,0,-8),"SR":Vector3(16,0,0),"dy":-0.06},
}

## Kilp või vaba vasak käsi ees (ühekäerelvad).
const SHIELD_UP:={"UL":Vector3(-48,0,14),"FL":Vector3(-72,0,0),"HL":Vector3(0,0,0)}
const SHIELD_BLOCK:={"UL":Vector3(-84,8,6),"FL":Vector3(-62,0,0),"HL":Vector3(0,0,0)}

## Perekond -> ootepoos (stance) ning rünnakud ja kaitsed (võtmeasendid [aeg, poos]).
const FAMILIES:={
	"spear":{
		"stance":{"legs":"ready","C":Vector3(0,-10,0),"UR":Vector3(-35,0,-12),"FR":Vector3(-62,0,0),"HR":Vector3(-3,0,0),"UL":Vector3(-48,0,14),"FL":Vector3(-72,0,0)},
		"attack":[
			# alt torge (käsi tõmbub taha, siis väljasirutus koos väljaastega)
			[[0.18,{"C":Vector3(0,-32,0),"UR":Vector3(-8,0,-16),"FR":Vector3(-78,0,0),"HR":Vector3(-4,0,0),"dy":-0.04}],
			 [0.33,{"legs":"lunge","B":Vector3(8,0,0),"C":Vector3(4,26,0),"UR":Vector3(-74,0,-4),"FR":Vector3(-12,0,0),"HR":Vector3(-6,0,0)}],
			 [0.45,{}]],
			# ülalt pistmine üle kilbi
			[[0.2,{"C":Vector3(-4,-18,0),"UR":Vector3(-152,0,-14),"FR":Vector3(-40,0,0),"HR":Vector3(100,0,0)}],
			 [0.36,{"legs":"lunge","B":Vector3(10,0,0),"C":Vector3(6,22,0),"UR":Vector3(-118,0,-4),"FR":Vector3(-6,0,0),"HR":Vector3(36,0,0)}],
			 [0.48,{}]],
			# madal torge jalgadesse
			[[0.18,{"legs":"crouch","C":Vector3(8,-16,0),"UR":Vector3(-26,0,-20),"FR":Vector3(-44,0,0),"HR":Vector3(-8,0,0)}],
			 [0.34,{"legs":"deep","B":Vector3(14,0,0),"C":Vector3(8,20,0),"UR":Vector3(-58,0,-6),"FR":Vector3(-4,0,0),"HR":Vector3(22,0,0)}],
			 [0.46,{}]],
		],
		"guard":[
			# kilbi taha (kükitab, pea alla, oda tagasi)
			[[0.14,{"UL":Vector3(-84,8,6),"FL":Vector3(-62,0,0),"HL":Vector3(0,0,0),"legs":"back","C":Vector3(4,16,0),"H":Vector3(14,0,0),"UR":Vector3(-18,0,-16),"FR":Vector3(-86,0,0),"HR":Vector3(-6,0,0)}],
			 [0.42,{}]],
			# varrega tõrje kõrvale ja samm tagasi
			[[0.14,{"legs":"back","C":Vector3(0,-22,0),"UR":Vector3(-72,-34,0),"FR":Vector3(-42,0,0),"HR":Vector3(-28,0,0)}],
			 [0.3,{"C":Vector3(0,14,0),"UR":Vector3(-70,22,0),"FR":Vector3(-40,0,0),"HR":Vector3(-24,0,0)}],
			 [0.42,{}]],
		],
	},
	"javelin":{
		"stance":{"legs":"ready","C":Vector3(0,-10,0),"UR":Vector3(-30,0,-14),"FR":Vector3(-66,0,0),"HR":Vector3(-6,0,0),"UL":Vector3(-40,0,16),"FL":Vector3(-60,0,0)},
		"attack":[
			# üleõla vise: hoovõtt taha, vasak käsi sihib, vise ja järelliikumine
			[[0.26,{"legs":"back","B":Vector3(-8,0,0),"C":Vector3(-6,-48,0),"UR":Vector3(-62,-62,-38),"FR":Vector3(-96,0,0),"HR":Vector3(78,0,0),"UL":Vector3(-90,42,8),"FL":Vector3(-12,0,0)}],
			 [0.40,{"legs":"lunge","B":Vector3(14,0,0),"C":Vector3(8,40,0),"UR":Vector3(-158,18,-10),"FR":Vector3(-8,0,0),"HR":Vector3(70,0,0),"UL":Vector3(-24,0,22),"FL":Vector3(-40,0,0)}],
			 [0.52,{"UR":Vector3(-88,20,-4),"FR":Vector3(-6,0,0),"HR":Vector3(10,0,0)}]],
			# lähivõitluse torge
			[[0.18,{"C":Vector3(0,-30,0),"UR":Vector3(-6,0,-16),"FR":Vector3(-80,0,0),"HR":Vector3(-4,0,0)}],
			 [0.32,{"legs":"lunge","B":Vector3(8,0,0),"C":Vector3(4,26,0),"UR":Vector3(-72,0,-4),"FR":Vector3(-10,0,0),"HR":Vector3(-6,0,0)}],
			 [0.44,{}]],
			# kiire külgvise (madal kaar)
			[[0.2,{"legs":"side","C":Vector3(0,-40,0),"UR":Vector3(-74,-56,-12),"FR":Vector3(-30,0,0),"HR":Vector3(-10,0,0),"UL":Vector3(-70,30,10),"FL":Vector3(-20,0,0)}],
			 [0.34,{"legs":"lunge","C":Vector3(4,36,0),"UR":Vector3(-92,42,0),"FR":Vector3(-6,0,0),"HR":Vector3(-12,0,0)}],
			 [0.46,{}]],
		],
		"guard":[
			[[0.14,{"UL":Vector3(-84,8,6),"FL":Vector3(-62,0,0),"HL":Vector3(0,0,0),"legs":"back","C":Vector3(4,14,0),"H":Vector3(12,0,0),"UR":Vector3(-16,0,-18),"FR":Vector3(-88,0,0),"HR":Vector3(-6,0,0)}],[0.42,{}]],
			[[0.12,{"legs":"side","B":Vector3(0,0,-10),"C":Vector3(0,-26,6),"UR":Vector3(-60,-26,-10),"FR":Vector3(-50,0,0),"HR":Vector3(-30,0,0)}],[0.3,{"C":Vector3(0,10,0),"UR":Vector3(-62,20,0)}],[0.42,{}]],
		],
	},
	"pike":{
		"stance":{"legs":"ready","twohand":0.7,"C":Vector3(0,-16,0),"UR":Vector3(-8,0,-12),"FR":Vector3(-80,0,0),"HR":Vector3(4,0,0),"UL":Vector3(-62,0,-16),"FL":Vector3(-40,0,0),"HL":Vector3(0,0,0)},
		"attack":[
			# tõuge rivist: tõmme taha ja kahe käega ette
			[[0.2,{"C":Vector3(-4,-28,0),"UR":Vector3(12,0,-14),"FR":Vector3(-92,0,0),"HR":Vector3(0,0,0),"UL":Vector3(-36,0,-20),"FL":Vector3(-62,0,0),"dy":-0.04}],
			 [0.36,{"legs":"lunge","B":Vector3(10,0,0),"C":Vector3(4,8,0),"UR":Vector3(-30,0,-6),"FR":Vector3(-58,0,0),"UL":Vector3(-82,0,-10),"FL":Vector3(-14,0,0)}],
			 [0.48,{}]],
			# õla kõrguselt üleval torge
			[[0.22,{"C":Vector3(-4,-20,0),"UR":Vector3(-146,0,-16),"FR":Vector3(-52,0,0),"HR":Vector3(106,0,0),"UL":Vector3(-112,0,-16),"FL":Vector3(-40,0,0),"HL":Vector3(70,0,0)}],
			 [0.38,{"legs":"lunge","B":Vector3(8,0,0),"C":Vector3(4,6,0),"UR":Vector3(-122,0,-6),"FR":Vector3(-22,0,0),"HR":Vector3(56,0,0),"UL":Vector3(-112,0,-10),"FL":Vector3(-10,0,0),"HL":Vector3(32,0,0)}],
			 [0.5,{}]],
			# madal torge (jalgu või hobust)
			[[0.2,{"legs":"crouch","C":Vector3(6,-20,0),"UR":Vector3(2,0,-16),"FR":Vector3(-70,0,0),"HR":Vector3(30,0,0),"UL":Vector3(-40,0,-16),"FL":Vector3(-30,0,0)}],
			 [0.36,{"legs":"deep","B":Vector3(14,0,0),"C":Vector3(8,6,0),"UR":Vector3(-22,0,-6),"FR":Vector3(-46,0,0),"HR":Vector3(26,0,0),"UL":Vector3(-62,0,-10),"FL":Vector3(-6,0,0)}],
			 [0.48,{}]],
		],
		"guard":[
			# põlvele, piik maas ja kaldu ette (ratsaväe vastu)
			[[0.24,{"legs":"kneel","B":Vector3(8,0,0),"C":Vector3(6,-12,0),"UR":Vector3(10,0,-14),"FR":Vector3(-50,0,0),"HR":Vector3(40,0,0),"UL":Vector3(-46,0,-16),"FL":Vector3(-30,0,0)}],
			 [0.44,{}]],
			# varre tõste ja kõrvale tõrje
			[[0.14,{"legs":"back","C":Vector3(0,-20,0),"UR":Vector3(-60,0,-14),"FR":Vector3(-90,0,0),"HR":Vector3(-22,0,0),"UL":Vector3(-102,0,-10),"FL":Vector3(-50,0,0)}],
			 [0.3,{"C":Vector3(0,12,0),"UR":Vector3(-66,24,0),"UL":Vector3(-104,24,0)}],
			 [0.42,{}]],
		],
	},
	"polearm":{
		"stance":{"legs":"ready","twohand":0.5,"C":Vector3(0,-12,0),"UR":Vector3(-22,0,-10),"FR":Vector3(-70,0,0),"HR":Vector3(-20,0,0),"UL":Vector3(-52,0,-20),"FL":Vector3(-50,0,0)},
		"attack":[
			# kahe käega ülalt raiumine
			[[0.24,{"C":Vector3(-10,-10,0),"B":Vector3(-6,0,0),"UR":Vector3(-170,0,-10),"FR":Vector3(-30,0,0),"HR":Vector3(-30,0,0),"UL":Vector3(-150,0,-20),"FL":Vector3(-40,0,0)}],
			 [0.40,{"legs":"lunge","B":Vector3(12,0,0),"C":Vector3(14,10,0),"UR":Vector3(-82,0,-5),"FR":Vector3(-14,0,0),"HR":Vector3(22,0,0),"UL":Vector3(-70,0,-14),"FL":Vector3(-10,0,0)}],
			 [0.52,{}]],
			# tipuga torge
			[[0.2,{"C":Vector3(0,-26,0),"UR":Vector3(0,0,-14),"FR":Vector3(-96,0,0),"HR":Vector3(0,0,0),"UL":Vector3(-30,0,-20),"FL":Vector3(-70,0,0)}],
			 [0.34,{"legs":"lunge","B":Vector3(8,0,0),"C":Vector3(4,20,0),"UR":Vector3(-52,0,-6),"FR":Vector3(-40,0,0),"HR":Vector3(0,0,0),"UL":Vector3(-92,0,-10),"FL":Vector3(-6,0,0)}],
			 [0.46,{}]],
			# konksuga haaramine ja tõmme
			[[0.2,{"legs":"lunge","UR":Vector3(-112,0,-5),"FR":Vector3(-10,0,0),"HR":Vector3(10,0,0),"UL":Vector3(-100,0,-14),"FL":Vector3(-10,0,0)}],
			 [0.42,{"legs":"back","B":Vector3(-8,0,0),"C":Vector3(0,-20,0),"UR":Vector3(-20,0,-20),"FR":Vector3(-110,0,0),"HR":Vector3(-10,0,0),"UL":Vector3(-40,0,-24),"FL":Vector3(-100,0,0)}],
			 [0.52,{}]],
		],
		"guard":[
			# vars risti pea kohal
			[[0.14,{"legs":"ready","dy":-0.05,"aim":[Vector3(-0.3,0.58,0.22),Vector3(1,0.12,0)]}],[0.42,{}],[0.5,{"aim":null}]],
			# madal pühkiv tõrje
			[[0.14,{"legs":"back","C":Vector3(0,-30,0),"UR":Vector3(-40,-30,-14),"FR":Vector3(-40,0,0),"HR":Vector3(20,0,0),"UL":Vector3(-50,-20,-20),"FL":Vector3(-30,0,0)}],
			 [0.3,{"C":Vector3(0,24,0),"UR":Vector3(-40,34,0),"UL":Vector3(-50,30,-6)}],[0.42,{}]],
		],
	},
	"sword":{
		"stance":{"legs":"ready","C":Vector3(0,-12,0),"UR":Vector3(-24,0,-14),"FR":Vector3(-64,0,0),"HR":Vector3(-22,0,0),"UL":Vector3(-48,0,14),"FL":Vector3(-72,0,0)},
		"attack":[
			# ülalt raiumine
			[[0.2,{"B":Vector3(-4,0,0),"C":Vector3(-6,-12,0),"UR":Vector3(-165,0,-10),"FR":Vector3(-36,0,0),"HR":Vector3(-40,0,0)}],
			 [0.33,{"legs":"lunge","B":Vector3(8,0,0),"C":Vector3(10,16,0),"UR":Vector3(-76,0,-5),"FR":Vector3(-14,0,0),"HR":Vector3(10,0,0)}],
			 [0.45,{"UR":Vector3(-44,0,0),"FR":Vector3(-10,0,0),"HR":Vector3(20,0,0)}]],
			# külglöök paremalt vasakule (tera horisontaalne)
			[[0.2,{"C":Vector3(0,-46,0),"UR":Vector3(-82,-62,-10),"FR":Vector3(-22,0,0),"HR":Vector3(-10,80,0)}],
			 [0.36,{"legs":"lunge","C":Vector3(4,36,0),"UR":Vector3(-82,46,0),"FR":Vector3(-10,0,0),"HR":Vector3(-10,80,0)}],
			 [0.48,{"UR":Vector3(-70,70,10)}]],
			# torge
			[[0.18,{"C":Vector3(0,-26,0),"UR":Vector3(-18,0,-20),"FR":Vector3(-102,0,0),"HR":Vector3(-4,0,0)}],
			 [0.32,{"legs":"deep","B":Vector3(12,0,0),"C":Vector3(4,30,0),"UR":Vector3(-86,0,-5),"FR":Vector3(-4,0,0),"HR":Vector3(-4,0,0)}],
			 [0.46,{}]],
		],
		"guard":[
			# kõrge tõrje: tera risti pea kohal, kilp üles
			[[0.14,{"legs":"ready","dy":-0.05,"aim":[Vector3(-0.16,0.62,0.26),Vector3(1,0.25,0.15)],"UL":Vector3(-108,0,10),"FL":Vector3(-50,0,0)}],[0.42,{}],[0.5,{"aim":null}]],
			# tõrje kõrvale ja samm tagasi
			[[0.14,{"legs":"back","C":Vector3(0,-26,0),"UR":Vector3(-62,-30,-10),"FR":Vector3(-50,0,0),"HR":Vector3(-40,0,0)}],
			 [0.3,{"C":Vector3(0,10,0),"UR":Vector3(-62,16,0),"FR":Vector3(-46,0,0),"HR":Vector3(-30,0,0)}],[0.42,{}]],
		],
	},
	"axe":{
		"stance":{"legs":"ready","C":Vector3(0,-14,0),"UR":Vector3(-20,0,-16),"FR":Vector3(-72,0,0),"HR":Vector3(-58,0,0),"UL":Vector3(-46,0,16),"FL":Vector3(-70,0,0)},
		"attack":[
			# raske raiumine ülalt
			[[0.24,{"B":Vector3(-6,0,0),"C":Vector3(-8,-16,0),"UR":Vector3(-172,0,-8),"FR":Vector3(-42,0,0),"HR":Vector3(-32,0,0)}],
			 [0.38,{"legs":"deep","B":Vector3(14,0,0),"C":Vector3(16,20,0),"UR":Vector3(-62,0,-5),"FR":Vector3(-10,0,0),"HR":Vector3(10,0,0)}],
			 [0.52,{}]],
			# diagonaallöök paremalt õlalt
			[[0.22,{"C":Vector3(0,-50,0),"UR":Vector3(-140,-50,-10),"FR":Vector3(-40,0,0),"HR":Vector3(-20,0,0)}],
			 [0.38,{"legs":"lunge","C":Vector3(6,36,0),"UR":Vector3(-60,42,14),"FR":Vector3(-10,0,0),"HR":Vector3(0,0,0)}],
			 [0.5,{}]],
			# tagasilöök vasakult paremale
			[[0.2,{"C":Vector3(0,40,0),"UR":Vector3(-80,56,0),"FR":Vector3(-92,0,0),"HR":Vector3(-20,-90,0)}],
			 [0.36,{"legs":"side","C":Vector3(0,-34,0),"UR":Vector3(-80,-56,-10),"FR":Vector3(-12,0,0),"HR":Vector3(-10,-90,0)}],
			 [0.48,{}]],
		],
		"guard":[
			[[0.14,{"UL":Vector3(-84,8,6),"FL":Vector3(-62,0,0),"HL":Vector3(0,0,0),"legs":"back","C":Vector3(4,16,0),"H":Vector3(14,0,0),"UR":Vector3(-58,0,-20),"FR":Vector3(-92,0,0),"HR":Vector3(-40,0,0)}],[0.42,{}]],
			# kirve habemega kõrvale ja külgsamm
			[[0.14,{"legs":"side","B":Vector3(0,0,-6),"C":Vector3(0,-22,0),"UR":Vector3(-92,-20,-10),"FR":Vector3(-60,0,0),"HR":Vector3(-30,0,0)}],
			 [0.3,{"UR":Vector3(-92,26,0)}],[0.42,{}]],
		],
	},
	"mace":{
		"stance":{"legs":"ready","C":Vector3(0,-14,0),"UR":Vector3(-14,0,-18),"FR":Vector3(-80,0,0),"HR":Vector3(-50,0,0),"UL":Vector3(-46,0,16),"FL":Vector3(-70,0,0)},
		"attack":[
			# purustav löök ülalt
			[[0.26,{"B":Vector3(-6,0,0),"C":Vector3(-10,-10,0),"UR":Vector3(-176,0,-5),"FR":Vector3(-52,0,0),"HR":Vector3(-36,0,0)}],
			 [0.4,{"legs":"deep","B":Vector3(16,0,0),"C":Vector3(18,14,0),"UR":Vector3(-52,0,0),"FR":Vector3(-6,0,0),"HR":Vector3(16,0,0)}],
			 [0.54,{}]],
			# lai külghoop pea kõrgusel
			[[0.24,{"C":Vector3(0,-60,0),"UR":Vector3(-96,-70,-10),"FR":Vector3(-30,0,0),"HR":Vector3(-30,0,0)}],
			 [0.4,{"legs":"lunge","C":Vector3(4,46,0),"UR":Vector3(-90,52,0),"FR":Vector3(-6,0,0),"HR":Vector3(-10,0,0)}],
			 [0.54,{}]],
			# lühike tõuge alt üles (pea või kilbi pihta)
			[[0.16,{"dy":-0.06,"C":Vector3(4,-18,0),"UR":Vector3(-8,0,-20),"FR":Vector3(-122,0,0),"HR":Vector3(-62,0,0)}],
			 [0.3,{"legs":"lunge","C":Vector3(-4,24,0),"UR":Vector3(-104,0,-5),"FR":Vector3(-58,0,0),"HR":Vector3(-80,0,0)}],
			 [0.44,{}]],
		],
		"guard":[
			# küünarvarre/kilbiga katmine
			[[0.14,{"legs":"back","C":Vector3(4,16,0),"H":Vector3(16,0,0),"UL":Vector3(-96,30,10),"FL":Vector3(-94,0,0),"UR":Vector3(-20,0,-20),"FR":Vector3(-100,0,0),"HR":Vector3(-40,0,0)}],[0.42,{}]],
			# kükitab löögi alt läbi
			[[0.14,{"legs":"crouch","B":Vector3(18,0,0),"C":Vector3(10,-22,0),"UR":Vector3(-10,0,-26),"FR":Vector3(-60,0,0),"HR":Vector3(-50,0,0)}],[0.36,{}]],
		],
	},
	"sling":{
		"stance":{"legs":"stand","C":Vector3(0,-8,0),"UR":Vector3(0,0,-12),"FR":Vector3(-20,0,0),"HR":Vector3(0,0,0),"UL":Vector3(-30,0,10),"FL":Vector3(-60,0,0)},
		"attack":[
			# pea kohal keerutamine ja vise
			[[0.08,{"UR":Vector3(-172,0,-14),"FR":Vector3(-10,0,0),"HR":Vector3(-62,0,0)}],
			 [0.15,{"HR":Vector3(-62,120,0)}],[0.22,{"HR":Vector3(-62,240,0)}],[0.29,{"HR":Vector3(-62,360,0),"C":Vector3(-4,-24,0)}],
			 [0.42,{"legs":"lunge","C":Vector3(6,32,0),"UR":Vector3(-108,0,-5),"FR":Vector3(0,0,0),"HR":Vector3(-12,360,0)}],
			 [0.54,{}]],
			# külje kõrval keerutamine ja vise
			[[0.1,{"legs":"side","C":Vector3(0,-34,0),"UR":Vector3(-86,-64,0),"FR":Vector3(0,0,0),"HR":Vector3(0,0,0)}],
			 [0.17,{"HR":Vector3(-120,0,0)}],[0.24,{"HR":Vector3(-240,0,0)}],[0.31,{"HR":Vector3(-360,0,0)}],
			 [0.44,{"legs":"lunge","C":Vector3(4,36,0),"UR":Vector3(-92,30,0),"HR":Vector3(-370,0,0)}],
			 [0.56,{}]],
			# alt vise
			[[0.16,{"legs":"back","C":Vector3(-4,-16,0),"UR":Vector3(42,0,-10),"FR":Vector3(-10,0,0),"HR":Vector3(10,0,0)}],
			 [0.32,{"legs":"lunge","C":Vector3(6,20,0),"UR":Vector3(-112,0,-5),"FR":Vector3(-6,0,0),"HR":Vector3(-20,0,0)}],
			 [0.46,{}]],
		],
		"guard":[
			# kükitab ja katab pea
			[[0.14,{"legs":"crouch","B":Vector3(20,0,0),"C":Vector3(15,0,0),"H":Vector3(25,0,0),"UL":Vector3(-130,30,10),"FL":Vector3(-80,0,0),"UR":Vector3(-130,-30,-10),"FR":Vector3(-80,0,0)}],[0.42,{}]],
			# põige kõrvale
			[[0.14,{"legs":"side","B":Vector3(0,0,-12),"C":Vector3(0,-14,8),"UR":Vector3(-20,0,-30),"FR":Vector3(-40,0,0)}],[0.36,{}]],
		],
	},
	"bow":{
		"stance":{"legs":"stand","C":Vector3(0,-10,0),"UL":Vector3(-14,0,10),"FL":Vector3(-28,0,0),"HL":Vector3(-10,0,0),"UR":Vector3(0,0,-10),"FR":Vector3(-30,0,0),"HR":Vector3(0,0,0)},
		"attack":[
			# sihitud lask: külg ette, vinna kõrvani, vabastus
			[[0.18,{"legs":"ready","C":Vector3(0,-42,0),"H":Vector3(0,36,0),"UL":Vector3(-88,40,0),"FL":Vector3(-4,0,0),"HL":Vector3(0,0,0),"aim":[Vector3(0.12,0.3,0.42),Vector3(0.9,0.0,0.44)]}],
			 [0.36,{"aim":[Vector3(-0.04,0.34,0.12),Vector3(0.88,-0.03,0.47)]}],
			 [0.5,{}],
			 [0.56,{"aim":null,"reach":Vector3(-0.2,0.33,-0.02)}]],
			# kiire lask puusalt
			[[0.12,{"C":Vector3(0,-30,0),"H":Vector3(0,24,0),"UL":Vector3(-72,30,0),"FL":Vector3(-6,0,0),"aim":[Vector3(0.1,0.2,0.4),Vector3(0.85,0.0,0.52)]}],
			 [0.26,{"aim":[Vector3(-0.04,0.24,0.14),Vector3(0.85,-0.03,0.52)]}],
			 [0.32,{"aim":null,"reach":Vector3(-0.18,0.24,0.0)}],[0.46,{"reach":null}]],
			# kõrge kaarega lask (üle oma rivi)
			[[0.2,{"legs":"ready","B":Vector3(-6,0,0),"C":Vector3(-14,-40,0),"H":Vector3(-18,34,0),"UL":Vector3(-128,40,0),"FL":Vector3(-2,0,0),"aim":[Vector3(0.1,0.42,0.36),Vector3(0.88,0.1,0.46)]}],
			 [0.44,{"aim":[Vector3(-0.04,0.36,0.1),Vector3(0.88,0.08,0.46)]}],
			 [0.52,{"aim":null,"reach":Vector3(-0.2,0.35,-0.03)}]],
		],
		# uus nool nooletupest (üle parema õla) ja vinna
		"reload":[
			[[0.3,{"reach":Vector3(-0.16,0.46,-0.16),"H":Vector3(0,-20,0)}],
			 [0.55,{"reach":Vector3(-0.12,0.3,0.05)}],
			 [0.8,{"reach":Vector3(0.08,0.12,0.32),"H":Vector3(10,10,0),"UL":Vector3(-40,20,10),"FL":Vector3(-20,0,0)}],
			 [1.0,{"reach":null}]],
		],
		"guard":[
			# samm tagasi, vibu põiki ette
			[[0.14,{"legs":"back","UL":Vector3(-100,16,0),"FL":Vector3(-60,0,0),"HL":Vector3(40,0,0),"UR":Vector3(-30,0,-20),"FR":Vector3(-90,0,0)}],[0.42,{}]],
			# kükitab madalaks
			[[0.14,{"legs":"crouch","B":Vector3(16,0,0),"C":Vector3(10,0,0),"H":Vector3(14,0,0),"UL":Vector3(-40,0,10),"FL":Vector3(-60,0,0),"UR":Vector3(-20,0,-20),"FR":Vector3(-70,0,0)}],[0.42,{}]],
		],
	},
	"crossbow":{
		"stance":{"legs":"stand","twohand":0.24,"C":Vector3(0,-12,0),"UR":Vector3(-20,0,-16),"FR":Vector3(-60,0,0),"HR":Vector3(-8,0,0),"UL":Vector3(-40,0,-26),"FL":Vector3(-60,0,0)},
		"attack":[
			# püstiasendist lask
			[[0.2,{"legs":"ready","C":Vector3(0,-6,0),"H":Vector3(8,12,0),"aim":[Vector3(-0.1,0.26,0.26),Vector3(0,0.02,1)]}],
			 [0.42,{}],[0.48,{"C":Vector3(-6,-6,0)}],[0.58,{"C":Vector3(0,-6,0)}]],
			# põlvelt lask
			[[0.24,{"legs":"kneel","C":Vector3(0,-6,0),"H":Vector3(8,12,0),"aim":[Vector3(-0.1,0.26,0.26),Vector3(0,0.02,1)]}],
			 [0.44,{}],[0.5,{"C":Vector3(-6,-6,0)}],[0.6,{"C":Vector3(0,-6,0)}]],
			# lähedal: löök kaarvibu tagumikuga
			[[0.18,{"C":Vector3(0,-30,0),"UR":Vector3(-20,0,-20),"FR":Vector3(-100,0,0),"HR":Vector3(40,0,0)}],
			 [0.32,{"legs":"lunge","C":Vector3(4,30,0),"UR":Vector3(-90,0,-5),"FR":Vector3(-30,0,0),"HR":Vector3(0,0,0)}],[0.46,{}]],
		],
		# vinnastamine: ammu nina maas jalaga jalusel, kummardus ja nööri tõmme üles
		"reload":[
			[[0.3,{"legs":"ready","B":Vector3(34,0,0),"C":Vector3(12,0,0),"H":Vector3(-20,0,0),"aim":[Vector3(-0.06,-0.28,0.32),Vector3(0,-1,0.12)],"twohand":0.12}],
			 [0.9,{"B":Vector3(18,0,0),"C":Vector3(4,0,0),"aim":[Vector3(-0.06,-0.1,0.28),Vector3(0,-1,0.1)],"twohand":0.18}],
			 [1.3,{"B":Vector3(0,0,0),"C":Vector3(0,-12,0),"aim":null,"twohand":0.24}]],
		],
		"guard":[
			[[0.14,{"legs":"back","aim":[Vector3(-0.2,0.48,0.26),Vector3(1,0.1,0)]}],[0.42,{}],[0.5,{"aim":null}]],
			[[0.14,{"legs":"crouch","B":Vector3(16,0,0),"C":Vector3(10,0,0),"H":Vector3(14,0,0),"UR":Vector3(-10,0,-20),"FR":Vector3(-70,0,0)}],[0.42,{}]],
		],
	},
	"gun":{
		"stance":{"legs":"stand","twohand":0.42,"C":Vector3(0,-12,0),"UR":Vector3(-10,0,-16),"FR":Vector3(-70,0,0),"HR":Vector3(-4,0,0),"UL":Vector3(-58,0,-30),"FL":Vector3(-40,0,0)},
		"attack":[
			# püsti lask (sihtimine, tagasilöök)
			[[0.2,{"legs":"ready","C":Vector3(0,-8,0),"H":Vector3(10,14,0),"aim":[Vector3(-0.1,0.27,0.3),Vector3(0,0.02,1)]}],
			 [0.4,{}],[0.45,{"C":Vector3(-8,-8,0)}],[0.6,{"C":Vector3(0,-8,0)}]],
			# põlvelt lask
			[[0.24,{"legs":"kneel","C":Vector3(0,-8,0),"H":Vector3(10,14,0),"aim":[Vector3(-0.1,0.27,0.3),Vector3(0,0.02,1)]}],
			 [0.44,{}],[0.49,{"C":Vector3(-8,-8,0)}],[0.62,{"C":Vector3(0,-8,0)}]],
			# tääktorge
			[[0.2,{"C":Vector3(0,-26,0),"UR":Vector3(2,0,-20),"FR":Vector3(-90,0,0),"HR":Vector3(0,0,0),"UL":Vector3(-40,0,-26),"FL":Vector3(-62,0,0)}],
			 [0.34,{"legs":"lunge","B":Vector3(10,0,0),"C":Vector3(4,24,0),"UR":Vector3(-60,0,-5),"FR":Vector3(-30,0,0),"UL":Vector3(-90,0,-14),"FL":Vector3(0,0,0)}],
			 [0.48,{}]],
		],
		# laadimine: püss püsti ees, vasak käsi lükkab laadimisvarrast suudmesse (üles-alla)
		"reload":[
			[[0.3,{"aim":[Vector3(-0.02,-0.12,0.3),Vector3(0.05,1,0.2)],"twohand":0.55,"H":Vector3(12,0,0)}],
			 [0.6,{"twohand":0.95}],[0.85,{"twohand":0.7}],[1.1,{"twohand":0.95}],[1.35,{"twohand":0.55}],
			 [1.6,{"aim":null,"twohand":0.42,"H":Vector3(0,0,0)}]],
		],
		"guard":[
			# püss põiki ette (kolvi ja raua vahel tõrje)
			[[0.14,{"legs":"back","aim":[Vector3(-0.24,0.5,0.26),Vector3(1,0.1,0)]}],[0.42,{}],[0.5,{"aim":null}]],
			# tääk lüüakse kõrvale
			[[0.14,{"legs":"back","C":Vector3(0,-24,0),"UR":Vector3(-50,-30,-16),"FR":Vector3(-60,0,0)}],[0.3,{"C":Vector3(0,16,0),"UR":Vector3(-52,30,0)}],[0.42,{}]],
		],
	},
	"lance":{
		"stance":{"C":Vector3(0,-6,0),"UR":Vector3(8,0,-10),"FR":Vector3(-96,0,0),"HR":Vector3(-4,0,0),"UL":Vector3(-44,0,10),"FL":Vector3(-70,0,0)},
		"attack":[
			# kaenla all oda tabab (rünnakul)
			[[0.16,{"C":Vector3(10,-4,0),"UR":Vector3(16,0,-5),"FR":Vector3(-100,0,0),"HR":Vector3(-6,0,0)}],
			 [0.3,{"C":Vector3(16,14,0),"H":Vector3(10,0,0),"UR":Vector3(-10,0,-5),"FR":Vector3(-84,0,0),"HR":Vector3(0,0,0)}],[0.46,{}]],
			# ülalt pistmine
			[[0.2,{"C":Vector3(-4,-16,0),"UR":Vector3(-150,0,-14),"FR":Vector3(-40,0,0),"HR":Vector3(100,0,0)}],
			 [0.35,{"C":Vector3(10,20,0),"UR":Vector3(-110,0,-5),"FR":Vector3(-10,0,0),"HR":Vector3(40,0,0)}],[0.48,{}]],
			# madal pühkiv torge jalaväe pihta
			[[0.2,{"C":Vector3(4,-30,0),"UR":Vector3(-30,-40,-10),"FR":Vector3(-40,0,0),"HR":Vector3(30,0,0)}],
			 [0.38,{"C":Vector3(8,30,0),"UR":Vector3(-40,40,0),"FR":Vector3(-20,0,0),"HR":Vector3(30,0,0)}],[0.5,{}]],
		],
		"guard":[
			[[0.14,{"H":Vector3(10,0,0),"UL":Vector3(-90,20,10),"FL":Vector3(-80,0,0),"UR":Vector3(-20,0,-10),"FR":Vector3(-110,0,0),"HR":Vector3(-60,0,0)}],[0.42,{}]],
			[[0.14,{"C":Vector3(-10,-26,-12),"H":Vector3(0,-20,0),"UR":Vector3(0,0,-20),"FR":Vector3(-100,0,0)}],[0.42,{}]],
		],
	},
}

static var libraries: Dictionary={}

static func clip(family: String,action: String,number: int) -> String:
	return "arms/%s_%s_%d" % [family,action,number]

## Valvel olek lähivõitluses löökide vahel (kordub): relvatüübi ootepoos, kerge hingamine ja raskuse nihe.
## Vibu: nool on vinnas tõmbe algusest vabastuseni (sekundites rünnaku alguse suhtes).
const NOCK_WINDOWS:={1:[0.1,0.53],2:[0.06,0.29],3:[0.12,0.5]}
## Heiteoda: vise lahkub käest (rünnaku number -> aeg); oda ilmub tagasi klipi lõpus (uus kimbust).
const THROW_RELEASE:={1:0.4,3:0.34,4:0.36}

static func carry_clip(family: String) -> String:
	return "arms/%s_carry" % family

## Kandekõnd: mudeli enda "walk" klipp, kus käed hoiavad relva kandeasendis.
static func add_carry(library: AnimationLibrary,walk: Animation,skeleton: Skeleton3D,path: String,families: Array) -> void:
	var rig:=rig_of(skeleton)
	for family in families:
		if not CARRY.has(family) or library.has_animation(family+"_carry"):continue
		var pose:=solve(resolve(stance(family),CARRY[family].merged({"twohand":null} if not CARRY[family].has("twohand") else {})),rig)
		var anim:=walk.duplicate(true) as Animation
		anim.loop_mode=Animation.LOOP_LINEAR
		var arms:=["UR","FR","HR"]
		if pose.has("twohand"):arms.append_array(["UL","FL","HL"])
		for short in arms:
			var bone_name: String=BONES[short][0]
			var bone:=skeleton.find_bone(bone_name)
			if bone<0:continue
			var track:=anim.find_track(NodePath(path+":"+bone_name),Animation.TYPE_ROTATION_3D)
			if track>=0:anim.remove_track(track)
			track=anim.add_track(Animation.TYPE_ROTATION_3D);anim.track_set_path(track,NodePath(path+":"+bone_name))
			var q:=Basis.from_euler((pose.get(short,Vector3.ZERO) as Vector3)*(PI/180.0)).get_rotation_quaternion()
			anim.rotation_track_insert_key(track,0.0,q);anim.rotation_track_insert_key(track,anim.length,q)
		library.add_animation(family+"_carry",anim)

static func ready_clip(family: String) -> String:
	return "arms/%s_ready" % family
const READY_LENGTH:=1.3

static func length(action: String,family:="") -> float:
	if action=="reload":return float(RELOAD_LENGTHS.get(family,1.2))
	return ATTACK_LENGTH if action=="attack" else GUARD_LENGTH

## Rünnaku valik: kaugrelvad lasevad kaugele (1-2), lähedal kasutavad lähivõitluse liigutust (3).
## Heiteoda: kaugel vise (1 või 3), lähedal torge (2). Lähivõitlusrelvad vahelduvad (1-3).
static func attack_number(family: String,distance: float,roll: int) -> int:
	var close:=distance>=0.0 and distance<3.4
	match family:
		"bow":return 1+posmod(roll,3) if not close else 1+posmod(roll,2)
		"sling":return 1+posmod(roll,3)
		"crossbow","gun":return 3 if close else 1+posmod(roll,2)
		"javelin":return 2 if close else [1,3][posmod(roll,2)]
	return 1+posmod(roll,3)

## In a hybrid loadout the contact and projectile pools are disjoint.
## Distance alone is not reliable: a point-blank shot can still be ranged.
const HYBRID:=["javelin","bow","crossbow","gun","sling"]
const FLASH_AT:={1:.42,2:.46,4:.34}
static func attack_pool(family: String,ranged: bool) -> Array:
	if family=="javelin":return [1,3,4] if ranged else [2,5,6]
	if family in ["crossbow","gun"]:return [1,2,4] if ranged else [3,5,6]
	if family in ["bow","sling"]:return [1,2,3] if ranged else [4,5,6]
	return [1,2,3]

## New per-mode variants augment the original three weapon-specific clips.
static func extra_attack(family: String,number: int) -> Array:
	if number==4 and family=="javelin":
		return [[.16,{"legs":"crouch","C":Vector3(10,-41,0),"UR":Vector3(-32,-12,-29),"FR":Vector3(-75,0,0)}],
			[.36,{"legs":"deep","B":Vector3(14,0,0),"C":Vector3(7,28,0),"UR":Vector3(-132,18,-5),"FR":Vector3(-7,0,0),"HR":Vector3(51,0,0)}],
			[.50,{"UR":Vector3(-60,12,-7),"FR":Vector3(-12,0,0)}]]
	if number==4 and family in ["crossbow","gun"]:
		return [[.12,{"legs":"side","C":Vector3(7,-14,0),"H":Vector3(0,12,0),"aim":[Vector3(-.12,.15,.25),Vector3(0,.01,1)]}],
			[.30,{"legs":"ready","aim":[Vector3(-.14,.20,.31),Vector3(0,.01,1)]}],
			[.37,{"C":Vector3(-7,-12,0),"aim":[Vector3(-.14,.22,.21),Vector3(0,.11,1)]}],
			[.52,{"C":Vector3(0,-8,0),"aim":null}]]
	var pose_a:={"legs":"back","C":Vector3(0,-38,0),"H":Vector3(0,22,0),"UR":Vector3(-55,-20,-26),"FR":Vector3(-90,0,0)}
	var hit_a:={"legs":"side","B":Vector3(8,0,0),"C":Vector3(5,34,0),"H":Vector3(0,-20,0),"UR":Vector3(-78,35,-8),"FR":Vector3(-22,0,0)}
	var pose_b:={"legs":"ready","C":Vector3(-7,12,0),"H":Vector3(4,-10,0),"UR":Vector3(-130,18,-10),"FR":Vector3(-58,0,0)}
	var hit_b:={"legs":"deep","B":Vector3(14,0,0),"C":Vector3(18,0,0),"H":Vector3(-9,0,0),"UR":Vector3(-70,-9,-5),"FR":Vector3(-26,0,0)}
	if number==4:
		return [[.17,{"legs":"ready","C":Vector3(1,-23,0),"UR":Vector3(-30,0,-13),"FR":Vector3(-98,0,0)}],
			[.32,{"legs":"lunge","B":Vector3(9,0,0),"C":Vector3(3,22,0),"UR":Vector3(-88,0,-5),"FR":Vector3(-12,0,0)}],[.47,{"FR":Vector3(-32,0,0)}]]
	if family in ["gun","crossbow","bow"]:
		pose_a.UL=Vector3(-55,-20,-18);pose_a.FL=Vector3(-75,0,0)
		hit_a.UL=Vector3(-82,32,-10);hit_a.FL=Vector3(-25,0,0)
		pose_b.UL=Vector3(-110,12,-16);pose_b.FL=Vector3(-55,0,0)
		hit_b.UL=Vector3(-74,-9,-14);hit_b.FL=Vector3(-16,0,0)
	return [[.22,pose_a],[.39,hit_a],[.54,{"FR":Vector3(-31,0,0)}]] if number==5 else [[.24,pose_b],[.41,hit_b],[.55,{"FR":Vector3(-45,0,0)}]]

## Champion poses: high crush, driving diagonal, rising blow. Wider body
## action and longer follow-through, while the head keeps the target in view.
static func heavy_pose(family: String,number: int) -> Array:
	var long_weapon:=family in ["spear","pike","polearm","lance","javelin"]
	var wind: Dictionary;var hit: Dictionary;var release: Dictionary
	match number:
		1:
			wind={"legs":"back","B":Vector3(-11,0,0),"C":Vector3(-12,-19,0),"H":Vector3(12,15,0),"UR":Vector3(-164,-12,-14),"FR":Vector3(-47,0,0),"HR":Vector3(5,0,0)}
			hit={"legs":"deep","B":Vector3(14,0,0),"C":Vector3(15,13,0),"H":Vector3(-15,-10,0),"UR":Vector3(-86,4,-7),"FR":Vector3(-16,0,0),"HR":Vector3(18,0,0)}
			release={"C":Vector3(12,9,0),"UR":Vector3(-62,7,-4),"FR":Vector3(-20,0,0)}
		2:
			wind={"legs":"side","B":Vector3(-4,-12,0),"C":Vector3(0,-42,0),"H":Vector3(0,39,0),"UR":Vector3(-110,-37,-21),"FR":Vector3(-55,0,0),"HR":Vector3(-12,32,0)}
			hit={"legs":"lunge","B":Vector3(13,11,0),"C":Vector3(10,32,0),"H":Vector3(-12,-32,0),"UR":Vector3(-77,28,-5),"FR":Vector3(-10,0,0),"HR":Vector3(-7,22,0)}
			release={"C":Vector3(8,32,0),"UR":Vector3(-60,49,-2),"FR":Vector3(-28,0,0)}
		_:
			wind={"legs":"crouch","B":Vector3(12,7,0),"C":Vector3(9,36,0),"H":Vector3(-11,-35,0),"UR":Vector3(-19,33,-13),"FR":Vector3(-60,0,0),"HR":Vector3(22,-30,0)}
			hit={"legs":"lunge","B":Vector3(0,-11,0),"C":Vector3(-8,-27,0),"H":Vector3(9,26,0),"UR":Vector3(-126,-17,-5),"FR":Vector3(-18,0,0),"HR":Vector3(-16,-21,0)}
			release={"B":Vector3(-3,-8,0),"UR":Vector3(-143,-25,-12),"FR":Vector3(-37,0,0)}
	if long_weapon:
		wind.UR=Vector3(-90,-19,-12) if number==1 else wind.UR
		wind.HR=Vector3(35,0,0)
		hit.HR=Vector3(42 if number==1 else 17,0,0)
	wind.merge(SHIELD_UP)
	hit.merge({"UL":Vector3(-70,6,9),"FL":Vector3(-53,0,0)})
	return [[.27,wind],[.46,hit],[.60,release],[.76,{"C":Vector3(4,4,0),"H":Vector3(0,-3,0),"FR":Vector3(-45,0,0)}]]

## Lisab sõduri AnimationPlayerisse relvaliigutuste teegi (luustikul, mille kaudu relv liigub).
## families: ainult selle sõduri relvade liigutused (küpsetatakse üks kord iga luustiku kohta).
static func install(model: Node3D,skeleton: Skeleton3D,mounted: bool,families: Array=[],champion:=false) -> AnimationPlayer:
	var player:=own_player(model)
	if player==null:
		player=AnimationPlayer.new();player.name="ArsenalPlayer";model.add_child(player)
		player.root_node=player.get_path_to(model)
		model.set_meta("arsenal_player_own",true)
	var root:=player.get_node(player.root_node)
	var path:=str(root.get_path_to(skeleton))
	if families.is_empty():families=FAMILIES.keys()
	var wanted:=families.duplicate();wanted.sort()
	var key:="%s|%s|%s|%s" % [signature(skeleton,path,mounted),",".join(wanted),skeleton.get_bone_count(),champion]
	if not libraries.has(key):
		libraries[key]=build_library(skeleton,path,mounted,wanted,champion)
		if not mounted and player.has_animation("walk"):add_carry(libraries[key],player.get_animation("walk"),skeleton,path,wanted)
	if not player.has_animation_library("arms"):player.add_animation_library("arms",libraries[key])
	model.set_meta("arsenal_player",player)
	return player

static func own_player(node: Node) -> AnimationPlayer:
	if node.has_meta("human_real"):return null
	if node is AnimationPlayer:return node
	for child in node.get_children():
		var found:=own_player(child)
		if found!=null:return found
	return null

static var baked: Dictionary={}

## Luustiku tunnus: sama ehitusega luustikud (kõik jagatud sõdurimudelid) jagavad küpsetatud liigutusi.
static func signature(skeleton: Skeleton3D,path: String,mounted: bool) -> String:
	var parts: Array=[path,str(mounted)]
	for short in BONES:
		for name in BONES[short]:
			var bone:=skeleton.find_bone(name)
			if bone>=0:parts.append(name+str(skeleton.get_bone_rest(bone).origin.snapped(Vector3.ONE*0.001)));break
	return "|".join(parts)

static func build_library(skeleton: Skeleton3D,path: String,mounted: bool,families: Array,champion:=false) -> AnimationLibrary:
	var library:=AnimationLibrary.new()
	var sig:=signature(skeleton,path,mounted)
	for family in families:
		if not FAMILIES.has(family):continue
		for action in ["attack","guard","reload"]:
			var list: Array=FAMILIES[family].get(action,[])
			for i in list.size():
				var name:="%s_%s_%d" % [family,action,i+1]
				if not baked.has(sig+name):
					var settle: bool=not mounted and action=="attack" and family in ["axe","mace","sword"]
					baked[sig+name]=bake(skeleton,path,family,list[i],length(action,family),mounted,{},settle)
				library.add_animation(name,baked[sig+name])
		if family in HYBRID:
			for n in range(4,7):
				var extra_name:="%s_attack_%d" % [family,n]
				if not baked.has(sig+extra_name):
					baked[sig+extra_name]=bake(skeleton,path,family,extra_attack(family,n),ATTACK_LENGTH,mounted)
				library.add_animation(extra_name,baked[sig+extra_name])
		if champion and not mounted:
			for n in range(1,4):
				var heavy_name:="%s_power_%d" % [family,n]
				if not baked.has(sig+heavy_name):
					baked[sig+heavy_name]=bake(skeleton,path,family,heavy_pose(family,n),Strikes.HEAVY_DURATION,false)
				library.add_animation(heavy_name,baked[sig+heavy_name])
		var ready:="%s_ready" % family
		if not baked.has(sig+ready):
			var base:=stance(family)
			var sway:=[[READY_LENGTH*0.5,{"C":(base.get("C",Vector3.ZERO) as Vector3)+Vector3(3,5,0),"H":(base.get("H",Vector3.ZERO) as Vector3)+Vector3(-2,-4,0),"dy":float(base.get("dy",0.0))-0.012}]]
			var anim:=bake(skeleton,path,family,sway,READY_LENGTH,mounted)
			anim.loop_mode=Animation.LOOP_LINEAR
			baked[sig+ready]=anim
		library.add_animation(ready,baked[sig+ready])
		# rivi hoiakud (odasein, kilbimüür) ja võidurõõm: korduvad, kerge hingamisega
		for hold in HOLDS.get(family,{}):
			var hold_name:="%s_hold_%s" % [family,hold]
			if not baked.has(sig+hold_name):
				var pose:=resolve(stance(family),HOLDS[family][hold])
				var breathe:=[[READY_LENGTH*0.5,{"C":(pose.get("C",Vector3.ZERO) as Vector3)+Vector3(2,2,0),"dy":float(pose.get("dy",0.0))-0.01}]]
				var held:=bake(skeleton,path,family,breathe,READY_LENGTH,mounted,pose)
				held.loop_mode=Animation.LOOP_LINEAR;baked[sig+hold_name]=held
			library.add_animation(hold_name,baked[sig+hold_name])
		# väsinud/haavatud (relv langeb, raske hingamine) ja kõikuv moraal (pilk üle õla)
		var tired:="%s_tired" % family
		if not baked.has(sig+tired):
			var low:=resolve(stance(family),tired_pose(family))
			var gasp:=[[TIRED_LENGTH*0.45,{"C":(low.get("C",Vector3.ZERO) as Vector3)+Vector3(6,0,0),"H":(low.get("H",Vector3.ZERO) as Vector3)+Vector3(-5,0,0),"dy":float(low.get("dy",0.0))-0.018}]]
			var anim:=bake(skeleton,path,family,gasp,TIRED_LENGTH,mounted,low)
			anim.loop_mode=Animation.LOOP_LINEAR;baked[sig+tired]=anim
		library.add_animation(tired,baked[sig+tired])
		var waver:="%s_waver" % family
		if not baked.has(sig+waver):
			var close:=resolve(stance(family),waver_pose(family))
			var anim:=bake(skeleton,path,family,waver_keys(close),WAVER_LENGTH,mounted,close)
			anim.loop_mode=Animation.LOOP_LINEAR;baked[sig+waver]=anim
		library.add_animation(waver,baked[sig+waver])
		var cheer:="%s_cheer" % family
		if not baked.has(sig+cheer):
			var up:=resolve(stance(family),cheer_pose(family,0.0))
			var anim:=bake(skeleton,path,family,[[CHEER_LENGTH*0.5,cheer_pose(family,1.0)]],CHEER_LENGTH,mounted,up)
			anim.loop_mode=Animation.LOOP_LINEAR;baked[sig+cheer]=anim
		library.add_animation(cheer,baked[sig+cheer])
	return library

## Võidurõõm: relv (või vibu ja rusikas) tõuseb pea kohale ja pumpab, pea üleval, kerge hüpe.
const CHEER_LENGTH:=0.9
static func cheer_pose(family: String,phase: float) -> Dictionary:
	var lift:=lerpf(0.0,0.12,phase)
	var pose:={"legs":"stand","dy":-0.02-0.04*phase,"H":Vector3(-16-6*phase,0,0),"C":Vector3(-6,0,0)}
	if family in ["bow","sling"]:
		pose.merge({"UL":Vector3(-165+10*phase,0,14),"FL":Vector3(-20,0,0),"HL":Vector3(0,0,0),"UR":Vector3(-150+15*phase,0,-18),"FR":Vector3(-40,0,0),"HR":Vector3(0,0,0)},true)
		return pose
	pose["aim"]=[Vector3(-0.22,0.62+lift,0.08),Vector3(0.05,1.0,0.1)]
	if not family in ["pike","polearm","gun","crossbow"]:
		pose.merge({"twohand":null,"UL":Vector3(-150+20*phase,0,20),"FL":Vector3(-30,0,0),"HL":Vector3(0,0,0)},true)
	return pose

## Väsinud, haavatud või kaotanud sõdur: relv vajub (pikad varrerelvad vähem, et ots maad ei riivaks),
## keha ja pea kalduvad ette, põlved nõtkuvad.
const TIRED_LENGTH:=1.0
const LOWER:={"pike":0.9,"polearm":0.84,"lance":1.0,"gun":0.75}
static func tired_pose(family: String) -> Dictionary:
	var base:=stance(family)
	var k:=float(LOWER.get(family,0.6))
	var pose:={"legs":"stand","B":Vector3(12,0,0),"C":(base.get("C",Vector3.ZERO) as Vector3)*Vector3(1,0.5,1)+Vector3(10,0,0),"H":Vector3(18,0,0),"dy":-0.045}
	for side in ["R","L"]:
		if base.has("U"+side):pose["U"+side]=(base["U"+side] as Vector3)*Vector3(lerpf(1.0,k,0.8),1,1)
		if base.has("F"+side):pose["F"+side]=(base["F"+side] as Vector3)*Vector3(k,1,1)
	if CARRY.has(family):
		# pikk relv püsti (toetub sellele), mitte otsaga maas
		pose.merge(CARRY[family],true)
		if not CARRY[family].has("twohand"):pose["twohand"]=null
	elif family in ["bow","sling"]:
		pose.merge({"UL":Vector3(-12,0,10),"FL":Vector3(-16,0,0),"HL":Vector3(0,0,0),"UR":Vector3(-4,0,-8),"FR":Vector3(-14,0,0),"HR":Vector3(0,0,0)},true)
	return pose

## Kõikuv moraal (enne põgenemist): relv keha lähedal, kerge kükk, pilk käib üle mõlema õla tagasi.
const WAVER_LENGTH:=2.4
static func waver_pose(family: String) -> Dictionary:
	var base:=stance(family)
	var pose:={"B":Vector3(-3,0,0),"dy":-0.03}
	for side in ["R","L"]:
		if base.has("F"+side):pose["F"+side]=(base["F"+side] as Vector3)*Vector3(1.12,1,1)
	return pose

static func waver_keys(pose: Dictionary) -> Array:
	var c: Vector3=pose.get("C",Vector3.ZERO);var h: Vector3=pose.get("H",Vector3.ZERO)
	return [[0.55,{"C":c+Vector3(-3,18,0),"H":h+Vector3(-6,58,0)}],[1.05,{"C":c,"H":h}],[1.7,{"C":c+Vector3(-3,-16,0),"H":h+Vector3(-6,-52,0)}],[2.15,{"C":c,"H":h}]]

static func clip_for_mood(family: String,mood: String) -> String:
	return tired_clip(family) if mood=="tired" else waver_clip(family)

static func tired_clip(family: String) -> String:
	return "arms/%s_tired" % family

static func waver_clip(family: String) -> String:
	return "arms/%s_waver" % family

## Korduvate klippide algushetk ja tempo on igal sõduril veidi erinev (rivi ei hinga ühes taktis).
static func phase_of(seed: int,length: float) -> float:
	return float(posmod(seed,997))/997.0*length

static func tempo_of(seed: int) -> float:
	return 0.88+float(posmod(seed/7,25))/100.0

static func hold_clip(family: String,hold: String) -> String:
	return "arms/%s_hold_%s" % [family,hold]

static func cheer_clip(family: String) -> String:
	return "arms/%s_cheer" % family

## Võtmeasend: jalgade eelasend + määratud luud; määramata luud jäävad eelmisest võtmest.
static func resolve(previous: Dictionary,pose: Dictionary) -> Dictionary:
	var out:=previous.duplicate()
	if pose.has("legs"):
		var legs: Dictionary=LEGS[pose.legs]
		for k in legs:out[k]=legs[k]
	for k in pose:
		if k=="legs":continue
		if pose[k]==null:out.erase(k)
		else:out[k]=pose[k]
	return out

static func stance(family: String) -> Dictionary:
	var base:={"B":Vector3.ZERO,"C":Vector3.ZERO,"H":Vector3.ZERO,"HL":Vector3.ZERO,"UL":Vector3(-10,0,8),"FL":Vector3(-20,0,0)}
	base=resolve(base,{"legs":"stand"})
	return resolve(base,FAMILIES[family].stance)

static func bake(skeleton: Skeleton3D,path: String,family: String,keys: Array,duration: float,mounted: bool,base: Dictionary={},settle:=false) -> Animation:
	var arm_rig:=rig_of(skeleton)
	var first:=stance(family) if base.is_empty() else base
	var start:=solve(first,arm_rig)
	var poses: Array=[[0.0,start]]
	var current:=first
	for key in keys:
		current=resolve(current,key[1])
		# A duplicated impact key used to freeze the whole pose for 3–5
		# frames. Let the upper body settle into recovery during that hold.
		# Feet, contact key, length, simulation timing and endpoints stay put.
		if settle and (key[1] as Dictionary).is_empty():
			current=current.duplicate()
			for part in ["B","C","H","UR","FR","HR"]:
				var amount:=.21 if part in ["B","C","H"] else .13
				current[part]=Vector3(current.get(part,Vector3.ZERO)).lerp(start.get(part,Vector3.ZERO),amount)
		poses.append([float(key[0]),solve(current,arm_rig)])
	poses.append([duration,start])
	var anim:=Animation.new();anim.length=duration;anim.loop_mode=Animation.LOOP_NONE
	var scale: float=arm_rig.scale
	for short in BONES:
		if mounted and not short in UPPER:continue
		var bone:=-1
		for name in BONES[short]:
			bone=skeleton.find_bone(name)
			if bone>=0:break
		if bone<0:continue
		var track:=anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(track,NodePath(path+":"+skeleton.get_bone_name(bone)))
		var steps:=int(ceil(duration*FPS))
		for step in steps+1:
			var t:=minf(duration,step/FPS)
			anim.rotation_track_insert_key(track,t,sample_rotation(poses,short,t))
		if short=="B" and not mounted:
			var moved:=anim.add_track(Animation.TYPE_POSITION_3D)
			anim.track_set_path(moved,NodePath(path+":"+skeleton.get_bone_name(bone)))
			var rest:=skeleton.get_bone_rest(bone).origin
			var steps2:=int(ceil(duration*FPS))
			for step in steps2+1:
				var t:=minf(duration,step/FPS)
				anim.position_track_insert_key(moved,t,rest+Vector3(0,sample_value(poses,"dy",t)*scale,0))
	return anim

static func segment(poses: Array,t: float) -> Array:
	for i in poses.size()-1:
		var a: Array=poses[i];var b: Array=poses[i+1]
		if t<=float(b[0]) or i==poses.size()-2:
			var span:=maxf(0.0001,float(b[0])-float(a[0]))
			var u:=clampf((t-float(a[0]))/span,0.0,1.0)
			return [a[1],b[1],u*u*(3.0-2.0*u)]
	return [poses[0][1],poses[0][1],0.0]

static func euler(pose: Dictionary,short: String) -> Vector3:
	var v: Vector3=pose.get(short,Vector3.ZERO)
	# reie nurk maailma suhtes: keha kalle lahutatakse
	if short in ["TL","TR"]:v-=Vector3((pose.get("B",Vector3.ZERO) as Vector3).x,0,(pose.get("B",Vector3.ZERO) as Vector3).z)
	return v

static func sample_rotation(poses: Array,short: String,t: float) -> Quaternion:
	var s: Array=segment(poses,t)
	# nurkade lineaarne segu (lubab ka täispöördeid, nt linga keerutamine), siis kvaternioon
	var e: Vector3=euler(s[0],short).lerp(euler(s[1],short),float(s[2]))
	return Basis.from_euler(e*(PI/180.0)).get_rotation_quaternion()

static func sample_value(poses: Array,name: String,t: float) -> float:
	var s: Array=segment(poses,t)
	return lerpf(float(s[0].get(name,0.0)),float(s[1].get(name,0.0)),float(s[2]))


# ---------------------------------------------------------------- käte sihtimine (lihtne IK)
## Võtmeasendis võib anda käe sihi rinna ruumis (meetrites, jagatud sõduri mõõdus):
##   "aim": [käepideme koht, relva suund]  -> parem käsi (õlavars, küünarvars, käsi) lahendatakse
##   "reach": käe koht                      -> parem käsi ainult asukoha järgi (vibu vinn põse juures)
##   "twohand": kaugus meetrites            -> vasak käsi haarab relva varrest nii kaugelt paremast
## Lahendus on koordinaatlaskumine liigeste piirides; tehakse küpsetamisel üks kord.
static func rig_of(skeleton: Skeleton3D) -> Dictionary:
	var out:={"scale":1.0}
	var forearm:=skeleton.find_bone("forearm_R")
	if forearm>=0:out.scale=skeleton.get_bone_rest(forearm).origin.length()/0.296
	for side in ["R","L"]:
		for part in ["upperArm","forearm","hand"]:
			var bone:=skeleton.find_bone(part+"_"+side)
			out[part+"_"+side]=skeleton.get_bone_rest(bone).origin if bone>=0 else Vector3.ZERO
	return out

static func arm_chain(rig: Dictionary,side: String,ua: Vector3,fa: Vector3,hand: Vector3) -> Transform3D:
	var d:=PI/180.0
	var t:=Transform3D(Basis.from_euler(ua*d),rig["upperArm_"+side])
	t*=Transform3D(Basis.from_euler(fa*d),rig["forearm_"+side])
	t*=Transform3D(Basis.from_euler(hand*d),rig["hand_"+side])
	return t

static func grip_of(rig: Dictionary,t: Transform3D) -> Vector3:
	return t*(Vector3(0,-0.085,0.01)*float(rig.scale))

static func solve(pose: Dictionary,rig: Dictionary) -> Dictionary:
	if not (pose.has("aim") or pose.has("reach") or pose.has("twohand")):return pose
	var out:=pose.duplicate()
	var s: float=rig.scale
	if out.has("aim") or out.has("reach"):
		var want_at: Vector3=(out.aim[0] if out.has("aim") else out.reach)*s
		var want_dir: Vector3=(out.aim[1] as Vector3).normalized() if out.has("aim") else Vector3.ZERO
		var params:=[out.get("UR",Vector3(-40,0,-15)),out.get("FR",Vector3(-60,0,0)),out.get("HR",Vector3.ZERO)]
		var cost:=func(p: Array) -> float:
			var t:=arm_chain(rig,"R",p[0],p[1],p[2])
			var e:=(grip_of(rig,t)-want_at).length_squared()/(s*s)
			if want_dir!=Vector3.ZERO:e+=0.08*(t.basis*Vector3(0,-1,0)-want_dir).length_squared()
			return e
		params=descend(params,cost,[[0,0,-200.0,70.0],[0,1,-90.0,90.0],[0,2,-120.0,30.0],[1,0,-150.0,0.0],[2,0,-90.0,110.0],[2,1,-120.0,120.0]] if want_dir!=Vector3.ZERO else [[0,0,-200.0,70.0],[0,1,-90.0,90.0],[0,2,-120.0,30.0],[1,0,-150.0,0.0]])
		out.UR=params[0];out.FR=params[1];out.HR=params[2]
	if out.has("twohand"):
		var right:=arm_chain(rig,"R",out.get("UR",Vector3.ZERO),out.get("FR",Vector3.ZERO),out.get("HR",Vector3.ZERO))
		var target:=grip_of(rig,right)+(right.basis*Vector3(0,-1,0)).normalized()*float(out.twohand)*s
		var params2:=[out.get("UL",Vector3(-50,0,-20)),out.get("FL",Vector3(-50,0,0)),out.get("HL",Vector3.ZERO)]
		var cost2:=func(p: Array) -> float:
			return (grip_of(rig,arm_chain(rig,"L",p[0],p[1],p[2]))-target).length_squared()/(s*s)
		params2=descend(params2,cost2,[[0,0,-200.0,70.0],[0,1,-90.0,90.0],[0,2,-30.0,120.0],[1,0,-150.0,0.0],[2,0,-60.0,60.0]])
		out.UL=params2[0];out.FL=params2[1];out.HL=params2[2]
	return out

## Koordinaatlaskumine: iga nurka nihutatakse sammuga, kuni hind ei vähene; samm poolitub.
static func descend(params: Array,cost: Callable,axes: Array) -> Array:
	var best: float=cost.call(params)
	var step:=24.0
	while step>0.4:
		var improved:=true;var rounds:=0
		while improved and rounds<40:
			improved=false;rounds+=1
			for axis in axes:
				for sign in [-1.0,1.0]:
					var trial:=params.duplicate()
					var v: Vector3=trial[axis[0]]
					var value: float=clampf(v[axis[1]]+sign*step,axis[2],axis[3])
					if value==v[axis[1]]:continue
					v[axis[1]]=value;trial[axis[0]]=v
					var c: float=cost.call(trial)
					if c<best-1e-7:best=c;params=trial;improved=true
		step*=0.5
	return params
