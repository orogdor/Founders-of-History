extends Control

const Layout=preload("res://scripts/research_layout.gd")
const Catalog=preload("res://scripts/research_catalog.gd")
var graph:Dictionary={}
var selected:=""
var highlighted:Dictionary={}

func _draw()->void:
	for band:Dictionary in graph.get("bands",[]):
		var y:=28.
		var age:=int(band.age)
		var heading:=tr(Catalog.AGE_NAMES[age])
		if age>Catalog.Rules.MAX_AGE:heading+="  ·  "+tr("Preview only")
		var font:=get_theme_default_font()
		var width:=font.get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		draw_string(font,Vector2(band.start,y),heading,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("eac888"))
		if band.start+width+28<band.end:
			var end:=Vector2(band.end,y-5)
			draw_line(Vector2(band.start+12+width,y-5),end,Color("a98752"),1.)
			draw_colored_polygon(PackedVector2Array([end,end+Vector2(-7,-3),end+Vector2(-7,3)]),Color("d4a961"))
	for emphasis in [false,true]:
		for edge:Dictionary in graph.get("edges",[]):
			var active:bool=edge.from==selected or edge.to==selected or (highlighted.has(edge.from) and highlighted.has(edge.to))
			if active!=emphasis:continue
			var colour:=Color("ecb962") if active else Color("4c6874")
			var points:PackedVector2Array=edge.points
			var b:=points[-1]
			if edge.optional:
				for i in points.size()-1:
					if points[i]!=points[i+1]:draw_dashed_line(points[i],points[i+1],colour,2.,4.)
			else:draw_polyline(points,colour,2.25 if active else 1.5,true)
			draw_colored_polygon(PackedVector2Array([b,b+Vector2(-7,-4),b+Vector2(-7,4)]),colour)

