extends SceneTree
## Offline source for the three independent, tileable wall reliefs.
## Run with godot --headless -s res://tools/bake_historical_walls.gd
## The runtime only loads the resulting lossless texture.
const SIDE := 4096
# Wavelengths and tool dimensions are authored on the original 2K sheet.
# Keep the size of knots and broad strokes stable as density increases.
const SCALE := SIDE / 2048.0
const MASK := SIDE-1
const FOLDER := "res://assets/domestic/walls/"

static func layer(salt:int, wavelength:float, octaves:int) -> PackedByteArray:
	var noise:=FastNoiseLite.new()
	noise.seed=salt
	noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency=1./(wavelength*SCALE)
	noise.fractal_octaves=octaves
	noise.fractal_gain=.54
	var image:=noise.get_seamless_image(SIDE,SIDE,false,false,.11)
	image.convert(Image.FORMAT_L8)
	return image.get_data()

# Periodic splinters, lime trowel marks and short chisel blows. A soft
# raised lip lies beside each cut, so grazing light can pick up the edge.
static func marks(seed_:int,kind:int) -> PackedFloat32Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_
	var values:=PackedFloat32Array()
	values.resize(SIDE*SIDE)
	var count:int=[1320,6100,4100][kind]
	for i in count:
		var x:=rng.randf_range(0,SIDE)
		var y:=rng.randf_range(0,SIDE)
		var angle:=rng.randf_range(-.46,.46)
		var length:=rng.randf_range(32.,245.)*SCALE
		var width:=rng.randf_range(2.,11.)*SCALE
		var bend:=rng.randf_range(-.6,.6)
		var depth:=rng.randf_range(.032,.16)
		if kind==1:
			angle+=.51 if i%4 else 2.71
			bend*=.28
			length*=.19
			width*=.28
		elif kind==2:
			angle*=.028
			bend*=.055
			length*=.85
			width*=.15
		var forward:=Vector2(cos(angle),sin(angle))
		var across:=forward.orthogonal()
		for j in ceili(length):
			var t:=float(j)/length
			var fade:=sin(t*PI)
			var pos:=Vector2(x,y)+forward*j+across*(bend*t*(1.-t)*length)
			var size:=.55+width*fade
			for k in range(-ceili(size),ceili(size)+1):
				var s:=float(k)/size
				var pt:=pos+across*k
				var at:=(roundi(pt.x)&MASK)+SIDE*(roundi(pt.y)&MASK)
				var lip:=smoothstep(-1.,-.16,s)*(1.-smoothstep(-.16,.52,s))
				var groove:=smoothstep(-.18,.35,s)*(1.-smoothstep(.35,1.,s))
				values[at]+=depth*fade*(lip*.6-groove)
	return values

# The cross-grain displacement around a knot has a smooth boundary.
# Accumulate it once for the master sheet, never in the fragment shader.
static func knots() -> PackedVector2Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=17411
	var field:=PackedVector2Array()
	field.resize(SIDE*SIDE)
	for i in 15:
		var cx:=rng.randi_range(0,MASK)
		var cy:=rng.randi_range(0,MASK)
		var a:=rng.randf_range(120.,310.)*SCALE
		var b:=a*rng.randf_range(.23,.52)
		for y in range(-ceili(b),ceili(b)):
			for x in range(-ceili(a),ceili(a)):
				var uv:=Vector2(x/a,y/b)
				if uv.length_squared()>=1.:continue
				var at:=((cx+x)&MASK)+SIDE*((cy+y)&MASK)
				var reach:=1.-smoothstep(0.,1.,uv.length())
				var dist:=Vector2(uv.x*1.6,uv.y).length()
				var ring:=sin(92.*dist)*(1.-smoothstep(.1,.37,dist))*.094
				var pit:=1.-smoothstep(.058,.148,dist)
				field[at]+=Vector2(-uv.y*reach*b*1.36,ring-.28*pit)
	return field

static func channel(height:float) -> int:
	# Leave headroom for embedded aggregate and the deep grain in end knots.
	return clampi(roundi(height*255.),0,255)

func _initialize() -> void:
	var swell:=layer(120,421.,4)
	var curl:=layer(6812,137.,3)
	var brush:=layer(778,53.,3)
	var grain:=layer(294,13.,2)
	var salt:=layer(1917,3.8,1)
	# One octave of sub-millimetre inclusions at the new sampling pitch.
	var dust:=layer(33581,1.32,1)
	var blade:=marks(9811,0)
	var chisel:=marks(8482,1)
	var splinter:=marks(6171,2)
	var knot:=knots()
	var data:=PackedByteArray()
	data.resize(SIDE*SIDE*3)
	for y in SIDE:
		for x in SIDE:
			var i:=y*SIDE+x
			var large:=(swell[i]-127.)/255.
			var swirl:=(curl[i]-127.)/255.
			var speck:=(salt[i]-127.)/255.
			var micro:=(dust[i]-127.)/255.
			var mid:=(brush[i]-127.)/255.
			var sand:=(grain[i]-127.)/255.
			# Lime. Long trowel sweeps with small grains of broken shell.
			var trace:=(roundi(x+22.*swirl*SCALE)&MASK)+SIDE*((y*4+roundi((77.*large+24.*mid)*SCALE))&MASK)
			var drag:=(brush[trace]-127.)/255.
			var grit:=smoothstep(.19,.42,sand+speck*.18)
			var wash:=.51+.35*large+.15*swirl+.12*drag+.095*mid+.118*sand+.089*speck
			var shell:=smoothstep(.24,.41,micro+.24*speck)
			data[3*i]=channel(wash+.083*grit+blade[i]+.052*shell+.035*micro)
			# Broken stone. Interrupted bedding, soft inclusions, pores and tool marks.
			var fault:=absf(swirl+.072*mid+.026*sand)
			var flake:=smoothstep(.22,.31,sand-.07*mid+.06*speck)
			var vein:=1.-smoothstep(.001,.012,fault)
			var rock:=.56+.21*large+.34*mid+.23*sand+.126*speck-.183*flake
			var pore:=smoothstep(.21,.41,micro+.32*speck-.21*mid)
			data[3*i+1]=channel(rock+chisel[i]-.136*vein*(.6+mid)-.118*pore+.042*micro)
			# Wood. The fibre direction is always +U, including sloping braces.
			var bend:=knot[i].x+SCALE*(25.*large+4.*swirl+.64*mid)
			var cross:=y+bend
			var ring:=sin(cross*TAU*(123./SIDE)+3.9*swirl+13.*large)
			var fibre:=(brush[(x&MASK)+SIDE*(roundi(cross*18.)&MASK)]-127.)/255.
			var thin:=(grain[(x&MASK)+SIDE*(roundi(cross*5.)&MASK)]-127.)/255.
			# Narrow vessels follow the local grain, including around knots.
			var slit:=(grain[x+SIDE*(roundi(cross*12.)&MASK)]-127.)/255.
			var vessel:=smoothstep(.18,.37,slit+.25*fibre)
			var timber:=.49+.18*large+.135*swirl+.064*ring-.097*smoothstep(.67,.99,ring)
			data[3*i+2]=channel(timber+.29*fibre+.14*thin+.062*speck+knot[i].y+splinter[i]-.077*vessel+.024*micro)
		if y%512==0:print("Wall relief rows ",y)
	var result:=Image.create_from_data(SIDE,SIDE,false,Image.FORMAT_RGB8,data)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var error:=result.save_webp(FOLDER+"craft_height.webp",false)
	quit(0 if error==OK else 1)
