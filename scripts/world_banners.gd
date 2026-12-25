extends RefCounted
## Banners of towns, villages and forces on the campaign map. Drawn over the 3D map
## by world_resource_overlay.gd; every value comes from the running campaign.

const Setup=preload("res://scripts/match_setup.gd")
const Rules=preload("res://scripts/diplomacy_rules.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const Raids=preload("res://scripts/world_raids.gd")
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Rural=preload("res://scripts/ai_rural.gd")
const UiTheme=preload("res://scripts/ui_theme.gd")
const FOOD:=preload("res://assets/ui/ui-art-v263_res_food.webp")

var overlay: Control
var host: Node
var regions: Array=[] # clickable: {rect, kind, id, tile}
var strengths: Dictionary={}
var clock:=1.0
var taken: Array[Rect2]=[]

func tick(delta: float) -> void:
	clock+=delta
	if clock<.6:return
	clock=0.0;strengths.clear()
	for unit in host.game.get("units",[]):
		if float(unit.get("hp",0))<=0 or ArmyExperience.is_garrisoned(unit):continue
		var key:="%d:%d"%[int(unit.team),int(unit.get("armyId",0))]
		strengths[key]=int(strengths.get(key,0))+1

func unit_scale() -> float:
	return clampf(overlay.size.y/900.0,.72,1.7)*(1.0-.16*smoothstep(70.0,190.0,float(host.zoom)))

func hit(at: Vector2) -> Dictionary:
	for i in range(regions.size()-1,-1,-1):
		if regions[i].rect.has_point(at):return regions[i]
	return {}

func draw(view: Control) -> void:
	overlay=view;regions.clear();taken.clear()
	draw_places()
	draw_forces()
	draw_towns()

func screen(at: Vector3) -> Variant:
	if host.camera.is_position_behind(at):return null
	var p:Vector2=host.camera.unproject_position(at)
	return p if Rect2(Vector2(-130,-60),overlay.size+Vector2(260,130)).has_point(p) else null

## One look for every town on both maps: the residents in a carved ring over the colour of the
## realm, the name in gilt capitals on an enamel plate. `state` is normal, lit or warn.
static var plates:={}
static func plate(state: String) -> StyleBox:
	if not plates.has(state):plates[state]=UiTheme.card(state,0,0)
	return plates[state]

static func measure(name: String,u: float,tail: float) -> Vector2:
	return Vector2(UiTheme.title_font().get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(16*u)).x+34.0*u+22.0*u+tail,28.0*u)

static func paint(view: CanvasItem,rect: Rect2,name: String,count: String,tint: Color,u: float,state:="normal",progress:=-1.0,growing:=true) -> Vector2:
	var radius:=17.0*u;var hub:=Vector2(rect.position.x+radius,rect.get_center().y)
	var body:=Rect2(hub.x,rect.position.y,rect.end.x-hub.x,rect.size.y)
	view.draw_rect(body.grow(1.5*u).grow_individual(0,-2*u,0,3*u),Color(0,0,0,.30))
	view.draw_style_box(plate(state),body)
	view.draw_rect(Rect2(hub.x,rect.position.y+3.2*u,body.size.x-3.4*u,2.4*u),Color(tint,.92))
	var letters:=UiTheme.title_font();var size:=roundi(16*u);var at:=Vector2(rect.position.x+radius*2+8*u,rect.get_center().y+size*.40+1.0*u)
	view.draw_string(letters,at+Vector2(0,1.2*u),name,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(0,0,0,.65))
	view.draw_string(letters,at,name,HORIZONTAL_ALIGNMENT_LEFT,-1,size,UiTheme.TEXT_TITLE)
	view.draw_circle(hub+Vector2(0,2.5*u),radius+3.0*u,Color(0,0,0,.34),true,-1.0,true)
	view.draw_circle(hub,radius,Color("0b1826"),true,-1.0,true)
	view.draw_circle(hub,radius-(2.6*u if progress>=0.0 else 0.0),tint.darkened(.20),true,-1.0,true)
	view.draw_circle(hub-Vector2(0,radius*.22),radius*.62,Color(tint.lightened(.22),.34),true,-1.0,true)
	# The rim of an own town fills up to the next resident.
	if progress>=0.0:
		view.draw_arc(hub,radius-1.3*u,-PI/2,TAU-PI/2,40,Color(1,1,1,.14),2.6*u,true)
		if progress>.01:view.draw_arc(hub,radius-1.3*u,-PI/2,-PI/2+TAU*progress,40,Color("ffe08a") if growing else Color("e08a68"),2.6*u,true)
	var ring:=radius/.76
	view.draw_texture_rect(UiTheme.Gilt.kit("ring_lit" if state=="lit" else "ring"),Rect2(hub-Vector2.ONE*ring,Vector2.ONE*ring*2.0),false)
	var bold:=UiTheme.bold();var digits:=roundi((15 if count.length()<3 else 12)*u)
	var wide:=bold.get_string_size(count,HORIZONTAL_ALIGNMENT_LEFT,-1,digits).x
	view.draw_string_outline(bold,hub+Vector2(-wide*.5,digits*.36),count,HORIZONTAL_ALIGNMENT_LEFT,-1,digits,roundi(3*u),Color(0,0,0,.65))
	view.draw_string(bold,hub+Vector2(-wide*.5,digits*.36),count,HORIZONTAL_ALIGNMENT_LEFT,-1,digits,Color.WHITE)
	return hub

func alarm(city: Dictionary) -> String:
	if city.get("besieged",false):return "siege"
	for raid in host.game.get("raidsV276",[]):
		if int(raid.get("target_c",-1))==int(city.c) and int(raid.get("target_r",-1))==int(city.r):return "raid"
	if city.economy.realms[int(city.team)].get("foodShortage",false):return "food"
	return ""

func draw_towns() -> void:
	var u:=unit_scale()
	var pulse:=.5+.5*sin(Time.get_ticks_msec()*.006)
	var shown: Array=[]
	for city:Dictionary in host.game.get("cities",[]):
		if int(city.team)!=0 and not Campaign.visible_now(host.game,0,city):continue
		var key:=str(int(city.id))
		var ground:Vector3=host.cell_position(Vector2i(int(city.c),int(city.r)))+Vector3(1,0,1)
		ground=host.world_towns.banner_point(key,ground)
		ground.y=host.world_marker_height(ground)
		# The banner hangs behind the town, so it never covers its streets.
		var reach:float=host.world_towns.core_drawn(key)
		var away:Vector3=-host.camera.global_transform.basis.z;away.y=0.0
		var p:Variant=screen(ground+away.normalized()*reach*.92+Vector3.UP*.18)
		if p!=null:shown.append([p,city,screen(ground)])
	shown.sort_custom(func(a,b):return a[0].y<b[0].y)
	for entry in shown:
		var p:Vector2=entry[0];var city:Dictionary=entry[1];var team:=int(city.team);var own:=team==0
		var realm:Dictionary=city.economy.realms[team];var tint:=Setup.tint(team)
		var active:bool=own and int(host.active_city_index)<host.game.cities.size() and host.game.cities[int(host.active_city_index)]==city
		var name:=str(city.get("name","Town"))
		var trouble:=alarm(city) if own else ""
		var relation:=str(Rules.relation(host.game,0,team)) if not own else ""
		var tail:=(26.0*u if not trouble.is_empty() else 0.0)+(22.0*u if relation=="war" else 0.0)
		var full:=measure(name,u,tail);var tall:=full.y;var radius:=17.0*u
		var rect:=Rect2(Vector2(p.x-full.x*.5,p.y-tall-13*u),full)
		for other in taken:
			if other.intersects(rect):rect.position.y=other.position.y-tall-10*u
		taken.append(rect)
		var edge:=UiTheme.GOLD_BRIGHT if active else Color("e06a50") if relation=="war" else Color("8fd0a0") if relation=="friendly" else UiTheme.GOLD if own else tint.lightened(.25)
		# Pointer to the town itself.
		if entry[2]!=null:
			var foot:=Vector2(rect.get_center().x,rect.end.y)
			overlay.draw_line(foot,Vector2(p.x,p.y-2*u),Color(0,0,0,.4),3.4*u,true)
			overlay.draw_line(foot,Vector2(p.x,p.y-2*u),Color(edge,.9),1.6*u,true)
			overlay.draw_circle(Vector2(p.x,p.y-1*u),3.4*u,Color(0,0,0,.5));overlay.draw_circle(Vector2(p.x,p.y-1*u),2.4*u,edge)
		var progress:=clampf(float(realm.get("growthProgress",0))/maxf(.01,float(realm.get("growthNeed",1))),0,1) if own else -1.0
		var hub:=paint(overlay,rect,name,str(floori(float(realm.pop))),tint,u,"lit" if active else "warn" if relation=="war" else "normal",progress,not realm.get("foodShortage",false) and not realm.get("housingShortage",false))
		var mark:=Vector2(rect.end.x-18*u,rect.get_center().y)
		if trouble=="food":overlay.draw_texture_rect(FOOD,Rect2(mark-Vector2.ONE*10*u,Vector2.ONE*20*u),false,Color(1,.62+.3*pulse,.55))
		elif not trouble.is_empty() or relation=="war":swords(mark,8.0*u,Color("ff8a66").lerp(Color("ffd2b0"),pulse if not trouble.is_empty() else 0.0))
		regions.append({"rect":rect.grow(3*u).merge(Rect2(hub-Vector2.ONE*radius,Vector2.ONE*radius*2)),"kind":"city","id":int(city.id),"tile":Vector2i(int(city.c),int(city.r)),"own":own,"alarm":trouble,"relation":relation})

func swords(at: Vector2,size: float,color: Color) -> void:
	for side in [-1.0,1.0]:
		overlay.draw_line(at+Vector2(-size*.8*side,size*.8),at+Vector2(size*.8*side,-size*.8),color,size*.24,true)
		overlay.draw_line(at+Vector2(-size*.75*side,size*.15),at+Vector2(-size*.15*side,size*.75),color,size*.20,true)

## Villages and ruins: a small tag near by, only a dot from afar.
func draw_places() -> void:
	var u:=unit_scale();var font:Font=host.game_hud.ui_font;var near:=float(host.zoom)<42.0
	if float(host.zoom)>120.0:return
	for landmark:Dictionary in host.game.get("landmarks",[]):
		if landmark.get("destroyedV276",false):continue
		var tile:=Vector2i(int(landmark.c),int(landmark.r))
		if not host.reveal_all and not host.game.explored[0].has("%d:%d"%[tile.x,tile.y]):continue
		var ground:Vector3=host.cell_position(tile)+Vector3(1,0,1);ground.y=host.world_marker_height(ground)
		var p:Variant=screen(ground+Vector3.UP*.55)
		if p==null:continue
		var village:bool=landmark.kind=="village";var raiders:bool=village and Discoveries.village_type(landmark)=="raiders"
		var color:=Color("d8644c") if raiders else Color("e2bd62") if village else Color("a9b4ba")
		if landmark.get("claimedBy")!=null:color=Setup.tint(int(landmark.claimedBy))
		if not near:
			overlay.draw_circle(p,4.6*u,Color(0,0,0,.5));overlay.draw_circle(p,3.5*u,color);continue
		var text:=tr("Bandit village") if raiders else tr("Merchant village") if village else tr(str(landmark.get("title","Ancient ruins")))
		if village and not raiders:
			var profile:String=landmark.get("villageEconomy",{}).get("profile","")
			text=tr(str(Discoveries.VILLAGE_PROFILES.get(profile,{}).get("name","Merchant village")))
		tag(p,text,color,font,u,{"kind":"landmark","tile":tile,"own":false})
	if host.selected.x>=0:
		var key:=preload("res://scripts/district_context.gd").key(host.selected)
		for parent:Dictionary in host.game.cities:
			var ctx:Dictionary=parent.get("districts",{}).get(key,{})
			if ctx.is_empty() or int(parent.team)!=0 and not Campaign.visible_now(host.game,0,ctx):continue
			var kind:=Rural.village_kind(parent,ctx)
			if kind.is_empty():continue
			var ground:Vector3=host.cell_position(host.selected)+Vector3(1,0,1);ground.y=host.world_marker_height(ground)
			var p:Variant=screen(ground+Vector3.UP*.6)
			if p!=null:tag(p,str(parent.name)+" · "+tr(kind),Setup.tint(int(parent.team)),font,u,{"kind":"landmark","tile":host.selected,"own":false})

func tag(p: Vector2,text: String,color: Color,font: Font,u: float,region: Dictionary) -> void:
	var size:=roundi(12.5*u);var width:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var rect:=Rect2(p.x-(width+27*u)*.5,p.y-23*u,width+27*u,22*u)
	taken.append(rect)
	overlay.draw_style_box(plate("normal"),rect)
	overlay.draw_circle(Vector2(rect.position.x+11*u,rect.get_center().y),4.6*u,Color("2b1504"));overlay.draw_circle(Vector2(rect.position.x+11*u,rect.get_center().y),3.5*u,color)
	overlay.draw_string(font,Vector2(rect.position.x+19*u,rect.get_center().y+size*.36),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color("e9dcc0"))
	region.rect=rect;regions.append(region)

## Shields over armies, raiders and ships. The number counts the standing soldiers.
func draw_forces() -> void:
	var u:=unit_scale()
	for i:int in host.army_markers:
		if i>=host.game.armies.size():continue
		var army:Dictionary=host.game.armies[i];var icon:Node3D=host.army_markers[i]
		var men:=int(strengths.get("%d:%d"%[int(army.team),int(army.get("id",0))],0))
		var chosen:bool=int(army.team)==0 and host.selected_entity=="army" and host.selected_army()==army
		shield(icon.position+Vector3.UP*(.62*icon.scale.y),Setup.tint(int(army.team)),str(men) if men>0 else "",u,chosen,false)
	for key in host.raid_markers:
		var icon:Node3D=host.raid_markers[key];var men:=0
		for raid in host.game.get("raidsV276",[]):
			if str(raid.id)==str(key):men=roundi(float(raid.get("men",0)))
		shield(icon.position+Vector3.UP*(.62*icon.scale.y),Color("a8392b"),str(men) if men>0 else "",u,false,true)

func shield(at: Vector3,tint: Color,text: String,u: float,chosen: bool,hostile: bool) -> void:
	var p:Variant=screen(at)
	if p==null:return
	var w:=10.5*u;var h:=13.5*u;var c:Vector2=p-Vector2(0,h)
	var outline:=PackedVector2Array([c+Vector2(-w,-h),c+Vector2(w,-h),c+Vector2(w,h*.15),c+Vector2(w*.62,h*.68),c+Vector2(0,h),c+Vector2(-w*.62,h*.68),c+Vector2(-w,h*.15)])
	var shade:=PackedVector2Array()
	for corner in outline:shade.append(corner+Vector2(1.2,2.6)*u)
	overlay.draw_colored_polygon(shade,Color(0,0,0,.38))
	overlay.draw_colored_polygon(outline,tint.darkened(.18))
	overlay.draw_colored_polygon(PackedVector2Array([outline[0],outline[1],outline[2],c+Vector2(-w,h*.15)]),tint)
	outline.append(outline[0])
	overlay.draw_polyline(outline,Color("2b1504"),(4.6 if chosen else 3.8)*u,true)
	overlay.draw_polyline(outline,Color("fff0c4") if chosen else Color("ff9a78") if hostile else Color("dda23c"),(2.6 if chosen else 2.0)*u,true)
	overlay.draw_polyline(outline,Color(1,.95,.78,.85),.7*u,true)
	if text.is_empty():
		swords(c-Vector2(0,2*u),6.0*u,Color(1,.96,.86));return
	var font:Font=host.game_hud.ui_bold;var size:=roundi((13 if text.length()<3 else 10)*u)
	var width:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	overlay.draw_string_outline(font,c+Vector2(-width*.5,size*.24),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,roundi(3*u),Color(0,0,0,.7))
	overlay.draw_string(font,c+Vector2(-width*.5,size*.24),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color.WHITE)
