extends HBoxContainer
## Shows every choice of an OptionButton side by side instead of in a drop-down list. The
## option stays the only owner of the value: settings, saves and tests go on reading it.
const Ui=preload("res://scripts/ui_theme.gd")
var option:OptionButton
var pictures:Array=[]
var plates:Array[Button]=[]
var tall:=40.0
var letters:=15
var shown:=-2

static func of(source:OptionButton,tall_:=40.0,letters_:=15,pictures_:=[])->HBoxContainer:
	var row:HBoxContainer=new()
	row.option=source;row.tall=tall_;row.letters=letters_;row.pictures=pictures_
	return row

func _ready()->void:
	add_theme_constant_override("separation",8 if not pictures.is_empty() else 6)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	option.hide()
	if option.get_parent()==null:add_child(option)
	for i in option.item_count:
		var plate:=Button.new();plate.text=option.get_item_text(i)
		plate.size_flags_horizontal=Control.SIZE_EXPAND_FILL;plate.custom_minimum_size.y=tall
		plate.clip_text=true;plate.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		plate.add_theme_font_override("font",Ui.bold());plate.add_theme_font_size_override("font_size",letters)
		plate.accessibility_name=plate.text
		if not pictures.is_empty():paint(plate,i)
		plate.pressed.connect(pick.bind(i))
		add_child(plate);plates.append(plate)
	refresh()

## A picture card: the painting above, the name in two lines below it.
func paint(plate:Button,index:int)->void:
	var caption:=plate.text;plate.text=""
	var art:=TextureRect.new();art.texture=pictures[index];art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	plate.add_child(art);art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.offset_left=5;art.offset_right=-5;art.offset_top=5;art.offset_bottom=-48
	var label:=Label.new();label.name="Caption";label.text=caption;label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;label.max_lines_visible=2;label.add_theme_constant_override("line_spacing",-2)
	label.add_theme_font_override("font",Ui.bold());label.add_theme_font_size_override("font_size",letters)
	plate.add_child(label);label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top=-46;label.offset_bottom=-6;label.offset_left=8;label.offset_right=-8

func pick(index:int)->void:
	if option.selected==index:return
	option.select(index);option.item_selected.emit(index);refresh()

func refresh()->void:
	shown=option.selected
	for i in plates.size():
		var on:=i==shown
		if pictures.is_empty():Ui.choose(plates[i],on,8,4)
		else:
			Ui.card_button(plates[i],on)
			plates[i].get_node("Caption").add_theme_color_override("font_color",Color("ffe9b8") if on else Color("d6dde2"))
			plates[i].get_child(0).modulate=Color.WHITE if on else Color(.72,.76,.80)
		plates[i].tooltip_text=option.tooltip_text if not option.tooltip_text.is_empty() else option.get_item_text(i)
		plates[i].disabled=option.disabled

func _process(_delta:float)->void:
	if shown!=option.selected or (not plates.is_empty() and plates[0].disabled!=option.disabled):refresh()
