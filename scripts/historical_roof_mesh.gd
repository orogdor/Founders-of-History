extends RefCounted
## One bearing polygon per range, shared between the full model and the map.
## All positions are in the unscaled coordinates of the fitted house kit.
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Stock=preload("res://scripts/envelope_profiles.gd")
const Roofs=preload("res://scripts/envelope_roofs.gd")
const Kit=preload("res://scripts/envelope_kit.gd")
const Schedule=preload("res://scripts/historical_roof_profiles.gd")
const Details=preload("res://scripts/historical_roof_details.gd")
const Covers=preload("res://scripts/historical_roof_materials.gd")

class Frame:
	var wall:PackedVector2Array
	var eave:PackedVector2Array
	var planes:Array[Vector3]=[]
	var cuts:Array[Vector3]=[]
	var gutter:Array[Vector3]=[]
	var reach:float
	var ring:=false
	var pitch:float
	var fall:Vector2

static func offset(poly:PackedVector2Array,by:float) -> PackedVector2Array:
	if by<.001:return poly
	var expanded:=Geometry2D.offset_polygon(poly,by,Geometry2D.JOIN_MITER)
	return expanded[0] if expanded.size()==1 else poly

# A complete end of a wing may abut a longer hall; its rake boards stop
# there. Side-by-side storage bays share the bearing AND a valley gutter.
static func joint_cuts(frame:Frame,p:Dictionary,room:Dictionary,origin:Vector2) -> void:
	if room.type!="rect":return
	var poly:=Plan.room_polygon(room)
	for side in Plan.edges(poly):
		var length:float=side.a.distance_to(side.b)
		if length<1.:continue
		var axis:Vector2=side.a.direction_to(side.b)
		var normal:=axis.orthogonal()
		if Geometry2D.is_polygon_clockwise(poly):normal=-normal
		for other:Dictionary in p.rooms:
			if other==room or other.type!="rect":continue
			for edge in Plan.edges(Plan.room_polygon(other)):
				var a:Vector2=edge.a-side.a
				var b:Vector2=edge.b-side.a
				if absf(a.dot(normal))>.08 or absf(b.dot(normal))>.08:continue
				var lo:=minf(axis.dot(a),axis.dot(b))
				var hi:=maxf(axis.dot(a),axis.dot(b))
				var paired:bool=p.proportionsV1.form in ["store","slips"] or p.proportionsV1.kind in ["cellar","smelter","coppermine"]
				if minf(hi,length)-maxf(lo,0.)<1.:continue
				if not paired and (lo>.08 or hi<length-.08):continue
				var line:=Vector3(normal.x,normal.y,normal.dot(origin-side.a)/Plan.PX_PER_M)
				if frame.cuts.has(line):continue
				frame.cuts.append(line)
				if paired and normal.x>.9:
					frame.gutter.append(line)

static func shape(p:Dictionary,room:Dictionary,origin:Vector2,top:float) -> Frame:
	var frame:=Frame.new()
	var section:=Stock.get_section(p.wallStyle)
	var floor_poly:=PackedVector2Array()
	for pt in Plan.room_polygon(room):floor_poly.append((pt-origin)/Plan.PX_PER_M)
	if floor_poly.size()<3:return frame
	frame.pitch=tan(deg_to_rad(Schedule.angle(p)))
	frame.reach=0. if p.get("plotRoof",false) else Schedule.overhang(p)
	frame.ring=room.type=="round"
	frame.eave=Roofs.trim_shared(offset(floor_poly,frame.reach),floor_poly,p)
	frame.wall=Roofs.trim_shared(offset(floor_poly,minf(section.head*.48,frame.reach)),floor_poly,p)
	joint_cuts(frame,p,room,origin)
	for cut in frame.cuts:
		frame.eave=Roofs.clip(frame.eave,cut)
		frame.wall=Roofs.clip(frame.wall,cut)
	if frame.eave.size()<3 or frame.wall.size()<3:return frame
	var bounds:=Rect2(frame.eave[0],Vector2.ZERO)
	for pt in frame.eave:bounds=bounds.expand(pt)
	var eave:=top+.063
	if p.roofForm=="earthenShed":
		# Fall towards a free outer edge. A pair of opposite walls leaves
		# the two remaining ends available for a projecting drain.
		for candidate:Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT]:
			if Stock.shared(p,candidate):continue
			if frame.cuts.any(func(c:Vector3):return candidate.dot(Vector2(c.x,c.y))>.9):continue
			frame.fall=candidate
			break
		if frame.fall.is_zero_approx():frame.fall=Vector2.UP
		var slope:=-frame.fall*frame.pitch
		var low:=INF
		for pt in frame.eave:low=minf(low,pt.dot(slope))
		frame.planes.append(Vector3(slope.x,slope.y,eave+.09-low))
		return frame
	if frame.ring:return frame
	var span_x:=bounds.size.x<bounds.size.y
	if p.proportionsV1.form=="slips":span_x=true
	if Stock.attached_row(p):span_x=false
	# A wing meeting a taller wall ends in a vertical gable against it.
	# Rain falls to the sides rather than into the wall joint.
	if not Stock.attached_row(p) and p.proportionsV1.form not in ["slips","store"]:
		for cut in frame.cuts:
			if absf(cut.y)>.94 and bounds.size.x<bounds.size.y*1.6:span_x=true
			if absf(cut.x)>.94 and bounds.size.y<bounds.size.x*1.6:span_x=false
	var hip:bool=p.roofForm=="hip" and frame.cuts.is_empty() and not Stock.attached_row(p)
	if span_x or hip:
		frame.planes.append(Vector3(frame.pitch,0.,eave-bounds.position.x*frame.pitch))
		frame.planes.append(Vector3(-frame.pitch,0.,eave+bounds.end.x*frame.pitch))
	if not span_x or hip:
		frame.planes.append(Vector3(0.,frame.pitch,eave-bounds.position.y*frame.pitch))
		frame.planes.append(Vector3(0.,-frame.pitch,eave+bounds.end.y*frame.pitch))
	return frame

# A conical cap has no common UV axis. Unroll each triangle using the
# slant height and its real arc along the timber ring.
static func cone(model:Node3D,frame:Frame,top:float,density:Vector2) -> bool:
	var middle:=Vector2.ZERO
	for pt in frame.eave:middle+=pt/frame.eave.size()
	var rise:=frame.pitch*middle.distance_to(frame.eave[0])
	var apex:=Roofs.position(middle,top+.085+rise)
	var st:=Roofs.new_surface(model.roof_surface_material())
	var belt:=Kit.new()
	var run:=0.
	for i in frame.eave.size():
		var a:=Roofs.position(frame.eave[i],top+.085)
		var b:=Roofs.position(frame.eave[(i+1)%frame.eave.size()],top+.085)
		var w:=a.distance_to(b)
		var h:=a.lerp(b,.5).distance_to(apex)
		model.emit_roof_triangle(st,[a,b,apex],[Vector2(run,0)*density,Vector2(run+w,0)*density,Vector2(run+w*.5,-h)*density])
		Roofs.member(belt,"Heartwood",a,b,.21,.139)
		run+=w
	Roofs.finish(model,st,"RoofDeck",true)
	belt.install(model,"RoofCarpentry",model.texture_variant)
	return true

static func build(model:Node3D,p:Dictionary,room:Dictionary,top:float,dress_walls:=false) -> bool:
	var frame:=shape(p,room,model.origin,top)
	if frame.eave.size()<3 or frame.wall.size()<3:return false
	var scale_m:=Schedule.scale_of(p)
	var density:=Covers.density(p)
	if frame.ring:return cone(model,frame,top,density)
	if frame.planes.is_empty():return false
	var label:="PlotRoof" if p.get("plotRoof",false) else "RoofDeck"
	if not Roofs.deck(model,frame.eave,frame.planes,label,density,scale_m):return false
	var section:=Stock.get_section(p.wallStyle)
	var age:=int(p.proportionsV1.age)
	var parts:=Kit.new()
	if p.get("build")!="open":
		var facing:=preload("res://scripts/wall_craft_gable.gd").new(p,model.texture_variant) if dress_walls else null
		Roofs.close_sides(model,p,frame.wall,frame.planes,top,[],facing)
		Roofs.gables(parts,frame.wall,frame.planes,p,section,top,age)
	else:
		Details.trusses(parts,p,frame,top)
	if p.roofForm=="earthenShed":Details.terrace(model,parts,p,frame)
	Details.vents(model,parts,p,frame)
	Details.summer_shade(model,parts,p,frame,room)
	Details.shared_gutters(parts,frame)
	Details.lofts(model,parts,p,frame,room)
	Roofs.verge(parts,frame.eave,frame.planes,p,section,frame.reach,age,frame.cuts)
	Roofs.ridges(parts,frame.eave,frame.planes,p.roofMat)
	parts.install(model,"RoofCarpentry",model.texture_variant)
	return true

# Four complete ranges. Reject partial courts and editor-altered junctions
# before raising the shorter walls to a common wall plate.
static func court_rects(p:Dictionary)->Array[Rect2]:
	var empty:Array[Rect2]=[]
	if not Schedule.enabled(p) or p.proportionsV1.form!="cloister" or p.rooms.size()!=4 or p.roofForm not in ["gable","hip"] or p.get("upper") is Dictionary:return empty
	var bays:Array[Rect2]=[]
	for room:Dictionary in p.rooms:
		if room.type!="rect":return empty
		var r:=Rect2(Plan.point(room.a),Plan.point(room.b)-Plan.point(room.a)).abs()
		if minf(r.size.x,r.size.y)<1.:return empty
		bays.append(r)
	var outer:=bays[0].merge(bays[3])
	var inside:=Rect2(Vector2(bays[1].end.x,bays[0].end.y),Vector2.ZERO)
	inside.end=Vector2(bays[2].position.x,bays[3].position.y)
	if minf(inside.size.x,inside.size.y)<2.1*Plan.units_per_m(p):return empty
	for i in [0,3]:
		if absf(bays[i].position.x-outer.position.x)>.05 or absf(bays[i].end.x-outer.end.x)>.05:return empty
	for i in [1,2]:
		if absf(bays[i].position.y-inside.position.y)>.05 or absf(bays[i].end.y-inside.end.y)>.05:return empty
	if absf(bays[1].position.x-outer.position.x)>.05 or absf(bays[2].end.x-outer.end.x)>.05:return empty
	return [outer,inside]

static func corners(r:Rect2)->PackedVector2Array:
	return PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])

# Paired trapezoids give each wing an outside hip and an inside valley.
# Adjacent ranges use exactly the same three corner vertices. Vary pitch
# with the bay depth so all four ridges meet at one height.
static func court(model:Node3D,p:Dictionary,rects:Array[Rect2],top:float)->void:
	var reach:=0. if p.get("plotRoof",false) else Schedule.overhang(p)
	var fit:=Schedule.scale_of(p)
	var outer:=corners(rects[0].grow(reach*Plan.PX_PER_M))
	var inner:=corners(rects[1].grow(-reach*Plan.PX_PER_M))
	var ridge:=PackedVector2Array()
	for i in 4:
		outer[i]=(outer[i]-model.origin)/Plan.PX_PER_M
		inner[i]=(inner[i]-model.origin)/Plan.PX_PER_M
		ridge.append(outer[i].lerp(inner[i],.5))
	var y:=top+.063
	var rise:=((outer[2]-outer[0])-(inner[2]-inner[0])).dot(Vector2.ONE)*.125*tan(deg_to_rad(Schedule.angle(p)))
	var kit:=Kit.new()
	var density:=Covers.density(p)
	for i in 4:
		var j:=(i+1)%4
		var r:=Roofs.position(ridge[i],y+rise)
		var next:=Roofs.position(ridge[j],y+rise)
		Roofs.member(kit,"Heartwood",r,next,.142/fit,.18/fit)
		var f:=Frame.new()
		for ring:PackedVector2Array in [outer,inner]:
			var edge:=ring[i].direction_to(ring[j])
			var normal:=-edge.orthogonal() if ring==outer else edge.orthogonal()
			f.pitch=rise/normal.dot(ridge[i]-ring[i])
			var grad:=normal*f.pitch
			var plane:=Vector3(grad.x,grad.y,y-grad.dot(ring[i]))
			f.planes.append(plane)
			var slope:=PackedVector2Array([ring[i],ring[j],ridge[j],ridge[i]])
			var planes:Array[Vector3]=[plane]
			Roofs.deck(model,slope,planes,"RoofDeck",density,fit)
			# A recessed timber plate closes the gap below the overhang.
			var inset:=maxf(0.,reach-.10/fit)
			var depth:=.08+f.pitch*inset
			var start:=ring[i]+normal*inset
			var end:=ring[j]+normal*inset
			var trim:=inset if ring==outer else -inset
			Roofs.member(kit,"Heartwood",Roofs.position(start+edge*trim,top+depth*.5),Roofs.position(end-edge*trim,top+depth*.5),depth+.016,.16/fit)
			var corner:=Roofs.position(ring[i],y)
			Roofs.member(kit,"Heartwood",corner,Roofs.position(ring[j],y),.22/fit,.145/fit)
			Roofs.member(kit,"Heartwood" if ring==outer else "PressedSteel",corner,r,.094/fit,.123/fit)
		if i==0:
			for pt in Plan.room_polygon(p.rooms[0]):f.wall.append((pt-model.origin)/Plan.PX_PER_M)
			f.eave=f.wall
			Details.lofts(model,kit,p,f,p.rooms[0])
	kit.install(model,"RoofCarpentry",model.texture_variant)
