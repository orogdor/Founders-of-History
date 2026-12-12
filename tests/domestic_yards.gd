extends SceneTree
## Repeatable geometry checks. Optional argument is the sample count per house type.
const Sites=preload("res://scripts/house_site_plans.gd")
const Lots=preload("res://scripts/house_free_lot.gd")
const Court=preload("res://scripts/household_courtyards.gd")
const Budget=preload("res://scripts/house_family_budget.gd")
const Streets=preload("res://scripts/historical_town_patterns.gd")
var failures:=0
var checks:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if ok:return
	failures+=1
	if failures<=10:push_error(what)

func adjacent_titles()->void:
	var plan:=Sites.design("house@1",0,0)
	var nav:=LocalNavigation.new(-24,-24,49,49,func(_x,_y):return true)
	var at:=Vector2.ZERO
	var parcel:=Lots.rect_points(Rect2(-6.,-7.,12.,13.))
	var neighbour:=PackedVector2Array([Vector2(4.4,-9),Vector2(11,-9),Vector2(11,9),Vector2(3.2,9)])
	var titles:Array[PackedVector2Array]=[neighbour]
	var i:=nav.index(4.,1.)
	var straight:=PackedVector2Array()
	for mode in 5:
		if mode>0:nav.mask[i]=0
		if mode==3:nav.heat[str(i)]=5.
		if mode==4:
			nav.heat.clear()
			nav.base[i]=0
		var res:=Lots.fit(plan,at,0.,nav,titles,3.,PackedVector4Array(),0.,parcel,0.,"town",titles if mode!=1 else titles.slice(0,0))
		check(res.has("parcel"),"Title next to an angled boundary")
		if not res.has("parcel"):continue
		if mode==0:straight=res.parcel
		if mode==2:
			check(res.parcel==straight,"A neighbouring fence must not add a second jagged line")
		elif mode!=0:
			check(res.parcel!=straight,"Keep terrain, roads and unregistered obstacles clear")
		check(Geometry2D.intersect_polygons(res.parcel,neighbour).is_empty(),"No claim beyond the shared side")

func block_depths()->void:
	var blocks:=preload("res://scripts/urban_blocks.gd")
	var street:={"points":PackedVector2Array([Vector2(-30,0),Vector2(30,0)]),"key":"cross","distances":[0.,60.],"priority":3}
	var land:=Lots.rect_points(Rect2(-20,-14,40,28))
	var rural:=blocks.survey(land,[street],Vector2(100,0),Vector2.ZERO,false,Rect2())
	var centre:=blocks.survey(land,[street],Vector2.ZERO,Vector2.ZERO,false,Rect2())
	var inner:=blocks.survey(land,[street],Vector2(100,0),Vector2.ZERO,true,Rect2())
	check(not rural.is_empty() and rural.size()<centre.size(),"A village shares the same block between fewer gardens")
	check(inner.size()>=centre.size(),"The curtain overrides the distance to the market")
	for lot:Dictionary in rural:
		check(lot.urbanZone=="suburb" and lot.has("streetAddress"),"Back gardens keep their entrance")
	for lot:Dictionary in inner:
		check(lot.urbanZone!="suburb" and lot.denseRow,"No outlying garden in a walled row")

func narrow_fronts()->void:
	var unit:=Sites.Geometry.PX_PER_M/float(Sites.Fits.data["house@1"].scale[0])
	var point:=func(x:float,y:float):return Sites.Geometry.dict_point(Vector2(x,y)*unit)
	var stock:={"wood":1000.,"stone":1000.}
	var wallet:={"gold":500.}
	for extent:Vector2 in [Vector2(3.2,10.),Vector2(6.,10.),Vector2(3.,5.)]:
		var plan:=Sites.design("house@1",0,0).duplicate(true)
		plan.streetLineV1=true
		plan.lotGate=point.call(0.,0.)
		plan.yard=[point.call(-3.,0.),point.call(-3.,-extent.y),point.call(extent.x,-extent.y),point.call(extent.x,0.)]
		plan.rooms=[{"type":"rect","a":point.call(-2.4,-4.5),"b":point.call(2.4,-.66)}]
		plan.fences=[]
		var before:=hash(plan)
		var quote:={"cost":{},"fee":0.,"label":""}
		var paid:=Budget.add_courtyard_wall(quote,stock,wallet,plan)
		check(before==hash(plan),"A materials quote must not move the entrance")
		check(paid==Court.enclose(plan),"Charge only for a buildable yard")
		if extent.y<6.:
			check(not paid and quote.cost.is_empty() and quote.fee==0.,"No charge when the house fills the plot")
			continue
		check(paid and plan.fences.size()>=3,"Keep the rear garden wall on a narrow frontage")
		var length:=0.
		var gate:=0.
		for edge:Dictionary in plan.fences:
			var segment:=Sites.Geometry.point(edge.a).distance_to(Sites.Geometry.point(edge.b))/unit
			length+=segment
			if edge.kind=="gateLine":gate=segment
		check(quote.cost.stone==maxi(4,ceili(length*.4)),"Price the built wall, excluding the existing facade")
		if extent.x<4.:
			check(gate==0. and plan.lotGate==point.call(0.,0.),"Keep the original entrance between adjoining houses")
		else:
			check(gate>1.8 and gate<2.,"A smaller pedestrian gate fits the side lane")

func _initialize()->void:
	narrow_fronts()
	block_depths()
	adjacent_titles()
	var args:=OS.get_cmdline_user_args()
	var count:=12 if args.is_empty() else clampi(int(args[0]),1,5000)
	var row:={"economy":{"buildings":[{"type":"hall","x":0.,"z":0.}]}}
	check(Lots.setting(row,Vector2(12.,9.))=="first","First home starts close to the hall")
	for i in 4:row.economy.buildings.append({"type":"house","x":8.*i,"z":5.})
	check(Lots.setting(row,Vector2(11.,5.))=="town","Established frontage stays compact")
	check(Lots.setting(row,Vector2(98.,66.))=="village","Outlying garden")
	check(Lots.setting(row,Vector2(98.,66.),{"denseRow":true})=="town","Walls take precedence")
	for age in 7:
		var id:="house" if age==0 else "house@"+str(age)
		var total:=Vector3.ZERO
		for shape in 3:
			var plan:=Sites.design(id,shape,0)
			var original:=hash(plan)
			var outlines:={}
			for i in count:
				var pos:=Vector2(i%51-24,i%83-39)*1.3
				var yaw:float=deg_to_rad(float((i*37)%360))
				var areas:=[]
				var gate:=Vector2.INF
				for key in ["first","town","village"]:
					var result:=Lots.fit(plan,pos,yaw,null,[],0.,PackedVector4Array(),0.,PackedVector2Array(),0.,key)
					check(result.has("design"),"%s shape %d %d %s fit"%[id,shape,i,key])
					if result.is_empty():continue
					var home:Dictionary=result.design
					areas.append(home.lotArea)
					var poly:PackedVector2Array=result.parcel
					check(not Geometry2D.triangulate_polygon(poly).is_empty(),"Yard must be simple")
					check(absf(Lots.area(poly)-home.lotArea)<.06,"Saved title area")
					if gate.is_finite():check(gate.distance_to(result.gate)<.005,"Keep street entry %s %d #%d %s %s %s"%[id,shape,i,key,gate,result.gate])
					gate=result.gate
					check(home.rooms==plan.rooms and home.openings==plan.openings,"Do not reshape rooms when surveying garden")
					if key=="village":
						outlines[hash(home.yard)]=true
						check(Court.enclose(home),"Can build a garden wall")
						for edge in home.fences:
							if edge.kind=="gateLine":continue
							var a:=Sites.Geometry.point(edge.a)
							var b:=Sites.Geometry.point(edge.b)
							var g:=Sites.Geometry.point(home.lotGate)
							var radius:=g.distance_to(Geometry2D.get_closest_point_to_segment(g,a,b))*float(Sites.Fits.data[id].scale[0])/Sites.Geometry.PX_PER_M
							check(radius>=1.14,"Gate clearance")
				if areas.size()==3:
					check(areas[0]<areas[2] and areas[1]<areas[2],"Larger village yard")
					total+=Vector3(areas[0],areas[1],areas[2])
				check(Streets.garden_depth(age,[i],true,false)<Streets.garden_depth(age,[i],false,true),"Shorter survey inside walls")
			check(outlines.size()>=mini(4,count),"No repeated stock boundary")
			check(hash(plan)==original,"Survey does not mutate the source")
		print("LOT_MEAN ",age," ",total/(count*3.))
	print("DOMESTIC_YARDS ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
