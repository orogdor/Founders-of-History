extends SceneTree
const Hud=preload("res://scripts/web_hud.gd")
const Stock=preload("res://scripts/realm_overview.gd")
class ExpectedHUD extends "res://scripts/web_hud.gd":
	func _ready()->void:pass
	func _process(_delta:float)->void:pass
	func update_snapshot()->void:pass

class Host extends Node:
	var city_created:=false
	var menu_open:=false
	var game:Dictionary={"seed":4242}

var checks:=0
var failures:=0
func check(ok:bool,description:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(description)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var h:=ExpectedHUD.new()
	var host:=Host.new()
	h.host=host
	root.add_child(h)
	# Exercise the real Control/label methods without booting the world renderer.
	h.ui_bold=SystemFont.new()
	h.ui_scale=1.
	h.snapshot={"stock":{"wood":111.,"stone":103.,"grain":10.,"bread":5.,"meat":12.},"totals":{"food":24.},"cities":[]}
	for key in ["gold","population","food","materials","luxury","science"]:
		h.text_item(key+"_value","0",17)
		h.text_item(key+"_caption",key,12)
		h.elements[key+"_icon"]=TextureRect.new()
		h.elements[key+"_button"]=Button.new()
		h.add_child(h.elements[key+"_icon"])
		h.add_child(h.elements[key+"_button"])
		if key in ["food","materials"]:h.make_stock_preview(key)
	for width in [320.,480.,900.,1280.,1920.]:
		h.layout_categories(Vector2(width,720.),width<1000.)
		await process_frame
		var food:HBoxContainer=h.elements.food_preview
		var material:HBoxContainer=h.elements.materials_preview
		check(food.get_child(0).get_child(1).text=="12","Most stocked food shown")
		check(food.get_child(1).get_child(1).text=="10","Second food shown")
		check(material.get_child(0).get_child(1).text=="111","Wood shown")
		check(material.get_child(1).get_child(1).text=="103","Stone shown")
		check(material.position.x+material.size.x<=h.elements.materials_button.position.x+h.elements.materials_button.size.x+.1,"Material preview fits click area at "+str(width))
		check(food.position.x+food.size.x<=h.elements.food_button.position.x+h.elements.food_button.size.x+.1,"Food preview fits click area at "+str(width))
		check(not h.labels.materials_value.visible and not h.labels.food_value.visible,"Old totals do not overlap previews")
	check(Stock.header_goods("food",{})==["bread"],"Empty food stock fallback")
	check(Stock.header_goods("materials",{})==["wood","stone"],"Zero wood and stone still visible")
	check(Stock.header_goods("food",{"bread":4.,"meat":12.,"grain":10.})==["meat","grain","bread"],"Food ordering")
	check(h.stock_icon("wood")==h.stock_icon("wood"),"Stock art is reused")
	h.snapshot.settler=true
	h.snapshot.local=false
	h.snapshot.totals.materials=214.
	h.stores_panel=PanelContainer.new()
	h.stores_scroll=ScrollContainer.new()
	h.stores_body=VBoxContainer.new()
	h.research_screen=Control.new()
	h.game_menu=Control.new()
	h.research_screen.hide()
	h.game_menu.hide()
	h.add_child(h.research_screen);h.add_child(h.game_menu)
	h.add_child(h.stores_panel);h.stores_panel.add_child(h.stores_scroll);h.stores_scroll.add_child(h.stores_body)
	h.stores_panel.hide()
	h.hover_stores("materials")
	check(h.stores_panel.visible and not h.pinned and h.stores_kind=="materials","Hover opens details without pin")
	check(h.stores_values.size()==Stock.goods("materials").size()+3,"Breakdown includes full construction catalogue plus cargo heading, total and gold")
	h.open_stores("materials")
	check(h.stores_panel.visible and h.pinned,"Click pins hovered breakdown")
	h.hover_stores("food")
	check(h.stores_kind=="materials" and h.pinned,"Hover does not replace pinned breakdown")
	h.open_stores("food")
	check(h.stores_panel.visible and h.pinned and h.stores_kind=="food","Click switches pinned breakdown")
	check(h.stores_values.size()==Stock.goods("food").size()+2,"Breakdown includes full food catalogue and meal total")
	h.open_stores("food")
	check(not h.stores_panel.visible,"Second click closes")
	await process_frame
	h.free()
	host.free()
	print("RESOURCE_HUD_PREVIEW ",checks," checks · ",failures," failures")
	quit(1 if failures>0 else 0)
