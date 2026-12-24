extends RefCounted

const Joinery=preload("res://scripts/household_exterior.gd").Joinery
const Fences=preload("res://scripts/house_fence.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")

# Reuse the already clipped spans, including the shared side of two yards.
# This is a finish pass only. Gates, corner cuts, and collisions are owned
# by the existing fence layout and the party-wall resolver.
static func style(plan:Dictionary,age:int,variant:int)->Dictionary:
	var region:Dictionary=plan.get("regionalArchitectureV1",{})
	var climate:String=region.get("climate","temperate")
	var paid:bool=plan.get("yardEnclosureV1","")=="walled" or plan.get("yardProsperous",false)
	var rural:bool=plan.get("yardSetting","")=="village"
	var roll:=posmod(variant+int(plan.get("siteShape",0))*5,8)
	var body:="fieldstone"
	var cap:="limewash"
	var timber:=false
	var height:=1.32 if paid else (.76 if rural else .88)+.07*(roll%4)
	if age==1:
		if climate=="dry" or roll in [0,4]:body="adobe"
		elif paid or roll in [2,3]:body="limewash"
		cap="fieldstone" if body=="limewash" else "limewash"
	elif age==2:
		body="limewash" if paid or roll%2==0 else "fieldstone"
		cap="romanTile" if roll%3!=0 else "romanTravertine"
	elif age in [4,5]:
		body="portBrick" if age==4 else "millBrick"
	elif age>=6:
		body="boardConcrete"
		cap="metalTrim"
	if paid and climate in ["cold","wet","monsoon"]:
		body="fieldstone"
		cap="cedar" if climate!="wet" else "fieldstone"
	if not paid and (climate in ["cold","monsoon"] or (rural and roll%2==0) or (age==3 and roll%3!=0)):
		body="osier" if age<=3 and (roll%2==0 or climate=="monsoon") else "cedar"
		cap="wood"
		timber=true
	return {"body":body,"cap":cap,"height":height,"timber":timber,"paid":paid,"roll":roll}

static func domestic(edge:Dictionary,plan:Dictionary)->bool:
	if edge.kind=="gateLine":return plan.has("lotGate") and edge.get("gateType","rail")=="rail"
	return edge.get("domesticWall",false) or (plan.has("lotOrigin") and plan.has("siteShape") and edge.kind in ["rail","stoneLine"])

# Retain the hinges and open/closed state used by the navigation system.
# The opening stays the full width of the survey with posts outside its jambs.
static func gate(kit:Joinery,model:Node3D,edge:Dictionary,spec:Dictionary,a:Vector3,b:Vector3)->void:
	var gate_profile:=Fences.gate_profile(edge)
	var axis:=a.direction_to(b)
	var post_height:=maxf(1.14,float(spec.height)+.26)
	var frame:="wood" if spec.timber else "cedar"
	var deep:=bool(spec.paid) or int(spec.roll)%3==0
	if deep:post_height=maxf(post_height,2.13)
	for side in 2:
		var hand:=1. if side else -1.
		var at:Vector3=(b if side else a)+axis*.052*hand
		kit.member(at-Vector3.UP*.1,at+Vector3.UP*post_height,.19,.19,frame)
		for y:float in [.19,post_height-.12]:
			var band:=at+Vector3.UP*y
			kit.member(band-axis*.122,band+axis*.122,.095,.246,spec.cap)
		var pivot:Vector3=model.local(gate_profile.hinges[side])
		var tip:Vector3=model.local(gate_profile.tips[side])
		if pivot.distance_to(tip)<.06:continue
		var h:=minf(1.27,post_height-.16)
		var width:=tip.distance_to(pivot)
		var panels:=maxi(2,roundi(width/.15))
		var delta:=(tip-pivot)/panels
		for i in panels:
			var start:=pivot+delta*i+Vector3.UP*(.08+h*.5)
			kit.member(start+delta*.075,start+delta*.925,h,.046,frame)
		for y:float in [h*.23,h*.89]:
			kit.member(pivot+Vector3.UP*y,tip+Vector3.UP*y,.074,.105,"wood")
		kit.member(pivot+Vector3.UP*h*.23,tip+Vector3.UP*h*.89,.057,.085,"wood")
	if deep:
		var top:=Vector3.UP*(post_height-.02)
		kit.member(a+top-axis*.26,b+top+axis*.26,.16,.28,frame)
		var cover:=top+Vector3.UP*.127
		kit.member(a+cover-axis*.31,b+cover+axis*.31,.095,.46,spec.cap)

static func hurdle(spec:Dictionary,age:int)->Dictionary:
	return spec.merged({"timber":true,"height":.83,"body":"osier" if age<4 else "cedar","cap":"wood"},true)

static func build(model:Node3D,design:Dictionary,fences:Array,age:int)->void:
	var kit:=Joinery.new()
	var masonry:=style(design,age,model.texture_variant)
	var low:=hurdle(masonry,age)
	var home:=fences.filter(func(edge):return domestic(edge,design))
	if preload("res://scripts/yard_enclosure.gd").build(model,design,home,home.map(func(edge):return low if edge.kind=="rail" else masonry),age,model.texture_variant):return
	var ends:={}
	for edge:Dictionary in fences:
		if not domestic(edge,design):continue
		var spec:=low if edge.kind=="rail" else masonry
		var a:Vector3=model.local(Plan.point(edge.a))
		var b:Vector3=model.local(Plan.point(edge.b))
		var length:=a.distance_to(b)
		if length<.04:continue
		if edge.kind=="gateLine":
			gate(kit,model,edge,spec,a,b)
			continue
		var axis:=a.direction_to(b)
		var high:float=spec.height
		var foot:=.10 if spec.timber else .23
		var width:=.12 if spec.timber else .245
		var top:=.07 if spec.timber else .095
		kit.member(a+Vector3.UP*(foot-.13)*.5,b+Vector3.UP*(foot-.13)*.5,foot+.13,.16 if spec.timber else .276,"wood" if spec.timber else "fieldstone")
		kit.member(a+Vector3.UP*(foot+high)*.5,b+Vector3.UP*(foot+high)*.5,high-foot,width,spec.body)
		var crest:=Vector3.UP*(high+top*.5)
		kit.member(a+crest-axis*.024,b+crest+axis*.024,top,width+.068,spec.cap)
		var bays:=maxi(1,ceili(length/(2.2 if spec.timber else 3.9)))
		for i in bays+1:
			var p:=a.lerp(b,float(i)/bays)
			var key:=Vector2i(roundi(p.x*30.),roundi(p.z*30.))
			if ends.has(key):continue
			ends[key]=true
			var h:=high+(.17 if spec.timber else .135)
			var w:=.136 if spec.timber else .30
			var post:String="wood" if spec.timber else spec.body
			var middle:=p+Vector3.UP*(h-.10)*.5
			kit.member(middle-axis*w*.5,middle+axis*w*.5,h+.10,w,post)
			if not spec.timber:
				var tip:=p+Vector3.UP*(h+.047)
				kit.member(tip-axis*.17,tip+axis*.17,.096,.34,spec.cap)
	kit.install(model,model,"DomesticBoundary")
