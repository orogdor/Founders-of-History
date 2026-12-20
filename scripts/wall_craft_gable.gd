extends "res://scripts/wall_craft_batch.gd"
## Replace the patterned end-wall surface, retaining the existing roof
## visibility group. Clip the courses of masonry and individual boards to
## the actual roof planes. Shared returns receive no projecting pieces.
const WallPanel=preload("res://scripts/wall_craft_panel.gd")
const Craft=preload("res://scripts/historical_walls.gd")
var fit:float
var ceiling:Plane
var style:String
var plan:Dictionary

func _init(p:Dictionary,variation:int) -> void:
	var source:=Craft.new(p,int(p.proportionsV1.age),variation)
	fit=source.fit
	upper=source.upper
	seed_tone=source.batch.seed_tone
	style=p.wallStyle
	plan=p

func fill(a:Vector2,b:Vector2,normal:Vector2,low:float,left:float,right:float,fall:=0.) -> void:
	var x:=Vector3(a.x,0.,a.y)
	var y:=Vector3(b.x,0.,b.y)
	var axis:=x.direction_to(y)
	var width:=x.distance_to(y)
	var top:=maxf(left,right)
	if width<.0005 or top-low<.0005:return
	var outward:=Vector3(normal.x,0.,normal.y)
	var span:={"a":a,"b":b,"craft_edge":[a,b],"craft_normal":outward,"top":top,"finish":style}
	var f:=WallPanel.new(self,span,x,y,0.,fit,low,top)
	ceiling=Plane((Vector3.UP-axis*((right-left)/width)+outward*fall).normalized(),x+Vector3.UP*left)
	var timber:=style in Craft.Timber.BOARDS
	var masonry:=style in Craft.Stones.BONDS
	var colour:=Color("64432d") if timber else Color("85725d") if masonry else Color(Craft.WASH.get(style,"d7bf9c"))
	f.flat(0.,f.low,f.width,f.high,0.,colour,WOOD if timber else STONE if masonry else LIME)
	if WallPanel.Profiles.shared(plan,normal) or f.high-f.low<.088 or f.width<.075:return
	if masonry and f.high-f.low>.19:
		Craft.Stones.draw(f,style,f.low,f.high)
	elif timber:
		# Lighter upright boarding above a log wall. Its grain follows
		# the ridge posts, including on irregular or stepped gables.
		var pitch:=.205
		var tint:=Color(Craft.Timber.BOARDS[style])
		var first:=floori(f.station/pitch)
		var last:=ceili((f.station+f.width)/pitch)
		for index in range(first,last):
			var x0:=maxf(0.,pitch*index-f.station+.003)
			var x1:=minf(f.width,pitch*(index+1)-f.station-.003)
			if x1-x0<.012:continue
			var mid:=(x0+x1)*.5
			var beam:=f.colour(tint,.81+f.noise(index+47.)*.26)
			f.beam(Vector2(mid,f.low),Vector2(mid,f.high),x1-x0,0.,.031,beam)
	elif masonry:
		f.flat(0.,f.low,f.width,f.high,.001,Color(Craft.Stones.BONDS[style][3]),STONE)
	elif style in ["medievalLime","halftimber"]:
		Craft.Timber.rail(f,f.low+.057,.114,0.,.053,Craft.Timber.HEART)

# Sutherland-Hodgman in the model's own coordinate system. Interpolate
# the unwrapped UV at each intersection to keep the grain in scale.
func face(vertices:PackedVector3Array,coords:PackedVector2Array,out:Vector3,tint:Color,kind:int,level:=BODY) -> void:
	var points_in:=PackedVector3Array()
	var tex:=PackedVector2Array()
	var previous:=vertices.size()-1
	var before:=ceiling.distance_to(vertices[previous])+.0008
	for i in vertices.size():
		var now:=ceiling.distance_to(vertices[i])+.0008
		if (before<0. and now>0.) or (before>0. and now<0.):
			var ratio:=before/(before-now)
			points_in.append(vertices[previous].lerp(vertices[i],ratio))
			tex.append(coords[previous].lerp(coords[i],ratio))
		if now<=0.:
			points_in.append(vertices[i])
			tex.append(coords[i])
		before=now
		previous=i
	if points_in.size()>=3:super.face(points_in,tex,out,tint,kind,level)
