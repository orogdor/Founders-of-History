extends RefCounted
const WallPanel=preload("res://scripts/wall_craft_panel.gd")
const Batch=WallPanel.Batch
const BOARDS={"norseTimber":"9a623b","plank":"ad7748","norsePaint":"9a4431","stave":"ad7644","wood":"a06941","bamboo":"b49c5a"}
const HEART=Color("69402b")
const OAK=Color("865233")

static func boards(f:WallPanel,lo:float) -> void:
	var vertical:=f.style!="wood"
	var colour:=Color(BOARDS[f.style])
	var logs:=f.style in ["wood","stave","bamboo"]
	var bed:=.003
	f.flat(0.,lo,f.width,f.high,bed,Color("50301f"),Batch.WOOD)
	var pitch:=.06*f.scale_m if f.style=="bamboo" else (.19 if not vertical else .20)*f.scale_m if logs else .228
	var width:=f.width if vertical else (f.high-lo)
	var start:=f.station if vertical else lo
	var i:=floori(start/pitch)-1
	var x:=i*pitch-start
	while x<width:
		i+=1
		var end:=i*pitch-start+pitch*.24*(f.noise(i+48.)-.5)
		var left:=maxf(0.,x+.003)
		var right:=minf(width,end-.003)
		x=end
		if right-left<.01:continue
		var tint:=f.colour(colour,.85+.3*f.noise(i+37.))
		if logs:
			rounded(f,lo,left,right,vertical,tint,i)
			f.reverse_side()
			rounded(f,lo,left,right,vertical,f.colour(tint,.94),i)
			f.reverse_side()
			continue
		var middle:=(left+right)*.5
		var z:=.033+.018*f.noise(i+77.)
		f.beam(Vector2(middle,lo),Vector2(middle,f.high),right-left,bed,z,tint)
		if f.style=="plank" and left>.026 and i%2==0:
			f.beam(Vector2(left,lo),Vector2(left,f.high),.04,z-.017,.064,OAK,Batch.WOOD,Batch.EDGE)
		if i%2==1 and f.high-lo>.5:
			for height in [lo+.128,f.high-.131]:
				f.peg(Vector2(middle,height),.013,z,true)
	if f.style=="stave" and f.high-lo>.3:
		rail(f,lo+.073,.146,.039,.128,HEART)
		rail(f,f.high-.083,.166,.019,.13,HEART)
	if not logs and f.high-lo>.23:
		rail(f,lo+.045,.09,.019,.073,HEART)
		rail(f,f.high-.063,.126,.024,.083,HEART)
		if not f.opening and f.width>.34:
			for distance in [.07,f.width-.07]:
				post(f,distance,lo,f.high,.135,.093,HEART)

# A convex hewn surface with a dark bevel at both longitudinal joints.
static func rounded(f:WallPanel,lo:float,a:float,b:float,vertical:bool,tint:Color,index:int) -> void:
	var height:=f.high-lo if vertical else f.width
	var project:=not vertical and (index+int(absf(f.axis.x)>.7))%2==0
	var left:=project and f.left_joint
	var right:=project and f.right_joint
	var reach:=(.194+.034*f.noise(index+674.))*f.scale_m
	var radius:=minf((b-a)*.49,.117)
	var heel:=minf(.012,.34*radius)
	var ends:=[PackedVector3Array(),PackedVector3Array()]
	var end_uv:=[PackedVector2Array(),PackedVector2Array()]
	var offset:=f.phase+Vector2(f.noise(index+92.)+(lo if vertical else f.station),f.noise(index-97.))
	for k in 4:
		var pts:=PackedVector3Array()
		var uv:=PackedVector2Array()
		for q in [Vector2(0,k),Vector2(height,k),Vector2(height,k+1),Vector2(0,k+1)]:
			var angle:float=(q.y-2.)*.65
			var across:=lerpf(a,b,.5+.5*sin(angle)/sin(1.3))
			var x:float=across if vertical else q.x
			var y:float=lo+(q.x if vertical else across)
			var depth:=heel+radius*(cos(angle)-cos(1.3))
			var point:=f.vertex(x,y,depth)
			if not vertical and ((left and q.x==0.) or (right and q.x>0.)):
				point=f.start+(f.axis*(-reach if q.x==0. else f.width+reach)+Vector3.UP*y+f.out*(depth+f.foot))/f.scale_m
			pts.append(point)
			# One half of the split end, meeting the centre plane.
			if q.y==k or k==3:
				var end:int=int(q.x>0.)
				ends[end].append(pts[-1])
				end_uv[end].append(Vector2(across-(a+b)*.5,depth+f.foot))
			uv.append(Vector2(q.x,angle*radius)+offset)
		f.batch.face(pts,uv,f.out,f.colour(tint,1. if k in [1,2] else .80),Batch.WOOD,Batch.BODY if k in [1,2] else Batch.EDGE)
	for i in 2:
		var along:=float(i)*height
		for across in [b,a]:
			var x:float=across if vertical else along
			var y:float=lo+(along if vertical else across)
			var point:=f.vertex(x,y,-f.foot)
			if (left and i==0) or (right and i==1):
				point=f.start+(f.axis*(-reach if i==0 else f.width+reach)+Vector3.UP*y)/f.scale_m
			ends[i].append(point)
			end_uv[i].append(Vector2(across-(a+b)*.5,0.))
		var n:Vector3=(Vector3.UP if vertical else f.axis)*(-1. if i==0 else 1.)
		f.batch.face(ends[i],end_uv[i],n,f.colour(tint,.97),Batch.ENDWOOD,Batch.EDGE)
	f.batch.count+=1
	f.batch.max_lift=maxf(f.batch.max_lift,heel+radius*(1.-cos(1.3)))

static func rail(f:WallPanel,y:float,h:float,inner:float,outer:float,tone:Color,kind:=Batch.WOOD) -> void:
	var foot:=maxf(f.low,y-h*.5)
	var head:=minf(f.high,y+h*.5)
	if head-foot<.008:return
	y=(foot+head)*.5
	f.beam(Vector2(0.,y),Vector2(f.width,y),head-foot,inner,outer,tone,kind)

static func post(f:WallPanel,x:float,lo:float,hi:float,w:float,z:float,tone:Color) -> void:
	f.beam(Vector2(x,lo),Vector2(x,hi),w,.012,z,tone)
	for y in [lo+.076,hi-.079]:
		f.peg(Vector2(x,y),minf(w*.154,.023),z)

static func frame(f:WallPanel,lo:float) -> void:
	var height:=f.high-lo
	var sill:=minf(.147,height*.29)
	var lintel:=minf(.166,height*.32)
	var shade:=f.colour(HEART,.97+f.noise(61.)*.15)
	rail(f,lo+sill*.5,sill,.01,.084,shade)
	if height<.204:return
	rail(f,f.high-lintel*.5,lintel,.01,.087,shade)
	if height<.39 or f.width<.15:return
	var bays:=maxi(1,roundi(f.width/(1.23+f.noise(29.)*.43)))
	var w:=minf(.159,f.width*.26)
	var step_:=(f.width-w)/bays
	for i in bays+1:
		var station:=w*.5+i*step_
		post(f,station,lo,f.high,w,.098,f.colour(shade,.91+.2*f.noise(i+3.)))
		if i==bays or step_-w<.39 or height<.71:continue
		var left:=station+w*.5
		var right:=station+step_-w*.5
		var start_y:=lo+sill
		var stop_y:=f.high-lintel
		var flip:=f.noise(741.+i+floorf(f.station))>.5
		var knee:=step_>1.17 and (f.noise(48.+i)>.55 or height>2.8)
		if knee:
			start_y=stop_y-minf(.78,(stop_y-start_y)*.7)
			right=minf(right,left+.76)
		var a:=Vector2(left+.026,start_y-.018)
		var b:=Vector2(right-.026,stop_y+.018)
		if flip:
			a.x=station+step_-w*.5-.026
			b.x=a.x-(right-left-.052)
		f.beam(a,b,.119,.012,.071,OAK)
		for p in [a.lerp(b,.084),a.lerp(b,.916)]:f.peg(p,.018,.071)
