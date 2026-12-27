extends PanelContainer
## Read-only shipment details for the city market. The simulation owns the clock.
const Flight=preload("res://scripts/freight_motion.gd")
const Goods=preload("res://scripts/market_art.gd")
const Ports=preload("res://scripts/port_operations.gd")
const Art=preload("res://scripts/ui_action_art.gd")
const AGE=preload("res://scripts/house_period_styles.gd")
const Ui=preload("res://scripts/ui_theme.gd")
const GOLD:=Color("f1c979")
const FOAM:=Color("84dac8")
const WAIT:=Color("ffab77")
const MODES:={"road":"By road","sea":"By water","air":"By air","rail":"By rail"}
static var portraits:Dictionary={}

var row:HBoxContainer
var meter:ProgressBar
var detail:Label
var quantities:Dictionary={}
var cargo:Dictionary
var last_second:=-1
var heading_text:=""

static func interchanges(item:Dictionary)->Array[int]:
	var stops:Array[int]=[]
	if item.get("mode")!="rail":return stops
	for leg:Dictionary in item.get("railStops",[]):
		var id:=int(leg.get("to",-1))
		if id>=0 and id!=int(item.to):stops.append(id)
	return stops

static func progress(item:Dictionary)->float:
	var mass:=float(item.get("unloadBatch",0.))
	if mass>0.:
		return 1.-Ports.remaining_fraction(item,item.goods)
	if item.get("mode")=="air" and item.has("flightDuration"):return Flight.progress(item)
	if item.get("mode")=="rail":
		if item.get("blocked",false):return -1.
		var done:=int(item.get("railSteps",0))
		var count:=int(item.get("path",[]).size())
		if done+count==0:return -1.
		var partial:=clampf(float(item.get("travelClock",0.)),0.,1.) if count>0 else 0.
		return (done+partial)/(done+count)
	var legs:Array=item.get("legs",[])
	var leg:=int(item.get("leg",0))
	if leg<0 or leg>=legs.size():return -1.
	var length:int=legs[leg].get("path",[]).size()
	if length==0:return -1.
	var remaining:int=item.get("path",[]).size()
	var fraction:=0.
	if remaining>0 and not item.get("blocked",false) and float(item.get("restLeft",0.))<=0. and float(item.get("travelDuration",0.))>0.:
		fraction=clampf(float(item.get("travelClock",0.))/float(item.travelDuration),0.,1.)
	return clampf((length-remaining+fraction)/length,0.,1.)

static func artwork(mode:String,age:int)->Texture2D:
	if mode=="rail":return Art.texture("tech/railways" if age==5 else "tech/rail_freight")
	if mode=="air":return Art.texture("tech/aviation")
	if mode not in ["sea","road"]:return Art.texture("trade")
	var key:="%s_%d"%[mode,clampi(age,0,6)]
	if not portraits.has(key):
		portraits[key]=load("res://assets/merchant_fleet/%s.res"%key)
	return portraits[key]

func line(parent:Container,value:String,tint:Color,size:int)->Label:
	var label:=Label.new()
	label.text=value
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",tint)
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func build(state:Dictionary,shipment:Dictionary,route:String,direction:String,caption:Callable)->void:
	cargo=shipment
	var mode:String=cargo.get("mode","road")
	var age:=AGE.campaign_age(state,int(cargo.get("team",0)))
	add_theme_stylebox_override("panel",Ui.card("normal",13,11))
	row=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	add_child(row)
	var image:=TextureRect.new()
	image.texture=artwork(mode,age)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size=Vector2(120,75)
	image.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(image)
	var column:=VBoxContainer.new()
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(column)
	line(column,route,GOLD,16)
	var goods:=HFlowContainer.new()
	goods.add_theme_constant_override("h_separation",12)
	column.add_child(goods)
	for key:String in cargo.goods:
		var group:=HBoxContainer.new()
		goods.add_child(group)
		var icon:=TextureRect.new()
		icon.texture=Goods.texture(key)
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size=Vector2(23,23)
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		group.add_child(icon)
		var qty:=line(group,"",Color("f4eddd"),14)
		qty.autowrap_mode=TextServer.AUTOWRAP_OFF
		quantities[key]=[qty,caption.call(key)]
	if cargo.goods.is_empty():line(column,tr("Empty load"),Color("c7d2dc"),14)
	meter=ProgressBar.new()
	meter.max_value=1.
	meter.step=.001
	meter.show_percentage=false
	meter.custom_minimum_size.y=11
	meter.add_theme_stylebox_override("background",Ui.gauge())
	meter.add_theme_stylebox_override("fill",Ui.gauge("blue"))
	column.add_child(meter)
	detail=line(column,"",FOAM,14)
	heading_text=direction+"  ·  "+tr(MODES.get(mode,"Road"))
	image.tooltip_text=heading_text
	update_state(state.time)

func add_follow(action:Callable)->void:
	var button:=Art.medal("map","",action,false,false)
	button.tooltip_text=tr("Follow shipment on the map")
	button.accessibility_name=button.tooltip_text
	button.custom_minimum_size=Vector2(50,50)
	button.size_flags_horizontal=Control.SIZE_SHRINK_END
	button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(button)

func status(amount:float)->String:
	if cargo.get("blocked",false):return tr(str(cargo.get("status","Route closed")))
	if cargo.get("mode") in ["air","rail"] and amount>=0.:
		if amount>=1.:return tr("Waiting for free storage") if cargo.get("status","")=="Waiting for free storage" else tr("Arrived")
		if cargo.mode=="air":
			return tr("Flight %d%% · %d s to landing")%[floori(amount*100.),ceili(float(cargo.flightLeft))]
		var seconds_left:=ceili(cargo.path.size()-float(cargo.get("travelClock",0.)))
		return tr("Train %d%% · %d s to arrival")%[floori(amount*100.),seconds_left]
	match cargo.get("portStage",""):
		"storage":return tr("Waiting for free storage")
		"missing":return tr("Waiting for a dock")
		"queue":
			var wait:=ceili(float(cargo.get("berthWait",0.)))
			if wait>0:return tr("Berth · %d ahead · about %d s wait")%[int(cargo.berthRank),wait]
			return tr("Waiting for berth · %d ahead")%int(cargo.berthRank)
		"working":
			var rate:=maxf(.001,float(cargo.unloadRate))
			var seconds:=ceili((1.-amount)*float(cargo.unloadBatch)/rate)
			return tr("Unloading %d%% · about %d s left")%[floori(amount*100.),seconds]
	if float(cargo.get("restLeft",0.))>0.:
		return tr("Resting · %d s left")%ceili(cargo.restLeft)
	if amount>=0. and not cargo.get("path",[]).is_empty():
		# The plan includes travel time separately from rest and handling.
		var index:=int(cargo.get("leg",0))
		var leg:Dictionary=cargo.legs[index] if index>=0 and index<cargo.get("legs",[]).size() else {}
		var seconds:=ceili(float(leg.get("travelSeconds",0.))*(1.-amount))
		if seconds>0:return tr("Current leg %d%% · about %d s of travel left")%[floori(amount*100.),seconds]
		return tr("Current leg %d%%")%floori(amount*100.)
	return tr(str(cargo.get("status","In transit")))

func update_state(time:float)->void:
	if last_second==floori(time):return
	last_second=floori(time)
	var amount:=progress(cargo)
	meter.visible=amount>=0.
	meter.value=maxf(0.,amount)
	var waiting:bool=cargo.get("blocked",false) or cargo.get("portStage","") in ["queue","missing","storage"]
	detail.add_theme_color_override("font_color",WAIT if waiting else FOAM)
	detail.text=heading_text+"  ·  "+status(amount)
	for key:String in quantities:
		var fields:Array=quantities[key]
		var quantity:=float(cargo.goods.get(key,0.))
		fields[0].text="%s ×%s"%[fields[1],str(int(quantity)) if is_equal_approx(quantity,roundf(quantity)) else "%.1f"%quantity]
