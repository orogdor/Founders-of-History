extends RefCounted
## Dress the already cut span, never a second opening guessed from room bounds.
const Kit = preload("res://scripts/envelope_kit.gd")
const Profiles = preload("res://scripts/envelope_profiles.gd")
const Plan = preload("res://scripts/house_plan_geometry.gd")
const Roman = preload("res://scripts/iron_age_architecture.gd")
const Face = Kit.Face
const GLASS := ["factoryWindow","sash","glazed","pictureWindow"]
const STONE := ["megalith","rubble","ashlar","dressed","order","buttress","quoin","palace"]
const BRICK := ["bond","net","flattile","bay"]

const GLAZING = preload("res://scripts/envelope_glass.gdshader")
const PANE = preload("res://assets/domestic/shell/panes.png")
static var glazing := {}

static func glass(style:String,cols:int,rows:int) -> ShaderMaterial:
	if not glazing.has(style):
		var pigment := ShaderMaterial.new()
		pigment.shader = GLAZING
		pigment.set_shader_parameter("pane",PANE)
		pigment.set_shader_parameter("divisions",Vector2(cols,rows))
		var warmth := "ddd4b0" if style=="sash" else "adb9b2" if style=="factoryWindow" else "a0b7df"
		pigment.set_shader_parameter("tint",Color(warmth))
		pigment.set_shader_parameter("unevenness",1. if style=="sash" else .62 if style=="factoryWindow" else .13)
		glazing[style] = pigment
	return glazing[style]

# Keep the opening width set by the plan. Folding each leaf back is allowed
# only when the adjacent stretch is solid and ends before the next opening.
static func clearance(frame:Dictionary,axis:Vector3,mid:Vector3,width:float,model:Node3D) -> Vector2:
	var room := Vector2.ZERO
	if frame.get("curved",false):return room
	for p:Vector2 in frame.edge:
		var x:float = (model.local(p)-mid).dot(axis)
		room[int(x>0.)] = maxf(0.,absf(x)-width*.5-.15)
	for point:Vector2 in frame.neighbours:
		var x:float = (model.local(point)-mid).dot(axis)
		if absf(x)>width*.5+.002:
			var side := int(x>0.)
			room[side] = minf(room[side],maxf(0.,(absf(x)-width*.5)*.49-.05))
	return room

static func build(model:Node3D,kit:Kit,plan:Dictionary,frame:Dictionary,a:Vector3,b:Vector3,age:int,lo:float,hi:float) -> void:
	var opening:Dictionary = frame.opening
	var style := str(opening.get("style",""))
	var section := Profiles.get_section(frame.finish)
	var w := a.distance_to(b)
	var centre := (a+b)*.5
	var n := (b-a).normalized().cross(Vector3.UP)
	if n.dot(frame.outward)<0.:n = -n
	var f := Face.new(kit,centre,n)
	var clearance_m := clearance(frame,f.basis.x,centre,w,model)
	var face := maxf(.075,maxf(section.head,section.foot)*.5)
	if frame.finish in ["wood","stave","bamboo","weave"]:face = .111
	var zone := str(plan.get("regionalArchitectureV1",{}).get("climate","temperate"))
	if opening.type=="window":
		window(f,model,age,section,face,w,lo,hi,style,clearance_m,zone,frame.height)
	else:
		door(f,model,plan,age,section,face,w,hi,style,clearance_m,zone,frame.height)

# The Blender head and the haunch share an intrados curve. The former
# projects in front of both jambs, the latter fills the corners all the
# way through the wall. A relieving arch above a *flat* opening uses only
# the outer band of stones.
static func arch(f:Face,w:float,y:float,z:float,rise:float,red:bool,through:=true) -> void:
	if through:f.piece("BrickHaunch" if red else "StoneHaunch",0,y+rise*.511,0,w,rise*1.022,z*2.+.012)
	f.piece("BrickHead" if red else "StoneHead",0,y+rise*.74,0,w*1.3,rise*1.48,z*2.+.196)

static func window(f:Face,model:Node3D,age:int,section:Profiles.Section,z:float,w:float,lo:float,hi:float,style:String,free:Vector2,zone:String,wall_top:float) -> void:
	var h := hi-lo
	var mid := (lo+hi)*.5
	var bare := style in ["hole","slit"]
	var modern := style in ["glazed","pictureWindow"]
	var mill := style=="factoryWindow" or (age==5 and section.joint=="bay")
	var slat := "Steel" if modern else "Iron" if mill else "Mullion" if style=="sash" else "OakBat"
	var rail := "Steel" if modern else "Iron" if mill else "Whitewash" if style=="sash" else "OakRail"
	var jamb := "Pier" if section.joint in STONE and not modern else slat
	var trim := minf(w*.15,.065 if not bare else .044)
	var reveal := z*2.+.042
	var arched := style=="archwin" or mill
	var rise := minf(.172,w*.27) if arched else 0.
	var curtain := zone in ["dry","monsoon"] and age in [1,2,3,4]
	var stone_sill := section.joint in STONE+BRICK or style in GLASS
	if age==0:
		# The original steep skirt is lower than a normal sill.
		if wall_top<lo+.03:return
		hi=minf(hi,wall_top)
		mid=(lo+hi)*.5
		h=hi-lo
	for sign_:float in [-1.,1.]:
		f.piece(jamb,sign_*(w*.5+trim*.39),mid-.5*rise,0,trim,h+.047-rise,reveal)
	f.piece("DripSill" if stone_sill else "OakRail",0,lo-.035,.039,w+trim*3.4,.079,reveal+.12)
	if arched:
		arch(f,w,hi-rise,z,rise,mill or age==2)
	elif hi<wall_top+.02:
		f.piece("BeamCap" if bare else rail,0,hi+.033,.012,w+trim*3.6,.076,reveal+.048)
	if style in GLASS:
		# The pane stays behind the wood or steel divisions. It remains
		# transparent in the walk-through and is not included in the opaque kit.
		var columns := 4 if style=="factoryWindow" else 3 if style=="pictureWindow" else 2
		var rows := 3 if style=="factoryWindow" else 2 if style=="sash" else 1
		var sheet:=MeshInstance3D.new()
		var pane:=BoxMesh.new()
		pane.size=Vector3(w,h,.012)
		pane.material=glass(style,columns,rows)
		sheet.name="Glazing"
		sheet.mesh=pane
		sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.transform=Transform3D(f.basis,f.origin+Vector3.UP*mid)
		model.add_child(sheet,true)
		for i in range(1,columns):
			f.piece(slat,w*(float(i)/columns-.5),mid,.009,.027,h,.062,Kit.FRAME)
		for j in range(1,rows):
			f.piece(rail,0,lo+h*float(j)/rows,.016,w,.039,.081,Kit.FRAME)
		if style=="sash":
			for sign_:float in [-1.,1.]:
				f.piece("Whitewash",sign_*(w*.5+.045),mid,z+.024,.092,h+.119,.064)
	elif style in ["lattice","archwin"]:
		if age==3:
			for slope:float in [-1.,1.]:
				for offset in range(-2,3):
					var shift := offset*.32
					var p := maxf(-.5,-.5-shift)
					var q := minf(.5,.5-shift)
					f.rail("OakRail",Vector2(w*p,mid+slope*(p+shift)*h),Vector2(w*q,mid+slope*(q+shift)*h),.014*slope,.021,.029)
		else:
			for i in range(1,4):
				f.piece("OakBat",w*(i*.25-.5),mid,.026,.018,h,.025,Kit.FRAME)
				f.piece("OakRail",0,lo+h*i*.25,.005,w,.019,.02,Kit.FRAME)
	if style=="shutter" or (age==2 and style=="lattice") or (age==4 and style=="sash"):
		for side in 2:
			var width := minf(free[side],w*.49)
			if width<.108:continue
			var x := (-1. if side==0 else 1.)*(w*.5+trim+.025+width*.5)
			var leaf := "OiledShutter" if age in [1,3] else "RedShutter" if age==2 else "Shutter"
			if curtain:leaf="Screen" if age<4 else "Louvre"
			f.piece(leaf,x,mid,z+.096,width,h,.075)
			if age>=3:
				for sign_:float in [-1.,1.]:
					f.piece("Iron",x,mid+h*.31*sign_,z+.138,width*.91,.027,.02,Kit.HARDWARE)
	if curtain and style!="slit" and hi < wall_top-.1:
		f.piece("Rushwork",0,hi-h*.115,z+.097,w+.118,h*.27,.062,Kit.FRAME)
		f.piece("OakRail",0,hi-h*.25,z+.123,w+.185,.039,.058,Kit.FRAME)
	if modern:
		var n := 3 if zone in ["dry","monsoon"] else 1
		for i in n:
			f.piece("PressedSteel",0,hi+.089-i*.092,z+.123,w+.21,.059,.27,Kit.FRAME)


static func door(f:Face,model:Node3D,plan:Dictionary,age:int,section:Profiles.Section,z:float,w:float,hi:float,style:String,free:Vector2,zone:String,wall_top:float) -> void:
	var masonry := section.joint in STONE
	var modern := age==6 and style not in ["hide","wattle","arched","greek","mycenaean"]
	var brick := section.joint in BRICK
	var stone_arch:bool = style=="arched" and not model.iron_family.is_empty()
	var existing_frame:bool = style=="timberLintel" and model.earthen_construction
	var jamb := "Pier" if masonry or style in ["greek","mycenaean"] else "HewnPost"
	if modern:jamb="Steel"
	var above := maxf(.054,minf(wall_top-hi,.173))
	if not existing_frame and not plan.get("upperLevel",false):
		f.piece("CaenStone" if masonry or brick or age>=4 else "Heartwood" if age>0 else "Fieldstone",0,.029,z*.69,w+.21,.06,z*2.+.27)
	if stone_arch:
		var arc := w*.43
		f.piece("RoundHaunch",0,hi-arc*.489,0,w,arc*1.022,z*2.)
		Roman.door_arch(model,f.origin-f.basis.x*w*.5,f.origin+f.basis.x*w*.5,hi)
	elif not existing_frame:
		var spring := hi-minf(.24,w*.33) if style=="arched" else hi
		var thick := minf(.12,w*.15)
		for sign_:float in [-1.,1.]:
			var x := sign_*(w*.5+thick*.48)
			f.piece(jamb,x,spring*.5,.018,thick,spring,z*2.+.123)
			if not modern and age>0:
				f.piece("Quoin" if masonry else "Heartwood",x,.126,z-.012,thick+.064,.188,.19,Kit.FRAME)
				f.piece("CaenStone" if masonry else "BeamCap",x,spring-.088,z+.032,thick+.081,.135,.153,Kit.FRAME)
		if style=="arched":
			arch(f,w,spring,z,hi-spring,brick)
		elif style=="mycenaean":
			f.piece("HewnQuoin",0,hi+above*.42,0,w+.54,above*1.35,z*2.+.23)
			var space:=minf(.324,wall_top-hi-above*1.07)
			if space>.097:
				f.piece("CorbelHead",0,hi+above+space*.5,z+.015,w*.86,space,.123)
		elif style=="greek":
			f.piece("Cornice",0,hi+.09,.03,w+.51,.18,z*2.+.23)
		elif style=="loadingDoor":
			f.piece("Steel",0,hi-.013,.03,w+.32,.17,z*2.+.31)
			f.piece("RaisedDoor",0,hi-.142,0,w,.248,.096)
			return
		elif brick and age>=4 and hi<wall_top-.12:
			arch(f,w,hi,z,.118,true,false)
		else:
			f.piece(section.lintel,0,hi+above*.44,.027,w+.34,above,z*2.+.19)
	if style=="hide":
		for side:float in [-1.,1.]:
			f.piece("TiedHide",side*w*.43,hi*.52,z+.075,w*.267,hi*.93,.136)
		f.piece("OakRail",0,hi-.019,z+.143,w+.29,.054,.06,Kit.FRAME)
		return
	if style=="tabernaFront":return
	if style=="timberLintel":
		for sign_:float in [-1.,1.]:
			f.piece("SplitLog",sign_*(w*.5+.054),hi+.094,z+.148,.08,.08,.09,Kit.HARDWARE)
	if not plan.get("upperLevel",false) and (modern or (age in [3,4,5] and zone in ["wet","monsoon"])):
		var reach := .48 if modern else .39
		var y := minf(wall_top-.045,hi+.20)
		if y>hi+.069:
			f.piece("PressedSteel" if modern else "Weatherboard",0,y,z+reach*.49,w+.42,.091,reach)
			for sign_:float in [-1.,1.]:
				f.piece("Steel" if modern else "Knee",sign_*(w*.5+.115),y-.156,z+.13,.068,.261,reach*.69,Kit.FRAME)
	var double := style=="double"
	var width := w*(.496 if double else .982)
	var height := hi-.084-(minf(.27,w*.36) if style=="arched" else 0.)
	var left := free.x>=free.y
	for i in (2 if double else 1):
		var sign_ := -1. if (i==0)==left else 1.
		var gap := free[0 if sign_<0. else 1]
		# Swing against a jamb. The open leaf never extends across the
		# centreline of the navigable doorway, including double doors.
		var projected := clampf((gap-.069)/width,0.,.78)
		if plan.get("upperLevel",false) or plan.get("plotRoof",false):projected=0.
		var fold := asin(projected)
		var axis := f.basis*Basis(Vector3.UP,sign_*(PI*.5+fold))
		var hinge := Vector3(sign_*(w*.5+.012),height*.5+.059,z+.098)
		var origin := f.origin+f.basis*hinge-axis.x*sign_*width*.5
		var panel := Face.new(f.parts,origin,axis.z)
		var name := "PlankDoor"
		if age==2:name="PaintedDoor" if double or style=="greek" else "ClenchedDoor"
		elif age==3:name="ClenchedDoor"
		elif age==4:name="FramedDoor"
		elif age==5:name="PanelDoor"
		elif modern:name="VerdigrisPaint"
		if style=="wattle":name="PlaitedDoor"
		panel.piece(name,0,0,0,width,height,.065)
		if age==0 or style=="wattle":continue
		if modern:
			for side:float in [-1.,1.]:
				panel.piece("Steel",width*.463*side,0,0,width*.074,height,.087,Kit.FRAME)
			panel.piece("PressedSteel",0,-height*.446,0,width,.124,.088,Kit.FRAME)
			for inset in 3:
				panel.piece("PressedSteel",width*.19*sign_,height*(.135+.088*inset),0,width*.31,.069,.076,Kit.FRAME)
		if age==1:
			panel.piece("OakBat",-.37*sign_*width,0,-.055,.042,.261,.063,Kit.FRAME)
			continue
		var knob:String = ["","","RingPull","RingPull","Knob","Knob","Lever"][age]
		var handle := .137 if age in [2,3] else .093
		panel.piece(knob,-sign_*width*.304,-height*.024,-.081,handle,handle,.093,Kit.HARDWARE)
		if age in [2,3,4]:
			for side:float in [-1.,1.]:
				panel.piece("Strap",sign_*width*.241,height*.34*side,-.056,width*.54,.115,.049,Kit.FRAME,PI if sign_>0. else 0.)
				if age==2:
					for stud in 3:
						panel.piece("Stud",width*(stud-1)*.321,height*.221*side,-.046,.042,.041,.033,Kit.HARDWARE)

# A single batched, load-bearing frame. Post centres sit on the solid
# returns so the opening seen by a walking agent stays unobstructed.
static func workshop_frame(model:Node3D,first:Vector3,last:Vector3,out:Vector3,top:float,age:int)->void:
	var kit:=Kit.new()
	var f:=Face.new(kit,(first+last)*.5,out)
	var width:=first.distance_to(last)
	var span:=width+.2
	var beam:="PressedSteel" if age>=5 else "Heartwood"
	var pillar:="Steel" if age>=5 else "HewnPost"
	var tie:=minf(.24,top*.108)
	var brace:=minf(.49,minf(width*.21,top*.23))
	f.piece(beam,0,top-tie*.5,.02,span+.18,tie,.285)
	for side:float in [-1.,1.]:
		var x:=side*span*.5
		f.piece("Fieldstone",x,.115,.016,.255,.23,.302)
		f.piece("DripSill",x,.245,.016,.268,.067,.312,Kit.FRAME)
		f.piece(pillar,x,(top-tie+.24)*.5,.02,.205,top-tie-.24,.241)
		f.piece(beam,x-side*.043,top-tie-.054,.02,.306,.11,.271)
		f.rail(beam,Vector2(x,top-tie-brace-.05),Vector2(x-side*brace-.05,top-tie),.025,.136,.164)
		if age>=2:
			for y:float in [.34,top-tie-.19]:
				f.piece("Iron",x,y,.02,.214,.051,.252,Kit.HARDWARE)
			f.piece("Iron",x,top-tie*.5,.172,.074,tie*.64,.034,Kit.HARDWARE)
	kit.install(model,"WorkshopFront",model.texture_variant)
