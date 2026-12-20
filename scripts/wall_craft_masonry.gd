extends RefCounted
## Physical courses with a recessed mortar bed. Vertical and horizontal
## stations stay continuous across cuts made by the plan editor.
const WallPanel=preload("res://scripts/wall_craft_panel.gd")
const Batch=WallPanel.Batch
# width, height, arris depth and stone or brick colour
const BONDS={
	"stone":[.43,.235,.061,"a49b88"], "medievalMasonry":[.47,.262,.064,"ad9c84"],
	"aegeanStone":[.69,.375,.069,"b59673"],"cyclopean":[.94,.52,.082,"a59276"],
	"cutstone":[.58,.302,.044,"c9b695"],"limestone":[.66,.301,.048,"d5bea1"],
	"marble":[.76,.39,.036,"e6d9c0"],"aegeanSlab":[.64,.319,.053,"cba884"],
	"romanTravertine":[.68,.342,.048,"d4ba91"],"reticulatum":[.225,.21,.03,"ae8566"],
	"brick":[.286,.103,.028,"b46243"],"romanBrick":[.398,.09,.028,"bf7350"],
	"romanbrick":[.398,.09,.028,"b85f3e"],"mudbrick":[.441,.183,.037,"c9915a"],
	"turf":[.52,.194,.053,"92844f"]
}

static func draw(f:WallPanel,style:String,lo:float,hi:float) -> void:
	if hi-lo<.005:return
	var scheme:Array=BONDS[style]
	var tone:=Color(scheme[3])
	var coarse:=style in ["stone","medievalMasonry","aegeanStone","cyclopean","turf"]
	var bed:=tone.lerp(Color("584937"),.67 if coarse else .57)
	if style in ["romanBrick","brick","romanbrick","reticulatum"]:bed=Color("ad947b")
	f.flat(0.,lo,f.width,hi,.004,bed,Batch.MORTAR)
	if style=="reticulatum":
		diamond_net(f,tone,lo,hi)
		return
	var unit:float=scheme[0]
	var pitch:float=scheme[1]
	var joint:=minf(.01,pitch*.047)
	for row in range(floori(lo/pitch)-1,ceili(hi/pitch)+1):
		var bottom:=maxf(lo,pitch*(row+variation(f,row,coarse))+joint)
		var top:=minf(hi,pitch*(row+1+variation(f,row+1,coarse))-joint)
		if top-bottom<.024:continue
		var shift:=unit*((row%2)*.5+f.noise(4.)) - f.station
		var uneven:=unit*(.217 if coarse else .057)
		var index:=floori(-shift/unit)-1
		var left:=shift+unit*index+uneven*(2.*f.noise(row*37.1+index)-1.)
		while left<f.width:
			index+=1
			var key:=row*37.1+index
			var right:=shift+unit*index+uneven*(2.*f.noise(key)-1.)
			var x0:=maxf(0.,left+joint)
			var x1:=minf(f.width,right-joint)
			if x1-x0>.024:
				var tint:=tone.lerp(Color("897562"),f.noise(key+15.)*(.25 if coarse else .09))
				var colour:=f.colour(tint,1.+(f.noise(key+26.)-.5)*(.31 if coarse else .19))
				var thickness:float=scheme[2]*(.70+.34*f.noise(key+7.))
				var rim:=block(f,x0,x1,bottom,top,key,coarse)
				stone(f,rim,Vector2((x0+x1)*.5,(bottom+top)*.5),thickness,colour,key,coarse)
			left=right

static func variation(f:WallPanel,row:int,coarse:bool) -> float:
	if row==0:return 0.
	return (f.noise(row+56.)-.5)*(.33 if coarse else .046)

static func block(f:WallPanel,x:float,end:float,y:float,top:float,key:float,coarse:bool) -> PackedVector2Array:
	var rim:=PackedVector2Array()
	var size:=minf(end-x,top-y)
	var corners:=[Vector2(x,y),Vector2(end,y),Vector2(end,top),Vector2(x,top)]
	for i in 4:
		var p:Vector2=corners[i]
		var chip:=f.noise(key+i*4.8)
		if coarse and chip>.22:
			rim.append(p+p.direction_to(corners[(i+3)%4])*size*(.04+chip*.19))
			rim.append(p+p.direction_to(corners[(i+1)%4])*size*(.029+f.noise(key-i)*.208))
		else:rim.append(p)
	return rim

static func stone(f:WallPanel,rim:PackedVector2Array,centre:Vector2,rise:float,tone:Color,key:float,coarse:bool) -> void:
	var cap:=PackedVector2Array()
	var scale_:=.83+f.noise(key+33.)*.083 if coarse else .929
	for p in rim:cap.append(centre+(p-centre)*scale_)
	f.relief(rim,cap,.003,rise,tone,Batch.STONE,Vector2.RIGHT,f.phase+Vector2(f.station,f.noise(key)))

# Opus reticulatum. Cut the diagonal courses short at jambs and sills.
static func diamond_net(f:WallPanel,tone:Color,lo:float,hi:float) -> void:
	var boundary:=PackedVector2Array([Vector2(0,lo),Vector2(f.width,lo),Vector2(f.width,hi),Vector2(0,hi)])
	var h:=.103
	for row in range(floori(lo/h),ceili(hi/h)+1):
		var shift:=h*(row%2)-f.station
		for i in range(floori(-shift/(2*h)),ceili((f.width-shift)/(2*h))+1):
			var c:=Vector2(i*2*h+shift,row*h)
			var rim:=PackedVector2Array([c+Vector2(-.096,0),c+Vector2(0,-.096),c+Vector2(.096,0),c+Vector2(0,.096)])
			if c.x<h or c.x>f.width-h or c.y<lo+h or c.y>hi-h:
				var parts:=Geometry2D.intersect_polygons(boundary,rim)
				if parts.is_empty():continue
				rim=parts[0]
				if Geometry2D.is_polygon_clockwise(rim):rim.reverse()
				c=Vector2.ZERO
				for p in rim:c+=p
				c/=float(rim.size())
			var key:=i+row*71.
			stone(f,rim,c,.025,f.colour(tone,.82+.31*f.noise(key)),key,false)
