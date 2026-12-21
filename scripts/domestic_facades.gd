extends RefCounted
## Shallow fittings follow actual exterior spans. They do not cut holes in a
## wall or change the project's floor area, roof line, doors or collision mesh.
const Joinery=preload("res://scripts/envelope_kit.gd")
const Profiles=preload("res://scripts/envelope_profiles.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Facade=preload("res://scripts/house_facade_details.gd")
const Structure=preload("res://scripts/bronze_home_structure.gd")
const Craft=preload("res://scripts/domestic_craft.gd")
const Catalog=preload("res://data/house_editor_catalog.json")
const SHOP:=["inn","taberna","bakery","guildhall","merchant_house","market","trading_post","tailor","weaver","pottery_kiln","perfumery","printer","brewery","winery","dairy","jeweler","trade_yard"]
const CERAMIC:=[Color("984431"),Color("326363"),Color("855338"),Color("aa6631"),Color("475d68")]
const DARK:=Color("422e22")
const OAK:=Color("845332")
const HONEY:=Color("bf874f")
const LINEN:=Color("efdbaf")
const METAL:=Color("394548")
const GLASS:=Color("416575")

static var finish:ShaderMaterial

static func fitting_material()->ShaderMaterial:
	if finish==null:
		finish=ShaderMaterial.new()
		finish.shader=preload("res://scripts/facade_fittings.gdshader")
		finish.set_shader_parameter("surface_fields",preload("res://assets/domestic/shell/surface_fields.png"))
	return finish

# One surface per house, in the same local metres as the underlying model.
class FacadePanel:
	var mesh:Craft
	var base:Vector3
	var basis:Basis
	func _init(kit:Craft,p:Vector3,normal:Vector3)->void:
		mesh=kit
		base=p
		basis=Basis(Vector3.UP.cross(normal),Vector3.UP,normal)
	func point(x:float,y:float,z:float)->Vector3:
		return base+basis*Vector3(x,y,z)
	func box(x:float,y:float,z:float,w:float,h:float,d:float,tint:Color)->void:
		mesh.st.set_uv(Vector2(1. if w>=h else 2.,fposmod(x*1.77+y*2.39+z,1.)))
		mesh.board(point(x,y,z),Vector3(w,h,d),tint,basis)
		mesh.st.set_uv(Vector2.ZERO)
	func stroke(a:Vector3,b:Vector3,r:float,tint:Color)->void:
		mesh.stick(base+basis*a,base+basis*b,r,tint)
	func diamond(x:float,y:float,z:float,w:float,h:float,tint:Color)->void:
		mesh.face(point(x,y+h,z),point(x+w,y,z),point(x,y-h,z),point(x-w,y,z),tint)

# Only place secondary details on clear lengths. Never decorate a party wall.
static func room_for(mid:Vector2,n:Vector2,extent:float,projection:float,outline:PackedVector2Array,floors:Array)->bool:
	for side:float in [-1.,0.,1.]:
		var probe:=mid+(n*projection+n.orthogonal()*extent*side)*Plan.PX_PER_M
		if outline.size()>=3 and not Geometry2D.is_point_in_polygon(probe,outline):return false
		for floor_poly:PackedVector2Array in floors:
			if Geometry2D.is_point_in_polygon(probe,floor_poly):return false
	return true

static func build(model:Node3D,plan:Dictionary,geometry:Dictionary,age:int,height:float,trim:Joinery)->void:
	if age<1 or geometry.floors.is_empty() or plan.get("build","wall")!="wall" or plan.get("openSite",false):return
	var id:=str(plan.get("id",""))
	var base:=id.get_slice("@",0)
	var category:=str(Catalog.data.catalog.get(id,{}).get("kind",""))
	if category in ["Defence","Infrastructure","Sample towns"] or base in ["theater","story_circle","observatory","mill","well","windmill","chapel","monastery"]:return
	var climate:=str(plan.get("regionalArchitectureV1",{}).get("climate","temperate"))
	var upper:=bool(plan.get("upperLevel",false))
	var shop:=base in SHOP and not upper
	var covered:bool=plan.get("items",[]).any(func(item):return item.type in ["workShelter","canopy","arbor","stall","sideShelter"])

	var house:=category=="Homes" and not shop
	var dark_wood:bool=plan.get("wallStyle") in ["wood","norseTimber","stave","plank"]
	var salt:=hash([id,plan.get("siteShape",0),plan.get("lotOrigin",{}),model.texture_variant])
	var tone:Color=CERAMIC[posmod(salt,5)]
	if climate=="cold":tone=CERAMIC[4] if salt%2 else CERAMIC[0]
	var outline:=PackedVector2Array()
	if plan.get("yard") is Array:
		for p in plan.yard:outline.append(Plan.point(p))
	var kit:=Craft.new()
	kit.st.set_uv(Vector2.ZERO)
	var panels:=0
	var shade:=false
	var marked:=false
	var flight:=[]
	if plan.get("upper") is Dictionary and plan.upper.get("stairs",{}).get("alongWall",false):
		flight=Plan.stair_segments(plan.upper.stairs)[0]
	var shell:=plan.duplicate()
	shell.wallFinishes=[]
	for edge:Dictionary in geometry.walls:
		if edge.group!="outer" or edge.get("curved",false):continue
		var n:=Facade.exterior(edge,geometry.floors)
		if Profiles.shared(plan,n):continue
		var out:=Vector3(n.x,0,n.y)
		for span:Dictionary in Plan.split_wall(edge,shell):
			var w:float=span.a.distance_to(span.b)/Plan.PX_PER_M
			var h:=Structure.wall_height(span,plan.get("rooms",[]),height)
			if h<1.27 or w<.46:continue
			var middle:Vector2=(span.a+span.b)*.5
			# Applied shutters and shop signs also need the stair clearance.
			if not flight.is_empty() and middle.distance_to(Plan.closest(middle,flight[0],flight[1]))<1.6*Plan.units_per_m(plan):continue
			var face:float=model.wall_thickness(span)*.5
			if model.residential:
				var skin:=Profiles.get_section(span.finish)
				face=maxf(.098,lerpf(skin.foot,skin.head,.55)*.5)+.028
			var form:=FacadePanel.new(kit,model.local(middle)+out*face,out)
			if span.has("opening"):
				if shade or covered or span.get("type")!="door" or not shop or h<1.68:continue
				if plan.get("periodOrnament","")=="veranda" or base in ["inn","guildhall","market"] and age>=3:continue
				if not room_for(middle,n,w*.5+.15,.89,outline,geometry.floors):continue
				awning(form,w+.24,h,tone,age)
				shade=true
				continue
			if panels>=6 or w<1.55:continue
			var index:=hash([salt,Vector2i(middle.round())])
			if w<2.1 and index%3!=0 and (not shop or marked):continue
			if not room_for(middle,n,.62,.31,outline,geometry.floors):continue
			# Shop signs occupy masonry beside the entrance, never the opening.
			if shop and not marked and edge_has_entry(edge,plan):
				signboard(form,base,h,tone,age)
				marked=true
			elif climate=="monsoon" and age<=4 and (house or shop):
				reed_blind(form,h,tone,index)
			elif age==1 or (age==2 and climate=="dry"):
				vent(form,h,tone,dark_wood,index)
			elif age in [2,3,4]:
				if age==3 and w<2.35:continue
				shutter(form,h,tone,age,house,index,trim)
			else:
				brise_soleil(form,h,tone,age,house,index)
			panels+=1
	if panels==0 and not shade:return
	var node:=MeshInstance3D.new()
	node.name="FacadeFittings"
	var fittings:=kit.finish()
	fittings.surface_set_material(0,fitting_material())
	node.mesh=fittings
	node.set_meta("period_static","wall")
	model.add_child(node)

static func edge_has_entry(edge:Dictionary,design:Dictionary)->bool:
	for opening:Dictionary in design.get("openings",[]):
		if opening.type!="door" or opening.get("group","outer")!="outer":continue
		var door:=Plan.point(opening.point)
		if door.distance_to(Plan.closest(door,edge.a,edge.b))<2.:return true
	return false

# High woven vents preserve privacy and the uninterrupted low earthen roof.
static func vent(form:FacadePanel,h:float,tone:Color,wood:bool,index:int)->void:
	var y:=h*.655
	var wide:=.58 if index%3 else .79
	var lintel:=HONEY if wood else OAK
	form.box(0,y,.024,wide,.36,.076,DARK)
	form.box(0,y+.195,.076,wide+.21,.09,.135,lintel)
	form.box(0,y-.20,.071,wide+.15,.083,.15,lintel)
	for i in 5:form.box(wide*(i*.225-.45),y,.077,.034,.32,.034,HONEY)
	for i in 2:form.box(0,y-.06+.12*i,.095,wide,.025,.025,LINEN.darkened(.24))
	if index%3==0:
		form.box(0,y-.302,.034,wide+.415,.103,.071,tone)
		for i in 5:form.diamond((i-2)*.196,y-.302,.073,.054,.045,LINEN)

# The mat hangs out from its head rail, shading the lattice without closing
# the bottom. Keep the sticks and cords inside room_for's 31 cm allowance.
static func reed_blind(form:FacadePanel,h:float,tone:Color,index:int)->void:
	var y:=h*.57
	var top:=y+minf(.41,h*.21)
	var drop:=.32+posmod(index,4)*.105
	var straw:=LINEN.lerp(HONEY,.55+posmod(index,3)*.125)
	form.box(0,y,.034,.94,.75,.084,DARK)
	for i in 6:form.box((i-2.5)*.167,y,.086,.041,.72,.034,OAK)
	form.box(0,y-.376,.072,1.05,.071,.128,HONEY)
	form.box(0,top+.02,.078,1.17,.085,.155,OAK)
	for i in 8:
		var a:=i/8.
		var b:=(i+.94)/8.
		var left:=Vector3(-.505,top-drop*a,.122+.132*a)
		var right:=Vector3(.505,top-drop*b,.122+.132*b)
		var color:=tone if i==6 else straw.darkened(.07*(i%2))
		form.mesh.face(form.point(left.x,left.y,left.z),form.point(right.x,left.y,left.z),
			form.point(right.x,right.y,right.z),form.point(left.x,right.y,right.z),color)
	form.box(0,top-drop,.253,1.09,.057,.065,HONEY)
	for side:float in [-1.,1.]:
		var x:=side*.365
		form.stroke(Vector3(x,top,.131),Vector3(x,top-drop,.268),.018,DARK)
		form.stroke(Vector3(x,top-drop,.254),Vector3(x,top-drop-.073,.066),.025,OAK)

static func shutter(form:FacadePanel,h:float,tone:Color,age:int,home:bool,index:int,trim:Joinery)->void:
	var y:=h*.555
	var a:=minf(.395,h*.207)
	var slats:=age==2 or index%3==0
	var color:=tone if home or age==4 else OAK
	var casing:=LINEN.darkened(.1) if age!=3 else DARK
	form.box(0,y,.046,.86,2.*a,.10,DARK)
	for side:float in [-1.,1.]:
		var x:=side*.203
		if trim!=null and not slats and age==3:
			var face:=Joinery.Face.new(trim,form.base,form.basis.z)
			var part:String=["BrownPale","BluePale","SiennaPale","BrownPale"][posmod(index,4)]
			face.piece(part,x,y,.113,.383,a*2.-.045,.098)
		elif slats:
			for i in 6:
				form.box(x,y+a*(i*.3-.75),.101,.366,.074,.061,color.lightened(.025*(i%3)))
		else:
			for i in 3:form.box(x+(i-1)*.119,y,.082,.112,2.*a-.06,.062,color.lightened(.04*i))
		if trim==null or slats or age!=3:
			for s:float in [-1.,1.]:form.box(x,y+s*a*.68,.136,.343,.05,.055,OAK if age==3 else color.darkened(.25))
		form.box(side*.456,y,.073,.072,a*2.+.16,.144,casing)
	form.box(0,y+a+.039,.094,1.08,.105,.174,casing)
	form.box(0,y-a-.053,.105,1.06,.104,.21,casing)
	if age==4:
		form.box(0,y+a+.127,.094,1.16,.07,.217,casing)
		form.diamond(0,y+a+.12,.21,.091,.13,tone)

static func brise_soleil(form:FacadePanel,h:float,tone:Color,age:int,home:bool,index:int)->void:
	var y:=h*.555
	var metal:=METAL if age==5 else LINEN
	form.box(0,y,.05,1.07,.75,.115,metal)
	for i in 3:
		for j in 2:
			form.box((i-1)*.326,y+.335*(j-.5),.107,.285,.287,.025,GLASS.lightened(.036*((index+i+j)&3)))
	form.box(0,y-.41,.12,1.225,.097,.241,LINEN.darkened(.18))
	if age==6:
		for j in 3:form.box(0,y+.35-j*.11,.173,1.16,.039,.30,tone if j==0 else LINEN)
	elif home:
		form.box(0,y+.406,.091,1.19,.112,.166,tone)

static func awning(form:FacadePanel,width:float,h:float,tone:Color,age:int)->void:
	var y:=minf(2.23,h+.018)
	var outer:=y-.18
	var panels:=7 if age>2 else 5
	var ink:=tone if age>1 else HONEY
	for side:float in [-1.,1.]:
		var x:=side*(width*.5-.035)
		form.stroke(Vector3(x,y-.25,0),Vector3(x,outer-.023,.69),.056,OAK)
		form.stroke(Vector3(x,y,.012),Vector3(x,outer,.735),.053,DARK)
	for i in panels:
		var a:=width*(float(i)/panels-.5)
		var b:=a+width/panels
		var hue:=ink if i%2==0 else LINEN
		form.mesh.face(form.point(a,y,.01),form.point(b,y,.01),form.point(b,outer,.74),form.point(a,outer,.74),hue)
		form.box((a+b)*.5,outer-.048,.734,b-a,.095,.028,hue)
		if age>1:form.mesh.tri(form.point(a,outer-.095,.747),form.point(b,outer-.095,.747),form.point((a+b)*.5,outer-.165,.747),hue)
	form.box(0,y,.04,width+.102,.054,.125,DARK)

static func signboard(form:FacadePanel,kind:String,h:float,tint:Color,age:int)->void:
	var y:=h*.64
	form.box(0,y,.079,.998,.592,.149,DARK if age<5 else METAL)
	form.box(0,y,.16,.891,.494,.032,tint)
	for side:float in [-1.,1.]:
		form.box(0,y+side*.287,.13,1.067,.056,.117,HONEY)
		form.box(side*.471,y,.13,.057,.56,.117,HONEY)
	var ink:=LINEN
	if kind in ["printer","guildhall"]:
		for side:float in [-1.,1.]:
			form.box(side*.155,y,.187,.269,.292,.032,ink)
			form.box(side*.155,y+.017,.207,.19,.021,.022,tint)
			form.box(side*.155,y+.086,.207,.19,.021,.022,tint)
	elif kind in ["inn","taberna","brewery","winery","dairy","pottery_kiln","perfumery"]:
		form.box(-.05,y-.016,.188,.315,.295,.032,ink)
		form.box(-.05,y+.139,.188,.391,.046,.038,ink)
		form.box(.171,y+.015,.188,.182,.194,.034,ink)
		form.box(.171,y+.015,.21,.085,.108,.015,tint)
	elif kind=="bakery":
		form.box(0,y-.043,.19,.57,.181,.036,ink)
		for i in 3:form.diamond((i-1)*.167,y+.043,.209,.101,.116,ink)
	else:
		form.diamond(0,y,.19,.237,.199,ink)
		form.diamond(0,y,.194,.134,.116,tint)
		for side:float in [-1.,1.]:form.diamond(side*.302,y,.187,.067,.071,ink)
