extends RefCounted
## Section-specific returns, courses and structural rhythms. Work on the
## real uninterrupted pieces left by the editor's opening and finish cuts.
const Kit = preload("res://scripts/envelope_kit.gd")
const Profiles = preload("res://scripts/envelope_profiles.gd")
const Face = Kit.Face

static func build(model:Node3D,kit:Kit,plan:Dictionary,spans:Array,age:int) -> void:
	var upper := bool(plan.get("upperLevel",false))
	for span:Dictionary in spans:
		if not span.has("outward") or span.flush or span.curved or span.get("type","")=="door":continue
		var section := Profiles.get_section(span.finish)
		var a:Vector3 = model.local(span.a)
		var b:Vector3 = model.local(span.b)
		var length := a.distance_to(b)
		var h := float(span.top)
		if length<.08 or h<.23:continue
		var f := Face.new(kit,(a+b)*.5,span.outward)
		var left := (a-b).dot(f.basis.x)<0.
		var first:bool = span.a.is_equal_approx(span.edge[0])
		var last:bool = span.b.is_equal_approx(span.edge[1])
		var foot := section.foot*.5
		var head := section.head*.5
		if span.finish in ["wood","bamboo","weave","stave"]:
			foot=.089
			head=foot
		var joint := section.joint
		if not span.has("craft_normal") and not upper and age>0 and not model.earthen_construction and model.iron_family.is_empty() and not model.has_meta("wall_feet"):
			var base := "Fieldstone" if age<4 else "Brick" if joint in ["bond","bay","quoin"] else "CaenStone" if age<6 else "Whitewash"
			f.piece(base,0,.109,foot-.012,length,.218,.088)
			f.piece("DripSill" if age>3 else "Heartwood",0,.238,foot+.007,length,.049,.097,Kit.FRAME)
		if span.has("opening"):continue
		# The fitted skin turns exposed corners in the same bond as
		# the adjacent courses. Keep lashings at wattle posts.
		var old_corner:=not span.has("craft_normal") or joint in ["hurdle","lash"]
		if old_corner and (first or last) and length>.25:
			if first:corner(f,section,-1. if left else 1.,length,h,foot,head,age)
			if last:corner(f,section,1. if left else -1.,length,h,foot,head,age)
		elif not old_corner and (first or last) and length>.16:
			# Short returns tie the two wall plates over the corner. Longer
			# quoins belong to the wall bond, not to this trim batch.
			var return_width:=minf(length*.49,head+.103)
			var cap:="CaenStone" if joint in ["ashlar","dressed","dado","buttress","order","quoin"] else "HewnQuoin" if joint in ["megalith","rubble"] else "Brick" if joint in ["bond","flattile","net"] else "Heartwood"
			for direction in [-1.,1.]:
				if (direction<0. and not first) or (direction>0. and not last):continue
				var x:float=direction*(1. if left else -1.)*(length-return_width)*.5
				f.piece(cap,x,h-.074,head+.03,return_width,.138,.119)
		if length<.32:continue
		match joint:
			"cob","adobe","bank":
				if age>0 or joint=="bank":
					f.piece("Adobe" if joint!="bank" else "Fieldstone",0,h-.078,head,length,.159,.092)
				if joint=="bank":
					for i in 2:
						f.piece("Fieldstone",0,.09+i*.163,foot-.038*i,length,.16,.098,Kit.FRAME)
			"bondbeam","painted","frieze","palace":
				var strip := "OxidePaint" if joint!="painted" else section.lintel
				f.piece(strip,0,h-.085,head,length,.133,.071)
				if joint!="bondbeam":
					f.piece("Whitewash",0,h-.2,head,length,.072,.054,Kit.FRAME)
					var count := mini(14,maxi(1,floori(length/.29)))
					for i in count:
						f.piece("VerdigrisPaint" if joint!="painted" else "OxidePaint",length*((i+.5)/count-.5),h-.195,head+.031,.066,.066,.028,Kit.HARDWARE,PI*.25)
			"truss","jetty":
				if joint=="jetty":
					f.piece("Heartwood",0,h-.107,head+.006,length,.185,.126)
					spaced(f,"Knee",length,h-.28,head+.068,.14,.29,.26,.92)
			"trestle","stave":
				if span.has("craft_normal"):continue
				f.piece("Heartwood",0,h-.095,head+.012,length,.162,.083)
				if length>1.3:spaced(f,"HewnPost",length,h*.52,head,.091,h*.899,.102,1.08)
			"batten","fins","rib","reveal":
				var battens := "OakBat" if joint=="fins" else "CedarStile" if joint=="batten" else "Steel" if joint=="rib" else "Iron"
				var spacing := .317 if joint=="fins" else .45 if joint=="batten" else .66
				spaced(f,battens,length,h*.54,head+.008,.05,h*.9,.114 if joint=="fins" else .057,spacing)
				if joint=="reveal":f.piece("PressedSteel",0,h-.11,head+.07,length,.22,.209)
			"lap":
				# Actual shadows along the top three clapboards. Start them
				# at the same height on all spans of a particular storey.
				for i in 3:
					f.piece("Weatherboard" if span.finish=="lappedPine" else "VerdigrisPaint",0,h-.103-.18*i,head+.014,length,.176,.065,Kit.FRAME)
			"canopy","lash","hurdle":
				f.piece("OakRail",0,h-.063,head+.017,length,.071,.076)
				if length>.94:spaced(f,"Rope",length,h-.064,head+.034,.041,.093,.083,.46)
			"bond","flattile","net":
				var tone := "Brick" if joint!="bond" else "CaenStone"
				var band := h*.615 if joint=="net" else h-.152
				f.piece(tone,0,band,head+.016,length,.093,.064)
				if joint=="net":f.piece("Brick",0,.3,foot,length,.114,.077)
			"order","dressed","quoin","render","panel":
				f.piece("Cornice" if joint!="panel" else "Whitewash",0,h-.101,head+.033,length,.194,.169)
				if joint in ["order","quoin"] and length>.85:
					spaced(f,"Corbel",length,h-.25,head+.036,.123,.154,.166,.39)
				if joint=="panel":
					f.piece("Whitewash",0,.42,foot,length,.066,.051,Kit.FRAME)
			"bay","cast","frame","slab":
				var fascia := "PressedSteel" if joint in ["cast","frame"] else "Whitewash" if joint=="slab" else "Brick"
				f.piece(fascia,0,h-.118,head,length,.205,.135)
				if joint=="bay" and length>.73:
					spaced(f,"Brick",length,h-.244,head+.023,.113,.11,.11,.207)
				if length>2.65 and joint!="slab":
					spaced(f,fascia if joint=="bay" else "Steel",length,h*.5,head+.031,.158,h-.018,.18,2.1)

static func spaced(f:Face,name:String,w:float,y:float,z:float,width:float,height:float,depth:float,pitch:float) -> void:
	var count := clampi(floori(w/pitch),1,18)
	for i in count:
		f.piece(name,w*((i+.5)/count-.5),y,z,width,height,depth,Kit.FRAME)

static func corner(f:Face,section:Profiles.Section,sign_:float,w:float,h:float,foot:float,head:float,age:int) -> void:
	var edge := sign_*w*.5
	var joint := section.joint
	var depth := (head+foot)*.5
	match joint:
		"notch":
			var count := clampi(roundi(h/.19),1,19)
			for i in count:
				var long_end := (i+int(absf(f.basis.x.x)>.7))%2==0
				f.piece("SplitLog",edge,h*(i+.5)/count,.084 if long_end else .042,.167,h/count*.85,.293 if long_end else .18,Kit.FRAME)
		"megalith","rubble","quoin","ashlar","dressed","net","flattile","bond":
			var course := .47 if joint=="megalith" else .33 if joint in ["quoin","dressed","ashlar"] else .226
			var count := clampi(roundi(h/course),1,13)
			var block := "HewnQuoin" if joint in ["rubble","megalith"] else "Brick" if joint in ["net","flattile","bond"] else "Quoin"
			for i in count:
				var width := minf(w*.43,course*(1.12 if i%2 else .65))
				var portion := (i+.5)/count
				var z := lerpf(foot,head,portion)
				f.piece(block,edge-sign_*(width-.058)*.5,h*portion,z-.018,width+.06,h/count*.963,.152,Kit.MASS if count<6 else Kit.FRAME)
		"bank","cob","adobe","buttress":
			var steps := 3 if joint=="buttress" else 2
			var part := "HewnQuoin" if joint=="buttress" else "Adobe" if joint!="bank" else "Fieldstone"
			for i in steps:
				var t := (i+.5)/steps
				var reach := lerpf(.33 if joint=="buttress" else .216,.057,t)
				var width := minf(.43*w,lerpf(.39,.21,t))
				f.piece(part,edge-sign_*width*.36,t*h,lerpf(foot,head,t),width,h/steps,reach*1.6)
		"order","palace","bay","cast","frame","slab","panel","render":
			var post := "Brick" if joint=="bay" else "Iron" if joint=="cast" else "Steel" if joint=="frame" else "Whitewash" if joint=="slab" else "Pier"
			var girth := minf(.4*w,.238 if joint in ["bay","slab","order"] else .155)
			f.piece(post,edge-sign_*girth*.26,h*.5,depth,girth,h,.143)
			if joint in ["order","palace","cast"]:
				f.piece("BeamCap" if joint=="cast" else "Cornice",edge-sign_*.044,h-.147,head+.021,girth+.116,.22,.228)
				f.piece(post,edge-sign_*.037,.144,foot+.019,girth+.069,.288,.205)
		"dado":
			f.piece("CaenStone",edge-sign_*.061,h*.5,depth,.14,h,.074,Kit.FRAME)
		_:
			var post := "Heartwood"
			if joint in ["lap","reveal"]:post="Whitewash"
			if joint in ["rib","reveal"]:post="Steel"
			if joint in ["painted","frieze"]:post=section.lintel
			if joint=="bondbeam":post="HewnPost"
			var width := .17 if joint in ["stave","trestle","jetty"] else .123
			f.piece(post,edge-sign_*.019,h*.5,depth,width,h,.134)
			if joint in ["trestle","stave","batten","fins"]:
				f.piece("Knee",edge-sign_*.036,h-.187,head+.081,width*.78,.364,.266,Kit.FRAME)
			if age<2 and joint in ["lash","hurdle","canopy"]:
				for y:float in [.185,h-.15]:
					f.piece("Rope",edge-sign_*.013,y,depth,.151,.093,.168,Kit.FRAME)
