extends VBoxContainer
## A row of gilt tabs with a round picture each, and one page of content below every tab.
const Ui=preload("res://scripts/ui_theme.gd")
const Art=preload("res://scripts/ui_action_art.gd")
signal turned(index:int)
var row:=HBoxContainer.new()
var pages:Array[VBoxContainer]=[]
var tabs:Array[Button]=[]
var marks:Array[int]=[]
var open:=0
var letters:=16

func _init(letters_:=16)->void:
	letters=letters_
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",12)
	row.add_theme_constant_override("separation",6);add_child(row)

func page(caption:String,art:="",gap:=10)->VBoxContainer:
	var made:=VBoxContainer.new();made.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	made.add_theme_constant_override("separation",gap);made.visible=pages.is_empty();add_child(made)
	var tab:=Button.new();tab.text=caption;tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL;tab.custom_minimum_size.y=46
	tab.clip_text=true;tab.add_theme_font_override("font",Ui.title_font());tab.add_theme_font_size_override("font_size",letters)
	if not art.is_empty():Art.decorate(tab,art,32)
	tab.accessibility_name=caption;tab.tooltip_text=caption
	var index:=pages.size()
	tab.pressed.connect(turn.bind(index));tab.draw.connect(badge.bind(tab,index))
	row.add_child(tab);pages.append(made);tabs.append(tab);marks.append(0)
	Ui.choose(tab,index==open,9,4)
	return made

func turn(index:int)->void:
	open=clampi(index,0,maxi(0,pages.size()-1))
	for i in pages.size():
		pages[i].visible=i==open
		Ui.choose(tabs[i],i==open,9,4)
	turned.emit(open)

## A red seal with a number on a tab that needs attention.
func mark(index:int,count:int)->void:
	if marks[index]!=count:marks[index]=count;tabs[index].queue_redraw()

func badge(tab:Button,index:int)->void:
	if marks[index]<=0:return
	var at:=Vector2(tab.size.x-14,8);var text:=str(marks[index]) if marks[index]<100 else "99"
	tab.draw_circle(at,11,Color("3a0d06"),true,-1.,true);tab.draw_circle(at,9.4,Color("b23a22"),true,-1.,true)
	tab.draw_arc(at,10.2,0,TAU,24,Color("f0bd58"),1.6,true)
	tab.draw_string(Ui.bold(),at+Vector2(-11,5),text,HORIZONTAL_ALIGNMENT_CENTER,22,12,Color("fff0d0"))
