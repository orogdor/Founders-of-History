extends Control
## Canvas-only status display. It has no authority over the camera, simulation,
## bag or targets. Gear icons and the frame styles are shared between draws.
const Kit=preload("res://scripts/player_kit.gd")
const Journey=preload("res://scripts/player_journey.gd")
const Ui=preload("res://scripts/ui_theme.gd")
const Art=preload("res://scripts/gilt_box.gd")
const INK:=Color("06111df0")
const LIGHT:=Color("fff1cf")
const GOLD:=Color("ffd482")
const GREEN:=Color("bde6a8")
const RED:=Color("ff9880")
const WHITE:=Color("fefcf3")
const PORTRAITS:={"warden":"spearman","ranger":"scout","traveller":"settler"}
var s:Node
var frame:StyleBox
var lit:StyleBox
var plaque:StyleBox
var portrait:Texture2D
var heading:Font
var body:Font
var display:Font
var announce:=""
var announce_age:=0.
var scar:=0.
var hit:=0.
var hit_line:=""
var hit_critical:=false
var pain:=0.
var pain_text:=""
var meters:={}
var bars:={}
var hero_name:=""
var drawn_at:=0.

func setup(owner_:Node)->void:
	s=owner_
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame=Ui.card("normal",0.,0.)
	lit=Ui.card("lit",0.,0.)
	plaque=Ui.gilt(12,2,2)
	body=Ui.font()
	heading=Ui.bold()
	display=Ui.title_font()
	for id:String in ["green","gold","red","blue"]:
		bars[id]=Art.kit("gauge_"+id)
	hide()

func toast(line:String)->void:
	announce=line
	announce_age=3.8

func hurt(result:Dictionary)->void:
	pain=.8
	pain_text=tr("Parried","player_hero") if result.get("parried",false) else tr("Blocked","player_hero") if int(result.get("hurt",0))==0 else "−%d"%int(result.hurt)
	if int(result.get("hurt",0))>0:scar=.53

func strike(result:Dictionary)->void:
	hit_line=""
	if result.get("hit",false):
		hit=.82
		hit_critical=result.get("critical",false)
		hit_line="" if result.get("kind")=="camp" else str(int(result.damage))+("!" if hit_critical else "")

func advance(dt:float)->void:
	for key:String in ["hit","pain","scar","announce_age"]:set(key,maxf(0.,float(get(key))-dt))
	drawn_at-=dt
	if drawn_at<=0.:
		drawn_at=.025
		queue_redraw()

func text(line:String,x:float,y:float,width:float,pt:int,tint:=LIGHT,align:=HORIZONTAL_ALIGNMENT_LEFT,font:Font=null)->void:
	if line.is_empty() or width<1:return
	var f:Font=font if font!=null else heading
	var px:=pt
	while px>11 and f.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:px-=1
	draw_string_outline(f,Vector2(x,y),line,align,width,px,4,Color(.02,.03,.04,.86*tint.a))
	draw_string(f,Vector2(x,y),line,align,width,px,tint)

func center(line:String,at:Vector2,width:float,pt:int,tint:=LIGHT,font:Font=null)->void:
	text(line,at.x-width*.5,at.y,width,pt,tint,HORIZONTAL_ALIGNMENT_CENTER,font)

func fade(tint:Color,alpha:float)->Color:
	tint.a=clampf(alpha,0.,1.)
	return tint

func meter(at:Vector2,extent:Vector2,fraction:float,id:String)->void:
	draw_rect(Rect2(at-Vector2.ONE,extent+Vector2.ONE*2.),Color("b89755"))
	draw_rect(Rect2(at,extent),Color("0a1014"))
	var ratio:=clampf(fraction,0.,1.)
	var image:Texture2D=bars[id]
	if ratio>0.:draw_texture_rect_region(image,Rect2(at,extent*Vector2(ratio,1.)),Rect2(Vector2.ZERO,Vector2(image.get_size())*Vector2(ratio,1.)))

func _draw()->void:
	if not is_instance_valid(s) or not s.live or s.p.calling.is_empty():return
	var p:Dictionary=s.p
	var a:Dictionary=s.stats
	var k:=clampf(minf(size.x/1160.,size.y/650.),.5,1.55)
	var span:=size/k
	var mid:=span*.5
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*k)
	if scar>0.:
		for i in 12:
			draw_rect(Rect2(Vector2.ZERO,span).grow(-3.*i),Color(.66,.035,.01,scar*(1.-i/12.)),false,6.)
	draw_hero(p,a,span)
	draw_belt(p,a,span)
	draw_compass(mid.x,span)
	draw_aim(mid,a)
	draw_controls(span,a,p)
	if not s.w.alarm.text.is_empty():
		center(s.w.alarm.text,Vector2(mid.x,101.),span.x*.44,17,RED)
	elif s.w.notice_age<6. and not s.aiming:
		center(s.w.notice.text,Vector2(mid.x,101.),span.x*.37,16,LIGHT)
	if s.paused():
		center(tr("Paused   ·   P to resume","player_hero"),mid+Vector2(0,104),450,25,GOLD,display)
	elif announce_age>0.:
		center(announce,Vector2(mid.x,span.y-117.),minf(span.x-60.,920.),18,fade(GOLD,announce_age*3.))

func draw_hero(p:Dictionary,a:Dictionary,span:Vector2)->void:
	var y:=span.y-93.
	draw_style_box(plaque,Rect2(34.,y,275.,76.))
	var call:String=p.calling
	if portrait==null or hero_name!=call:
		hero_name=call
		portrait=load("res://assets/ui/ui-art-v263_unit_"+str(PORTRAITS.get(call,"scout"))+".webp")
	var face:=Vector2(57.,y+34.)
	draw_circle(face,41.,INK)
	if portrait!=null:
		var points:=PackedVector2Array()
		var uv:=PackedVector2Array()
		for i in 36:
			var u:=Vector2.from_angle(i*TAU/36.)
			points.append(face+u*35.)
			uv.append(Vector2.ONE*.5+u*.44)
		draw_polygon(points,PackedColorArray([Color.WHITE]),uv,portrait)
	draw_texture_rect(Art.kit("ring_lit"),Rect2(face-Vector2.ONE*43.,Vector2.ONE*86.),false)
	draw_circle(face+Vector2(0,32),15.,GOLD)
	draw_circle(face+Vector2(0,32),13.5,INK)
	center(str(int(p.level)),face+Vector2(0,38.),31.,18)
	var pos:=Vector2(105.,y+14.)
	meter(pos,Vector2(183.,17.),float(p.hp)/a.hp,"red")
	center("%d / %d"%[ceili(p.hp),int(a.hp)],pos+Vector2(92.,14.),164,16)
	meter(pos+Vector2(0,23),Vector2(183.,13.),float(p.stamina)/a.stamina,"green")
	center("%d / %d"%[ceili(p.stamina),int(a.stamina)],pos+Vector2(92.,34.5),166.,14)
	var base:=Kit.xp_for_level(int(p.level))
	meter(pos+Vector2(0,43.),Vector2(183.,5.),1. if p.level>=Kit.MAX_LEVEL else float(p.xp-base)/maxi(1,Kit.next_xp(p)-base),"gold")
	text(str(p.name),31.,y-13.,161.,19,GOLD,HORIZONTAL_ALIGNMENT_LEFT,display)
	if p.points>0:text(tr("C   +%d skill","player_hero")%p.points,199.,y-13.,98.,16,GREEN,HORIZONTAL_ALIGNMENT_RIGHT)

func draw_belt(p:Dictionary,a:Dictionary,span:Vector2)->void:
	var left:=span.x*.5-125.
	for n in range(1,5):
		var stack:=Journey.shortcut(p,n)
		var worn:bool=not stack.is_empty() and Kit.is_equipped(p,stack.uid)
		var corner:=Vector2(left+(n-1)*64,span.y-74.)
		draw_style_box(lit if worn else frame,Rect2(corner,Vector2(57.,57.)))
		if worn:draw_rect(Rect2(corner+Vector2(5.,51.),Vector2(47.,2.)),GOLD)
		if not stack.is_empty():
			var icon:=Kit.icon(stack.id)
			if icon!=null:draw_texture_rect(icon,Rect2(corner+Vector2.ONE*6,Vector2.ONE*45),false)
			if int(stack.count)>1:text(str(int(stack.count)),corner.x+20.,corner.y+49.,30.,16,LIGHT,HORIZONTAL_ALIGNMENT_RIGHT)
			elif float(stack.wear)<=0.:text("!",corner.x+29.,corner.y+45.,21.,24,RED)
		draw_circle(corner+Vector2(5.,4.),11.,INK)
		center(str(n),corner+Vector2(5.,10.),23.,16,GOLD)
	var label:=Kit.title(a.weapon) if not str(a.weapon).is_empty() else tr("Fists","player_hero")
	if a.ranged:label+="   ·   "+tr("%d shots","player_hero")%Kit.ammo(p)
	center(label,Vector2(span.x*.5,span.y-87.),298.,17)

func draw_compass(cx:float,span:Vector2)->void:
	var width:=minf(span.x*.39,440.)
	var half:=width*.5
	var yaw:float=s.w.yaw
	draw_style_box(frame,Rect2(cx-half,13.,width,38.))
	for i in 32:
		var az:=wrapf(i*TAU/32.+yaw,-PI,PI)
		if absf(az)>1.24:continue
		var x:=cx+az*(half-12.)/1.26
		if i%4==0:center(tr(["N","NE","E","SE","S","SW","W","NW"][i/4]),Vector2(x,39.),33.,18,GOLD if i==0 else LIGHT,display)
		else:draw_line(Vector2(x,30.),Vector2(x,36. if i%2 else 39.),Ui.GOLD_DIM,1.3)
	draw_colored_polygon(PackedVector2Array([Vector2(cx-6.,15.),Vector2(cx+6.,15.),Vector2(cx,23.)]),GOLD)
	if not s.goal.is_empty():
		var delta:Vector2=s.goal.at-s.foot()
		var az:=wrapf(atan2(delta.x,-delta.y)+yaw,-PI,PI)
		var x:=cx+clampf(az/1.26,-1.,1.)*(half-10.)
		diamond(Vector2(x,48.),7.,GOLD)
		var arrow:="‹  " if az< -1.26 else ""
		var suffix:="  ›" if az>1.26 else ""
		center(arrow+str(s.goal.title)+"   ·   "+tr("%d m","player_hero")%roundi(delta.length())+suffix,Vector2(cx,73.),380.,17,GOLD)
	elif s.p.tracking not in ["off","story"]:
		center(s.tracking_name()+"   ·   "+tr("No sign nearby","player_hero"),Vector2(cx,70.),380.,16,GOLD)
	if s.p.tracking!="off":
		var caption:=Journey.story_name(s.p)
		var line:=Journey.story_goal(s.p)
		if s.p.tracking=="work" and not s.p.delivery.is_empty():
			caption=Journey.order_name(s.p.delivery.order)
			line=(tr("Return to %s.","player_hero")%s.p.delivery.name) if Journey.delivery_ready(s.p) else Journey.order_text(s.p,s.p.delivery.order)
			if Journey.issuer(s.host.game,s.p).is_empty():line=tr("The town has fallen. See the journal for options.","player_hero")
		text("J   ·   "+caption,24.,36.,cx-half-40.,19,GOLD,HORIZONTAL_ALIGNMENT_LEFT,display)
		var width_:float=minf(cx-half-42.,306.)
		var point:=Vector2(24.,58.)
		draw_multiline_string_outline(heading,point,line,HORIZONTAL_ALIGNMENT_LEFT,width_,16,3,4,INK)
		draw_multiline_string(heading,point,line,HORIZONTAL_ALIGNMENT_LEFT,width_,16,3,LIGHT)

func diamond(at:Vector2,r:float,color:Color)->void:
	var points:=PackedVector2Array([at+Vector2.UP*r,at+Vector2.RIGHT*r,at+Vector2.DOWN*r,at+Vector2.LEFT*r,at+Vector2.UP*r])
	draw_colored_polygon(points,color)
	draw_polyline(points,INK,1.4,true)

func draw_aim(mid:Vector2,a:Dictionary)->void:
	var f:Dictionary=s.foe
	var color:=GOLD if f.get("reach",false) else WHITE
	if not f.is_empty():
		var where:=mid-Vector2(0.,mid.y*.44)
		# The combat reach test uses the edge of a hitbox. The compass and
		# target label both show the horizontal distance to its centre.
		var meters:=float(f.get("distance",0.))
		if f.get("position") is Vector3:
			var at:Vector3=f.position
			meters=s.foot().distance_to(Vector2(at.x,at.z))
		var info:=str(f.get("name",""))+"   ·   "+tr("%d m","player_hero")%roundi(meters)
		if f.get("neutral",false):
			info=tr("Attack camp · %s","player_hero")%info
			color=Color("f7bb60")
		center(info,where,420.,19,color)
		meter(where+Vector2(-94.,9.),Vector2(188.,6.),float(f.get("hp",0))/maxf(1.,float(f.get("max",1))),"red")
		if not f.get("reach",true):center(tr("Move closer","player_hero"),where+Vector2(0.,38.),244.,16,LIGHT)
	if s.fight.get("incoming",-1.)>=0.:
		center(tr("%s attacks!","player_hero")%s.fight.get("threat",""),mid-Vector2(0.,75.),350.,21,RED)
	var spread:float=4.5 if s.aiming else 8. if a.ranged else 5.5
	for i in 4:
		var dir:=Vector2.from_angle(i*PI/2.)
		if a.ranged or not f.is_empty():
			draw_line(mid+dir*spread,mid+dir*(spread+5.),INK,3.)
			draw_line(mid+dir*spread,mid+dir*(spread+5.),color,1.6)
		if hit>.51:
			dir=dir.rotated(PI*.25)
			draw_line(mid+dir*9.,mid+dir*15.,GOLD if hit_critical else RED,3.)
	draw_circle(mid,2.9,INK)
	draw_circle(mid,1.8,color)
	var recovery:=preload("res://scripts/player_combat.gd").recovery(s.p,s.game_time)
	if recovery>0.:draw_arc(mid,22.,-PI/2.,TAU*(1.-recovery)-PI/2.,24,GOLD,2.,true)
	if hit>0.:center(hit_line,mid+Vector2(35.,-50.+hit*33.),80.,27,fade(GOLD if hit_critical else WHITE,hit*4))
	if pain>0.:center(pain_text,mid+Vector2(-62.,70.-pain*32.),125.,24,fade(RED,pain*4))

func draw_controls(span:Vector2,a:Dictionary,p:Dictionary)->void:
	var right:=span.x-340.
	text(tr("I  Pack    ·    C  Skills    ·    J  Journal","player_hero"),right,35.,318.,17,LIGHT,HORIZONTAL_ALIGNMENT_RIGHT)
	text(tr("F1  Controls    ·    Esc  Strategy","player_hero"),right,57.,318.,15,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	var skill:=Journey.technique(p)
	var delay:float=float(p.get("powerReady",0.))-s.game_time
	var active:float=float(p.get("powerUntil",0.))-s.game_time
	if active>0.:skill+="   %d s"%ceili(active)
	elif delay>0.:skill+="   %d s"%ceili(delay)
	text("R   "+skill,right,span.y-79.,318.,18,GREEN if active>0. else GOLD if delay<=0. else LIGHT,HORIZONTAL_ALIGNMENT_RIGHT)
	text(tr("Left  Shoot    ·    Right  Aim","player_hero") if a.ranged else tr("Left  Strike    ·    Right  Guard","player_hero"),right,span.y-52.,318.,17,LIGHT,HORIZONTAL_ALIGNMENT_RIGHT)
	text(tr("Q  Dodge    ·    Tab  Compass","player_hero"),right,span.y-29.,318.,16,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	if s.host.detail_loading_initial:
		text(tr("Loading nearby woods…","player_hero"),right,80.,318.,15,LIGHT,HORIZONTAL_ALIGNMENT_RIGHT)
	if not s.aiming and not s.guard:
		var hint:=str(s.w.hero_passage)
		if hint.is_empty() and not s.service.is_empty():hint="E    "+str(s.service.name)
		if not s.loose.is_empty():
			if not hint.is_empty():hint+="    ·    "
			hint+=tr("F    Pick up","player_hero")+"   "+Kit.title(s.loose.id)
		elif not s.supply.is_empty():
			if not hint.is_empty():hint+="    ·    "
			hint+="F    "+tr("Gather","player_hero")+"   "+Kit.title(s.supply.id)
		if not hint.is_empty():
			var extent:=heading.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+42.
			var at:=Vector2(span.x*.5,span.y*.5+85.)
			draw_style_box(frame,Rect2(at-Vector2(extent*.5,21.),Vector2(extent,39.)))
			center(hint,at+Vector2(0.,5.),extent-20.,18,GOLD)
