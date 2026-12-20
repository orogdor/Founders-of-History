extends SceneTree
## Offline asset source. Run godot --headless -s res://tools/bake_historical_roofs.gd
## Both the hand-painted value and the linear height channel come from the same
## cross-section. No individual tiles or generated textures at game startup.
const ROOT := "res://assets/domestic/roofs/"
const SIDE := 512

static func speck(x:int,y:int) -> float:
	var n:=(x*104729+y*613+31013)%173897
	return float(posmod(n*n*277+n*17,65521))/65521.

static func grain(p:Vector2, scale:int) -> float:
	var grid:=p*scale
	var x:=floori(grid.x)
	var y:=floori(grid.y)
	var x0:=posmod(x,scale)
	var y0:=posmod(y,scale)
	var x1:=posmod(x+1,scale)
	var y1:=posmod(y+1,scale)
	var u:=smoothstep(0.,1.,grid.x-x)
	var v:=smoothstep(0.,1.,grid.y-y)
	return lerpf(lerpf(speck(x0,y0),speck(x1,y0),u),lerpf(speck(x0,y1),speck(x1,y1),u),v)-.5

# Pan tiles with everted sides, covered by a slightly tapered half-cylinder.
# The separate pan and cap joints are staggered longitudinally.
static func roman(p:Vector2,clay:float,edge:float) -> Vector4:
	var u:=(p.x+edge*.002)*6.
	var v:=(p.y+edge*.002)*6.
	var pan_u:=u-floorf(u)
	var cap_u:=absf(pan_u-.5)
	var pan:=posmod(floori(u+.5),6)
	var cap:=posmod(floori(u),6)
	var row:=v+speck(pan,5)*.11
	var joint:=row-floorf(row)
	var bell:=v+.31+speck(cap,0)*.09
	var lip:=bell-floorf(bell)
	var radius:=.116+.044*lip
	var arch:=sqrt(maxf(0.,1.-pow(cap_u/radius,2.)))
	var inside:=1.-smoothstep(radius-.007,radius+.008,cap_u)
	var seam:=smoothstep(.0,.09,joint)
	var hem:=smoothstep(.0,.08,lip)
	var shoulder:=1.-smoothstep(.14,.215,cap_u)
	var occlusion:=.31*(1.-smoothstep(radius,radius+.12,cap_u))
	var base:=.205+.137*joint+.18*shoulder-.112*(1.-seam)
	var ridge:=.276+.54*arch+.105*lip-.101*(1.-hem)
	var height:=lerpf(base,ridge,inside)
	var pan_colour:=speck(pan,posmod(floori(row),6))
	var cap_colour:=speck(cap+26,posmod(floori(bell),6))
	var tint:=lerpf(pan_colour,cap_colour,inside)
	var rim:=smoothstep(.938,.99,joint)
	var tone:=lerpf(.82+.18*joint+.092*rim-.28*(1.-seam)-occlusion,
			.72+.38*arch+.14*lip-.24*(1.-hem)+.12*smoothstep(.935,.995,lip),inside)
	var hue:=Vector3(.685,.327,.185).lerp(Vector3(.883,.58,.355),tint*.76)
	return Vector4(hue.x*tone,hue.y*tone,hue.z*tone,height)+Vector4(.12,.119,.105,.054)*clay

# Plain tiles in half bond. Rounded bottom corners, rough edges and little
# variations in hanging height are deliberately shared by paint and relief.
static func plain(p:Vector2,clay:float,edge:float) -> Vector4:
	var v:=p.y*12.+.025*edge
	var row:=floori(v)
	var y:=v-row
	var u:=p.x*10.+float(posmod(row,2))*.5+edge*.023+.047*speck(2,posmod(row,12))
	var x:=u-floorf(u)
	var tint:=speck(posmod(floori(u),10),posmod(row,12))
	var fade:=minf(x,1.-x)-.066*smoothstep(.875,1.,y)
	var side:=smoothstep(.0,.038,fade)
	var overlap:=smoothstep(.012,.115,y)
	var rim:=smoothstep(.867,.957,y)*(1.-smoothstep(.951,.999,y))
	var corner:=smoothstep(0.,.015,fade)
	var height:=(.36+.468*y+.088*tint+.035*rim)*side*overlap
	var hue:=Vector3(.561,.236,.153).lerp(Vector3(.864,.481,.275),tint)
	var tone:=(.74+.26*y+.15*rim)*(.64+.36*side)*(.61+.39*overlap)*(.78+.22*corner)
	return Vector4(hue.x*tone,hue.y*tone,hue.z*tone,height)+Vector4(.114,.112,.098,.065)*clay

# Small groups of combed stems end at the cut edge of each course. Offset
# the tail of each bundle independently, with a second layer below it.
static func thatch(p:Vector2,clay:float,edge:float) -> Vector4:
	var y:=p.y*4.
	var row:=floori(y)
	var v:=y-row
	var u:=p.x*12.+.31*posmod(row,2)+.18*edge
	var bundle:=posmod(floori(u),12)
	var stain:=speck(bundle,posmod(row,4))
	var bend:=(stain-.5)*.24*v
	var x:=fposmod(u,1.)
	var stem:=(p.x*12.+bend+.035*edge)*11.
	var straw:=speck(posmod(floori(stem),132),posmod(row,4)+18)
	var fibre:=sin(fposmod(stem,1.)*PI)
	var crown:=sin(x*PI)
	var cut:=.903+.061*straw+.037*stain
	var under:=smoothstep(cut-.011,cut+.014,v)
	var seal:=smoothstep(0.,.24,v)
	var lit:=.64+.29*seal+.15*v+.051*crown+.057*fibre
	lit*=1.-.39*under
	var tint:=clampf(.42*stain+.58*straw+clay*.31,0.,1.)
	var hue:=Vector3(.456,.284,.121).lerp(Vector3(.936,.768,.452),tint)
	var height:=.135+.091*fibre+.197*straw+.141*crown+.302*v+.062*edge-.27*under
	return Vector4(hue.x*lit,hue.y*lit,hue.z*lit,maxf(.035,height))

# Broad split-palm warp and thinner cross ties. Both the pigment and the
# height turn over at the same intersection, with the next row reversed.
static func matting(p:Vector2,clay:float,edge:float) -> Vector4:
	var u:=18.*p.x+.043*edge+.069*sin(TAU*p.y)
	var v:=22.*p.y+.062*edge+.102*cos(TAU*p.x)
	var i:=posmod(floori(u),18)
	var j:=posmod(floori(v),22)
	var over:=(i+j)%2==0
	var along:=fposmod(v if over else u,1.)
	var across:=fposmod(u if over else v,1.)
	var strand:=speck(i,23) if over else speck(9,j)
	var crown:=sin(PI*along)
	var fibre:=sin(TAU*across*6.+edge*.35)
	var edge_roll:=smoothstep(.0,.105,minf(across,1.-across))
	var arch:=crown*.39+edge_roll*.23+sin(PI*across)*.099
	var height:=.127+arch+.058*clay+.034*fibre
	var tone:=.57+.56*arch+.04*fibre+.14*clay
	var straw:=Vector3(.68,.442,.206).lerp(Vector3(.932,.751,.477),strand)
	return Vector4(straw.x*tone,straw.y*tone,straw.z*tone,height)

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))
	for pattern:String in ["tegula","plain_tile","combed_reed","palm_mat"]:
		var paint:=Image.create(SIDE,SIDE,false,Image.FORMAT_RGB8)
		var relief:=Image.create(SIDE,SIDE,false,Image.FORMAT_L8)
		for y in SIDE:
			for x in SIDE:
				var p:=Vector2(x+.5,y+.5)/SIDE
				var dust:=speck(x,y)-.5
				var edge:=grain(p,29)+.54*grain(p,83)+.158*dust
				var clay:=grain(p,4)*.68+grain(p,13)*.5+edge*.66+grain(p,198)*.38+.34*dust
				var coat:Vector4
				match pattern:
					"tegula":coat=roman(p,clay,edge)
					"plain_tile":coat=plain(p,clay,edge)
					"combed_reed":coat=thatch(p,clay,edge)
					"palm_mat":coat=matting(p,clay,edge)
				paint.set_pixel(x,y,Color(coat.x,coat.y,coat.z))
				relief.set_pixel(x,y,Color(coat.w,coat.w,coat.w))
		if paint.save_png(ROOT+pattern+".png")!=OK or relief.save_png(ROOT+pattern+"_height.png")!=OK:
			quit(1)
			return
	quit()
