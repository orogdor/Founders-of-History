extends SceneTree
## The carved parts of the interface, the controls made of them and the pages of the menu.
## godot --headless -s tests/interface_kit.gd
const Ui=preload("res://scripts/ui_theme.gd")
const Gilt=preload("res://scripts/gilt_box.gd")
const ChoiceRow=preload("res://scripts/choice_row.gd")
const PageTabs=preload("res://scripts/page_tabs.gd")
const ChosenCorner=preload("res://scripts/chosen_corner.gd")
const Portraits=preload("res://scripts/research_portraits.gd")
const Setup=preload("res://scripts/match_setup.gd")
var checks:=0
var failures:=0
var heard:=0

func _initialize()->void:run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(what)

func frames(count:int)->void:
	for i in count:await process_frame

## Every picture that a script names must be in the kit, with smaller copies for small sizes.
func pictures()->void:
	var there:={}
	for file:String in DirAccess.get_files_at("res://assets/ui/kit"):
		if file.ends_with(".webp"):there[file.trim_suffix(".webp")]=true
		if file.ends_with(".import"):
			var settings:=ConfigFile.new();settings.load("res://assets/ui/kit/"+file)
			check(settings.get_value("params","mipmaps/generate",false),"no smaller copies of "+file)
	var word:=RegEx.create_from_string("(?:kit|make|gauge|round_button)\\(\"([a-z0-9_]*[a-z0-9])\"")
	var framed:=RegEx.create_from_string("kit_picture\\(\"[a-z_]+\",\"([a-z0-9_]+)\"")
	for file:String in DirAccess.get_files_at("res://scripts"):
		if not file.ends_with(".gd"):continue
		var text:=FileAccess.get_file_as_string("res://scripts/"+file)
		if not ("gilt_box" in text or "ui_theme" in text or file in ["gilt_box.gd","ui_theme.gd"]):continue
		for found:RegExMatch in word.search_all(text):
			var name_:=found.get_string(1);var call_:=found.get_string(0)
			if call_.begins_with("gauge"):name_="gauge_"+name_
			elif call_.begins_with("round_button"):name_="round_"+name_
			elif call_.begins_with("make") and not there.has(name_):continue # make() of another class
			check(there.has(name_),"%s asks for %s, which is not in the kit"%[file,name_])
		for found:RegExMatch in framed.search_all(text):check(there.has(found.get_string(1)),"%s frames with %s, which is not in the kit"%[file,found.get_string(1)])
	for state:String in Ui.PLATES.values():check(there.has(state),"plate "+state)
	for team in Setup.NATIONS.size():check(there.has("arms_%d"%team),"no shield for "+str(Setup.NATIONS[team]))

func surfaces()->void:
	for made:Array in [[Ui.window_box(),"window"],[Ui.sheet(),"sheet"],[Ui.card(),"card"],[Ui.card("lit"),"lit card"],[Ui.card("warn"),"warning"],[Ui.field(),"field"],[Ui.tip(),"tip"],[Ui.floor_box(),"inside of a window"]]:
		check(made[0].picture!=null and made[0].ground!=null,str(made[1])+" has no frame or ground")
	for state:String in Ui.PLATES:check(Ui.button_plate(state).picture!=null,"plate "+state+" is empty")
	var theme:=Ui.shared()
	for kind:String in ["Window","AcceptDialog","ConfirmationDialog","FileDialog"]:
		check(theme.get_font("title_font",kind)==Ui.title_font(),"titles of "+kind+" are not in capitals")
	# Gilt plates carry dark letters.
	for tint:String in ["font_pressed_color","font_hover_pressed_color"]:check(theme.get_color(tint,"Button").get_luminance()<.2,"light letters on gold: "+tint)
	var chosen:=Button.new();Ui.choose(chosen,true);check(chosen.get_theme_color("font_color").get_luminance()<.2,"chosen button has light letters");chosen.free()

func controls()->void:
	var option:=OptionButton.new()
	for word:String in ["Small","Medium","Large"]:option.add_item(word)
	option.select(0);option.item_selected.connect(func(_i):heard+=1)
	var row:=ChoiceRow.of(option);root.add_child(row);await frames(2)
	check(row.plates.size()==3 and row.shown==0,"one plate for every choice")
	row.plates[2].pressed.emit()
	check(option.selected==2 and heard==1 and row.shown==2,"a plate chooses and tells")
	row.plates[2].pressed.emit();check(heard==1,"the chosen plate stays quiet")
	option.select(1);await frames(2);check(row.shown==1,"the plates follow the option")
	option.disabled=true;await frames(2);check(row.plates[0].disabled,"a switched-off option switches its plates off")
	row.queue_free()
	var tabs:=PageTabs.new();root.add_child(tabs)
	for word:String in ["One","Two","Three"]:tabs.page(word)
	check(tabs.pages[0].visible and not tabs.pages[1].visible,"the first page is open")
	tabs.tabs[2].pressed.emit()
	check(tabs.open==2 and tabs.pages.filter(func(p):return p.visible).size()==1 and tabs.pages[2].visible,"one page at a time")
	tabs.queue_free()

## The sheet of building pictures belongs to the buildings of today.
func portraits()->void:
	var sheet:Texture2D=load(Portraits.ATLAS);var rows:=ceili(float(Portraits.SHEET.data.size())/Portraits.COLUMNS)
	check(is_equal_approx(float(sheet.get_width())/sheet.get_height(),float(Portraits.COLUMNS)/rows),"size of the picture sheet")
	for kind:String in Portraits.keys():check(Portraits.SHEET.data.has(kind),"no picture of %s: run tools/envelope/render_research.gd"%kind)
	var well:=Portraits.get_image("well")
	check(well!=null and Rect2(Vector2.ZERO,sheet.get_size()).encloses(well.region),"the cell lies on the sheet")

## The market lays all goods side by side, so none may borrow the picture of another.
func goods()->void:
	var tokens:=preload("res://scripts/market_art.gd");var spare:=preload("res://scripts/ui_action_art.gd").texture("trade")
	var seen:={}
	for key:String in preload("res://scripts/world_merchants.gd").Economy.DATA.data.resource_names:
		var picture:Texture2D=tokens.texture(key)
		check(picture!=null and picture!=spare,key+" has no picture of its own")
		check(not seen.has(picture),"%s and %s share a picture"%[key,seen.get(picture,"")])
		seen[picture]=key

## The cards of the buildings of an age are drawn from the models of today.
func cards()->void:
	var period:=preload("res://scripts/house_period_styles.gd");var missing:PackedStringArray=[]
	for id:String in period.Defaults.data:
		if period.portrait_path(id).is_empty():missing.append(id)
	check(missing.is_empty(),"no card for %s: run tools/envelope/render_portraits.gd"%", ".join(missing))

## The corner of the chosen thing: every order has a name that can be read, on a tag of its
## own that stays clear of the page beside it.
func corner()->void:
	var orders:=[["Town overview","Build","Recruit","Labour"],["Move","Choose town site","Resources","Stop"],["Sail or land","Load the settler","Load the army","Stop"],
		["Sail","Guard the coast","Return home","Stop"],["Move","Stop exploring","Stop","Focus"],["Switch map","Discoveries","Events","Diplomacy"],["Building info","Building","Workers","Focus"]]
	var node:=ChosenCorner.new();root.add_child(node)
	var hud:Control=preload("res://scripts/web_hud.gd").new();var face:=Ui.bold()
	for screen:Vector2 in [Vector2(1280,720),Vector2(1366,768),Vector2(1920,1080),Vector2(2560,1440),Vector2(2560,1080)]:
		hud.ui_scale=clampf(screen.y/1080.,.5,1.4)
		var fit:float=hud.selection_fit(screen);node.relayout(screen,fit,false)
		check(Rect2(Vector2.ZERO,screen).grow(1.).encloses(Rect2(node.position,node.size)),"the corner stands outside the screen %s"%screen)
		for words:Array in orders:
			for i in 4:node.orders[i].text=words[i]
			node.place_orders()
			for i in 4:
				var letters:int=node.orders[i].get_theme_font_size("font_size");var tag:Control=node.tags[i]
				check(letters>=11,"%s is written in %d units at %s"%[words[i],letters,screen])
				check(face.get_string_size(words[i],HORIZONTAL_ALIGNMENT_LEFT,-1,letters).x<=(node.EDGES[i]*fit-tag.position.x)-14.*fit,"%s runs off its tag at %s"%[words[i],screen])
				check(node.position.x+tag.position.x>=hud.selection_edge(screen)-1.,"the tag of %s lies under the page at %s"%[words[i],screen])
				if i>0:check(node.tags[i-1].position.y+node.tags[i-1].size.y<=tag.position.y+1.,"tags over each other at %s"%screen)
		node.show_figures(["128 residents · 131 homes","Food 1240 · 12 idle","3 under construction"])
		for i in 3:
			var line:Label=node.figures[i];var letters:int=line.get_theme_font_size("font_size")
			check(letters>=10,"line %d is written in %d units at %s"%[i,letters,screen])
	hud.free();node.queue_free()

func menu()->void:
	root.size=Vector2i(1920,1080)
	var scene:Node=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await frames(3)
	var menu_:Control=scene.game_hud.game_menu
	check(menu_.visible and menu_.at_title and menu_.logo.visible,"the title comes first")
	# The pause window opens after the title, whose foot was hidden: the line of the turn had no width yet.
	menu_.close_menu();await frames(2);menu_.menu_status.size.x=0
	menu_.at_title=false;menu_.show_home();menu_.show_status("Turn 140");menu_.visible=true;await frames(4)
	var spare:float=menu_.menu_card.size.y-menu_.home_margin.get_combined_minimum_size().y-menu_.footer.get_combined_minimum_size().y
	check(spare<100.,"%d empty units in the pause window"%spare)
	menu_.show_status("The graphics card does not offer the richer light, so the game has started with the simpler picture. The choice can be changed under Settings, Light.");await frames(4)
	check(menu_.menu_card.size.x<600. and menu_.menu_card.size.y>=menu_.home_margin.get_combined_minimum_size().y+menu_.footer.get_combined_minimum_size().y+44.,"a long message fits under the pause menu: "+str(menu_.menu_card.size))
	menu_.at_title=true;menu_.show_home();scene.menu_open=true;await frames(2)
	for size:Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3440,1440),Vector2i(1366,768),Vector2i(1280,720)]:
		root.size=size;await frames(4)
		var screen:Rect2=menu_.get_viewport_rect()
		for page:Array in [[null,"title"],[menu_.world_body,"new game"],[menu_.options_body,"settings"],[menu_.saves_body,"saves"]]:
			if page[0]==null:menu_.show_home()
			else:menu_.show_page(page[0],page[1])
			await frames(4)
			var card:Rect2=menu_.menu_card.get_global_rect()
			check(screen.grow(1).encloses(card),"%s runs over the edge at %s: %s"%[page[1],size,card])
			check(menu_.menu_scroll.get_child(0).get_combined_minimum_size().x<=menu_.menu_scroll.size.x+1.,"%s is too wide at %s"%[page[1],size])
			if menu_.back_button.visible:check(card.encloses(menu_.back_button.get_global_rect()),"the way back is outside at "+str(size))
	# Every setting shows its value among the plates.
	for key:String in menu_.graphics_controls:
		var option:OptionButton=menu_.graphics_controls[key]
		check(option.get_parent().get_script()==ChoiceRow and option.selected>=0,"setting "+key)
	menu_.show_page(menu_.options_body,"Settings");menu_.show_settings(1);await frames(2)
	check(menu_.settings_pages[1].visible and not menu_.settings_pages[0].visible,"subjects of the settings turn")
	menu_.show_home();check(menu_.active_page==null and menu_.new_tile.is_visible_in_tree(),"back to the title")
	scene.queue_free();await frames(3)

func run()->void:
	pictures();surfaces();await controls();portraits();goods();cards();corner();await menu()
	print("INTERFACE_KIT %d checks · %d failures"%[checks,failures])
	quit(1 if failures else 0)
