extends RefCounted
## Houses after the Middle Ages come from the older wall builder. Their walls stand on the same
## masonry as the heritage houses: real stones in front of the foot of the wall and, above
## them, a sloping bed of mortar in place of a ruled moulding. Appearance only.
const Mesh_=preload("res://scripts/heritage_mesh.gd")
const Walls=preload("res://scripts/heritage_walls.gd")
const Shell=preload("res://scripts/heritage_shell.gd")
const Facade=preload("res://scripts/house_facade_details.gd")
const Profiles=preload("res://scripts/envelope_profiles.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
## Covering, height in metres and tone of the footing in each period.
const STYLE:={4:["rubble",.40,"e8e2d6"],5:["ashlar",.46,"d9cfbc"],6:["ashlar",.36,"b2b3b0"]}
const MORTAR:={4:Color(.72,.67,.57),5:Color(.70,.65,.56),6:Color(.62,.62,.60)}
## Walls that hang from a frame or are pegged to the ground.
const LIGHT:=["khakiCanvas","weave","bamboo"]

static func wanted(plan:Dictionary,age:int)->bool:
	return STYLE.has(age) and plan.get("build","wall")=="wall" and not plan.get("upperLevel",false) and not plan.get("openSite",false) and not plan.get("pier") is Dictionary

## model: HousePlanModel. thick: thickness of a span of wall in plan units.
static func build(model:Node3D,plan:Dictionary,geometry:Dictionary,age:int,variant:int,origin:Vector2,thick:Callable)->void:
	var metre:=Shell.scale_of(plan)
	var style:Array=STYLE[age]
	var m:=Mesh_.new()
	var walls:=Walls.new(m)
	walls.age=age
	walls.seed_=variant*7
	walls.stone=Color(str(style[2]))
	var outer:=[]
	for edge:Dictionary in geometry.walls:
		if edge.group!="outer":continue
		var w:=Walls.Wall.new()
		w.a=(edge.a-origin)/Plan.PX_PER_M*metre
		w.b=(edge.b-origin)/Plan.PX_PER_M*metre
		if w.a.distance_to(w.b)<.03:continue
		w.out=Facade.exterior(edge,geometry.floors)
		w.plain=Profiles.shared(plan,w.out)
		w.top=2.4
		var half:=0.
		var hung:=false
		for span:Dictionary in Plan.split_wall(edge,plan):
			var finish:=Profiles.facade(plan,age,str(span.finish),edge)
			hung=hung or finish in LIGHT
			half=maxf(half,float(thick.call(finish))*.5*metre)
			if span.has("opening"):
				var from:float=edge.a.distance_to(span.a)/Plan.PX_PER_M*metre
				var to:float=edge.a.distance_to(span.b)/Plan.PX_PER_M*metre
				w.openings.append({"from":from,"to":to,"sill":0. if span.opening.type=="door" else float(span.opening.get("sill",.5))*metre,"head":2.3,"type":span.opening.type})
		if hung:continue
		w.set_meta("half",half)
		outer.append(w)
	for w:Walls.Wall in outer:turn(w,outer)
	var feet:=[]
	var rows:Array=Walls.SECTIONS.haunch
	for w:Walls.Wall in outer:
		var half:float=w.get_meta("half")
		if not w.plain:walls.masonry(w,style[0],minf(style[1],w.top),half,"haunch","limewash",MORTAR[age],half-.05)
		var gaps:=[]
		for o:Dictionary in w.openings:
			if o.type=="door":gaps.append(Vector2(o.from,o.to)/metre)
		feet.append({"a":w.a/metre,"b":w.b/metre,"out":w.out,"face":(half+float(rows[0][1]))/metre,"mitre":Vector2(w.ends[0],w.ends[2])/half,"base":style[0],"stone":walls.stone,
			"shift":w.a.x*.7+w.a.y*.9,"gaps":gaps,"plain":w.plain,"metre":metre,"skin":style[0],"tone":Color.WHITE,"on_ground":false})
	if feet.is_empty():return
	model.set_meta("wall_feet",feet)
	var first:=model.get_child_count()
	m.install(model,1./metre)
	# The footing takes no more room on the plot than the moulding it replaces.
	for i in range(first,model.get_child_count()):model.get_child(i).set_meta("wall_sculpt",0)

## Corners close at the depth of each wall.
static func turn(w:Walls.Wall,all:Array)->void:
	var half:float=w.get_meta("half")
	var dir:=w.a.direction_to(w.b)
	for end in 2:
		var p:=w.a if end==0 else w.b
		for q:Walls.Wall in all:
			if q==w or minf(q.a.distance_to(p),q.b.distance_to(p))>.02 or absf(q.out.dot(w.out))>.9999:continue
			var reach:=half*(w.out+q.out).dot(-dir if end==0 else dir)/maxf(.2,1.+w.out.dot(q.out))
			w.ends[end*2]=reach
			w.ends[end*2+1]=-reach
