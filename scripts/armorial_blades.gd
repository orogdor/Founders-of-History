extends RefCounted
## Purely cosmetic profiles in the arsenal renderer's local art space.
## Never re-roll a soldier's selected loadout or equip a sword on another kit.
const House=preload("res://scripts/house_enamel.gd")
const STYLES:=["sun","wing","knot"]
# (along the painted silhouette, centreline offset, half width).
# Each style keeps the characteristic outline of its original campaign model.
const SILHOUETTES:={
	"sword_leaf":[[.065,0,.020],[.14,0,.023],[.27,0,.021],[.42,0,.035],[.51,0,.033],[.60,0,.020],[.66,0,0]],
	"khopesh":[[.07,0,.015],[.23,0,.014],[.29,-.006,.019],[.365,-.043,.031],[.45,-.099,.033],[.53,-.169,.030],[.59,-.222,.020],[.604,-.25,0]],
	"gladius":[[.065,0,.029],[.14,0,.030],[.30,0,.027],[.455,0,.027],[.48,0,.025],[.54,0,.012],[.58,0,0]],
	"spatha":[[.065,0,.026],[.15,0,.027],[.33,0,.026],[.59,0,.022],[.73,0,.019],[.804,0,.011],[.84,0,0]],
	"seax":[[.06,-.005,.023],[.12,-.005,.024],[.27,-.005,.026],[.33,-.007,.024],[.40,-.014,.012],[.43,-.02,0]],
	"arming_sword":[[.07,0,.028],[.14,0,.032],[.23,0,.026],[.49,0,.023],[.72,0,.016],[.83,0,.009],[.90,0,0]],
	"falchion":[[.07,0,.023],[.17,-.004,.026],[.37,-.007,.030],[.55,-.011,.036],[.69,-.016,.040],[.73,-.012,.025],[.78,-.01,0]],
	"sabre":[[.07,0,.018],[.22,.004,.020],[.40,.017,.021],[.55,.032,.021],[.69,.060,.019],[.805,.092,.017],[.86,.12,0]],
}
# Bright metal, half-tone, deep shade, ornament, leather and enamel.
const PALETTES:={
	"sun":["fff0c4","daa350","84522d","fed587","652f26","f79239"],
	"wing":["effaff","b3c9d3","485d75","f6edd3","203c4a","67d9df"],
	"knot":["ffda9d","cf8852","65402c","fae5ad","422621","46a889"],
}

static func style_for(id: String,choice: String) -> String:
	return choice if choice in STYLES and SILHOUETTES.has(id) else ""

static func draw(b: Variant,id: String,style: String) -> void:
	var bronze:=id in ["sword_leaf","khopesh"]
	var palette: Array=PALETTES[style]
	var raised:=Color(palette[0]) if not bronze else Color("ffdb88")
	var metal:=Color(palette[1]) if not bronze else Color("d39442")
	var shade:=Color(palette[2]) if not bronze else Color("8b4e27")
	var inlay:=Color(palette[3]) if not bronze else Color("ffe6a3")
	var hide:=Color(palette[4])
	var enamel:=Color(palette[5]).lerp(hide,.11)
	# Warm and cool facets give a readable reflection even in flat ambient light.
	var edge:=Color("ffeaad") if bronze else Color("f5f6ed")
	var face:=Color("df9f54") if bronze else Color("a6c0d0")
	var shadow:=Color("8b4f2b") if bronze else Color("455875")
	var wash:=Color("bd763b") if bronze else Color("7a92a4")
	var contours: Array=SILHOUETTES[id]
	var bands:=[[-1.,0.],[-.75,.65],[-.29,.97],[-.20,.66],[0.,.70],[.20,.66],[.29,.97],[.75,.65],[1.,0.]]
	var shades:=[edge,wash,shadow,inlay,metal,edge,face,edge]
	var previous: Array=[]
	for i in contours.size():
		var p: Array=contours[i]
		var width: float=p[2]
		var section: Array=[]
		for side in [-1.,1.]:
			var row: Array=[]
			for band: Array in bands:
				row.append(Vector3(float(side)*float(band[1])*minf(.009,width*.40),float(p[1])+width*float(band[0]),p[0]))
			section.append(row)
		if i==0:
			# Cap the underside of the coloured facets at every view angle.
			for k in bands.size()-1:
				b.quad(section[0][k],section[0][k+1],section[1][k+1],section[1][k],shade,true)
		else:
			for side in 2:
				for k in bands.size()-1:
					var hue: Color=shades[k]
					if k in [3,4] and i>=contours.size()-2:hue=wash
					var a: Vector3=previous[side][k]
					var c: Vector3=section[side][k+1]
					var d: Vector3=previous[side][k+1]
					var e: Vector3=section[side][k]
					if side==0:b.quad(a,e,c,d,hue,true)
					else:b.quad(a,d,c,e,hue,true)
		previous=section
	# Early pieces have lower crests and less jewellery. Later ceremonial
	# silhouettes have room for a raised border and a larger inlaid stone.
	var modest:=id in ["sword_leaf","khopesh","gladius","seax"]
	b.shaft(-.11,.055,.017,.016,hide,false,8)
	var last:=Vector3.ZERO
	for i in 41:
		var step:=i/40.
		var angle:=5*TAU*step
		var point:=Vector3(cos(angle)*.0176,sin(angle)*.0176,lerpf(-.101,.031,step))
		if i>0:
			var width:=Vector3(0,0,.007)
			b.quad(last,point,point+width,last+width,hide.lightened(.20),false)
		last=point
	for z in [-.11,.037]:b.shaft(z,z+.012,.021,.020,metal,true,8)
	var reach: float={"sword_leaf":.055,"khopesh":.060,"gladius":.067,"seax":.040,"spatha":.087}.get(id,.12)
	for side in [-1.,1.]:
		var y:=float(side)*reach
		if id=="falchion" and side>0.:y*=.66
		if modest:
			var tip: float={"sun":.044,"wing":.067,"knot":.028}[style]
			if id=="khopesh":tip-=.013*side
			var edge_height:=.015 if id=="seax" else .021
			relief(b,[Vector2(.035,0),Vector2(.031,y*.68),Vector2(tip-edge_height,y*.91),Vector2(tip+edge_height,y),Vector2(.074,y*.63),Vector2(.079,0)],.017,metal,raised)
			if id!="seax":b.sphere(Vector3(0,y*.69,.052),.009,inlay,true,Vector3(2.18,1.,1.))
		elif style=="sun":
			relief(b,[Vector2(.041,0),Vector2(.037,y*.53),Vector2(.021,y*.89),Vector2(.037,y),Vector2(.061,y*.76),Vector2(.079,y*.31),Vector2(.082,0)],.013,metal,raised)
			b.sphere(Vector3(0,y*.88,.04),.011,raised,true)
		elif style=="wing":
			relief(b,[Vector2(.042,0),Vector2(.042,y*.44),Vector2(.07,y*.82),Vector2(.115,y),Vector2(.094,y*.62),Vector2(.10,y*.47),Vector2(.076,y*.2),Vector2(.074,0)],.010,metal,raised)
			for s in [-1.,1.]:
				var x:=float(s)*.011
				b.arc([Vector3(x,y*.20,.054),Vector3(x,y*.69,.077),Vector3(x,y*.87,.098)],.003,inlay,true)
		else:
			relief(b,[Vector2(.045,0),Vector2(.034,y*.68),Vector2(.010,y*.84),Vector2(.044,y),Vector2(.078,y*.89),Vector2(.064,y*.65),Vector2(.072,0)],.014,metal,raised)
			b.sphere(Vector3(0,y*.84,.046),.010,shade,true,Vector3(1.7,.84,1.3))
		if id=="sabre" and side<0.:
			b.arc([Vector3(0,0,-.106),Vector3(0,y*.65,-.088),Vector3(0,y*.75,-.018),Vector3(0,y*.75,.058)],.006,metal,true)
	var centre:=Vector3(0,0,.057)
	b.sphere(centre,.024,shade,true,Vector3(.80,1.23,1.1))
	b.sphere(centre,.022,raised,true,Vector3(1.05,1.22,1.04))
	var pommel:=Vector3(0,0,-.129)
	if id=="seax":
		b.shaft(-.125,-.109,.021,.020,metal,true,8)
	elif style=="knot":
		relief(b,[Vector2(-.096,0),Vector2(-.129,.033),Vector2(-.164,0),Vector2(-.129,-.033)],.018,metal,raised)
	else:
		b.sphere(pommel,.030,metal,true,Vector3(.72,.86,1.33) if style=="wing" else Vector3(.82,1.,1.))
	# The model's existing colour slots also paint the relief: no extra
	# texture, surface or node. The arsenal only calls this for styled LOD0.
	var colours:=[shade,metal,inlay,enamel,enamel.lerp(raised,.24)]
	jewel(b,style,centre,.022,.013 if modest else .018,colours)
	if id!="seax":jewel(b,style,pommel,.024 if style!="knot" else .019,.013 if modest else .017,colours)

static func jewel(b: Variant,style: String,at: Vector3,seat: float,size: float,ink: Array)->void:
	var points: Array=House.SUN_XYZ
	var faces: Array=House.SUN_TRIS
	if style=="wing":
		points=House.WING_XYZ
		faces=House.WING_TRIS
	elif style=="knot":
		points=House.KNOT_XYZ
		faces=House.KNOT_TRIS
	var placed:=PackedVector3Array()
	placed.resize(points.size()/3)
	for side: int in [-1,1]:
		for i in placed.size():
			var k:=i*3
			placed[i]=at+Vector3(side*(seat+points[k+2]*.0008*size),side*points[k]*.001*size,points[k+1]*.001*size)
		for k in range(0,faces.size(),4):
			var paint: int=faces[k+3]
			b.tri(placed[faces[k]],placed[faces[k+1]],placed[faces[k+2]],ink[paint],paint<3)

## Closed relief with a highlight around each edge, including the side view.
## The source control points are in the same local paint plane as the blade.
static func relief(b: Variant,profile: PackedVector2Array,depth: float,colour: Color,glint: Color) -> void:
	if Geometry2D.is_polygon_clockwise(profile):profile.reverse()
	var indices:=Geometry2D.triangulate_polygon(profile)
	var middle:=Vector2.ZERO
	for p in profile:middle+=p
	middle/=float(profile.size())
	for side in [-1.,1.]:
		var cap:=PackedVector3Array()
		for p in profile:
			var q:=p.lerp(middle,.14)
			cap.append(Vector3(float(side)*depth,q.y,q.x))
		for k in range(0,indices.size(),3):
			var a:=cap[indices[k]];var c:=cap[indices[k+1]];var d:=cap[indices[k+2]]
			if side<0.:b.tri(a,c,d,colour,true)
			else:b.tri(a,d,c,colour,true)
		for i in profile.size():
			var j:=(i+1)%profile.size()
			var a:=Vector3(0,profile[i].y,profile[i].x)
			var c:=Vector3(0,profile[j].y,profile[j].x)
			if side>0.:b.quad(cap[i],cap[j],c,a,glint,true)
			else:b.quad(cap[i],a,c,cap[j],glint,true)
