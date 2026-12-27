extends RefCounted
## Compact late workshops. Fixtures are skinned and batched with the building,
## sharing its metal, wood, glass and ceramic materials.
const Parts=preload("res://scripts/house_period_props.gd")

static func block(m: Node3D,p: Vector3,size: Vector3,finish: String) -> Node3D:
	return Parts.box(m,p,size,finish)

static func drum(m: Node3D,p: Vector3,h:float,r:float,finish:String,axis:=Vector3.UP) -> Node3D:
	var piece:=Parts.cylinder(m,p,h,r,r,finish)
	piece.basis=Basis(Quaternion(Vector3.UP,axis))
	return piece

static func frame(m: Node3D,p:Vector3,w:float,d:float,h:float,skin:String) -> void:
	for x:float in [-1.,1.]:
		for z:float in [-1.,1.]:
			block(m,p+Vector3(x*(w*.5-.087),h*.5,z*(d*.5-.07)),Vector3(.1,h,.1),skin)
		block(m,p+Vector3(x*(w*.5-.087),.16,0),Vector3(.08,.082,d-.12),skin)
	block(m,p+Vector3(0,h,0),Vector3(w,.11,d),skin)

static func mechanism(m:Node3D,first:int,p:Vector3,motion:String,speed:float)->void:
	# Leave the moving assembly separate from its fixed frame. Compact all
	# matching spokes and segments once, before the finished model is cached.
	var parts:=m.get_children().slice(first)
	var pivot:=Node3D.new()
	pivot.name="WorkDrive"
	pivot.position=p
	pivot.set_meta("drive",motion)
	pivot.set_meta("shaft_speed",speed)
	pivot.set_meta("centre",p.x if motion=="pick" else p.y)
	pivot.set_meta("height",p.y)
	m.add_child(pivot,true)
	for mesh:MeshInstance3D in parts:
		mesh.reparent(pivot,false)
		mesh.position-=p
		mesh.set_meta("period_static","machine")
	preload("res://scripts/house_period_mesh_batches.gd").compact(pivot)

static func wheel(m:Node3D,p:Vector3,r:float) -> void:
	var first:=m.get_child_count()
	# Tangent rim segments and six open spokes.
	for i in 16:
		var angle:=TAU*i/16.
		var at:=p+Vector3(cos(angle),sin(angle),0.)*r
		block(m,at,Vector3(.044,2.*r*tan(PI/16.)+.003,.078),"castIron").rotation.z=angle
	for i in 3:
		block(m,p,Vector3(2*r,.036,.047),"machineGreen").rotation.z=PI*i/3.
	drum(m,p,.18,.079,"metalTrim",Vector3.BACK)
	mechanism(m,first,p,"flywheel",4.4)

static func dairy(m:Node3D,p:Vector3,age:int) -> void:
	var c:=p+Vector3(-.26,0,0)
	var vessel:="wood" if age<5 else "bellBronze" if age==5 else "metalTrim"
	var band:="castIron" if age<6 else "labWhite"
	drum(m,c+Vector3.UP*.385,.71,.402,vessel)
	for h:float in [.115,.609,.733]:
		drum(m,c+Vector3.UP*h,.036,.416,band)
	drum(m,c+Vector3.UP*.76,.022,.365,"clockFace")
	if age<5:
		for i in 12:
			var a:=i*TAU/12.
			block(m,c+Vector3(sin(a)*.401,.39,cos(a)*.401),Vector3(.012,.65,.011),"counterInset").rotation.y=a
		Parts.beam(m,c+Vector3(-.17,.758,0),c+Vector3(.18,1.235,.11),.056,"wood")
	else:
		drum(m,c+Vector3.UP*.79,.058,.404,vessel)
		drum(m,c+Vector3.UP*.99,.37,.036,"castIron")
		drum(m,c+Vector3.UP*1.14,.186,.126,"machineGreen")
		Parts.beam(m,c+Vector3(.0,1.07,0),c+Vector3(.59,1.07,0),.067,"metalTrim")
	# A follower presses the curds through a drained hoop.
	var b:=p+Vector3(.43,0,0)
	frame(m,b,.53,.58,.5,vessel)
	for x:float in [-.222,.222]:
		block(m,b+Vector3(x,.865,0),Vector3(.064,.68,.084),vessel)
	block(m,b+Vector3.UP*1.21,Vector3(.531,.084,.085),vessel)
	drum(m,b+Vector3.UP*.661,.209,.179,"clockFace")
	drum(m,b+Vector3.UP*.783,.046,.183,vessel)
	drum(m,b+Vector3.UP*1.1,.61,.039,"castIron")
	var first:=m.get_child_count()
	block(m,b+Vector3.UP*1.38,Vector3(.482,.048,.045),band)
	mechanism(m,first,b+Vector3.UP*1.38,"handle",1.3)

static func press(m:Node3D,p:Vector3,age:int) -> void:
	var finish:="wood" if age==4 else "machineGreen" if age==5 else "labWhite"
	frame(m,p,1.52,.88,.72,finish)
	block(m,p+Vector3(0,.788,0),Vector3(1.33,.038,.738),"clockInk")
	if age==4:
		for x:float in [-.596,.596]:
			block(m,p+Vector3(x,1.26,-.18),Vector3(.112,1.16,.135),finish)
			Parts.beam(m,p+Vector3(x,1.245,-.18),p+Vector3(x,.805,.38),.074,finish)
		block(m,p+Vector3(0,1.73,-.18),Vector3(1.43,.166,.224),finish)
		drum(m,p+Vector3(.0,1.55,-.18),.76,.066,"castIron")
		for i in 7:drum(m,p+Vector3(.0,1.32+i*.045,-.18),.021,.08,"metalTrim")
		Parts.beam(m,p+Vector3(.0,1.46,-.18),p+Vector3(-.554,1.47,.461),.065,finish)
		var first:=m.get_child_count()
		drum(m,p+Vector3(0,1.332,-.18),.35,.043,"castIron")
		block(m,p+Vector3(0,1.135,-.18),Vector3(.967,.096,.414),finish)
		mechanism(m,first,p+Vector3(0,1.135,-.18),"press",2.5)
		block(m,p+Vector3(0,.82,.16),Vector3(1.,.017,.44),"clockFace")
		for col in 2:
			for line in 5:
				block(m,p+Vector3(-.225+.45*col,.831,.05+.05*line),Vector3(.343-.064*(line%2),.004,.016),"clockInk")
	else:
		for x:float in [-.574,.574]:
			block(m,p+Vector3(x,1.064,0),Vector3(.137,.55,.69),finish)
		for i in 3:
			drum(m,p+Vector3(0,1.+.197*(i%2),-.22+i*.22),1.18,.143,["clockInk","metalTrim","clockFace"][i],Vector3.RIGHT)
		if age==5:wheel(m,p+Vector3(.446,.746,.43),.259)
		else:
			var first:=m.get_child_count()
			var at:=p+Vector3(0,1.,.22)
			# Registration stripe on the impression cylinder.
			block(m,at+Vector3.BACK*.143,Vector3(.989,.014,.003),"maritimePaint")
			mechanism(m,first,at,"roller",-4.)
			block(m,p+Vector3(0,1.44,.023),Vector3(1.35,.17,.81),finish)
			for i in 4:
				block(m,p+Vector3(-.429+.28*i,1.44,.437),Vector3(.211,.075,.015),["maritimePaint","romanRed","machineYellow","clockInk"][i])

static func engines(m:Node3D,p:Vector3,age:int) -> void:
	block(m,p+Vector3.UP*.13,Vector3(1.96,.26,.915),"castIron")
	for s: float in [-1.,1.]:
		block(m,p+Vector3(0,.32,s*.327),Vector3(1.86,.14,.123),"metalTrim")
	if age==5:
		var c:=p+Vector3(-.596,.716,0)
		block(m,c+Vector3.DOWN*.249,Vector3(.66,.268,.665),"machineGreen")
		drum(m,c,.606,.257,"machineGreen",Vector3.RIGHT)
		for s:float in [-1.,1.]:
			drum(m,c+Vector3.RIGHT*.309*s,.054,.279,"bellBronze",Vector3.RIGHT)
		# Steam admission, manometer, flanges and the fixed guide for the
		# piston rod sit clear of the moving flywheel.
		drum(m,c+Vector3.UP*.343,.222,.098,"bellBronze")
		drum(m,c+Vector3.UP*.461,.038,.12,"castIron")
		drum(m,c+Vector3(0,.248,.199),.296,.026,"bellBronze")
		var gauge:=c+Vector3(0,.408,.211)
		drum(m,gauge,.075,.117,"castIron",Vector3.BACK)
		drum(m,gauge+Vector3.BACK*.041,.016,.093,"clockFace",Vector3.BACK)
		block(m,gauge+Vector3(.007,.012,.053),Vector3(.106,.011,.011),"clockInk").rotation.z=.62
		for x:float in [-.19,.19]:drum(m,c+Vector3.RIGHT*x,.032,.265,"castIron",Vector3.RIGHT)
		for i in 8:
			drum(m,c+Vector3(.342,cos(i*PI/4.)*.215,sin(i*PI/4.)*.215),.024,.027,"castIron",Vector3.RIGHT)
		block(m,p+Vector3(.056,.474,0),Vector3(.126,.184,.259),"castIron")
		drum(m,p+Vector3(.056,.719,0),.146,.115,"bellBronze",Vector3.RIGHT)
		drum(m,p+Vector3(.034,.719,.0),.619,.059,"metalTrim",Vector3.RIGHT)
		Parts.beam(m,p+Vector3(.3,.719,0),p+Vector3(.637,.924,.19),.071,"castIron")
		block(m,p+Vector3(.524,.536,0),Vector3(.408,.406,.393),"machineGreen")
		wheel(m,p+Vector3(.52,.755,.364),.379)
	else:
		block(m,p+Vector3(0,.669,0),Vector3(1.2,.646,.516),"machineGreen")
		block(m,p+Vector3(0,1.04,0),Vector3(1.284,.131,.613),"metalTrim")
		for i in 4:
			var c:=p+Vector3(-.437+i*.287,1.166,0.)
			drum(m,c,.087,.11,"castIron")
			Parts.beam(m,c+Vector3(0,-.214,.274),c+Vector3(.111,-.469,.41),.067,"bellBronze")
		var first:=m.get_child_count()
		drum(m,p+Vector3(.681,.666,.0),.184,.328,"castIron",Vector3.RIGHT)
		drum(m,p+Vector3(.819,.666,.0),.098,.091,"metalTrim",Vector3.RIGHT)
		for i in 6:
			var pin:=p+Vector3(.777,.666+sin(i*PI/3.)*.194,cos(i*PI/3.)*.194)
			drum(m,pin,.026,.034,"bellBronze",Vector3.RIGHT)
		mechanism(m,first,p+Vector3(.681,.666,.0),"crank",3.4)
		block(m,p+Vector3(-.811,.711,.0),Vector3(.205,.756,.423),"labWhite")
		block(m,p+Vector3(-.811,.92,.212),Vector3(.162,.168,.02),"windowGlass")

static func circuits(m:Node3D,p:Vector3) -> void:
	frame(m,p,1.94,.852,.834,"metalTrim")
	block(m,p+Vector3(0,.477,-.058),Vector3(1.627,.753,.683),"labWhite")
	block(m,p+Vector3(0,.92,0),Vector3(2.,.067,.735),"clockInk")
	for x:float in [-.664,.0,.664]:
		var board:=p+Vector3(x,.965,.017)
		block(m,board,Vector3(.509,.024,.422),"sageTrim")
		for i in 4:
			block(m,board+Vector3(-.142+.105*i,.031,-.052),Vector3(.077,.037,.119),"clockInk")
			block(m,board+Vector3(-.142+.105*i,.014,.087),Vector3(.018,.006,.15),"bellBronze")
	for x:float in [-.424,.424]:
		block(m,p+Vector3(x,1.291,-.274),Vector3(.098,.68,.157),"labWhite")
	block(m,p+Vector3(0,1.593,0.),Vector3(1.046,.134,.782),"labWhite")
	block(m,p+Vector3(0,1.534,.396),Vector3(1.04,.032,.024),"machineGreen")
	for i in 7:
		block(m,p+Vector3(-.413+i*.039,1.662,.046),Vector3(.014,.007,.376),"counterInset")
	# Operator panel faces the loading side beside the status beacon.
	block(m,p+Vector3(.25,1.611,.399),Vector3(.411,.062,.015),"clockInk")
	for i in 3:
		block(m,p+Vector3(.127+i*.122,1.611,.409),Vector3(.078,.039,.012),["machineYellow","sageTrim","romanRed"][i])
	for x:float in [-.821,.821]:
		block(m,p+Vector3(x,.937,.378),Vector3(.292,.065,.048),"machineYellow")
	var first:=m.get_child_count()
	block(m,p+Vector3(0,1.429,.0),Vector3(.209,.217,.227),"machineGreen")
	drum(m,p+Vector3(0,1.203,0),.242,.039,"metalTrim")
	mechanism(m,first,p+Vector3(0,1.429,0),"pick",3.9)
	for i in 3:
		drum(m,p+Vector3(.412,1.722+.102*i,-.268),.093,.052,["sageTrim","machineYellow","romanRed"][i])
	for i in 4:
		drum(m,p+Vector3(-.596+i*.396,.53,.314),.073,.158,"darkRubber",Vector3.BACK)
		drum(m,p+Vector3(-.596+i*.396,.53,.367),.066,.054,"metalTrim",Vector3.BACK)

static func build(m:Node3D,kind:String,p:Vector3,age:int)->void:
	match kind:
		"cheeseVat":dairy(m,p,age)
		"letterpress":press(m,p,age)
		"engineStand":engines(m,p,age)
		"circuitLine":circuits(m,p)
