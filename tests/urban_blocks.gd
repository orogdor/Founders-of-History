extends SceneTree

const Blocks=preload("res://scripts/urban_blocks.gd")
const Streets=preload("res://scripts/historical_streets.gd")
const Market=preload("res://scripts/land_market.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
const House=preload("res://scripts/plot_house.gd")

func adjoining_titles()->int:
	var errors:=0
	var plan:=Sites.design("house@3",0,0)
	var measured:Array[PackedVector2Array]=[]
	for zone:String in House.COVERAGE:
		for i in 2:
			var title:=Sites.FreeLot.rect_points(Rect2(i*8.,0.,8.,12.))
			var at:=Vector2(i*8.+4.,6.)
			var house:=House.draw(plan,title,at,0.,zone)
			if house.is_empty():return errors+1
			var floor:PackedVector2Array=Sites.layout_from_plan(house).floors[0]
			for j in floor.size():floor[j]+=at
			var ratio:=Sites.FreeLot.area(floor)/Sites.FreeLot.area(title)
			var range_:Vector2=House.COVERAGE[zone]
			if ratio<range_.x-.005 or ratio>range_.y+.005:errors+=1
			if zone=="centre" and i==0:
				if house.coveredPassage.size()<2:return errors+1
				var nav:=LocalNavigation.new(-10,-10,32,32,func(_x,_z):return true)
				var cells:Dictionary={}
				nav.paint_courtyard_rooms({"x":at.x,"z":at.y,"houseDesignV354":house},cells)
				if cells.size()<3:errors+=1
				for cell in cells:
					if nav.mask[cell]==0:errors+=1
				var route_mask:=nav.mask.duplicate()
				route_mask.fill(0)
				for cell in cells:route_mask[cell]=1
				var passage:=LocalNavigation.from_base_mask(nav.min_x,nav.min_z,nav.width,nav.height,route_mask)
				var door_points:=[]
				var model:Dictionary=House.Fits.data[house.id]
				var scale:=Vector2(model.scale[0],model.scale[2])/House.Geometry.PX_PER_M
				for point:Dictionary in [house.coveredPassage.front(),house.coveredPassage.back()]:
					var door:=at+(House.Geometry.point(point)-House.Geometry.point(house.modelOrigin))*scale+Vector2(model.offset[0],model.offset[2])
					door_points.append(passage.nearest({"x":door.x,"z":door.y},1))
				if door_points.has(null) or not passage.reachable(door_points[0],door_points[1]):errors+=1
				nav.rebuild([{"type":"house","x":at.x,"z":at.y,"houseDesignV354":house}],[])
				for cell in cells:
					if nav.site_mask[cell]!=0:errors+=1
			if zone=="centre":measured.append(floor)
	# A workshop can acquire the neighbouring free title without blocking
	# traffic. Listing it or moving it across an alley prevents the merger.
	var left:={"x":4.,"z":6.,"width":8.,"depth":12.,"angle":0.}
	var right:=left.merged({"x":12.},true)
	var required:=Sites.FreeLot.rect_points(Rect2(1.,2.,12.,8.))
	var bin:={Vector2i.ZERO:[left,right]}
	var joined:=Blocks.assemble(left,required,bin,func(_p):return true)
	if joined.is_empty() or absf(Sites.FreeLot.area(Market.polygon(joined))-192.)>.01:errors+=1
	if not Blocks.assemble(left,required,bin,func(p):return Sites.FreeLot.bounds(p).position.x<7.).is_empty():errors+=1
	right.x+=1.
	if not Blocks.assemble(left,required,bin,func(_p):return true).is_empty():errors+=1
	var common:=0.
	for i in measured[0].size():
		var a:=measured[0][i]
		var b:=measured[0][(i+1)%measured[0].size()]
		if absf(a.x-8.)>.01 or absf(b.x-8.)>.01:continue
		for j in measured[1].size():
			var c:=measured[1][j]
			var d:=measured[1][(j+1)%measured[1].size()]
			if absf(c.x-8.)>.01 or absf(d.x-8.)>.01:continue
			common+=maxf(0.,minf(maxf(a.y,b.y),maxf(c.y,d.y))-maxf(minf(a.y,b.y),minf(c.y,d.y)))
	if common<3.:errors+=1
	for road in [{"key":"gate","priority":0.,"min":5.,"max":8.},{"key":"row","priority":3.,"min":2.5,"max":4.},{"key":"lane","priority":9.,"min":1.,"max":2.}]:
		var width:=Blocks.width(road)
		if width<road.min or width>road.max:errors+=1
	return errors

func _initialize()->void:
	var region:=PackedVector2Array([Vector2(-56,-53),Vector2(70,-40),Vector2(52,52),Vector2(-49,40)])
	var bad:=adjoining_titles()
	for age in [1,2,3]:
		var layout:={"age":age,"streetEra":age,"streetBearing":.27,"gates":[],"center":Vector2.ZERO,"slots":[],"parcelBlocks":true,"packedOutlines":[region]}
		var lots:=Streets.frontages(layout,null,region,Vector2.ZERO)
		var fits:=0
		var classic_fits:=0
		var floor_area:=0.
		var title_area:=0.
		for i in lots.size():
			var lot:Dictionary=lots[i]
			var title:=Market.polygon(lot)
			for other in lots.slice(i+1):
				for part in Geometry2D.intersect_polygons(title,Market.polygon(other)):
					if Sites.FreeLot.area(part)>.02:bad+=1
			var at:=Vector2(lot.x,lot.z)
			var traditional:=Sites.fit_automatic("house@%d"%age,at,[lot.angle],null,[],[],{"wood":500,"stone":500,"clay":500},[0],PackedVector4Array(),4.,false,Callable(),Callable(),title,true,false,true,0.,lot.urbanZone)
			if not traditional.has("error"):
				classic_fits+=1
				if traditional.design.get("plotRoof",false):bad+=1
			var plan:=House.draw(Sites.design("house@%d"%age,0,0),title,at,lot.angle,lot.urbanZone)
			if plan.is_empty():continue
			var fit:=Sites.FreeLot.fit(plan,at,lot.angle,null,[],4.,PackedVector4Array(),0.,title)
			if fit.is_empty():continue
			fits+=1
			var measured:=Sites.layout_from_plan(plan)
			floor_area+=Sites.FreeLot.area(measured.floors[0])
			title_area+=Sites.FreeLot.area(title)
			if absf(Sites.FreeLot.area(measured.floors[0])/Sites.FreeLot.area(title)-float(plan.plotCoverage))>.015:bad+=1
			if fits==1:
				var model:=preload("res://scripts/house_plan_model.gd").new()
				model.rebuild(fit.design)
				if model.get_node_or_null("PlotRoof")==null:bad+=1
				model.free()
		print("AGE ",age," surveyed ",lots.size()," fitted ",fits," measured coverage ",floor_area/maxf(1.,title_area))
		if fits<8 or classic_fits<8:bad+=1
		print("Traditional house plans fit ",classic_fits," surveyed plots")
	print("URBAN_BLOCKS failures ",bad)
	quit(1 if bad else 0)
