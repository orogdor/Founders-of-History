extends Control
## The gilt shield of a realm: rim and charge are carved (assets/ui/kit/arms_*), the field
## between them takes the colour of its banner.
const Setup=preload("res://scripts/match_setup.gd")
const Gilt=preload("res://scripts/gilt_box.gd")
const FULL:=Vector2(60,70)
static var field:=PackedVector2Array()
var team:=0:
	set(value):
		if team!=value:team=value;queue_redraw()
var tint:=Color.TRANSPARENT:
	set(value):
		if tint!=value:tint=value;queue_redraw()
## A list in the new game window hands over its colour chooser instead of a colour.
var picker:OptionButton
var picked:=-1

static func of(team_:int,size_:=Vector2(42,49))->Control:
	var made:Control=new();made.team=team_;made.custom_minimum_size=size_;made.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return made

func _process(_delta:float)->void:
	if picker!=null and picked!=picker.selected:picked=picker.selected;tint=Color(str(Setup.PALETTE[picked]))

func _draw()->void:
	var k:=minf(size.x/FULL.x,size.y/FULL.y)
	paint(self,Rect2(size*.5-FULL*k*.5,FULL*k),team,tint if tint.a>0. else Setup.tint(team))

static func paint(view:CanvasItem,rect:Rect2,team_:int,ink:Color)->void:
	if field.is_empty():
		var right:=PackedVector2Array()
		for i in 13:right.append(Vector2(21.6,-26).bezier_interpolate(Vector2(22,-8.9),Vector2(21,10.4),Vector2(0,26.4),i/12.))
		for i in range(12,-1,-1):field.append(Vector2(-right[i].x,right[i].y))
		field.append_array(right.slice(0,12))
	var k:=rect.size.x/FULL.x;var at:=rect.position+Vector2(30,33.5)*k
	var points:=PackedVector2Array()
	for p in field:points.append(at+p*k)
	view.draw_colored_polygon(points,ink.darkened(.06))
	view.draw_texture_rect(Gilt.kit("arms_%d"%clampi(team_,0,5)),rect,false)
