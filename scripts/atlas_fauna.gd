extends RefCounted
const Kit=preload("res://scripts/faceted_mesh.gd")
const Motion=preload("res://scripts/coastal_animal.gdshader")
const HERDS:=["bison","horse","reindeer","antelope","elephant","camel","boar","walrus","moose"]
const PREDATORS:=["wolf","bear","polar bear","tiger","fox","snake"]
const POLAR:=["reindeer","reindeer","hare","wolf","moose","bear"]
const ICE:=["seal","seal","walrus","polar bear","reindeer"]
const WOODS:=["hare","deer","deer","boar","fox","boar","wolf","bear"]
const PLAINS:=["bison","horse","hare","antelope","antelope","wolf"]
const ARID:=["camel","antelope","snake","lizard","camel","lizard"]
const TROPICS:=["elephant","tiger","monkey","boar","monkey","deer"]
# Full length in metres, pigment, body height, body radius, neck lift.
const BODY:={
	"wolf":[1.25,"79756d",.52,.19,.12],"bear":[1.93,"624432",.48,.31,.05],
	"polar bear":[2.5,"ede4c9",.5,.29,.12],"fox":[.82,"bf592a",.48,.18,.16],
	"reindeer":[1.92,"80654f",.59,.23,.23],"moose":[2.65,"573d2b",.65,.24,.18],
	"boar":[1.35,"604733",.38,.26,-.04],"horse":[2.32,"885134",.63,.24,.28],
	"bison":[2.74,"5e3926",.53,.29,.0],"antelope":[1.45,"c89350",.62,.21,.23],
	"camel":[2.78,"be884e",.6,.24,.34],"elephant":[4.55,"867c77",.52,.31,.12],
	"tiger":[1.91,"c46c26",.46,.21,.11],"monkey":[.62,"886134",.51,.21,.22],
	"lizard":[.48,"79843a",.12,.088,.035],"snake":[1.18,"907435",.042,.035,.04],
	"walrus":[2.74,"8d5d49",.225,.222,.13],"seal":[1.86,"787a78",.185,.18,.12]
}
static var meshes:Dictionary={}

static func choose(cell:Dictionary,mark:int)->String:
	var choices:=WOODS
	match str(cell.habitat):
		"snow","taiga","tundra","snow_mountain":choices=ICE if cell.get("seashore",false) else POLAR
		"steppe":choices=PLAINS
		"jungle":choices=TROPICS
		"grassland":choices=PLAINS if mark%3==0 else WOODS
		"desert","mesa":choices=ARID
	return choices[posmod(mark,choices.size())]

static func model(kind:String,mark:int)->MeshInstance3D:
	if not meshes.has(kind):meshes[kind]=sculpt(kind)
	var node:=MeshInstance3D.new()
	node.name=kind.capitalize()
	node.mesh=meshes[kind]
	node.scale=Vector3.ONE*float(BODY[kind][0])*(.94+.031*posmod(mark,5))
	var mat:=ShaderMaterial.new()
	mat.shader=Motion
	mat.set_shader_parameter("gait",2 if kind in ["walrus","seal","lizard","snake"] else 4)
	mat.set_shader_parameter("coat",Vector3.ONE*(.89+.045*posmod(mark,5)))
	node.material_override=mat
	return node

static func pose(animal:MeshInstance3D,clip:String,time:float,phase:float)->void:
	var mat:ShaderMaterial=animal.material_override
	mat.set_shader_parameter("clock",time*(10. if clip=="run" else 6. if clip=="walk" else 1.8)+phase)
	mat.set_shader_parameter("effort",1.3 if clip=="run" else .89 if clip=="walk" else .09)

static func sculpt(kind:String)->Mesh:
	var k:=Kit.new()
	var data:Array=BODY[kind]
	var fur:=Color(data[1]).lightened(.068)
	var dark:=fur.darkened(.42)
	var light:=fur.lightened(.39)
	var ivory:=Color("e7d5ab")
	var h:=float(data[2]);var r:=float(data[3])
	var rump:=Vector3(-.25,h,0)
	var neck:=Vector3(.22,h+.016,0)
	var head:=Vector3(.44,h+float(data[4]),0)
	var head_size:=.185 if kind=="elephant" else .126 if kind in ["wolf","bear","polar bear","bison","monkey","tiger"] else .095
	var marine:=kind in ["seal","walrus"]
	var mount:=kind in ["horse","camel","moose","reindeer","antelope"]
	if mount:head.x=.49
	if kind=="camel":head.y+=.043
	if kind=="horse":head.y-=.036
	if kind=="snake":
		for i in 16:
			var a:=Vector3(i/16.-.56,h,.087*sin(i*.69))
			var b:=Vector3((i+1)/16.-.56,h,.087*sin((i+1)*.69))
			k.beam(a,b,.012+.025*minf(1.,i/6.),.013+.025*minf(1.,i/6.),dark if i%3==1 else fur)
		head=Vector3(.46,.052,-.08);head_size=.054
	else:
		k.oval(Vector3(-.04,h,0),Vector3(.437,r,r*.79),fur)
		if kind=="camel":
			var bend:=neck+Vector3(.171,-.001,0)
			k.beam(neck,bend,.14,.12,fur,8)
			k.beam(bend,head,.134,.072,fur,8)
			k.oval(bend,Vector3(.125,.124,.119),fur)
		else:k.beam(neck,head,.79*r,head_size*.8,fur,8)
		if mount:
			k.oval(neck-Vector3(.035,.07,0),Vector3(.174,.214,.16),fur)
			k.oval(rump,Vector3(.185,.222,.18),fur)
			k.oval(head+Vector3(.069,-.051,0),Vector3(.124,.077,.074),fur,-.59)
			for i in 7:
				var hair:=head.lerp(neck,float(i)/8.)+Vector3(-.059,.063,0)
				if kind=="horse":k.beam(hair,hair+Vector3(-.074,-.077,-.047),.031,.011,dark)
		if marine:
			k.oval(rump-Vector3(.11,.013,0),Vector3(.212,r*.76,r*.7),fur)
		if kind=="camel":
			k.oval(Vector3(-.106,h+.16,0),Vector3(.227,.187,.173),fur)
			k.oval(Vector3(-.12,h+.293,0),Vector3(.115,.073,.098),fur.darkened(.17))
		if kind=="bison":k.oval(neck+Vector3.UP*.1,Vector3(.243,.279,.237),dark)
		if kind=="horse":
			k.beam(neck+Vector3(-.09,.11,0),head+Vector3(-.09,.06,0),.059,.024,dark)
		if kind=="tiger":
			for j in 7:
				var x:=float(j-3)*.1-.04
				k.oval(Vector3(x,h+.064,0),Vector3(.02,r*(.81-absf(x)*.68),r*(.8-absf(x)*.53)),Color("352516"),sin(j)*.25)
		for side in [-1,1]:
			for front in [-1,1]:
				var shoulder:=Vector3(front*.27-.016,h-r*.19,side*r*.45)
				if marine:
					var fin:=Vector3(front*.31-.12,.025,side*.26)
					k.beam(shoulder,fin,.072,.022,dark)
					k.oval(fin,Vector3(.104,.033,.076),dark)
					continue
				var knee:=Vector3(shoulder.x-front*.037,h*.42,side*r*.57)
				var foot:=Vector3(shoulder.x+.014,.025,knee.z)
				if kind=="lizard":
					knee.z=side*.16;foot.z=side*.194
				var thickness:=r*(.27 if kind=="elephant" else .16)
				k.beam(shoulder,knee,r*.37,thickness,fur)
				k.beam(knee,foot,thickness,thickness*.79,fur.darkened(.15))
				if mount:
					k.oval(knee,Vector3.ONE*thickness*1.16,fur)
					k.oval(foot+Vector3.UP*.045,Vector3(.047,.06,.045),dark)
				k.oval(foot,Vector3(thickness*1.35,.034,thickness),dark)
		if not marine:
			var tail:=Vector3(-.54,h*.48,0)
			if kind in ["tiger","wolf","fox","monkey","lizard"]:tail.x=-.8
			if kind=="monkey":tail.y=h*1.4
			if kind=="horse":
				tail.y=.09
				k.beam(rump-Vector3(.145,-.097,0),tail,.064,.03,dark)
			if kind=="camel":tail.y=.21
			k.beam(rump,tail,.077 if kind=="fox" else .051,.021 if kind!="lizard" else .001,dark)
			if kind=="fox":k.oval(tail,Vector3(.074,.042,.044),ivory)
	k.oval(head,Vector3(head_size*1.18,head_size,head_size),fur)
	if kind not in ["snake","elephant","lizard"]:
		var muzzle:=head+Vector3(.136,-.105,0) if mount else head+Vector3(head_size,-.043,0)
		k.oval(muzzle,Vector3(.081,.056,.063),light if kind!="horse" else dark)
		k.oval(muzzle+Vector3(.069,.008,0),Vector3(.022,.022,.035),dark)
		if kind=="walrus":
			for j in 9:
				var p:=muzzle+Vector3(.042,0,.012*(j-4))
				k.beam(p,p+Vector3(.036,-.056,.012*(j-4)),.003,.001,ivory,4)
	if kind=="elephant":
		var bend:=head+Vector3(.213,-.4,0)
		k.beam(head+Vector3(.105,0,0),bend,.089,.043,fur)
		k.beam(bend,bend+Vector3(.095,-.038,0),.046,.033,fur)
	for sign_z in [-1,1]:
		var ear:=head+Vector3(-.047,head_size*.57,sign_z*head_size*.61)
		var eye:=head+Vector3(head_size*.65,.015,sign_z*head_size*.79)
		k.oval(eye,Vector3.ONE*.016,Color("201814"))
		k.oval(eye+Vector3(.007,.006,sign_z*.012),Vector3.ONE*.004,ivory)
		if kind=="elephant":k.oval(ear+Vector3(-.073,-.1,sign_z*.075),Vector3(.154,.19,.035),fur.darkened(.17))
		elif not marine and kind not in ["snake","lizard"]:
			k.beam(ear,ear+Vector3(-.03,.095,sign_z*.04),.038,.009,fur,5)
		if kind in ["reindeer","moose","bison","antelope"]:
			var top:=ear+Vector3(-.1,.29,sign_z*.146)
			if kind=="bison":top=ear+Vector3(.05,.074,sign_z*.15)
			k.beam(ear,top,.023,.006,ivory)
			if kind in ["reindeer","moose"]:
				for n in 3:
					var v:=ear.lerp(top,.34+.21*n)
					k.beam(v,v+Vector3(.076,.097,sign_z*.04),.03 if kind=="moose" else .014,.004,ivory)
		elif kind in ["elephant","walrus","boar"]:
			var tooth:=head+Vector3(.12,-.079,sign_z*.068)
			var tip:=Vector3(.045,-.193,0) if marine else Vector3(.26,-.084,0) if kind=="elephant" else Vector3(.065,.067,0)
			k.beam(tooth,tooth+tip,.023,.004,ivory)
	return k.bake()
