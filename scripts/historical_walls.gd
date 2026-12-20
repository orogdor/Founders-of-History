extends RefCounted
## Dress only exposed wall solids. The structural core, room plan, reveals,
## paths and parcel fit remain the responsibility of the house model.
const WallPanel=preload("res://scripts/wall_craft_panel.gd")
const Batch=WallPanel.Batch
const Stones=preload("res://scripts/wall_craft_masonry.gd")
const Timber=preload("res://scripts/wall_craft_timber.gd")
const Scale=preload("res://scripts/historical_roof_profiles.gd")
const WASH={
	"aegeanPlaster":"e1c497","aegeanBlue":"88a6a8","aegeanFrieze":"e9cfa2","aegeanRed":"b95335",
	"romanStucco":"e1c49b","romanRed":"b75034","romanMosaic":"e6cfa4","plaster":"e3d1a7",
	"medievalLime":"e4c990","halftimber":"e6d0a6","clay":"c38f5b","fresco":"e6b987",
	"prestigePlaster":"f0d7b1","weave":"ab834d"
}
var batch:=Batch.new()
var age:int
var fit:float
var upper:bool

func _init(plan:Dictionary,era:int,variation:int) -> void:
	fit=Scale.scale_of(plan)
	age=era
	upper=plan.get("upperLevel",false)
	batch.upper=upper
	batch.seed_tone=fposmod(variation*.325+str(plan.id).hash()*.367+(.286 if upper else .0),1.)

func install(parent:Node3D) -> void:
	batch.install(parent)

func draw(span:Dictionary,a:Vector3,b:Vector3,thickness:float,low:float,high:float) -> void:
	var f:=WallPanel.new(batch,span,a,b,thickness,fit,low,high)
	if f.width<.013 or f.high-f.low<.009:return
	if upper and (low==0. or span.get("type","")=="door"):floor_edge(f)
	inner_finish(f)
	if f.style in Stones.BONDS:
		Stones.draw(f,f.style,f.low,f.high)
		return
	if f.style in Timber.BOARDS:
		var start:=f.low
		if not upper and f.style in ["plank","norseTimber","norsePaint"] and f.low<.25:
			start=minf(.25,f.high)
			Stones.draw(f,"stone",f.low,start)
		if f.high-start>.008:Timber.boards(f,start)
		return
	if not f.style in WASH:return
	var half_timber:=f.style in ["medievalLime","halftimber"]
	# Timber and earth are kept clear of splash water on rubble feet.
	var start:=f.low
	if not upper and f.low<.26 and f.high>.27 and not f.style=="weave":
		var plinth:=minf(f.high,.268 if age==3 else .223)
		Stones.draw(f,"stone",f.low,plinth)
		start=plinth
	if f.high-start<.009:return
	if f.style=="weave":
		# The interlaced rods already project through the earthen backing.
		f.flat(0.,start,f.width,f.high,.006,Color(WASH.weave),Batch.LIME)
		Timber.rail(f,f.high-.041,.082,.004,.086,Timber.OAK)
		return
	render_wash(f,start)
	if half_timber:Timber.frame(f,start)
	elif age==1:
		var strip:=Color("406d79") if f.style in ["aegeanRed","aegeanBlue"] else Color("973626")
		Timber.rail(f,f.top-.092*fit,.139*fit,.008,.047,strip,Batch.LIME)
		Timber.rail(f,f.top-.184*fit,.033*fit,.01,.036,Color("eed49f"),Batch.LIME)
		if f.high-start>.59 and f.width>.32 and not f.opening:
			if f.left_end:Timber.post(f,.064,start,f.high,.128,.062,Timber.HEART)
			if f.right_end:Timber.post(f,f.width-.064,start,f.high,.128,.062,Timber.HEART)
	elif age==2:
		if f.style in ["clay","plaster"]:
			Timber.rail(f,f.top-.044,.088,.012,.049,Timber.OAK)
			return
		var red:=Color("a83f29") if f.style!="romanRed" else Color("81402a")
		var base:=minf(.65*fit,f.top*.38)
		if start<base:
			f.flat(0.,start,f.width,minf(base,f.high),.025,red,Batch.LIME)
			Timber.rail(f,base,.038,.019,.042,Color("d79d49"),Batch.LIME)
			Timber.rail(f,base+.041,.032,.016,.034,Color("753824"),Batch.LIME)
		Timber.rail(f,f.top-.08,.12,.012,.055,Color("dbc298"),Batch.STONE)
		Timber.rail(f,f.top-.166,.038,.012,.034,red,Batch.LIME)
		if f.width>.32 and not f.opening and f.high-start>.91:
			if f.left_end:anta(f,0.,start)
			if f.right_end:anta(f,1.,start)
			if f.style in ["romanRed","romanMosaic","prestigePlaster","fresco"] and f.width>1.16:
				painted_panels(f,base+.14,f.top-.27)
	elif f.high-start>.28:Timber.rail(f,f.top-.067,.134,.009,.071,Timber.OAK)

# Hand-laid render, slightly proud between float strokes. Use the same
# function on adjoining panels so the surface doesn't reset under windows.
func render_wash(f:WallPanel,lo:float) -> void:
	var tone:=f.colour(Color(WASH[f.style]),.93+.087*batch.seed_tone)
	var columns:=maxi(1,ceili(f.width/.61))
	var rows:=maxi(1,ceili((f.high-lo)/.42))
	for i in columns:
		for j in rows:
			var pts:=PackedVector3Array()
			var uv:=PackedVector2Array()
			for q in [Vector2(i,j),Vector2(i+1,j),Vector2(i+1,j+1),Vector2(i,j+1)]:
				var x:float=f.width*q.x/columns
				var y:=lerpf(lo,f.high,q.y/rows)
				var u:=x+f.station
				var depth:=.013+.004*sin(u*3.47+y*3.03)+.004*cos(u*1.93-y*7.37)
				pts.append(f.vertex(x,y,depth))
				uv.append(f.phase+Vector2(u,y))
			batch.face(pts,uv,f.out,tone,Batch.LIME)

func floor_edge(f:WallPanel) -> void:
	var stone:=f.style in Stones.BONDS
	var colour:=Color("ac9572") if stone else Timber.HEART
	var material:=Batch.STONE if stone else Batch.WOOD
	# Match the floor-link offset. This also covers the wall beneath a
	# door on the upper floor without raising a threshold in the opening.
	var y:=-.146*fit
	f.flat(0.,y,f.width,0.,0.,colour,material)
	f.beam(Vector2(0.,y*.5),Vector2(f.width,y*.5),-y,0.,.068,colour,material)
	var points:=PackedVector3Array()
	var coords:=PackedVector2Array()
	for q in [Vector2(0.,0.),Vector2(f.width,0.),Vector2(f.width,-2.*f.foot),Vector2(0.,-2.*f.foot)]:
		points.append(f.vertex(q.x,y,q.y))
		coords.append(q+f.phase)
	batch.face(points,coords,Vector3.DOWN,colour,material)

# Inside a doorway the return should lead into the same building.
# Interior faces have a thin lime wash, a dado or a lining of boards.
# Keep all of this shallower than existing skirting and window reveals.
func inner_finish(f:WallPanel) -> void:
	f.reverse_side()
	if f.style in Timber.BOARDS:
		if f.style in ["wood","stave","bamboo"]:
			f.flat(0.,f.low,f.width,f.high,.003,Color("4e3424"),Batch.WOOD)
		else:
			var boards:=maxi(1,roundi(f.width/.248))
			var w:=f.width/boards
			for i in boards:
				var tint:=f.colour(Color("a4774d"),.87+.21*f.noise(i+42.))
				f.flat(w*i,f.low,w*(i+1)-.008,f.high,.006,tint,Batch.WOOD)
	elif f.style!="weave":
		var wash:Color=Color("dfc8a9") if age!=1 else Color("dac19c")
		if f.style in ["turf","clay","mudbrick"]:wash=Color("bb8e62")
		elif f.style in ["stone","medievalMasonry","cyclopean","aegeanStone"]:
			wash=Color("bcaa90")
		f.flat(0.,f.low,f.width,f.high,.005,wash,Batch.LIME)
		var base:=minf(f.top*.29,.61)
		if f.low<base:
			var red:=age==2 and f.style in ["romanStucco","romanMosaic","romanRed"]
			var tint:=Color("92462e") if red else f.colour(wash,.78)
			f.flat(0.,f.low,f.width,minf(base,f.high),.009,tint,Batch.LIME)
			Timber.rail(f,base,.038,.004,.018,Color("b17a44") if red else Timber.OAK)
	f.reverse_side()

# A shallow corner pier returning around the two faces of a Roman house.
func anta(f:WallPanel,side:float,lo:float) -> void:
	var w:=minf(.153,f.width*.34)
	var centre:=lerpf(w*.5,f.width-w*.5,side)
	var stone:=Color("c7af86")
	f.beam(Vector2(centre,lo),Vector2(centre,f.high-.076),w,.012,.054,stone,Batch.STONE)
	for y in [lo+.051,f.high-.122]:
		var a:=lerpf(0.,f.width-w-.055,side)
		f.beam(Vector2(a,y),Vector2(a+w+.055,y),.098,.009,.071,Color("dac098"),Batch.STONE)

func painted_panels(f:WallPanel,lo:float,hi:float) -> void:
	if hi-lo<.44:return
	var count:=clampi(roundi(f.width/1.53),1,10)
	var step_:=(f.width-.48)/count
	var light:=Color("ebcc8d")
	var dark:=Color("7e3929") if f.style!="romanRed" else Color("492b24")
	for i in count:
		var x0:=.281+i*step_
		var x1:=x0+step_-.082
		var ink:=light if f.style=="romanRed" else dark
		f.flat(x0,lo,x1,hi,.022,ink,Batch.LIME,Batch.EDGE)
		f.flat(x0+.022,lo+.021,x1-.022,hi-.021,.026,Color(WASH[f.style]),Batch.LIME,Batch.EDGE)
		var centre:=Vector2((x0+x1)*.5,(lo+hi)*.5)
		var half:=minf(.108,step_*.14)
		var delta:=Vector2(half,half)
		f.beam(centre-delta,centre+delta,2.*half,.022,.042,ink,Batch.LIME,Batch.EDGE)
		f.peg(centre,half*.32,.043,true)
