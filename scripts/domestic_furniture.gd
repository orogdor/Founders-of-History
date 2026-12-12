extends RefCounted

const Craft=preload("res://scripts/domestic_craft.gd")
const Finishes=preload("res://scripts/domestic_finishes.gd")
const INDOORS:=["reedStool","paintedCoffer","wovenCarpet","diningCouch","scrollPress","panelSettle","trestleTable","linenPress","writingBureau","enamelStand","springSofa"]
const OUTDOORS:=["jarCradle","arbor","herbTrough","dryingFrame","gardenSeat"]
const WOOD:=Color("8b4e29")
const TRIM:=Color("c5894a")
const HONEY:=Color("d4a557")
const DARK:=Color("49291f")
const LINEN:=Color("efdbad")
const RUST:=Color("ad4925")
const TEAL:=Color("296466")
const BRASS:=Color("dfac4a")
static var meshes:={}

static func known(kind:String)->bool:
	return kind in INDOORS or kind in OUTDOORS

static func create(kind:String)->MeshInstance3D:
	if not known(kind):return null
	var piece:=MeshInstance3D.new()
	piece.name="Item_"+kind
	if not meshes.has(kind):
		if kind=="wovenCarpet":
			var rug:=PlaneMesh.new()
			rug.size=Vector2(1.37,.91)
			rug.center_offset=Vector3.UP*.042
			rug.material=Finishes.surface("kilim",1)
			meshes[kind]=rug
		else:
			var kit:=Craft.new()
			match kind:
				"jarCradle":amphorae(kit)
				"reedStool":stool(kit)
				"arbor":vine(kit)
				"herbTrough":herbs(kit)
				"dryingFrame":laundry(kit)
				"trestleTable":trestle(kit)
				"enamelStand":basin(kit)
				"paintedCoffer","scrollPress","linenPress","writingBureau":cabinet(kit,kind)
				_:seat(kit,kind)
			meshes[kind]=kit.finish()
	piece.mesh=meshes[kind]
	return piece

static func legs(kit:Craft,x:float,z:float,h:float,spread:=0.,tint:=WOOD)->void:
	for u:float in [-1.,1.]:
		for v:float in [-1.,1.]:
			kit.stick(Vector3((x+spread)*u,.03,(z+spread)*v),Vector3(x*u,h,z*v),.072,tint)

static func stool(kit:Craft)->void:
	legs(kit,.16,.15,.37,.056)
	kit.board(Vector3(0,.35,0),Vector3(.48,.068,.43),DARK)
	for i in 7:
		var x:=(i-3)*.064
		kit.board(Vector3(x,.401,0),Vector3(.061,.048,.419),HONEY if i%2 else TRIM)
	for sign_:float in [-1.,1.]:
		kit.board(Vector3(0,.15,sign_*.183),Vector3(.389,.048,.04),TRIM)

static func pot(kit:Craft,at:Vector3,s:float,glaze:Color)->void:
	var rings:=[]
	for v in [[0.,0.],[.12,.02],[.2,.23],[.21,.38],[.19,.43],[.115,.51],[.115,.56],[.137,.57],[.134,.61],[.095,.606],[.086,.51],[0.,.49]]:
		rings.append([v[0]*s,v[1]*s])
	kit.turned(at,rings,[DARK,TRIM,glaze,LINEN,glaze,RUST,TRIM,HONEY,DARK,DARK,DARK])
	for sign_:float in [-1.,1.]:
		var hand:=at+Vector3(.234*sign_,.486,0)*s
		kit.stick(at+Vector3(.108*sign_,.55,0)*s,hand,.038*s,glaze)
		kit.stick(hand,at+Vector3(.198*sign_,.365,0)*s,.038*s,glaze)

static func amphorae(kit:Craft)->void:
	legs(kit,.56,.17,.22)
	for k:float in [-1.,1.]:
		kit.board(Vector3(0,.19,k*.16),Vector3(1.35,.094,.084),WOOD)
		kit.board(Vector3(0,.32,k*.214),Vector3(1.35,.055,.05),TRIM)
	for i in 3:
		pot(kit,Vector3((i-1)*.434,.195,0),[.93,.74,.87][i],[RUST,TEAL,WOOD][i])

static func seat(kit:Craft,kind:String)->void:
	var sofa:=kind=="springSofa"
	var garden:=kind=="gardenSeat"
	var couch:=kind=="diningCouch"
	var rear:=.34 if sofa or couch else .24
	var frame:=DARK if sofa or couch else WOOD
	legs(kit,.694,rear,.38,.023,frame)
	kit.board(Vector3(0,.33,0),Vector3(1.57,.14,rear*2.+.10),frame)
	if not couch:
		for sign_:float in [-1.,1.]:
			kit.stick(Vector3(.714*sign_,.31,-rear),Vector3(.714*sign_,1.,-rear-.067),.087,frame)
		if sofa:
			kit.board(Vector3(0,.71,-rear),Vector3(1.56,.55,.213),TEAL,Basis(Vector3.RIGHT,-.12))
		else:
			var rails:=3 if garden else 7
			for i in rails:
				if garden:kit.board(Vector3(0,.58+i*.12,-rear),Vector3(1.42,.09,.067),TRIM)
				else:kit.board(Vector3((i-3)*.20,.69,-rear),Vector3(.157,.57,.07),TRIM if i%2 else WOOD)
			kit.board(Vector3(0,.975,-rear-.03),Vector3(1.58,.11,.1),frame)
	if garden:
		for i in 5:kit.board(Vector3(0,.428,(i-2)*.116),Vector3(1.61,.062,.105),TRIM)
		return
	for sign_:float in [-1.,1.]:
		kit.board(Vector3(.365*sign_,.472,0),Vector3(.704,.157,rear*2.),TEAL if sofa else LINEN if couch else RUST)
		kit.board(Vector3(.752*sign_,.545,0),Vector3(.104,.368,rear*2.+.084),TEAL if sofa else frame)
		kit.board(Vector3(.752*sign_,.743,0),Vector3(.14,.059,rear*2.+.13),TEAL if sofa else BRASS if couch else TRIM)
	kit.board(Vector3(-.498,.666,-.05),Vector3(.272,.29,.315),RUST if sofa else TEAL,Basis(Vector3.FORWARD,-.29))
	if couch:
		for k in 6:kit.board(Vector3((k-2.5)*.064,.563,0),Vector3(.066,.022,.687),RUST if k in [1,4] else TEAL)

static func cabinet(kit:Craft,kind:String)->void:
	var chest:=kind=="paintedCoffer"
	var writing:=kind=="writingBureau"
	var height:=.54 if chest else .86 if writing else 1.53
	var width:=1.16 if chest else 1.25
	legs(kit,width*.416,.213,.23)
	kit.board(Vector3(0,(height+.112)*.5,0),Vector3(width,height-.112,.53),DARK)
	for level:float in [.135,height]:
		kit.board(Vector3(0,level,0),Vector3(width+.084,.084,.625),TRIM)
	for side:float in [-1.,1.]:
		var x:=side*width*.47
		kit.board(Vector3(x,(height+.145)*.5,.28),Vector3(.083,height-.15,.063),WOOD)
	if chest:
		kit.board(Vector3(0,.34,.268),Vector3(width-.11,.287,.03),TEAL)
		for i in 5:
			kit.board(Vector3((i-2)*.196,.34,.29),Vector3(.118,.118,.023),HONEY,Basis(Vector3.BACK,PI/4))
		for x:float in [-.46,0.,.46]:
			kit.board(Vector3(x,.363,.321),Vector3(.046,.37,.034),BRASS)
			kit.board(Vector3(x,.588,0),Vector3(.047,.018,.619),BRASS)
	elif kind=="scrollPress":
		for i in 4:
			kit.board(Vector3(0,.214+i*.312,.274),Vector3(1.13,.052,.082),WOOD)
			for j in 7:
				var pos:=Vector3((j-3)*.145,.367+i*.312,.29)
				kit.board(pos,Vector3(.116,.205,.083),LINEN if j%3 else HONEY,Basis(Vector3.BACK,.064*(j-3)))
				kit.board(pos+Vector3.FORWARD*-.053,Vector3(.113,.029,.016),RUST)
	else:
		for i in 3:
			var h:=(height-.204)/3.
			var y:=.165+h*(i+.5)
			kit.board(Vector3(0,y,.27),Vector3(width-.168,h-.023,.06),WOOD)
			for sign_:float in [-1.,1.]:kit.board(Vector3(.30*sign_,y,.331),Vector3(.102,.039,.065),BRASS)
		if writing:
			kit.board(Vector3(.10,.916,.035),Vector3(.452,.022,.341),LINEN,Basis(Vector3.UP,.165))
			kit.turned(Vector3(-.387,.906,-.102),[[.065,0],[.062,.085],[.039,.109],[0,.112]],[TEAL,BRASS,DARK])
			kit.stick(Vector3(-.387,.999,-.102),Vector3(-.24,1.33,-.10),.027,LINEN)

static func trestle(kit:Craft)->void:
	for side:float in [-1.,1.]:
		for leg:float in [-1.,1.]:
			kit.stick(Vector3(.55*side,.026,.338*leg),Vector3(.55*side,.79,-.261*leg),.088,WOOD)
	kit.board(Vector3(0,.389,0),Vector3(1.298,.091,.087),DARK)
	for i in 4:kit.board(Vector3(0,.813,(i-1.5)*.216),Vector3(1.65,.084,.208),WOOD if i%2 else TRIM)
	pot(kit,Vector3(-.422,.856,.014),.54,TEAL)
	for i in 2:
		kit.turned(Vector3(.31,.856,(i-.5)*.41),[[.079,0],[.162,.069],[.14,.074],[.078,.024],[0,.024]],[RUST,HONEY,TRIM,WOOD])

static func basin(kit:Craft)->void:
	legs(kit,.334,.231,.824,.017,TEAL)
	for y:float in [.25,.806]:kit.board(Vector3(0,y,0),Vector3(.828,.061,.612),LINEN)
	kit.turned(Vector3(0,.84,0),[[.146,0.],[.25,.126],[.25,.16],[.214,.16],[.151,.079],[0.,.079]],[LINEN,TEAL,LINEN,LINEN,Color("7eafb2")],16)
	kit.board(Vector3(0,1.079,-.286),Vector3(.786,.492,.044),TEAL)
	kit.board(Vector3(0,1.092,-.251),Vector3(.666,.365,.036),Color("88b2ba"))

static func herbs(kit:Craft)->void:
	kit.board(Vector3(0,.127,0),Vector3(1.68,.22,.741),WOOD)
	kit.board(Vector3(0,.246,0),Vector3(1.56,.046,.64),DARK)
	for i in 4:
		for j in 2:kit.spray(Vector3((i-1.5)*.398,.238,(j-.5)*.349),.235+.036*i,.216,i+j,true)

static func laundry(kit:Craft)->void:
	for sign_:float in [-1.,1.]:
		kit.stick(Vector3(.908*sign_,0,0),Vector3(.908*sign_,1.63,0),.084,WOOD)
		kit.board(Vector3(.908*sign_,.09,0),Vector3(.181,.166,.344),TRIM)
	kit.board(Vector3(0,1.522,0),Vector3(1.976,.054,.054),WOOD)
	for i in 3:
		var c:Color=[RUST,LINEN,TEAL][i]
		for j in 5:
			var x:=(i-1)*.56+(j-2)*.092
			var h:=.656+i*.096+.014*sin(j)
			kit.board(Vector3(x,1.541-h*.5,.05+.017*sin(j*1.6)),Vector3(.095,h,.039),c.darkened(.036*(j%3)))
			kit.board(Vector3(x,1.611-h,.073+.017*sin(j*1.6)),Vector3(.096,.042,.014),HONEY)

static func vine(kit:Craft)->void:
	for x:float in [-.947,.947]:
		for z:float in [-.491,.491]:kit.stick(Vector3(x,0,z),Vector3(x,1.916,z),.086,WOOD)
	for z:float in [-.49,.49]:kit.board(Vector3(0,1.924,z),Vector3(2.223,.116,.099),TRIM)
	for i in 7:
		var x:=(i-3)*.32
		kit.board(Vector3(x,2.,0),Vector3(.064,.091,1.365),WOOD)
		for j in 3:
			var p:=Vector3(x,1.987,(j-1)*.416)
			kit.spray(p,.204,.31,i+j*3)
			if (i+j*3)%4==0:
				kit.turned(p,[[0,-.335],[.084,-.175],[.049,-.067],[0,0]],[Color("503447"),Color("75435c"),Color("314a23")],6)
	kit.stick(Vector3(-.924,.04,.48),Vector3(-.73,2.,.42),.056,DARK)
