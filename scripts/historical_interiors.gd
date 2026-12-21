extends RefCounted
## Fit usable rooms to a measured shell. Furniture is never scaled with
## the ground plan. Locations in a room are fractions of that bay, exterior
## stations below use absolute clearances from the door and the roof line.
const Medieval=preload("res://scripts/medieval_ranges.gd")
const Geo=preload("res://scripts/house_plan_geometry.gd")

static func set_out(builder,room:Rect2,group:Array)->void:
	for item:Array in group:
		builder.put(item[0],room.position+room.size*Vector2(item[1],item[2]))

static func barrack(builder,r:Rect2)->void:
	var count:int=builder.survey.cells
	var half:float=r.size.x*.5
	var corridor:=minf(1.95,r.size.x*.24)
	var depth:=r.size.y/count
	for side:float in [-1.,1.]:
		var inner:=r.position.x+half+side*corridor*.5
		var outer:=r.position.x+half+side*half
		var left:=minf(inner,outer)
		builder.p.inner.append({"a":builder.point(Vector2(inner,r.position.y)),"b":builder.point(Vector2(inner,r.end.y))})
		for i in count:
			var z:=r.position.y+depth*i
			if i>0:builder.p.inner.append({"a":builder.point(Vector2(inner,z)),"b":builder.point(Vector2(outer,z))})
			builder.p.openings.append({"group":"inner","type":"door","style":"plank","point":builder.point(Vector2(inner,z+depth*.58))})
			var cell:=Rect2(left,z,absf(outer-inner),depth)
			set_out(builder,cell,[["norseSleepingBench" if builder.age==3 else "bed",.26 if side<0 else .74,.49],["chest",.72 if side<0 else .28,.21]])
	builder.put("spears",Vector2(r.position.x+.8,r.end.y+.72))
	builder.put("periodGuard",Vector2(r.end.x-.85,r.end.y+.72))

static func teach(builder,room:Rect2)->void:
	var count:=maxi(1,floori((room.size.y-1.6)/1.77))
	for side:float in [.24,.76]:
		for i in count:
			var at:=room.position+Vector2(room.size.x*side,1.42+1.77*i)
			builder.put("desk" if builder.age>1 else "table",at)
			builder.put("bench",at+Vector2(0,.68))
	builder.put("clayTablet" if builder.age==1 else "periodWriting",room.position+Vector2(room.size.x*.5,.71))

static func storage(builder)->void:
	var stock:Array=["storagePithos","storagePithos","grain","storagePithos"] if builder.age==1 else ["crate","barrel","grain","jar"]
	for bay:Rect2 in builder.parts:
		var count:=clampi(floori((bay.size.y-1.2)/1.48),2,8)
		for edge:float in [-1.,1.]:
			var x:=bay.get_center().x+(bay.size.x*.5-.68)*edge
			for i in count:
				var z:=bay.position.y+(bay.size.y-.82)*(i+.5)/count
				builder.put(stock[i%stock.size()],Vector2(x,z))
		if builder.kind=="warehouse":builder.put("bronzeCargo" if builder.age==1 else "crate",bay.position+Vector2(.6,bay.size.y+.85))

static func records(builder,bay:Rect2)->void:
	for x:float in [.17,.83]:
		for i in maxi(1,floori(bay.size.y/2.5)):
			builder.put("shelf" if builder.age==1 else "bookshelf",bay.position+Vector2(bay.size.x*x,1.19+i*2.5))

static func arrange(builder)->bool:
	var kind:String=builder.kind
	var age:int=builder.age
	var r:Rect2=builder.parts[0]
	if builder.survey.has("beds"):
		Medieval.beds_along_wall(builder,r,builder.survey.beds)
		return true
	if builder.survey.get("shaft",false):
		Medieval.shaft_house(builder)
		return true
	if builder.survey.has("cells"):
		barrack(builder,r)
		return true
	match kind:
		"coal":
			# Wood in, charcoal out. Keep the burning mound off the timber
			# floor, at the end of the apron opposite the dry log stacks.
			set_out(builder,r,[["logs",.29,.21],["logs",.68,.22],["tools",.71,.64]])
			builder.put("coalPile",Vector2(r.position.x+.29,r.end.y+3.53))
			builder.put("basket",Vector2(r.end.x+.37,r.end.y+1.67))
			return true
		"nitrate":
			# A coopered workroom with water in the yard. There is no pit.
			set_out(builder,r,[["barrel",.12,.25],["barrel",.24,.25],["bench",.74,.65],
				["workbench",.75,.28],["jar",.88,.62],["shelf",.47,.12]])
			builder.put("periodWaterStand",Vector2(r.end.x+.12,r.end.y+1.41))
			builder.put("barrel",Vector2(r.position.x+.62,r.end.y+1.98))
			return true
		"farm":
			if not builder.survey.get("crossroom",false):return false
			# The two smaller rooms share the rear half. One opens to the
			# hall, one to the other room, keeping a continuous passage.
			var back:=Rect2(r.position,Vector2(r.size.x,r.size.y*.496))
			Medieval.split_lengthwise(builder,back,.51)
			var partition:Dictionary=builder.p.openings[0]
			partition.point.x=builder.point(r.position+r.size*Vector2(.29,.49)).x
			set_out(builder,r,[["bed",.14,.28],["bench",.4,.15],["grain",.83,.33],["chest",.78,.13],
				["norseHearth",.23,.74],["table",.73,.69],["bench",.73,.76],["barrel",.87,.91]])
			builder.put("hay",Vector2(r.position.x+.8,r.end.y+2.35))
			builder.put("trough",Vector2(r.end.x-1.6,r.end.y+1.57))
			builder.put("periodGarden",Vector2(r.end.x+1.39,r.end.y-2.4))
		"house":
			if builder.survey.has("roomsAcross") and not builder.p.inner.is_empty():
				set_out(builder,r,[["norseSleepingBench",.17,.23],["chest",.15,.82],["bench",.33,.75],
						["norseHearth",.87,.34],["table",.63,.24],["basket",.9,.8],["jar",.54,.12]])
				builder.put("periodGarden",Vector2(r.position.x+1.41,r.position.y-2.21))
				return true
			if builder.parts.size()!=1 or builder.p.inner.is_empty() or not builder.survey.has("partition"):return false
			# Rear sleeping place faces the common room across a single door.
			var split:float=builder.survey.partition
			var rear:=Rect2(r.position,Vector2(r.size.x,split))
			var common:=Rect2(r.position+Vector2(0,split),r.size-Vector2(0,split))
			set_out(builder,rear,[["norseSleepingBench" if age==3 else "bed",.23,.47],["chest",.78,.26],["basket",.78,.69]])
			set_out(builder,common,[["norseHearth" if age==3 else "fire",.21,.23],["table",.73,.45],["bench",.74,.65],["jar",.17,.77]])
		"merchant_house","taberna":
			if age!=3:return false
			set_out(builder,r,[["barrel",.18,.14],["barrel",.8,.14],["shelf",.75,.28],
					["desk" if kind=="merchant_house" else "table",.24,.71],["bench",.24,.8],["table",.79,.67],["bench",.79,.75]])
			builder.put("signpost",Vector2(r.end.x-.49,r.end.y+.86))
			builder.put("barrel",Vector2(r.end.x-.54,r.end.y+1.68))
		"windmill":
			builder.put("post",r.get_center())
			set_out(builder,r,[["millstone",.73,.52],["grain",.21,.38],["basket",.25,.68],["quern",.52,.23]])
			builder.put("millSails",Vector2(r.get_center().x,r.end.y+1.05))
			builder.put("grain",Vector2(r.position.x+.5,r.end.y+1.76))
		"watermill":
			set_out(builder,r,[["millstone",.76,.46],["millstone",.55,.46],["grain",.21,.29],["periodFlour",.35,.17],["basket",.18,.72]])
			builder.put("waterwheel",Vector2(r.end.x+1.,r.get_center().y))
			if builder.parts.size()==1:
				for offset:float in [.19,.33,.79]:builder.put("grain",Vector2(r.position.x+r.size.x*offset,r.end.y+1.31))
			else:
				var granary:Rect2=builder.parts[1]
				set_out(builder,granary,[["grain",.28,.19],["grain",.69,.2],["grain",.63,.69]])
				builder.put("barrel",Vector2(granary.get_center().x,granary.end.y+1.34))
		"smelter":
			if age!=3:return false
			for range_box:Rect2 in builder.parts:
				set_out(builder,range_box,[["furnace",.5,.18],["ore",.16,.41],["ingots",.84,.5],["workbench",.24,.72],["barrel",.83,.8]])
				builder.put("coalPile",Vector2(range_box.position.x+.7,range_box.end.y+1.54))
		"market":
			for i in builder.parts.size():
				var range_box:Rect2=builder.parts[i]
				var side:=range_box.size.y>range_box.size.x
				var count:=maxi(1,floori(maxf(range_box.size.x,range_box.size.y)/3.12))
				for j in count:
					var f:=(j+.5)/count
					if not side and absf(range_box.position.x+range_box.size.x*f-builder.front.x)<1.29:continue
					builder.put("stall",range_box.position+range_box.size*(Vector2(.5,f) if side else Vector2(f,.5)))
			if builder.kind=="market" and age==2:
				builder.put("marketTholos",Vector2(r.get_center().x-1.6,r.end.y+4.4))
		"tannery":
			if not builder.survey.get("vats",false):return false
			# Mau fig. 229. Paired vats follow the back wall and return
			# down one side. The floor in front of the door stays open.
			for i in 4:
				for x:float in [.39,.53,.67,.81]:
					if i>=2 and x<.66:continue
					builder.put("tanningVat",r.position+r.size*Vector2(x,.14+.19*i))
			set_out(builder,r,[["workbench",.15,.42],["hide",.18,.76],["rack",.31,.86],["barrel",.87,.88]])
		"mill":
			if age!=2:return false
			for x:float in [.23,.77]:
				for y:float in [.3,.68]:builder.put("romanMill",r.position+r.size*Vector2(x,y))
			set_out(builder,r,[["grain",.14,.91],["basket",.88,.92]])
		"hall","guildhall":
			if builder.survey.get("loft","")=="council":
				for f:float in [.33,.68,.87]:
					builder.put("stall",r.position+r.size*Vector2(f,.63))
					builder.put("crate",r.position+r.size*Vector2(f,.21))
				for f:float in [.38,.88]:builder.put("banner",Vector2(r.size.x*f,r.end.y+.47))
				return true
			var count:=clampi(floori(r.size.y/3.2),1,5)
			for side:float in [.22,.78]:
				for i in count:
					var table:=r.position+Vector2(r.size.x*side,r.size.y*(.18+.68*(i+.5)/count))
					builder.put("table",table)
					builder.put("bench",table+Vector2(0,.79))
			builder.put("fire" if age==1 else "periodSeat" if age==2 else "norseHearth",r.position+r.size*Vector2(.5,.12))
			builder.put("chest",r.position+r.size*Vector2(.1,.13))
			for x:float in [.14,.86]:
				builder.put("banner",Vector2(r.position.x+r.size.x*x,builder.box.end.y+.54))
		"warehouse","cellar":storage(builder)
		"barracks","stable","pasture":
			for i in range(maxi(2,floori(r.size.x/2.52))):
				builder.put("manger" if kind!="barracks" else "bed",r.position+Vector2(1.24+i*2.52,1.))
			if kind=="pasture":
				builder.put("trough",Vector2(r.position.x+1.45,r.end.y+2.18))
				builder.put("hay",Vector2(r.end.x-1.13,r.end.y+1.77))
			else:
				for x:float in [.16,.84]:
					builder.put("trough",r.position+r.size*Vector2(x,.74))
					builder.put("hay",r.position+r.size*Vector2(x,.49))
		"scriptorium","library":
			var count:int=builder.survey.get("desks",clampi(floori(r.size.y/2.8),1,4))
			for i in count:
				var z:=r.position.y+r.size.y*(i+.5)/count
				builder.put("desk",Vector2(r.position.x+r.size.x*.28,z))
				builder.put("bench",Vector2(r.position.x+r.size.x*.28,z+.68))
				builder.put("clayTablet" if age==1 else "scrolls",Vector2(r.position.x+r.size.x*.74,z))
				if age==3:builder.put("bookshelf",Vector2(r.end.x-.56,z+.31))
			if builder.parts.size()==1:builder.put("shelf",r.position+r.size*Vector2(.8,.08))
			for i in range(1,builder.parts.size()):records(builder,builder.parts[i])
		"study","school","academy","university":
			teach(builder,r)
			for i in range(1,builder.parts.size()):
				if builder.survey.get("peristyle",false):
					# Keep the long exercise walk beside the columns clear.
					var aisle:Rect2=builder.parts[i]
					for f:float in [.19,.51,.84]:
						builder.put("bench",aisle.position+aisle.size*Vector2(.23 if i==1 else .77,f))
				elif kind=="university" and i==3:
					set_out(builder,builder.parts[i],[["bench",.18,.4],["desk",.27,.68],["bookshelf",.81,.28]])
				elif i%2==1:records(builder,builder.parts[i])
				else:set_out(builder,builder.parts[i],[["bench",.34,.74],["desk",.32,.56],["shelf",.72,.18]])
		"chapel":
			for x:float in [.22,.78]:
				for i in maxi(1,floori(r.size.y/1.82)):
					var row:=1.35+i*1.82
					if builder.survey.get("sideEntry",false) and x<.5:
						var entry:Rect2=builder.parts[2]
						if absf(row-entry.get_center().y)<1.02:continue
					builder.put("bench",r.position+Vector2(r.size.x*x,row))
			builder.put("table",builder.parts[1].get_center())
		"inn":
			if age<3:return false
			builder.put("norseHearth",r.position+r.size*Vector2(.5,.2))
			for f:float in [.15,.34,.66,.85]:
				builder.put("table",r.position+r.size*Vector2(f,.46))
				builder.put("bench",r.position+r.size*Vector2(f,.61))
			for i in [1,2]:
				var side:Rect2=builder.parts[i]
				for j in 2:builder.put("bed",side.position+side.size*Vector2(.5,.22+j*.48))
				builder.put("barrel",Vector2(side.get_center().x,side.end.y+.89))
		"infirmary","monastery":
			for i in builder.parts.size():
				var wing:Rect2=builder.parts[i]
				if i==0:
					set_out(builder,wing,[["table",.26,.4],["bench",.26,.68],["shelf",.8,.29],["jar",.71,.38]])
				elif kind=="monastery" and i==3:
					for x:float in [.14,.31,.69,.86]:set_out(builder,wing,[["table",x,.45],["bench",x,.7]])
				else:
					for j in maxi(1,floori(wing.size.y/2.55)):
						builder.put("bed",wing.position+Vector2(wing.size.x*(.72 if i==2 else .28),1.25+j*2.55))
					builder.put("shelf",wing.position+wing.size*Vector2(.24 if i==2 else .76,.14))
		"harbor":
			# Boats are in the two covered slips. Leave the axis of the
			# projecting pier clear instead of putting both hulls on the apron.
			for i in builder.parts.size():
				var slip:Rect2=builder.parts[i]
				if i<2:builder.put("bronzeBoat" if i==0 else "bronzeBoatFrame",slip.get_center())
				set_out(builder,slip,[["workbench",.23,.12],["bronzeCargo",.78,.11],["bronzeNet",.18,.81]])
		"powdermill":
			set_out(builder,r,[["millstone",.32,.39],["tools",.69,.67]])
			set_out(builder,builder.parts[1],[["barrel",.27,.28],["barrel",.69,.27],["workbench",.72,.69]])
			builder.put("waterwheel",Vector2(r.end.x+1.,r.get_center().y))
		_:return false
	return true

# Only take the trade's outdoor equipment out of the stock kit. A narrow
# title can have fewer stations. Never bury an outdoor kiln inside the shop.
const STATIONS={
	"civic_watch_house":["periodGuard","spears"],
	"trading_post":["stall","bronzeCargo","signpost"],
	"trade_yard":["periodMarket","periodCargo","barrel"],
	"taberna":["barrel","bench"],"inn":["barrel","periodYardBench"],
	"road_depot":["roadStones","cart","signpost"],
	"cartwright":["wheelParts","cart","logs"],"siegeworkshop":["catapult","wheelParts","logs"],
	"mason":["bronzeBlocks","roadStones","stone"],"pottery_kiln":["kiln","periodPottery","jar"],
	"weaver":["clothRack","basket"],"silk_weaver":["clothRack","basket"],
	"tailor":["clothRack","basket"],"tannery":["tanningVat","rack","hide"],
	"hunter":["rack","periodDrying"],"fisher":["net","basket"],
	"lumber":["logs","periodTimber","workbench"],"forester":["saplings","logs"],
	"saw":["logs","periodTimber"],"mill":["grain","periodFlour"],"watermill":["grain","barrel"],
	"windmill":["grain","periodWillowBasket"],"bakery":["logs","breadBoard","grain"],
	"farm":["trough","grain","hay"],"dairy":["trough","barrel"],"silk_farm":["flaxRow","basket"],
	"smith":["bronzeQuenchTrough","barrel"],"bronze_foundry":["bronzeQuenchTrough","ore"],
	"smelter":["ore","coalPile"],"armor_workshop":["swords","barrel"],"master_workshop":["barrel","coalPile"],
	"coppermine":["shaft","ore","bronzeSledge"],"tinmine":["shaft","ore","basket"],
	"mine":["shaft","ore","bronzeOutcrop"],"gem_mine":["shaft","ore","bronzeOutcrop"],
	"jeweler":["signpost"]
}

static func yard_stations(builder,contents:Array)->void:
	var r:Rect2=builder.box
	var z:float=builder.yard_depth
	var m:Array=builder.survey.yard
	var role:String=builder.kind
	var stations:Array=STATIONS.get(role,[])
	if stations.is_empty():return
	# Working against the gable leaves room for a wagon or a pack animal
	# straight through the doorway. Cantilevered wings shelter this apron.
	var half:=.92
	for cut:Dictionary in builder.p.openings:
		if cut.group=="outer" and cut.type=="door":
			half=maxf(half,.5*float(cut.get("spanPx",0))/builder.px.x)
	var axis:float=builder.front.x
	var free_left:=axis-half-r.position.x+float(m[0])
	var free_right:=r.end.x+float(m[2])-axis-half
	var left_first:=free_left>=free_right
	var used:Array[Rect2]=[]
	var sizes:Dictionary=preload("res://data/house_editor_catalog.json").data.itemSizes
	for item:String in stations:
		var props:Array=sizes.get(item,[75,75])
		var footprint:Vector2=Vector2(props[0],props[1])/builder.px
		var radius:=footprint*.5+Vector2(.16,.18)
		var placed:=false
		for left:bool in [left_first,not left_first]:
			if radius.x*2.>(free_left if left else free_right):continue
			var edge:float=r.position.x if left else r.end.x
			var pad:float=m[0] if left else m[2]
			var x:=edge+(1. if left else -1.)*(radius.x-pad*.50)
			if absf(x-axis)<half+radius.x:continue
			for i in [0,1,2]:
				var distance:float=(z*.5 if i==0 else .19+radius.y if i==1 else z-radius.y-.2)
				if distance<radius.y or z-distance<radius.y:continue
				var at:=Vector2(x,r.end.y+distance)
				var occupied:=Rect2(at-radius,radius*2)
				if used.any(func(other):return other.intersects(occupied)):continue
				if role in ["windmill","watermill"] and absf(x-axis)<1.9:continue
				var ix:=contents.find_custom(func(o):return o.type==item)
				if ix<0 and item not in ["logs","ore","basket","grain","barrel","periodYardBench","swords","signpost"]:break
				builder.put(item,at,contents.pop_at(ix) if ix>=0 else {})
				used.append(occupied)
				placed=true
				left_first=not left
				break
			if placed:break

static func garden_edges(builder)->void:
	var kind:String=builder.kind
	if kind not in ["farm","dairy","monastery","library","infirmary","guildhall","merchant_house","trade_yard","silk_farm","inn","academy","university","tannery","stable","school","keep","forester"]:return
	var line:Array=builder.p.yard
	var masonry:bool=kind in ["monastery","merchant_house","library","keep","university","guildhall","academy"] and builder.age>=2
	for i in line.size():
		if i==4:
			# Cut the entrance out of the front line, even on a narrow
			# ramp or the short arm of an L-shaped house.
			var a:=Geo.point(line[5])
			var b:=Geo.point(line[4])
			var gate:float=builder.point(builder.front).x
			var clearance:float=(1.87 if kind in ["trade_yard","inn","stable"] else 1.52)*builder.px.x
			for pair in [[a,Vector2(gate-clearance,a.y)],[Vector2(gate+clearance,b.y),b]]:
				if pair[1].x-pair[0].x>builder.px.x*.5:
					builder.p.fences.append({"kind":"stoneLine" if masonry else "rail","a":Geo.dict_point(pair[0]),"b":Geo.dict_point(pair[1])})
		else:
			builder.p.fences.append({"kind":"stoneLine" if masonry else "rail","a":line[i].duplicate(),"b":line[(i+1)%line.size()].duplicate()})

# Larger rooms can have a deep internal court, while the strip of land
# facing the street remains narrow. Place furniture in the open space
# enclosed by the wings first. Leave the cross aisles at the doors free.
const COURT_USES={
	"house":["basket","jar"],"civic_watch_house":["spears","bench"],"hunter":["rack","basket"],
	"cellar":["jar","barrel"],"market":["basket","jar"],"tannery":["rack","barrel"],
	"mill":["grain","basket"],"study":["bench","periodWaterStand"],
	"academy":["periodGarden","bench"],"university":["bench","periodGarden"],
	"scriptorium":["bench","jar"],"library":["periodGarden","bench"],
	"monastery":["periodGarden","periodGarden","bench","bench"],
	"stable":["trough","hay"],"merchant_house":["periodGarden","bench"],
	"school":["bench","periodWaterStand"],"keep":["banner","spears"],
	"chapel":["bench","jar"],"harbor":["bronzeCargo","bronzeNet","basket"]
}

static func court_equipment(builder)->void:
	var items:Array=COURT_USES.get(builder.kind,[])
	if items.is_empty():return
	var p:Dictionary=builder.p
	var bounds:Rect2=builder.box
	var opening:Rect2=Rect2(Vector2(bounds.position.x,bounds.end.y),Vector2(bounds.size.x,builder.yard_depth))
	if builder.form in ["court","cloister"] and builder.parts.size()>=3:
		var left:Rect2=builder.parts[1]
		var right:Rect2=builder.parts[2]
		opening=Rect2(Vector2(left.end.x,left.position.y),Vector2(right.position.x-left.end.x,minf(left.size.y,right.size.y)))
	elif builder.form=="stalls" and builder.parts.size()==2:
		var far:Rect2=builder.parts[0]
		var near:Rect2=builder.parts[1]
		opening=Rect2(Vector2(far.position.x,far.end.y),Vector2(far.size.x,near.position.y-far.end.y))
	if builder.kind=="monastery" and minf(opening.size.x,opening.size.y)>=9.:
		# Divide the garth around the two crossing paths, with beds and
		# shade on the inside. Keep the four door approaches clear.
		for x:float in [.26,.74]:
			for z:float in [.27,.73]:
				var place:=opening.position+opening.size*Vector2(x,z)
				builder.put("vegBed",place+Vector2(0.,-.56))
				builder.put("vegBed",place+Vector2(0.,.56))
		builder.put("fruitTree",opening.position+opening.size*Vector2(.14,.14))
		builder.put("well",opening.position+opening.size*Vector2(.85,.87))
		builder.put("periodYardBench",opening.position+opening.size*Vector2(.24,.86))
		return
	if builder.survey.get("peristyle",false):
		# The palaestra's prize table stood beside the pedestal across the walk.
		builder.put("table",opening.position+opening.size*Vector2(.77,.5))
		return
	if builder.kind=="house":
		if builder.age==3:return # The Vitteaux plan fits the garden beside its stair.
		items=["basket","jar"] if builder.age==1 else ["periodGarden","jar"]
	var in_front:=opening.position.y>=bounds.end.y-.001
	var clear:=.91
	var doors:Array[Vector2]=[]
	for cut in p.openings:
		if cut.type=="door" and cut.group=="outer":doors.append(Geo.point(cut.point))
	var unit:float=builder.px.x
	var sizes:Dictionary=preload("res://data/house_editor_catalog.json").data.itemSizes
	for i in items.size():
		var item:String=items[i]
		var pair:Array=sizes.get(item,[70,40])
		var half:=Vector2(pair[0],pair[1])/(unit*2.)
		if opening.size.y<half.y*2.+.24:continue
		for option in 4:
			var left_edge:=posmod(i+option,2)==0
			var x:=opening.position.x+half.x+.46 if left_edge else opening.end.x-half.x-.46
			if in_front:
				# A work bench or jar can sit beyond the wall return, in the
				# entrance yard. Stay inside the chamfer and leave cart doors clear.
				var margin:float=builder.survey.yard[0 if left_edge else 2]
				x+=(.38+minf(.97,margin*.58))*(-1. if left_edge else 1.)
			var z:=opening.position.y+opening.size.y*(.5 if opening.size.y<3.45 else .25 if posmod(i/2+option/2,2)==0 else .75)
			z=clampf(z,opening.position.y+half.y+.12,opening.end.y-half.y-.12)
			var pos:=Vector2(x,z)
			var at:=Geo.point(builder.point(pos))
			if absf(x-builder.front.x)<half.x+clear:continue
			if doors.any(func(door):return door.distance_to(at)<(half.length()+1.)*unit):continue
			if (builder.kind=="harbor" or builder.form in ["store","twin","slips","pavilion","works"]) and doors.any(func(door):return absf(door.x-at.x)<(half.x+.96)*unit):continue
			if p.get("upper") is Dictionary:
				var steps:Dictionary=p.upper.stairs
				if Geo.stair_segments(steps).any(func(leg):return at.distance_to(Geo.closest(at,leg[0],leg[1]))<(1.04+half.length())*unit):continue
			if p.items.any(func(prop):return Geo.point(prop.point).distance_to(at)<(half.length()+.84)*unit):continue
			builder.put(item,pos)
			break
