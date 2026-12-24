extends RefCounted
## Landing stages from older games stand where the coast used to run. When the shore of a
## tile has moved, such a jetty moves to the nearest free beach that a ship can reach.
## It keeps its office, its fittings, its crew and its place in the harbour.
const Aside=preload("res://scripts/aside.gd")
const Coast=preload("res://scripts/coastal_placement.gd")
const Builder=preload("res://scripts/harbor_builder.gd")
const SHORE:=1 # raise this when the shape of the coast changes

static func stranded(dock:Dictionary,surface:Callable,ocean:Callable)->bool:
	if dock.get("riverBankV276",false) or not dock.has("shoreAngle"):return false
	var yaw:=float(dock.shoreAngle)
	var tip:=Vector2(dock.x,dock.z)-Vector2(sin(yaw),cos(yaw))*7.5
	return float(surface.call(tip.x,tip.y))>=0. or not bool(ocean.call(tip.x,tip.y))

## Returns true when a jetty of this tile has moved.
static func tend(host,ctx:Dictionary)->bool:
	Aside.breathe()
	if not host.has_method("detail_visual_for"):return false
	var revision:=SHORE*100000+int(host.game.get("terrainRevision",0))
	var chart:=[];var moved:=false
	for dock:Dictionary in ctx.economy.buildings:
		if dock.type!="dock" or float(dock.get("hp",0))<=0. or dock.get("virtual",false):continue
		if int(dock.get("shoreChecked",-1))==revision:continue
		if chart.is_empty():chart=Builder.sounded(host,ctx,{})
		if stranded(dock,chart[0],chart[1]) and relocate(host,ctx,dock,chart):moved=true
		dock.shoreChecked=revision
	return moved

static func relocate(host,ctx:Dictionary,dock:Dictionary,chart:Array)->bool:
	var from:=Vector2(dock.x,dock.z)
	var beaches:=Coast.waterfront_sites(host.detail_visual_for(int(ctx.c),int(ctx.r)),false)
	beaches.sort_custom(func(a:Vector2,b:Vector2)->bool:return a.distance_squared_to(from)<b.distance_squared_to(from))
	for p:Vector2 in beaches.slice(0,64):
		var site:=Coast.sea("dock",p,chart[0],chart[0],chart[1])
		if site.has("error"):continue
		var at:=Vector2(site.p.x,site.p.z);var inland:=Vector2(sin(site.shoreAngle),cos(site.shoreAngle))
		if chart[2].call(at.x+inland.x*6.,at.y+inland.y*6.) or chart[2].call(site.landEntry.x,site.landEntry.z):continue
		var free:=true
		for b:Dictionary in ctx.economy.buildings:
			if is_same(b,dock) or float(b.get("hp",0))<=0. or b.get("virtual",false):continue
			var gap:=14. if b.type=="dock" else 11.
			if Vector2(b.x,b.z).distance_to(at)<gap or Vector2(b.x,b.z).distance_to(at+inland*8.)<7.:free=false;break
		if not free:continue
		dock.x=at.x;dock.z=at.y;dock.shoreAngle=site.shoreAngle;dock.landEntry=site.landEntry;dock.baseY=site.baseY
		# Everything that was surveyed at the old place is surveyed again.
		for key:String in ["approach","channelDepth","silt","scour","moleSide","unloadId","onQuay"]:dock.erase(key)
		return true
	return false
