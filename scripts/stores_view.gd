extends ScrollContainer
## Linna kõik varud rühmade kaupa: ikoon, nimi, kogus ja muutus minutis.

const Economy=preload("res://scripts/economy_rules.gd")
const UiTheme=preload("res://scripts/ui_theme.gd")
const Trends=preload("res://scripts/stock_trends.gd")
const UI:="res://assets/ui/"
const GROUPS:=[
	["Food and water",["water","bread","grain","flour","fish","meat","berries","vegetables","fruit","milk","cheese","honey","salt","coffee","cocoa","chocolate"]],
	["Building materials",["wood","plank","stone","cutstone","clay","bricks","lime","glass"]],
	["Metals and fuel",["copper","tin","bronze","ore","iron","coal","steel","oil","fuel"]],
	["Crafts and goods",["gold","pottery","cloth","linen","wool","flax","leather","hides","dye","clothes","wine","jewelry","gems","spices","silk","perfume","tools","carts","paper","books"]],
	["Military equipment",["weapons","bows","armor","horses","gunpowder","saltpeter"]],
]
const ALWAYS:=["water","bread","wood","plank","stone","clay"]

var host: Node
var body: VBoxContainer
var rows: Dictionary={}
var stamp: String=""

func _ready() -> void:
	horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	body=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",6);add_child(body)

static func icon_for(key: String) -> Texture2D:
	var art_key: String={"bread":"food","ore":"iron","game":"meat"}.get(key,key)
	var path: String=UI+"ui-art-v263_res_"+art_key+".webp"
	if not ResourceLoader.exists(path):
		var technology: String={"cloth":"guilds","wine":"commerce","jewelry":"bronze_crafts","spices":"city_trade","steel":"steelmaking","clothes":"guilds","linen":"guilds"}.get(key,"")
		if not technology.is_empty():path=UI+"tech/"+technology+".webp"
	return load(path) if ResourceLoader.exists(path) else null

func refresh() -> void:
	if host==null or not host.city_created:return
	var city: Dictionary=host.game.cities[host.active_city_index]
	var stock: Dictionary=city.economy.realms[int(city.team)].resources
	var names: Dictionary=Economy.DATA.data.resource_names
	var shown: Dictionary={}
	for key in names:
		if float(stock.get(key,0))>0.00001 or key in ALWAYS:shown[key]=true
	var layout: Array=[]
	var used: Dictionary={}
	for group in GROUPS:
		var keys: Array=group[1].filter(func(k):return shown.has(k))
		for k in keys:used[k]=true
		if not keys.is_empty():layout.append([group[0],keys])
	var rest: Array=shown.keys().filter(func(k):return not used.has(k))
	if not rest.is_empty():layout.append(["Other",rest])
	var next_stamp:=str(layout)
	if next_stamp!=stamp:
		stamp=next_stamp;rebuild(layout,names)
	for key in rows:
		var row: Dictionary=rows[key]
		var amount:=float(stock.get(key,0))
		row.value.text=("%.1f" % amount) if amount<10.0 and absf(amount-roundf(amount))>0.05 else str(roundi(amount))
		var rate: Variant=Trends.per_minute(int(city.id),key)
		row.trend.text=Trends.label(rate) if rate!=null else ""
		row.trend.add_theme_color_override("font_color",UiTheme.TEXT_DIM if rate==null or absf(float(rate))<0.05 else UiTheme.GOOD if float(rate)>0 else UiTheme.BAD)

func rebuild(layout: Array, names: Dictionary) -> void:
	for child in body.get_children():body.remove_child(child);child.queue_free()
	rows.clear()
	var columns:=2 if size.x>=420 or custom_minimum_size.x>=420 else 1
	for group in layout:
		body.add_child(UiTheme.section(group[0]))
		var grid:=GridContainer.new();grid.columns=columns;grid.add_theme_constant_override("h_separation",14);grid.add_theme_constant_override("v_separation",4);body.add_child(grid)
		for key in group[1]:
			var line:=HBoxContainer.new();line.size_flags_horizontal=Control.SIZE_EXPAND_FILL;line.add_theme_constant_override("separation",7);grid.add_child(line)
			var picture:=TextureRect.new();picture.custom_minimum_size=Vector2(26,26);picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;picture.texture=icon_for(key);line.add_child(picture)
			var label:=Label.new();label.text=str(names.get(key,key));label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;label.clip_text=true;line.add_child(label)
			var value:=Label.new();value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;value.add_theme_font_override("font",UiTheme.bold());line.add_child(value)
			var trend:=Label.new();trend.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;trend.custom_minimum_size.x=74;trend.add_theme_font_size_override("font_size",UiTheme.SMALL_FONT_SIZE);line.add_child(trend)
			rows[key]={"value":value,"trend":trend}
		body.add_child(HSeparator.new())
	if body.get_child_count()>0:body.get_child(body.get_child_count()-1).queue_free()
