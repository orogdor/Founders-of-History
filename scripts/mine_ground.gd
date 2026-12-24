extends RefCounted
## The land of a mineral in three sizes, in metres: a low bank with a pit, a rocky knoll
## with one gallery, a rocky hill with a large yard. Real broken rock (rock_kit.gd) stands
## in a gentle rise of the ground, and a working yard is cut into its open side.
## Local +Z leads out of the yard. Both maps use this one layout.
const Rock:=preload("res://scripts/rock_kit.gd")
const RADIUS:=[9.,15.,23.]
const HEIGHT:=[1.3,4.3,8.0]
const YARD:=[5.0,7.4,9.8]
const PIT:=[7.,10.5,15.]          # clay pits and oil seeps lie flat
const CRAGS:=[[6.0,2.15],[7.8,2.25],[5.0,3.6],[4.4,1.8],[8.6,3.4]] # width and height of the models
static var clouds:={}

static func flat(good:String)->bool:return good in ["clay","oil"]
static func reach(good:String,size:int)->float:return PIT[size] if flat(good) else RADIUS[size]
## Middle of the yard, from the middle of the hill.
static func yard_z(good:String,size:int)->float:return 0. if flat(good) else RADIUS[size]*(.66 if size==0 else .74)
static func yard_radius(good:String,size:int)->float:return YARD[size]*(1.18 if good=="stone" else 1.)
## The rock face, where the works begin.
static func foot(good:String,size:int)->float:return PIT[size]*.15 if flat(good) else yard_z(good,size)-yard_radius(good,size)*.84
## From the middle of the hill to the building whose people work here.
static func stand_off(good:String,size:int)->float:return PIT[size]+6.5 if flat(good) else yard_z(good,size)+yard_radius(good,size)+7.5

static func cloud(variant:int)->FastNoiseLite:
	if not clouds.has(variant):
		var noise:=FastNoiseLite.new();noise.seed=771+variant*37;noise.frequency=.055;noise.fractal_octaves=3
		clouds[variant]=noise
	return clouds[variant]

## Share of the yard at a point: 1 on its trodden floor, 0 outside.
static func yard(good:String,size:int,variant:int,x:float,z:float)->float:
	var r:=yard_radius(good,size);var c:=yard_z(good,size)
	if flat(good):r=PIT[size]*.62
	var wave:=1.+.10*cloud(variant).get_noise_2d(x*1.6+40.,z*1.6)*2.
	var q:=Vector2(x,maxf(0.,z-c)*.62+minf(0.,z-c)).length()/(r*wave)
	return 1.-smoothstep(.97,1.12,q)

## Height of the ground above the land around it.
static func rise(good:String,size:int,variant:int,worked:bool,x:float,z:float)->float:
	var big:=reach(good,size);var noise:=cloud(variant)
	var d:=Vector2(x,z).length()/(big*(1.+.26*noise.get_noise_2d(x*.8,z*.8)))
	if d>=1.:return 0.
	if flat(good):
		# A shallow pit with its spoil thrown up around it.
		var bank:=exp(-pow((d-.78)/.13,2.))*(.62+.9*noise.get_noise_2d(x*2.,z*2.))*(1.-smoothstep(.0,.5,1.-absf(x)/(big*.34)) if z>0. else 1.)
		return maxf(0.,bank)*[.8,1.1,1.5][size]*smoothstep(1.,.86,d)
	var dome:=pow(1.-d*d,1.55)
	var h:float=HEIGHT[size]*dome*(1.+.42*noise.get_noise_2d(x+90.,z-30.))
	if not worked:return h
	return h*(1.-yard(good,size,variant,x,z))

static func roll(i:int,salt:int)->float:
	var v:=sin(i*127.1+salt*74.7)*43758.5453
	return v-floorf(v)

## Every stone of the place: [group, model, pose above the land, share of fresh stone].
static func rocks(good:String,size:int,variant:int,worked:bool)->Array:
	var list:=[];var salt:=variant*7+size*3+(50 if worked else 0)
	var stand:=func(model:int,x:float,z:float,yaw:float,tall:float,base:float,fresh:=0.)->void:
		var s:float=clampf(tall/CRAGS[model][1],.28,2.1)
		list.append(["crags",model,Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(s*lerpf(.9,1.12,roll(list.size(),salt+9)),s,s)),Vector3(x,base-.12*s,z)),fresh])
	var pour:=func(kind:String,step:int,x:float,z:float,fresh:=0.)->void:
		for row:Array in Rock.heap(kind,step,list.size()+variant):
			var pose:Transform3D=Transform3D(Basis(Vector3.UP,roll(list.size(),salt)*0.+x*1.3),Vector3.ZERO)*row[1]
			pose.origin+=Vector3(x,0,z);pose.origin.y+=rise(good,size,variant,worked,pose.origin.x,pose.origin.z)
			list.append(["stones",row[0],pose,fresh])
	if flat(good):return list
	if worked:
		# Rock stands around the yard like the walls of a small amphitheatre.
		var r:=yard_radius(good,size);var c:=yard_z(good,size)
		var i:=0
		for way:float in [-1.,1.]:
			var a:=0. if good=="stone" or size==0 else 1.75/r
			while a<deg_to_rad(118.):
				var model:int=[0,2,3,1,4,0,3,2,1][(i*2+variant)%9] if size>0 else [3,1,3,0][(i+variant)%4]
				var side:=a/deg_to_rad(118.)
				var uncut:=rise(good,size,variant,false,way*sin(a)*(r+2.),c-cos(a)*(r+2.))
				var tall:=maxf([.9,1.7,2.5][size],uncut+[.35,.9,1.5][size]*lerpf(.4,1.25,roll(i,salt)))*lerpf(1.08,.62,side*side)
				var wide:float=CRAGS[model][0]*clampf(tall/CRAGS[model][1],.28,2.1)
				var half:=wide*.42/(r+1.2);var at:=way*(a+half)
				var back:=r*.93+wide*.13+(2.4 if good=="stone" and absf(at)<.85 else 0.)
				stand.call(model,sin(at)*back,c-cos(at)*back,-at+(roll(i,salt+2)-.5)*.35,tall,0.)
				a+=half*1.75;i+=1
		if size>0:
			# A second tier holds the cut bank behind the first and closes over the gallery.
			for entry:Array in [[4,-64.],[2,-31.],[0,2.],[1,33.],[2,62.]]+([[4,-15.],[1,17.]] if good=="stone" else []):
				var at:=deg_to_rad(entry[1]+(roll(entry[0],salt+6)-.5)*9.)
				var bank:=rise(good,size,variant,false,sin(at)*(r+2.6),c-cos(at)*(r+2.6))
				var tall:float=maxf(1.6,bank*.66+.9)
				var s:=clampf(tall/CRAGS[entry[0]][1],.28,2.1)
				var out:=r*(1.04 if good!="stone" else 1.10)+1.0*s+(1.3 if absf(at)<.25 and good!="stone" else 0.)
				stand.call(entry[0],sin(at)*out,c-cos(at)*out,-at+(roll(entry[0],salt+7)-.5)*.4,tall,maxf(.0,bank*.46))
			if good!="stone":
				for side:float in [-1.,1.]:stand.call(2,side*(2.1+.8*size),c-r*.84-1.2-.6*size,-side*.22,HEIGHT[size]*.45+1.6,0.)
		if good=="stone":
			# Benches of squared blocks, the upper ones farther back.
			var rows:int=[1,3,4][size];var span:int=[3,5,7][size]
			for k in rows:
				var n:=span-k
				for j in n:
					if roll(j+k*9,salt+4)<.12 and k==rows-1:continue
					list.append(["blocks",j+k,Transform3D(Basis(Vector3.UP,(roll(j,k+salt)-.5)*.07),Vector3((j-(n-1)*.5)*1.53+(.3 if k%2 else 0.),.40+k*.84,c-r*.80-k*1.02)),1.])
		pour.call("deposit",maxi(0,size-1),r*.80,c-r*.50)
	else:
		# Untouched rock breaks out on the open flank, larger towards the crown.
		var count:int=[3,6,9][size]
		for i in count:
			var a:=deg_to_rad(lerpf(-105.,105.,(i+.5+(roll(i,salt)-.5)*.7)/count));var d:float=RADIUS[size]*lerpf(.18,.62,roll(i,salt+1))
			var x:=sin(a)*d;var z:=cos(a)*d;var model:int=[0,4,1,2,3,0,1,3,2][(i+variant*2)%9]
			var tall:float=[1.3,2.4,3.7][size]*lerpf(.65,1.25,roll(i,salt+3))*lerpf(1.2,.8,d/RADIUS[size])
			stand.call(model,x,z,a+(roll(i,salt+5)-.5)*.5,tall,rise(good,size,variant,false,x,z)-.1*tall)
		pour.call("deposit",size,RADIUS[size]*.30,RADIUS[size]*.82)
		if size>0:pour.call("deposit",size-1,-RADIUS[size]*.58,RADIUS[size]*.60)
	return list
