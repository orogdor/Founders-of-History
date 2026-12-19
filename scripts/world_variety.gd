extends RefCounted
## Versioned generation after resampling, before starts and drainage.
## Preview and generation may share a cached source, never the edited fields.
const Geography = preload("res://scripts/world_geography.gd")
const DIRECTIONS = [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
# 3: open sea, only a few island chains in the widest basins.
const VERSION := 3
const Planet = preload("res://scripts/planet_relief.gd")
const SCALE := 1.5
const DESERT_WET := (1.08 - .70) / .92

static func apply(data: Dictionary, size: Vector2i, version := VERSION) -> void:
	if version<=0 or data.has("landscapeVersion"):
		return
	data.landscapeVersion = version
	var h: PackedFloat32Array = data.heights.duplicate()
	var wet: PackedFloat32Array = data.moisture.duplicate()
	var heat: PackedFloat32Array = data.heat.duplicate()
	var lat: PackedFloat32Array = data.lat.duplicate()
	var land := PackedFloat32Array()
	var peaks := 0
	var snow := 0
	var desert := 0
	for i in h.size():
		if h[i] < 1: continue
		land.append(h[i])
		if h[i] > 30: peaks += 1
		elif version>=2: continue
		elif lat[i] > .86: snow += 1
		elif heat[i] > .72 and wet[i] < DESERT_WET: desert += 1
	if land.is_empty(): return
	# Lift existing uplands continuously. Keep coasts and summit heights fixed.
	land.sort()
	var limit := maxf(10.,cutoff(land,peaks,30.))
	var aridity := PackedFloat32Array()
	var cold := PackedFloat32Array()
	for i in h.size():
		if h[i] < 1: continue
		if h[i] > 8. and h[i] < 50.:
			h[i] += (30.-limit) * minf((h[i]-8.)/(limit-8.),(50.-h[i])/(50.-limit))
		if version==1 and h[i] <= 30.:
			aridity.append(minf(heat[i]-.72,DESERT_WET-wet[i]))
			# Break ties along constant-latitude rows on legacy maps using
			# continuous local climate, so a whole coast does not freeze at once.
			if lat[i]>.73 and lat[i]<=.86:
				lat[i] -= wet[i]*.008+heat[i]*.002
			cold.append(lat[i])
	data.heights = h
	data.moisture = wet
	data.lat = lat
	data.heat = heat
	if version>=2:
		Planet.new().generate(data,size,version>=3)
		add_lakes(data.heights,size,data.seed,true)
		return
	# Existing version 1 saves must reconstruct their original climates.
	aridity.sort()
	cold.sort()
	var dry_shift := minf(.115,-cutoff(aridity,desert,0.))
	var ice_shift := minf(.07,.86-cutoff(cold,snow,.86))
	for i in h.size():
		if h[i] < 1: continue
		# Extend only the hot, dry margins and the existing polar belt.
		var shift := dry_shift*smoothstep(.52,.60,heat[i])*(1.-smoothstep(.53,.63,wet[i]))
		heat[i] = minf(1.,heat[i]+shift)
		wet[i] = maxf(0.,wet[i]-shift)
		var frost := ice_shift*smoothstep(.73,.79,lat[i])
		lat[i] = minf(1.,lat[i]+frost)
		heat[i] = maxf(0.,heat[i]-frost)
	add_lakes(h,size,data.seed)

static func cutoff(sorted: PackedFloat32Array, count: int, original: float) -> float:
	if count == 0 or sorted.is_empty(): return original
	var i := maxi(0,sorted.size()-roundi(count*SCALE))
	return minf(original,(sorted[i]+sorted[maxi(0,i-1)])*.5)

# The same four-way connectivity as lake_outlets. Border-connected water
# is ocean. Count actual basins, not individual water cells.
static func regions(h: PackedFloat32Array, size: Vector2i, land: bool, eligible: PackedByteArray) -> Vector2i:
	var seen := PackedByteArray()
	seen.resize(h.size())
	var result := Vector2i.ZERO
	var queue := PackedInt32Array()
	for i in h.size():
		if (h[i]>=1)!=land or seen[i]: continue
		queue.clear()
		queue.append(i)
		seen[i] = 1
		var edge := false
		var cursor := 0
		while cursor < queue.size():
			var index := queue[cursor]
			cursor += 1
			var p := Vector2i(index%size.x,floori(float(index)/size.x))
			for dir: Vector2i in DIRECTIONS:
				var q := p+dir
				if q.x<0 or q.y<0 or q.x>=size.x or q.y>=size.y:
					edge = true
					continue
				var j := q.y*size.x+q.x
				if not seen[j] and (h[j]>=1)==land:
					seen[j] = 1
					queue.append(j)
		if land:
			if queue.size() >= 120:
				for index in queue: eligible[index] = 1
		elif not edge and queue.size()<=600:
			result += Vector2i(1,queue.size())
	return result

static func starting_land(h: PackedFloat32Array, size: Vector2i) -> PackedByteArray:
	var eligible := PackedByteArray()
	eligible.resize(h.size())
	regions(h,size,true,eligible)
	return eligible

static func add_lakes(h: PackedFloat32Array, size: Vector2i, seed_value: int, planet := false) -> void:
	var existing := regions(h,size,false,PackedByteArray())
	# Fractional targets use seeded rounding rather than always rounding
	# one existing lake up to two, even on tiny maps.
	var wanted := maxi(1,floori(existing.x*(SCALE-1.)+Geography.noise(size.x,size.y,seed_value)))
	var typical := clampf(float(existing.y)/maxi(1,existing.x),4.,20.)
	if planet:
		# Highlands and broad shields can be almost lake-free. Preserve
		# dispersed freshwater basins even without pre-existing lakes.
		wanted = maxi(wanted,roundi(size.x*size.y/2900.)-existing.x)
		typical = maxf(typical,10.)
	var sites: Array[Vector2] = []
	# Rank low depressions by the height of their immediate rim. Break ties
	# on flat inland plateaux with seeded noise, never the simulation RNG.
	for y in range(4,size.y-4):
		for x in range(4,size.x-4):
			var i := y*size.x+x
			if h[i]<1 or h[i]>24: continue
			var rim := minf(minf(h[i-1],h[i+1]),minf(h[i-size.x],h[i+size.x]))
			if rim < h[i]: continue
			sites.append(Vector2(rim-h[i]+Geography.noise(x,y,seed_value),i))
	sites.sort()
	for n in range(sites.size()-1,-1,-1):
		var origin := int(sites[n].y)
		var clear := true
		for dz in range(-4,5):
			for dx in range(-4,5):
				if h[origin+dz*size.x+dx]<1:
					clear = false
					break
			if not clear: break
		if not clear: continue
		var target := roundi(typical*(.65+.70*Geography.noise(origin,11,seed_value)))
		var basin: Array[int] = []
		var frontier: Array[int] = [origin]
		while not frontier.is_empty() and basin.size()<target:
			var best := 0
			for i in range(1,frontier.size()):
				if h[frontier[i]]<h[frontier[best]]: best = i
			var cell: int = frontier.pop_at(best)
			basin.append(cell)
			for offset: int in [-1,1,-size.x,size.x]:
				var j := cell+offset
				if absi(j%size.x-origin%size.x)>3 or absi(floori(float(j)/size.x)-floori(float(origin)/size.x))>3: continue
				if h[j]<26. and not basin.has(j) and not frontier.has(j): frontier.append(j)
		if basin.size()<3: continue
		for j in basin: h[j] = -2.0 if j!=origin else -6.0
		wanted -= 1
		if wanted==0: break
