extends RefCounted
## Plan symbols stay within the real outline, including on the phone canvas.
const INK:=Color("553925")
const WOOD:=Color("b67c42")
const PALE:=Color("e9be7e")
const LINEN:=Color("f1ddb1")
const LAKE:=Color("397371")
const RED:=Color("ac502e")
const GREEN:=Color("5e7843")

static func box(sheet:CanvasItem,r:Rect2,fill:Color,outline:=true)->void:
	sheet.draw_rect(r,fill)
	if outline:sheet.draw_rect(r,INK,false,1.5)

static func jar(sheet:CanvasItem,p:Vector2,r:float,hue:Color)->void:
	sheet.draw_circle(p,r,INK)
	sheet.draw_circle(p,r*.86,hue)
	sheet.draw_circle(p,r*.57,LINEN)
	sheet.draw_circle(p,r*.38,INK)

static func draw(sheet:CanvasItem,kind:String,r:Rect2,reverse:bool)->void:
	var p:=r.position
	var size:=r.size
	var c:=r.get_center()
	var x:=size.x
	var z:=size.y
	var front:=-1. if reverse else 1.
	var back:=p.y if not reverse else r.end.y-9.
	match kind:
		"wovenCarpet":
			box(sheet,r,LAKE)
			box(sheet,r.grow(-5.),LINEN)
			box(sheet,r.grow(-9.),RED)
			for i in 3:
				var m:=c+Vector2((i-1)*23.,0)
				sheet.draw_colored_polygon(PackedVector2Array([m+Vector2(0,-16),m+Vector2(11,0),m+Vector2(0,16),m-Vector2(11,0)]),PALE)
				sheet.draw_circle(m,4.,LAKE)
		"jarCradle":
			box(sheet,r.grow(-4.),WOOD)
			for i in 3:jar(sheet,c+Vector2((i-1)*30.,0),14.,RED if i!=1 else LAKE)
		"reedStool":
			box(sheet,r,WOOD)
			box(sheet,r.grow(-5.),PALE)
			for i in 4:
				sheet.draw_line(p+Vector2(7,9+i*7),p+Vector2(x-7,9+i*7),WOOD,2)
				sheet.draw_line(p+Vector2(9+i*7,7),p+Vector2(9+i*7,z-7),WOOD,2)
		"arbor","herbTrough":
			box(sheet,r,WOOD if kind=="herbTrough" else Color("89633655"))
			if kind=="arbor":
				for i in 8:box(sheet,Rect2(p.x+5+i*(x-16.)/7.,p.y,6.,z),PALE)
			else:box(sheet,r.grow(-5.),INK)
			for i in 7:
				var m:=p+Vector2((i+.7)*x/7.5,z*(.41+.17*(i%2)))
				sheet.draw_circle(m,13.,GREEN)
				sheet.draw_circle(m-Vector2(2,3),8.,Color("91a956"))
				sheet.draw_circle(m+Vector2(4,3),3.,LINEN)
		"dryingFrame":
			sheet.draw_line(p+Vector2(0,6),p+Vector2(x,6),INK,4)
			for i in 3:box(sheet,Rect2(p.x+4.+i*(x-6.)/3.,p.y+4.,(x-12.)/3.,z-5.),[RED,LINEN,LAKE][i])
		"enamelStand":
			box(sheet,r,LAKE)
			box(sheet,r.grow(-4.),LINEN)
			sheet.draw_circle(c,17.,INK)
			sheet.draw_circle(c,15.,Color("b2d8d1"))
			sheet.draw_circle(c,3.,LAKE)
		"diningCouch","panelSettle","springSofa","gardenSeat":
			box(sheet,r,WOOD if kind!="springSofa" else LAKE)
			box(sheet,Rect2(p.x+3,back,x-6,9),PALE if kind!="springSofa" else LAKE)
			for i in 2:
				var shade:=LAKE if kind=="springSofa" else RED if kind=="panelSettle" else PALE if kind=="gardenSeat" else LINEN
				box(sheet,Rect2(p.x+9+i*(x-18.)*.5,p.y+8.+front*3.,(x-18.)*.5-1.,z-16.),shade)
			if kind!="gardenSeat":box(sheet,Rect2(c.x-x*.33,c.y-8.,16,16),RED if kind=="springSofa" else LAKE)
		"trestleTable","writingBureau":
			box(sheet,r,WOOD)
			box(sheet,r.grow(-4.),PALE)
			for i in 3:sheet.draw_line(p+Vector2(4,z*(i+1)*.25),p+Vector2(x-4,z*(i+1)*.25),WOOD)
			jar(sheet,c+Vector2(-x*.264,0),10.,LAKE)
			if kind=="writingBureau":box(sheet,Rect2(c.x-2,c.y-13,30,26),LINEN)
			else:
				for side in [-1,1]:jar(sheet,c+Vector2(15,side*13),10.,RED)
		_:
			box(sheet,r,WOOD)
			box(sheet,r.grow(-4.),LAKE if kind=="paintedCoffer" else PALE)
			for i in 2:
				var x1:=p.x+x*(.25+.5*i)
				box(sheet,Rect2(x1-3,p.y+3,6,z-6),WOOD)
				sheet.draw_circle(Vector2(x1,c.y+front*(z*.5-5)),3.,INK)
			if kind=="scrollPress":
				for i in 7:sheet.draw_circle(Vector2(p.x+11.+i*13.,c.y),5.,LINEN)
