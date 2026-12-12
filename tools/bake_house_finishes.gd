extends SceneTree
## Offline source for the repeatable 512 px house finishes. No procedural
## painting or readback is needed on the phone. Run with godot --headless -s.
const EDGE:=512
const DIRECTORY:="res://assets/domestic/"
const EARTH:=[Color("b8784e"),Color("c78557"),Color("ce9361"),Color("c48960"),Color("b87a52")]
const STONES:=[Color("9b876e"),Color("b6a389"),Color("978974"),Color("c1a17f"),Color("a3937e"),Color("928677")]
const FABRIC:=[Color("813627"),Color("c17a3d"),Color("f1c986"),Color("356869"),Color("334f52")]
var noise:=FastNoiseLite.new()

func _initialize()->void:
	noise.seed=13987
	noise.frequency=1.
	noise.fractal_octaves=3
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIRECTORY))
	var maps:={}
	for name in ["adobe","fieldstone","limewash","osier","kilim","cedar","trampled","herbage","terracotta"]:
		maps[name]=Image.create(EDGE,EDGE,false,Image.FORMAT_RGB8)
	for y in EDGE:
		for x in EDGE:
			var p:=Vector2(x,y)/EDGE
			var coarse:=cloud(p,3.,4.)
			var fleck:=cloud(p,36.,43.)
			var whisk:=cloud(p,16.,128.)
			var grain:=jitter(x,y)*.06-.03
			var tooth:=fleck*.13+whisk*.065+grain
			var q:=p+Vector2(fleck*.004+coarse*.009,coarse*.011+whisk*.003)
			maps.trampled.set_pixel(x,y,soil(p,false,tooth,coarse,fleck))
			maps.herbage.set_pixel(x,y,soil(p,true,tooth,coarse,fleck))
			maps.terracotta.set_pixel(x,y,tile(p+Vector2(fleck,coarse)*.002,tooth,coarse))
			maps.adobe.set_pixel(x,y,course(q,false,tooth,coarse))
			maps.fieldstone.set_pixel(x,y,course(q,true,tooth,coarse))
			maps.limewash.set_pixel(x,y,Color("ead6b0").lerp(Color("ac7b56"),smoothstep(.19,.62,coarse+fleck*.31)*.54)*(1.+tooth*.6+coarse*.075))
			maps.osier.set_pixel(x,y,willow(q,tooth))
			maps.kilim.set_pixel(x,y,cloth(p,tooth))
			maps.cedar.set_pixel(x,y,board(p,tooth,coarse,whisk))
	for name:String in maps:
		var file:=DIRECTORY+name+".png"
		var error:Error=maps[name].save_png(file)
		print(file," ",error_string(error))
		if error!=OK:quit(1);return
	quit()

func cloud(p:Vector2,sx:float,sy:float)->float:
	var x:=smoothstep(0.,1.,p.x)
	var y:=smoothstep(0.,1.,p.y)
	return lerpf(lerpf(noise.get_noise_2d(p.x*sx,p.y*sy),noise.get_noise_2d((p.x-1.)*sx,p.y*sy),x),
		lerpf(noise.get_noise_2d(p.x*sx,(p.y-1.)*sy),noise.get_noise_2d((p.x-1.)*sx,(p.y-1.)*sy),x),y)

func jitter(i:int,j:int)->float:
	return float(posmod(hash(Vector2i(i,j)),1021))/1021.

func course(p:Vector2,rock:bool,tooth:float,coarse:float)->Color:
	var rows:=9 if rock else 12
	var row:=posmod(floori(p.y*rows),rows)
	var count:=5+floori(jitter(row,71)*4.) if rock else 5
	var u:=p.x*count+jitter(row,15)*.71
	var col:=posmod(floori(u),count)
	var rnd:=jitter(row,col)
	var side:=absf(fposmod(u,1.)-.5)
	var v:=fposmod(p.y*rows,1.)
	var joint:=minf((.5-side)*1.76,minf(v,1.-v))
	var radius:=.16+rnd*.2 if rock else .08
	var corners:=maxf(0.,side*1.76+absf(v-.5)-1.38+radius)
	joint-=corners*.53
	var palette:=STONES if rock else EARTH
	var base:Color=palette[int(rnd*palette.size())]
	var light:=1.+tooth+coarse*.13
	var height:=smoothstep(.012,.07,joint)
	var bevel:=smoothstep(.02,.068,joint)*(1.-smoothstep(.06,.145,joint))
	light+=bevel*(.23 if v<.4 else -.19)
	if rock:light+=.11*sin(float(col)*2.1+v*1.6)+.09*(1.-v)
	var mortar:=Color("594b3d") if rock else Color("996540")
	return mortar.lerp(base,height)*light

func willow(p:Vector2,tooth:float)->Color:
	var v:=p.y*30.
	var row:=posmod(floori(v),30)
	var u:=p.x*10.
	var band:=cos(PI*(u+row))
	var t:=fposmod(v+.10*band,1.)
	var lift:=1.+tooth*.74+band*.21+.21*sin(PI*t)-.22*t
	var twig:=Color("91623e").lerp(Color("c39559"),jitter(row,73))
	var face:=Color("573c27").lerp(twig,smoothstep(.04,.18,t)*smoothstep(0.,.10,1.-t))
	if absf(u-roundf(u))<.068 and band<0.:face=Color("805030")
	return face*lift

func cloth(p:Vector2,tooth:float)->Color:
	var a:=(p-Vector2(.5,.5)).abs()
	var inset:=.5-maxf(a.x,a.y)
	var index:=0
	if inset<.03:index=4
	elif inset<.048:index=2
	elif inset<.13:
		var along:=p.x if a.y>a.x else p.y
		var mark:=absf(fposmod(along*10.,1.)-.5)+absf(.09-inset)*10.
		index=2 if mark<.34 else 3
	elif inset<.147:index=1
	else:
		var diamond:=absf(fposmod(p.x*3.,1.)-.5)+absf(fposmod(p.y*3.,1.)-.5)
		if diamond<.10:index=2
		elif diamond<.23:index=4
		elif diamond<.29:index=1
		elif diamond<.37:index=2
	var nap:=sin(TAU*96.*p.x)*.04+sin(TAU*120.*p.y)*.055
	return FABRIC[index]*(1.+nap+tooth)

func board(p:Vector2,tooth:float,coarse:float,whisk:float)->Color:
	var v:=p.y*9.+coarse*.044
	var row:=posmod(floori(v),9)
	var t:=fposmod(v,1.)
	var knot:=Vector2((p.x-jitter(row,23)*.62-.19)*7.,t-.5).length()
	var grain:=sin(TAU*(p.y*84.+coarse*2.7+whisk*.24+.64*exp(-knot*6.)))
	var plank:=Color("754027").lerp(Color("b57844"),jitter(row,43))
	var light:=1.+tooth+.12*grain+.07*coarse-.33*exp(-knot*9.)
	return plank*(light+.25*exp(-t*28.))*lerpf(.53,1.,smoothstep(.008,.04,minf(t,1.-t)))

# Meter-scale garden ground, painted at build time. Small angular grit and
# irregular islands of grass stop distant courtyards reading as a flat colour.
func soil(p:Vector2,sage:bool,tooth:float,coarse:float,fleck:float)->Color:
	var d:=cloud(p,8.,9.)
	var mix:=smoothstep(-.4,.36,coarse+fleck*.36+d*.3)
	var shade:=Color("8c6545").lerp(Color("d4b481"),mix)
	var t:=smoothstep(-.12,.33,d+coarse*.85+fleck*.48)
	if sage:
		var grasses:=Color("697335").lerp(Color("a6a354"),mix)
		shade=shade.lerp(grasses,t*.89)
	var dot:=p*17.
	var cell:=Vector2i(posmod(floori(dot.x),17),posmod(floori(dot.y),17))
	var r:=jitter(cell.x+42,cell.y+35)
	var local:=dot.floor()*-1.+dot-Vector2(.35+.3*r,.31+.36*jitter(cell.y+18,cell.x+16))
	var stone:=maxf(absf(local.x+.21*local.y)*.65,absf(local.y))+.18*absf(local.x-local.y)
	if r>.41 and stone<.17*r:
		var surface:=Color("857156") if local.y>.049 else Color("d9c29d") if local.y<-.028 else Color("bca683")
		shade=shade.lerp(surface,.83)
	if sage and t>.35:
		var blade:=fposmod((p.x+.18*p.y)*160.+sin(p.y*79.)*.4,1.)
		if blade<.23 and fleck>.06:shade=shade.lightened(.18*t)
	return shade*(1.+tooth*.77+d*.038)

func tile(p:Vector2,tooth:float,coarse:float)->Color:
	var u:=(p.x+p.y)*4.
	var v:=(p.y-p.x)*4.
	var fx:=fposmod(u,1.)
	var fy:=fposmod(v,1.)
	var col:=posmod(floori(u),4)
	var row:=posmod(floori(v),4)
	var clay:=Color("a95f40").lerp(Color("d18955"),jitter(col+7,row+20))
	var x:=minf(fx,1.-fx)
	var y:=minf(fy,1.-fy)
	var bevel:=minf(minf(x,y),x+y-.14)
	if x+y<.14:
		clay=Color("466665") if x+y>.045 else Color("e6c997")
		bevel=.14-x-y
	var shadow:=smoothstep(.004,.027,bevel)
	return Color("6c4a34").lerp(clay,shadow)*(1.+tooth*.63+coarse*.097+(.08 if fy<.06 else 0.))
