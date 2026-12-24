extends VBoxContainer

const Art=preload("res://scripts/ui_action_art.gd")
const Ports=preload("res://scripts/port_operations.gd")
const Road=preload("res://scripts/harbor_road.gd")
const Feedback=preload("res://scripts/build_feedback.gd")
const Growth=preload("res://scripts/harbor_growth.gd")
const GOLD:=Color("f1d495")
const SEA:=Color("60caba")
const WARN:=Color("ff986b")
var inspector:Node
var metrics:Dictionary={}
var traffic:Label
var status:Label
var road:Button
var offer:Dictionary={}
var stage:=0
var offer_key:=0

func make_text(font_size:int=12,ink:=GOLD)->Label:
	var label:=Label.new()
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",ink)
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return label

func setup(owner_panel:Node)->void:
	inspector=owner_panel
	visible=false
	var panel:=PanelContainer.new()
	var frame:=StyleBoxFlat.new()
	frame.bg_color=Color("0c2232ef")
	frame.set_border_width_all(1)
	frame.border_color=Color("846034")
	frame.set_corner_radius_all(5)
	frame.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel",frame)
	add_child(panel)
	var column:=VBoxContainer.new()
	panel.add_child(column)
	traffic=make_text(13)
	column.add_child(traffic)
	for key:String in ["water","cargo","defense"]:
		var line:=HBoxContainer.new()
		column.add_child(line)
		var art:=TextureRect.new()
		art.custom_minimum_size=Vector2(29,29)
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.texture=Art.texture({"water":"fleet/transport","cargo":"fleet/hoist","defense":"fleet/quay"}[key])
		line.add_child(art)
		var desc:=make_text(12,Color("d4e4ed"))
		line.add_child(desc)
		var bar:=ProgressBar.new()
		bar.max_value=1.
		bar.step=.005
		bar.show_percentage=false
		bar.custom_minimum_size=Vector2(70,7)
		bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var bg:=StyleBoxFlat.new()
		bg.bg_color=Color("04101b")
		bg.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("background",bg)
		var fill:=bg.duplicate() as StyleBoxFlat
		bar.add_theme_stylebox_override("fill",fill)
		line.add_child(bar)
		metrics[key]=[desc,bar,fill]
	status=make_text()
	column.add_child(status)
	road=Button.new()
	road.pressed.connect(build_road)
	add_child(road)

func meter(key:String,description:String,value:float,warning:bool)->void:
	var controls:Array=metrics[key]
	controls[0].text=description
	controls[1].value=clampf(value,0.,1.)
	controls[2].bg_color=WARN if warning else SEA

func refresh(city:Dictionary,ctx:Dictionary,dock:Dictionary)->void:
	var host=inspector.host
	var age:=int(host.game.ages[city.team])
	var count:=0
	var available:=0
	var busy:=0
	var waiting:=0
	var storage:=0
	var shallow:=0
	var stranded:=0
	var draft:=Ports.draft(age)
	for b:Dictionary in ctx.economy.buildings:
		if not Ports.is_berth(b) or not Ports.active(b):continue
		count+=1
		if Ports.depth(b)>=draft:available+=1
		if b.has("unloadId"):busy+=1
	var id:="%d:%d:%d"%[city.id,ctx.c,ctx.r]
	for freight:Dictionary in host.game.get("shipments",[]):
		if freight.get("portKey","")==id and freight.get("portStage","")=="queue":waiting+=1
		if freight.get("holdingFor","")!=id:continue
		if freight.get("portStage","")=="storage":storage+=1
		elif freight.get("shallowWait",false):shallow+=1
		else:stranded+=1
	traffic.text=tr("Open berths %d/%d · Busy %d · Waiting %d")%[available,count,busy,waiting]
	var depth:=Ports.depth(dock)
	var condition:=1.-maxf(dock.get("wear",0),dock.get("scour",0))
	meter("water",tr("Depth %.2f m · Draft %.2f m")%[depth,draft],depth/float(dock.get("channelDepth",3.2)),depth<1.2*draft)
	meter("cargo",tr("Unloading %.2f/s · Workers %.1f")%[Ports.rate(dock),Ports.staff(dock)],Ports.staff(dock)/3.,waiting>0)
	meter("defense",tr("Condition %d%% · Silt %.2f m")%[roundi(condition*100.),dock.get("silt",0)],condition,condition<.65)
	var lines:=PackedStringArray()
	if storage:lines.append(tr("No storage · %d ships")%storage)
	if shallow:lines.append(tr("Waiting for the tide · %d ships")%shallow)
	if stranded:lines.append(tr("No suitable berth · %d ships")%stranded)
	if depth<draft:
		var wait:=Growth.Channel.wait_seconds(dock,draft,host.game.time)
		lines.append(tr("Entry in about %d s")%ceili(wait) if wait>=0. else tr("Dredging needed"))
	if dock.get("waitCalls",0)>0:
		lines.append(tr("Queue · mean %.1f s · longest %.1f s")%[float(dock.waitTotal)/dock.waitCalls,dock.maxWait])
	if dock.has("tide"):
		var channel:=tr("Deep basin") if dock.get("basin",false) else tr("Marked fairway") if dock.get("marked",false) or dock.get("lit",false) else tr("Open water")
		lines.append(channel+" · "+tr("Tide %+.2f m")%float(dock.tide))
		if dock.has("approach"):lines.append(tr("Mooring %.1f s · High water %.2f m")%[Ports.mooring_seconds(dock),Growth.Channel.high_water(dock)])
	var help:=PackedStringArray()
	if dock.get("craneNear",false):help.append(tr("harbour crane in reach"))
	if dock.get("onQuay",false):help.append(tr("lands on a quay"))
	if float(dock.get("shelter",0.))>0.:help.append(tr("sheltered from %d%% of the waves")%roundi(100.*float(dock.shelter)))
	if not help.is_empty():lines.append(" · ".join(help))
	if dock.has("portJob"):
		var task:String=dock.portJob.task
		lines.append(tr(Growth.LABELS[task])+" · %d%%"%int(100.*dock.portJob.done/Growth.DURATION[task]))
	var link:Dictionary=ctx.get("harborRoad",{})
	road.visible=false
	if link.has("work"):
		var next:=int(link.stage)+1
		var duration:float=Road.SECTION_SECONDS[next]*link.path.size()
		lines.append(tr(Road.TITLES[next])+" · %d%%"%int(100.*link.work/duration))
	elif not link.is_empty():
		lines.append(tr("Guarded harbor road") if link.stage==2 and not link.get("unstaffed",false) else tr("Harbor road"))
	if link.get("closed",false):lines.append(tr("Road closed · Check crossings and borders"))
	elif link.get("unstaffed",false):lines.append(tr("Port guard paused · Check staff and siege"))
	if ctx.has("districtOf") and age>=1 and dock.get("cargoYard",false) and not link.has("work") and int(link.get("stage",0))<mini(age,2):
		var key:=hash([city.id,ctx.c,ctx.r,age,link.get("stage",0),floori(host.game.time/10.),host.game.get("crossingRevision",0)])
		if key!=offer_key:
			offer_key=key
			offer=Road.quote(host,city,ctx)
		if not offer.is_empty():
			stage=offer.stage
			road.visible=true
			road.text=tr(Road.TITLES[stage])+" · "+tr("%d sections")%offer.path.size()
			road.tooltip_text=Feedback.format(offer.price)+" · %d s"%int(offer.seconds)
			Art.decorate(road,"services" if stage==1 else "wall",32)
			lines.append(road.tooltip_text)
		else:lines.append(tr("No safe land route to town"))
	status.text="\n".join(lines)
	status.visible=not lines.is_empty()

func build_road()->void:
	var b:Variant=inspector.selected()
	if not b is Dictionary or b.type!="dock" or not b.get("cargoYard",false):return
	var host=inspector.host
	var city:Dictionary=host.game.cities[host.active_city_index]
	var ctx:Dictionary=host.current_build_context()
	if city.team!=0 or ctx.team!=0 or stage<1:return
	var plan:=Road.quote(host,city,ctx)
	# If borders changed while the inspector was open, show the revised
	# price first. An outdated button cannot buy a longer route.
	if plan==offer and Road.order(host,city,ctx,stage):
		host.update_resources_status()
		host.update_status(tr(Road.TITLES[stage]))
	else:host.update_status(tr("Check materials, shoreline clearance and access."))
	offer_key=0
	inspector.refresh()
