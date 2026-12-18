extends RefCounted
## Pure weather at a world tile. All clocks are in game seconds, including
## when the tile has never been opened. No new save data or global RNG.
const SEASON_SECONDS:=4320.
const YEAR_SECONDS:=SEASON_SECONDS*4.
const SEASONS:=["Spring","Summer","Autumn","Winter"]
const DRY:=["desert","mesa","sea"]

static func climate(biome:String,temperature:float,moisture:float)->String:
	if biome in ["snow","snow_mountain","taiga","tundra"] or temperature<.28:return "cold"
	if biome in ["desert","mesa"] or (temperature>.58 and moisture<.31):return "dry"
	if biome=="jungle" or (temperature>.66 and moisture>.66):return "monsoon"
	if biome=="lush_river" or moisture>.75:return "wet"
	return "temperate"

static func wanted(front:float,biome:String)->float:
	return 0. if biome in DRY else smoothstep(.49,.86,front)

# Two fronts cross at different angles. A neighbouring tile sees the same
# storm a little earlier or later. Do not wrap the storm at the new year.
static func pressure(a:float,b:float)->float:
	return .66*sin(a)+.34*sin(b)

static func sample(seed:int,cell:Vector2i,clock:float,biome:String,heat:float,moisture:float)->Dictionary:
	var zone:=climate(biome,heat,moisture)
	var phase:=fposmod(clock,YEAR_SECONDS)/SEASON_SECONDS
	var summer:=cos((phase-1.5)*PI*.5)
	var tropical:=zone=="monsoon" or heat>.72
	var base:=heat
	match biome:
		"snow","snow_mountain":base=minf(heat,.07)
		"taiga":base=clampf(heat,.21,.39)
		"tundra":base=clampf(heat,.13,.26)
		"desert","mesa","jungle":base=maxf(heat,.64)
	var a:=clock/364.+float(posmod(seed,10007))*.042-cell.x*.092+cell.y*.063
	var b:=clock/147.+float(posmod(seed,9829))*.091-cell.x*.045-cell.y*.146
	var bias:=(moisture-.5)*.49
	if zone=="monsoon":bias+=summer*.31
	if biome in DRY:bias-=.38
	var front:=pressure(a,b)+bias
	var cloud:=smoothstep(-.49,.69,front)
	var amount:=wanted(front,biome)
	# Temperatures are indices on the world's 0..1 heat scale.
	var temperature:=base+summer*(.065 if tropical else .225)-.024*cloud
	var snow:=1.-smoothstep(.285,.345,temperature)
	if biome in DRY or tropical:snow=0.
	if biome in ["snow","snow_mountain"]:snow=1.
	# Reconstruct the recent storm locally instead of storing an accumulation
	# buffer for the entire world. Cold ground retains cover between showers.
	var cover:=0.
	if snow>0. and biome!="sea":
		var recent:=amount
		for i in range(1,6):
			var ago:=float(i)*155.
			recent+=wanted(pressure(a-ago/364.,b-ago/147.)+bias,biome)*(1.-i*.13)
		cover=snow*clampf((.25+.46*moisture)*(1.-smoothstep(.13,.31,temperature))+recent*.35,0.,1.)
		if biome in ["snow","snow_mountain"]:cover=maxf(cover,.78)
	var autumn:=0. if tropical or biome in DRY else smoothstep(1.55,2.30,phase)*(1.-smoothstep(3.,4.,phase))
	var seasonal:=summer*(.025 if tropical else .065)
	var growth:=seasonal+amount*(.03-.07*snow)
	var thirst:=smoothstep(.52,.85,temperature)-.55*(1.-smoothstep(.24,.47,temperature))-.3*amount
	return {"clock":clock,"season":floori(phase),"zone":zone,"temperature":temperature,
		"cloud":cloud,"amount":amount,"snow":snow,"cover":cover,"autumn":autumn,
		"seasonal":seasonal,"harvest":clampf(1.+growth,.92,1.08),"water":snappedf(.45+.02*thirst,.01)}

static func condition(weather:Dictionary)->String:
	if weather.amount>.02:
		if weather.snow>.72:return "Snow"
		if weather.snow>.28:return "Sleet"
		return "Rain"
	return "Overcast" if weather.cloud>.74 else "Partly cloudy" if weather.cloud>.3 else "Clear sky"
