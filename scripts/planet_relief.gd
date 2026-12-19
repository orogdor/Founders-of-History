extends RefCounted
## Earth-like relief for landscape version 2. Operates only on private
## fields of a new campaign or preview. Grid dimensions can differ from
## those of the live game while the preview worker is running.
const BASE_DEPTH := 165.0
const SEA := 1.0
enum Region { OCEAN, LOWLAND, MOUNTAINS }

var size: Vector2i
var seed_value: int
var scale: float
var relief: PackedFloat32Array
var shape: FastNoiseLite
var rock: FastNoiseLite
var rain: FastNoiseLite
var warp_x: FastNoiseLite
var warp_y: FastNoiseLite

func field(salt: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = (seed_value ^ salt) & 0x7fffffff
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency*scale
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	noise.fractal_gain = .52
	return noise

func generate(data: Dictionary, dimensions: Vector2i, open_sea := false) -> void:
	size = dimensions
	seed_value = data.seed
	scale = BASE_DEPTH/size.y
	shape = field(1743,.023,4)
	rock = field(7109,.067,3)
	rain = field(317,.016,3)
	warp_x = field(1019,.015,4)
	warp_y = field(853,.015,4)
	var kind: String = data.get("world_type","tectonic")
	var old: PackedFloat32Array = data.heights
	var peaks := 0
	var land := 0
	for i in old.size():
		if old[i] > 30.: peaks += 1
		if old[i] >= SEA: land += 1
	relief.resize(old.size())
	sculpt(old,kind)
	archipelagos(open_sea)
	# The older continents preset was mostly impassable highlands, while
	# inland had very few mountains. Spread the uplift over all presets.
	var fraction := .27 if kind=="continents" else .128 if kind=="inland" else .17
	lift_ranges(roundi(land*fraction*.9+peaks*.1))
	cut_passes()
	carve_basins()
	data.heights = relief
	weather(data)

# Bilinear sampling of the original plate boundaries. Limit the negative
# side near shores so very deep basins do not swallow narrow peninsulas.
func sample(h: PackedFloat32Array, x: float, y: float) -> float:
	var u := clampf(x,0.,size.x-1.001)
	var v := clampf(y,0.,size.y-1.001)
	var i := floori(v)*size.x+floori(u)
	var j := i+size.x
	var north := lerpf(maxf(-9.,h[i]),maxf(-9.,h[i+1]),u-floorf(u))
	var south := lerpf(maxf(-9.,h[j]),maxf(-9.,h[j+1]),u-floorf(u))
	return lerpf(north,south,v-floorf(v))

func sculpt(h: PackedFloat32Array, kind: String) -> void:
	var inland := kind=="inland"
	var belts := kind=="continents"
	var displacement := (17. if belts else 7.)/scale
	for y in size.y:
		for x in size.x:
			var i := y*size.x+x
			var u := (x+.5)/size.x*2.-1.
			var v := (y+.5)/size.y*2.-1.
			var a := warp_x.get_noise_2d(x,y)
			var b := warp_y.get_noise_2d(x,y)
			var hills := shape.get_noise_2d(x,y)
			var folds := rock.get_noise_2d(x,y)
			var z := sample(h,x+a*displacement,y+b*displacement)
			var margin := minf(1.-absf(u),1.-absf(v))
			if inland:
				# Replace the old square falloff with bays cut into a broad
				# shield. The interior drains along folded mountain ranges.
				var edge := .86-Vector2(u*.94+a*.22,v+b*.23).length()+.22*hills+.047*folds
				var range_field := shape.get_noise_2d(x+23./scale,y*.53+b*14./scale)
				var ridge := pow(maxf(0.,1.-absf(range_field)*2.1),3.)
				var backbone := smoothstep(-.32,.37,a+.5*hills)
				var shield := 9.+8.*hills+4.*folds+ridge*backbone*30.+.21*maxf(0.,z-5.)
				z = minf(shield,edge*154.+1.)
			else:
				var uplift := (4.6 if belts else 2.6)*hills+folds*1.65
				if belts:
					# Break the long straight land bridges and expose lower
					# valleys inside the high central plateaus.
					var divide := absf(shape.get_noise_2d(x*.72,y+31./scale))
					z -= (1.-smoothstep(.015,.102,divide))*minf(13.,maxf(0.,z*.48))
					uplift += 1.2+1.6*folds
					z -= 12.*smoothstep(.15,.55,a-.5*b)*smoothstep(8.,30.,z)
				elif z>4.:
					# Erode flat shelf interiors and extend the tectonic ridges.
					var spur := 1.-smoothstep(.012,.19,absf(a+.43*folds))
					uplift += (spur*6.5+2.5*folds)*smoothstep(4.,14.,z)
				z += uplift*smoothstep(-10.,-3.,z)
			relief[i] = clampf(minf(z,margin*280.-4.),-35.,65.)

func lift_ranges(count: int) -> void:
	var upper := PackedFloat32Array()
	for h in relief:
		if h>7.: upper.append(h)
	if upper.size()<=count or count<=0: return
	upper.sort()
	var k := upper.size()-count
	var level := maxf(10.,(upper[k-1]+upper[k])*.5)
	var summit := maxf(level+1.,upper[-1])
	# Apply this seed’s peak budget continuously across the uplands.
	for i in relief.size():
		var h := relief[i]
		if h>level:
			relief[i] = 30.+(h-level)*minf(1.7,27./(summit-level))
		elif h>7.:
			relief[i] = 7.+(h-7.)*23./(level-7.)

# Two chamfer sweeps over the sea or continental lowlands.
# Distances are in tiles, independent of noise space.
func feature_distance(region := Region.OCEAN) -> PackedFloat32Array:
	var dist := PackedFloat32Array()
	dist.resize(relief.size())
	for i in relief.size():
		if region==Region.LOWLAND:
			if relief[i]<SEA or relief[i]>30.: continue
		elif region==Region.MOUNTAINS:
			if relief[i]<=30.: continue
		elif relief[i]>=SEA: continue
		var d := float(size.x+size.y)
		var x := i%size.x
		if x>0: d = dist[i-1]+1.
		if i>=size.x:
			d = minf(d,dist[i-size.x]+1.)
			if x>0: d = minf(d,dist[i-size.x-1]+1.4142)
			if x<size.x-1: d = minf(d,dist[i-size.x+1]+1.4142)
		dist[i] = d
	for i in range(relief.size()-1,-1,-1):
		if dist[i]==0.: continue
		var d := dist[i]
		var x := i%size.x
		if x<size.x-1: d = minf(d,dist[i+1]+1.)
		if i<relief.size()-size.x:
			d = minf(d,dist[i+size.x]+1.)
			if x>0: d = minf(d,dist[i+size.x-1]+1.4142)
			if x<size.x-1: d = minf(d,dist[i+size.x+1]+1.4142)
		dist[i] = d
	return dist

# Open sea is part of the map, not empty space to fill. In landscape
# version 3 only the widest basins get an island chain, a few at most, and
# each keeps a wide ring of open water. Version 2 saves rebuild their old
# archipelagos so towns on those islands stay on land.
const OPEN_SEA := 34.
const MAX_CHAINS := 3
const LEGACY_GAP := 15.5

func archipelagos(open_sea := false) -> void:
	var dist := feature_distance()
	var gaps := PackedVector2Array()
	var min_gap := (OPEN_SEA if open_sea else LEGACY_GAP)/scale
	var max_chains := MAX_CHAINS if open_sea else 1<<30
	var chains := 0
	var edge := ceili(5./scale)
	var pole := ceili(9./scale)
	for y in range(pole,size.y-pole,2):
		for x in range(edge,size.x-edge,2):
			if dist[y*size.x+x]>min_gap: gaps.append(Vector2(x,y))
	# Only rank the still-empty basins. Each chain removes its neighbourhood
	# from consideration, so there is no fixed lattice of island positions.
	while not gaps.is_empty() and chains<max_chains:
		chains += 1
		var best := 0.
		var p := Vector2.ZERO
		for point in gaps:
			var d := dist[int(point.y)*size.x+int(point.x)]
			var score := d*(1.+.32*rain.get_noise_2d(point.x,point.y))
			if score>best:
				best = score
				p = point
		var selected := p
		var i := int(p.y)*size.x+int(p.x)
		var radius := clampf(dist[i]*.156,1.95/scale,7./scale)
		var angle := TAU*warp_y.get_noise_2d(p.x,p.y)
		var axis := Vector2.from_angle(angle)
		var bend := warp_x.get_noise_2d(p.x,p.y)*1.8
		var skew := rock.get_noise_2d(p.x,p.y)
		# Slide the larger islands away from the border.
		var current := rain.get_noise_2d(p.x+41./scale,p.y)
		var margin := Vector2.ONE*(radius+(5.+6.*current)/scale)
		p = p.clamp(margin,Vector2(size)-margin)
		var next := PackedVector2Array()
		var chain := PackedVector2Array()
		for n in range(-2,3):
			var t := n*(.72+.28*skew)
			var centre := p+axis*radius*(t*2.35)+axis.orthogonal()*radius*t*t*bend
			if not Rect2(Vector2(2,2),Vector2(size)-Vector2(4,4)).has_point(centre): continue
			var width := radius*(1.-absf(n)*.23+n*skew*.21)
			raise_island(centre,axis.rotated(t*bend+n*skew),width)
			chain.append(centre)
		for point in gaps:
			if point==selected: continue
			var j := int(point.y)*size.x+int(point.x)
			var d := dist[j]
			for centre in chain:
				d = minf(d,point.distance_to(centre))
			if d>min_gap:
				dist[j] = d
				next.append(point)
		gaps = next
	# Shelves, long submerged ridges and deep ocean basins.
	dist = feature_distance()
	for i in relief.size():
		if dist[i]==0.: continue
		var x := i%size.x
		var y := floori(float(i)/size.x)
		var bank := shape.get_noise_2d(x,y)
		var ridge := 1.-smoothstep(.0,.18,absf(warp_x.get_noise_2d(x,y)))
		var depth := (dist[i]-.7)*scale*(1.9+bank)
		relief[i] = -clampf(depth,.25,25.-8.*ridge+bank*5.)

func raise_island(centre: Vector2, axis: Vector2, radius: float) -> void:
	var span := 2.2*radius
	for y in range(maxi(2,floori(centre.y-span)),mini(size.y-2,ceili(centre.y+span))):
		for x in range(maxi(2,floori(centre.x-span)),mini(size.x-2,ceili(centre.x+span))):
			var v := (Vector2(x,y)-centre)/radius
			var r := Vector2(v.dot(axis)*.89,v.cross(axis)*1.13).length()
			var coast := 1.-r+.78*rock.get_noise_2d(x,y)+.41*shape.get_noise_2d(x,y)
			# Taper at the outer edge instead of slicing an island flat.
			var border := mini(mini(x,y),mini(size.x-1-x,size.y-1-y))
			coast -= 1.15*(1.-smoothstep(1.,5.,float(border)))
			var i := y*size.x+x
			relief[i] = maxf(relief[i],coast*(7.+radius*scale*2.2))

# In unusually broad mountain blocks, follow a sinuous valley through
# the unbroken core. Normal ranges and their narrow saddles stay intact.
func cut_passes() -> void:
	var distances := feature_distance(Region.MOUNTAINS)
	var widest := 0
	for i in distances.size():
		if distances[i]>distances[widest]: widest=i
	if distances[widest]*scale<13.: return
	var centre := Vector2(widest%size.x,floori(float(widest)/size.x))
	var axis := Vector2.from_angle(TAU*rock.get_noise_2d(centre.x,centre.y))
	var span := 2.2*distances[widest]
	for i in distances.size():
		if distances[i]<=0.: continue
		var point := Vector2(i%size.x,floori(float(i)/size.x))
		var delta := point-centre
		if delta.length_squared()>span*span: continue
		var along := delta.dot(axis)
		var bend := sin(along*scale*.23)*2.8+shape.get_noise_2d(point.x,point.y)*4.5
		var offset := absf(delta.cross(axis)*scale+bend)
		var floor_height := 18.+8.*absf(along/span)+offset*4.
		relief[i] = minf(relief[i],floor_height)

# Long lowland basins break up the largest featureless continental
# interiors. Leave ordinary valleys and narrow isthmuses untouched.
func carve_basins() -> void:
	var distances := feature_distance(Region.LOWLAND)
	var candidates: Array[Vector2] = []
	for i in distances.size():
		if distances[i]*scale<10.5 or relief[i]>21.: continue
		var variation := rain.get_noise_2d(i%size.x,floori(float(i)/size.x))
		var score := distances[i]*scale-.20*relief[i]+variation*3.
		candidates.append(Vector2(score,i))
	candidates.sort()
	var chosen := PackedVector2Array()
	for n in range(candidates.size()-1,-1,-1):
		var i := int(candidates[n].y)
		var origin := Vector2(i%size.x,floori(float(i)/size.x))
		var separate := true
		for point in chosen:
			if point.distance_to(origin)*scale<42.:
				separate = false
				break
		if not separate: continue
		chosen.append(origin)
		var direction := Vector2.from_angle(TAU*warp_x.get_noise_2d(origin.x,origin.y))
		var geology := clampf(.5+shape.get_noise_2d(origin.y,origin.x),0.,1.)
		var radius := minf(9./scale,distances[i]*(.23+.25*geology))
		var width := lerpf(1.45,3.8,absf(warp_y.get_noise_2d(origin.x,origin.y))*1.6)
		var arc := 1.3*rock.get_noise_2d(origin.y,origin.x)
		var along := ceili(radius*1.6)
		for y in range(maxi(1,int(origin.y)-along),mini(size.y-1,int(origin.y)+along+1)):
			for x in range(maxi(1,int(origin.x)-along),mini(size.x-1,int(origin.x)+along+1)):
				var j := y*size.x+x
				var offset := (Vector2(x,y)-origin)/radius
				var axis := offset.dot(direction)
				var across := offset.cross(direction)+arc*sin(axis*3.)
				var fringe := rock.get_noise_2d(x*1.65,y*1.65)
				var incision := clampf((relief[i]-relief[j])*.034,-.65,.24)
				var basin := 1.-Vector2(axis,across*width).length()+.86*fringe+incision
				if basin<=-.5: continue
				# Lower the banks too, to avoid a sheer rim on all sides.
				var bed := lerpf(relief[j],-7.,smoothstep(-.5,.42,basin))
				relief[j] = bed if bed>=SEA else minf(-.5,bed)

# Trace moist air in both directions. Windward slopes collect rain,
# beyond the crest drier air travels until it recovers over the sea.
func wind(direction: int) -> PackedFloat32Array:
	var exposure := PackedFloat32Array()
	exposure.resize(relief.size())
	# Mix neighbouring air columns so that a headland does not cast a
	# one-cell horizontal rain shadow right across the continent.
	var air := PackedFloat32Array()
	air.resize(size.y)
	air.fill(1.)
	var next := PackedFloat32Array()
	next.resize(size.y)
	for column in size.x:
		var x := column if direction>0 else size.x-column-1
		for y in size.y:
			var i := y*size.x+x
			var h := relief[i]
			var vapour := air[y]*.52+.24*(air[maxi(0,y-1)]+air[mini(size.y-1,y+1)])
			if h<SEA:
				next[y] = minf(1.,vapour+.26*scale)
				continue
			var last := maxf(0.,relief[i-direction]) if column>0 else 0.
			var rise := maxf(0.,h-last)
			exposure[i] = vapour*(1.+minf(.35,rise*.05))
			next[y] = maxf(.08,vapour-.008*scale-rise*.011)
		var previous := air
		air = next
		next = previous
	return exposure

func weather(data: Dictionary) -> void:
	var west := wind(1)
	var east := wind(-1)
	var heat: PackedFloat32Array = data.heat
	var wet: PackedFloat32Array = data.moisture
	var lat: PackedFloat32Array = data.lat
	for y in size.y:
		for x in size.x:
			var i := y*size.x+x
			var pattern := shape.get_noise_2d(x,y)
			var local := rock.get_noise_2d(x,y)
			var belt := warp_y.get_noise_2d(x,y)
			var latitude := absf(2.*(y+.5)/size.y-1.+.15*belt+.062*pattern)
			var altitude := maxf(0.,relief[i]-7.)
			lat[i] = clampf(latitude+.0015*altitude,0.,1.)
			heat[i] = clampf(1.09-.84*latitude-.17*latitude*latitude-.0045*altitude+.04*local,0.,1.)
			# Trade winds in the tropics, westerlies at mid-latitudes.
			var westerly := smoothstep(.29,.50,latitude)
			var moisture := lerpf(east[i],west[i],westerly)
			var storms := rain.get_noise_2d(x,y)
			var equator := 1.-smoothstep(.05,.24,latitude)
			var subtropics := 1.-smoothstep(.02,.225,absf(latitude-.30+.13*storms))
			var temperate := 1.-smoothstep(.08,.27,absf(latitude-.62))
			var precipitation := .52+.20*moisture+.14*equator-.25*subtropics+.068*temperate
			precipitation += .37*storms+.155*pattern+.058*local
			wet[i] = clampf(precipitation-.19*smoothstep(.72,.93,latitude),0.,.59 if lat[i]>.86 else 1.)
	data.lat = lat
	data.heat = heat
	data.moisture = wet
