extends SceneTree
## Repeatable geometry checks. Optional argument is the sample count per house type.
const Sites=preload("res://scripts/house_site_plans.gd")
const Lots=preload("res://scripts/house_free_lot.gd")
const Court=preload("res://scripts/household_courtyards.gd")
const Streets=preload("res://scripts/historical_town_patterns.gd")
var failures:=0
var checks:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if ok:return
	failures+=1
	if failures<=10:push_error(what)

func _initialize()->void:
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
