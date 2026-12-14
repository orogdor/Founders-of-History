extends Control

const Layout=preload("res://scripts/research_layout.gd")
const Catalog=preload("res://scripts/research_catalog.gd")
var graph:Dictionary={}
var viewport_scroll:ScrollContainer
var selected:=""
var completed_by_age:Dictionary={}
var highlighted:Dictionary={}

func _draw()->void:
	var left:float=(viewport_scroll.scroll_horizontal-position.x)/scale.x if viewport_scroll else 0.
	var right:float=left+viewport_scroll.size.x/scale.x if viewport_scroll else size.x
	for band:Dictionary in graph.get("bands",[]):
		if band.end<left or band.start>right:continue
		var y:=28.
		var age:=int(band.age)
		var heading:=tr(Catalog.AGE_NAMES[age])
		if age>Catalog.Rules.MAX_AGE:heading+="  ·  "+tr("Preview only")
		var target:=int(Catalog.DATA.data.ageGoals[age])
		var done:=int(completed_by_age.get(age,0))
		heading+="  ·  "+(tr("Age goal reached") if done>=target else tr("Age goal · %d/%d")%[done,target])
		var font:=get_theme_default_font()
		var width:=font.get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		var start:=maxf(band.start,minf(left+Layout.MARGIN_X,band.end-width))
		draw_string(font,Vector2(start,y),heading,HORIZONTAL_ALIGNMENT_LEFT,band.end-start,15,Color("eac888"))
		if start+width+28<band.end:
			var end:=Vector2(band.end,y-5)
			var origin:=Vector2(start+12+width,y-5)
			var extent:=minf(184.,end.x-origin.x-9.)
			draw_line(origin,end,Color("5a5646"),1.)
			if extent>54. and age<=Catalog.Rules.MAX_AGE:
				draw_line(origin,origin+Vector2.RIGHT*extent,Color("314959"),5.)
				var fill:=origin+Vector2.RIGHT*extent*clampf(float(done)/target,0.,1.)
				draw_line(origin,fill,Color("6cc9a7" if done>=target else "e5b05a"),4.)
				draw_circle(fill,3.5,Color("f9d595"),true,-1.,true)
			draw_colored_polygon(PackedVector2Array([end,end+Vector2(-7,-3),end+Vector2(-7,3)]),Color("d4a961"))
	for emphasis in [false,true]:
		for edge:Dictionary in graph.get("edges",[]):
			var points:PackedVector2Array=edge.points
			if points[0].x>right or points[-1].x<left:continue
			# The gate applies to the whole age. Highlight its line only
			# when inspecting the dependent, leaving named parents distinct.
			var gate:bool=edge.from in Catalog.DATA.data.era_ids
			var active:bool=edge.to==selected or (not gate and (edge.from==selected or (highlighted.has(edge.from) and highlighted.has(edge.to))))
			if active!=emphasis:continue
			var colour:=Color("efbb60") if active else Color("324e60")
			var b:=points[-1]
			if edge.optional:
				for i in points.size()-1:
					if points[i]!=points[i+1]:draw_dashed_line(points[i],points[i+1],colour,2.,4.)
			else:draw_polyline(points,colour,2.3 if active else 1.15,true)
			draw_colored_polygon(PackedVector2Array([b,b+Vector2(-7,-4),b+Vector2(-7,4)]),colour)

