extends Control

const Layout=preload("res://scripts/research_layout.gd")
const Catalog=preload("res://scripts/research_catalog.gd")
var graph:Dictionary={}
var selected:=""
var highlighted:Dictionary={}

func _draw()->void:
	for band:Dictionary in graph.get("bands",[]):
		var y:=float(band.start)+22.
		var age:=int(band.age)
		var heading:=tr(Catalog.AGE_NAMES[age])
		if age>Catalog.Rules.MAX_AGE:heading+="  ·  "+tr("Preview only")
		var font:=get_theme_default_font()
		var width:=font.get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		draw_string(font,Vector2(24,y),heading,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("eac888"))
		if width+61<size.x:draw_line(Vector2(36+width,y-5),Vector2(size.x-24,y-5),Color("926d3f"),1.)
	for emphasis in [false,true]:
		for edge:Dictionary in graph.get("edges",[]):
			var active:bool=edge.from==selected or edge.to==selected or (highlighted.has(edge.from) and highlighted.has(edge.to))
			if active!=emphasis:continue
			var from:Dictionary=graph.positions[edge.from]
			var to:Dictionary=graph.positions[edge.to]
			var a:=Vector2(from.x+Layout.NODE_W*.5,from.y+Layout.NODE_H)
			var b:=Vector2(to.x+Layout.NODE_W*.5,to.y)
			var colour:=Color("ecb962") if active else Color("4c6874")
			var lane:=float(posmod(hash(edge.to),5)-2)*3.
			var dy:=b.y-a.y
			var points:=PackedVector2Array([a])
			if dy>Layout.ROW_GAP+1.:
				var x:=a.x+(Layout.NODE_W+Layout.COL_GAP)*(.5 if b.x>a.x else -.5)+lane
				points.append_array(PackedVector2Array([a+Vector2(0,17+lane),Vector2(x,a.y+17+lane),Vector2(x,b.y-17+lane),b+Vector2(0,-17+lane)]))
			elif a.x!=b.x:
				points.append(a+Vector2(0,dy*.5+lane))
				points.append(b-Vector2(0,dy*.5-lane))
			points.append(b)
			if edge.optional:
				for i in points.size()-1:
					if points[i]!=points[i+1]:draw_dashed_line(points[i],points[i+1],colour,2.,4.)
			else:draw_polyline(points,colour,2.25 if active else 1.5,true)
			draw_colored_polygon(PackedVector2Array([b,b+Vector2(-4,-6),b+Vector2(4,-6)]),colour)

