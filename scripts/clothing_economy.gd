extends RefCounted
const Aside=preload("res://scripts/aside.gd")
const ResearchEffects=preload("res://scripts/research_effects.gd")
## City-wide textile production. Outfits become wearable only after a staffed
## tailor pays for and completes a lot. All persistent state is plain save data.
const DATA:=preload("res://data/economy.json")
const Construction=preload("res://scripts/garment_construction.gd")
const Shifts=preload("res://scripts/resident_shifts.gd")
const BATCH:=5
const PERIOD:=45.0
const LEVELS:=["Basic","Well made","Masterwork"]
const MATERIALS:={"bast":"cloth_fiber","fur":"raw_hide","leather":"tanned_hide","linen":"cloth","wool":"wool_cloth","felt":"wool_cloth","wood":"wood","bone":"stone","amber":"stone","bronze":"bronze","iron":"iron","silver":"jewelry"}
const EARLY_COLORS:=["#a0703d","#9c4a2a","#9a3b2a","#b89a3a","#6b4a2e"]
const RARE_COLORS:=["#6b2a26","#2f4f73","#1f2f45","#5b6a3a"]
const COLOR_KEYS:=["c1","c2","t1","t2","st"]
const NATURAL:={"wool":"#cbb995","felt":"#8a7a64","linen":"#d9cdb2","bast":"#c9b59a","fur":"#7d6a52","leather":"#7a5534"}

static func quality_cap(age: int) -> int:
	return clampi(age,1,2)

static func add_cost(cost: Dictionary,key: String,amount: float) -> void:
	cost[key]=float(cost.get(key,0))+amount

static func recipe(age: int,requested: int,designs: Dictionary,count: int) -> Dictionary:
	Aside.breathe()
	var tier:=clampi(requested,0,quality_cap(age))
	var cost: Dictionary={"cloth_fiber":count*.55}
	if tier==1:cost["tanned_hide" if age==0 else "cloth"]=count*.45
	if tier==2:cost["cloth"]=count*.6;cost["wool_cloth"]=count*.4;cost["iron"]=count*.12
	var fade:=0.0
	var extra_work:=0.0
	var pieces:=0
	var local_dye:=false
	var rare_dye:=false
	for key in designs:
		if not str(key).begins_with("%d_"%age):continue
		for piece: Dictionary in designs[key].get("pieces",{}).values():
			if str(piece.get("id","")).is_empty():continue
			var f: Dictionary=piece.get("f",{})
			extra_work+=Construction.stock_needs(f,age,count,cost)
			var mat:=str(f.get("mat","bast"))
			var stock_key:=str(preload("res://data/wardrobe_patterns.json").data.finishes.get(mat,{}).get("stock",MATERIALS.get(mat,"cloth_fiber")))
			if (age==0 and stock_key in ["cloth","wool_cloth","bronze","iron","jewelry"]) or (age==1 and stock_key in ["iron","jewelry"]):stock_key="cloth_fiber"
			var cut:=str(f.get("cut",""))
			var allowance:=1.22 if cut=="full" else .86 if cut=="short" else 1.
			add_cost(cost,stock_key,count*.055*allowance)
			if cut=="full":extra_work+=.09
			var metal:=str(f.get("metal",""))
			if (metal=="bronze" and age>=1) or (metal=="iron" and age>=2):add_cost(cost,metal,count*.045)
			if metal=="silver" and age>=2:add_cost(cost,"jewelry",count*.045)
			for color_key in COLOR_KEYS:
				if color_key=="c2" and str(f.get("pat","plain"))=="plain":continue
				if color_key in ["t1","t2"] and str(f.get("trim","none"))=="none" and not f.has("embroidery") and not f.has("panel"):continue
				if color_key=="st" and str(f.get("stitch","none"))=="none":continue
				var color:=str(f.get(color_key,"")).to_lower()
				local_dye=local_dye or color in EARLY_COLORS
				rare_dye=rare_dye or (age>=2 and color in RARE_COLORS)
			pieces+=1
			fade+=clampf(float(f.get("wear",0)),0,1)
	if local_dye:cost["cloth_pigment"]=count*.18
	if rare_dye:cost["dyes"]=count*.24
	return {"cost":cost,"work":PERIOD*(1.+extra_work/maxi(1,pieces)),"quality":clampf(52.+tier*(16. if age==0 else 21.)-(fade/maxi(1,pieces))*16.,25.,94.),"tier":tier}

static func can_pay(stock: Dictionary,cost: Dictionary) -> bool:
	for key in cost:
		if float(stock.get(key,0))+0.00001<float(cost[key]):return false
	return true

static func spend(stock: Dictionary,cost: Dictionary) -> void:
	for key in cost:stock[key]=maxf(0,float(stock.get(key,0))-float(cost[key]))

static func missing_text(stock: Dictionary,cost: Dictionary) -> String:
	var names:=PackedStringArray()
	for key in cost:
		if float(stock.get(key,0))+0.00001<float(cost[key]):
			names.append("%s %.1f"%[preload("res://scripts/wardrobe_text.gd").label(DATA.data.resource_names.get(key,key)),float(cost[key])-float(stock.get(key,0))])
	return ", ".join(names)

static func cost_text(cost: Dictionary) -> String:
	var parts:=PackedStringArray()
	for key in cost:parts.append("%s %.1f"%[preload("res://scripts/wardrobe_text.gd").label(DATA.data.resource_names.get(key,key)),float(cost[key])])
	return " · ".join(parts)

static func add_stock(stock: Dictionary,key: String,amount: float,cap: float) -> void:
	stock[key]=float(stock.get(key,0))+minf(maxf(0,cap-float(stock.get(key,0))),maxf(0,amount))

static func collected(stock: Dictionary,source: String,amount: float,pop: float) -> void:
	var cap:=maxf(30,pop*.8)
	match source:
		"lumber","berries":
			add_stock(stock,"cloth_fiber",amount*(.22 if source=="lumber" else .45),cap)
			add_stock(stock,"cloth_pigment",amount*.07,cap)
		"hunter":
			add_stock(stock,"raw_hide",amount*.45,cap)

static func productive(b: Dictionary) -> bool:
	return b.get("ready",false) and not b.get("virtual",false) and not b.get("disabled",false) and float(b.get("hp",0))>0 and float(b.get("assigned",0))>0

static func standard_colors(designs: Dictionary,keys: Array) -> Dictionary:
	var out:=designs.duplicate(true)
	for design: Dictionary in out.values():
		for piece: Dictionary in design.get("pieces",{}).values():
			var f: Dictionary=piece.get("f",{})
			for color_key in COLOR_KEYS:
				if str(f.get(color_key,"")).to_lower() in keys:f[color_key]=NATURAL.get(str(f.get("mat","bast")),"#c9b59a")
	return out

static func summary(city: Dictionary,pop: float) -> Dictionary:
	Aside.breathe()
	var info: Dictionary=city.get("clothingV1",{})
	var count:=0
	var total:=0.0
	for lot: Dictionary in info.get("lots",[]):
		var n:=int(lot.get("count",0))
		count+=n;total+=n*float(lot.get("quality",50))
	var coverage:=clampf(float(count)/maxf(1,pop),0,1)
	var average:=total/maxi(1,count) if count>0 else 0.
	# Treat ordinary, untracked garments in old and new settlements as neutral.
	# Only what residents have actually received changes their well-being.
	return {"count":count,"coverage":coverage,"quality":average,"happiness":clampf((average-50.)*.18,-4.,8.)*coverage}

static func trim_lots(lots: Array,cap: int) -> void:
	var total:=0
	for lot: Dictionary in lots:total+=int(lot.count)
	var extra:=maxi(0,total-cap)
	while extra>0 and not lots.is_empty():
		var n:=int(lots[0].count)
		if n<=extra:lots.pop_front();extra-=n
		else:lots[0].count=n-extra;extra=0

static func legacy_population(city: Dictionary,buildings: Array) -> Dictionary:
	Aside.breathe()
	if city.has("clothingV1"):return city.clothingV1
	var economy: Dictionary=city.get("economy",{})
	var realms: Array=economy.get("realms",[])
	var team:=int(city.get("team",-1))
	if team<0 or team>=realms.size():return {}
	var pop:=maxi(0,roundi(float(realms[team].get("pop",0))))
	if pop==0:return {}
	var legacy: Dictionary={}
	for b: Dictionary in buildings:
		if b.get("type","")=="tailor" and b.get("ready",false) and not b.has("tailorOrderV1"):
			legacy.merge(b.get("tailorOutfits",{}),true)
	if legacy.is_empty():return {}
	return {"pop":pop,"lots":[{"count":pop,"quality":50.,"designs":legacy.duplicate(true),"target":"legacy","finish":""}]}

static func tick(city: Dictionary,age: int,dt: float,buildings: Array,resident_orders:=true,on_sewing:=Callable(),workpiece: Dictionary={},now: float=-1.,known:Array=[]) -> bool:
	Aside.breathe()
	if dt<=0:return false
	var realm: Dictionary=city.economy.realms[city.team]
	var stock: Dictionary=realm.resources
	var pop:=maxi(0,roundi(float(realm.get("pop",0))))
	var initial:=legacy_population(city,buildings)
	var lots: Array=initial.get("lots",[])
	var old_count:=int(summary({"clothingV1":initial},pop).count)
	trim_lots(lots,pop)
	var changed:=old_count>pop
	# Cap dedicated byproducts independently of the food and building-material stock.
	var cap:=maxf(30,pop*.8)
	for b: Dictionary in buildings:
		if not productive(b):continue
		var amount:=dt*clampf(float(b.get("efficiency",b.assigned)),0,1)/60.
		amount*=ResearchEffects.textile_rate(known,b.type)
		match str(b.type):
			"pasture":
				var herd:=clampi(int(b.get("mythicHerd",6)),0,6)
				if herd>0:
					add_stock(stock,"raw_hide",amount*.8*herd/6.,cap)
					if age>=1:
						var sheep:=1+int(herd>=4)+int(herd>=6)
						add_stock(stock,"raw_wool",amount*sheep,cap)
			"weaver":
				if age>=1:process_stock(stock,"raw_wool","wool_cloth",amount*2.5,cap)
			"tannery":
				if age>=1:process_stock(stock,"raw_hide","tanned_hide",amount*4.5,cap,1.15,.45)
			"tailor":
				# The small workshop can tan its own leather. It need not wait for
				# another building before making early belts and shoes.
				process_stock(stock,"raw_hide","tanned_hide",amount*1.6,cap,1.3,1.)
	if pop>0 and resident_orders:
		var town_order: Dictionary={}
		var labor:=0.
		for candidate: Dictionary in buildings:
			if str(candidate.get("type",""))!="tailor" or not productive(candidate):continue
			labor+=clampf(float(candidate.get("efficiency",candidate.assigned)),0,1)
			if town_order.is_empty() or int(candidate.get("tailorOrderV1",0))>int(town_order.get("tailorOrderV1",0)):
				town_order=candidate
		for b: Dictionary in ([town_order] if not town_order.is_empty() else []):
			var era:=clampi(age,0,6)
			var saved: Dictionary=b.get("tailorOutfits",{})
			var designs: Dictionary={}
			for key in saved:
				if str(key).begins_with("%d_"%era):designs[key]=saved[key]
			var tier:=clampi(int(b.get("tailorQualityV1",0)),0,quality_cap(age))
			# Staffed workshops share the newest active town order and accelerate
			# the same queue, rather than overwriting different sets every tick.
			var r:=recipe(era,tier,designs,mini(BATCH,pop))
			var dyes_removed: Array=[]
			if float(stock.get("cloth_pigment",0))<float(r.cost.get("cloth_pigment",0)):
				dyes_removed.append_array(EARLY_COLORS)
			if float(stock.get("dyes",0))<float(r.cost.get("dyes",0)):
				dyes_removed.append_array(RARE_COLORS)
			var issued:=standard_colors(designs,dyes_removed) if not dyes_removed.is_empty() else designs
			var target_id:=JSON.stringify(JSON.parse_string(JSON.stringify({"era":era,"designs":designs,"tier":tier}))).sha256_text()
			var finish_id:=(",".join(PackedStringArray(dyes_removed))).sha256_text() if not dyes_removed.is_empty() else ""
			var already:=0
			for lot: Dictionary in lots:
				if str(lot.get("target",""))==target_id and (not dyes_removed.is_empty() or str(lot.get("finish","")).is_empty()):
					already+=int(lot.count)
			var n:=mini(BATCH,pop-already)
			if n<=0:
				b.tailorStatusV1="The town is supplied%s"%(" · natural tone" if not dyes_removed.is_empty() else "")
				break
			r=recipe(era,tier,issued,n)
			var cost: Dictionary=r.cost
			var produced_quality:=float(r.quality)-(2. if not dyes_removed.is_empty() else 0.)
			# A town supplied by hunters can make basic garments even without
			# gathered tree fibre. Fancy cloth still needs its proper inputs.
			if tier==0 and float(stock.get("cloth_fiber",0))<float(cost.get("cloth_fiber",0)) and float(cost.get("cloth_fiber",0))>0:
				add_cost(cost,"raw_hide",float(cost.get("cloth_fiber",0))*1.2)
				cost.erase("cloth_fiber")
			if not can_pay(stock,cost):
				b.tailorStatusV1="Missing: "+missing_text(stock,cost)
				break
			var sewing_time:=dt
			var roster: Dictionary=city.get("residentLife",{})
			if roster.has("workPhases"):
				var clock:=now if now>=0. else float(city.economy.get("time",0.))
				sewing_time=Shifts.available(roster,"tailor",clock,dt)*Shifts.RECIPE_RATE
			if sewing_time<=0. or labor<=0.:
				b.tailorStatusV1=TranslationServer.translate("Waiting for the tailor's shift")
				break
			var previous:=float(b.get("tailorProgressV1",0))
			var work:=float(r.work)
			var progress:=minf(work,previous+sewing_time*labor)
			b.tailorProgressV1=progress
			b.tailorStatusV1=TranslationServer.translate("%s · %d outfits · %d%%")%[Construction.stage(progress/work),n,roundi(progress/work*100.)]
			# Presentation observes real, supplied ongoing work. No new save field.
			if on_sewing.is_valid() and progress>previous and progress<work and float(b.get("efficiency",b.assigned))>0.:
				workpiece.merge(Construction.workpiece(issued,era,progress/work),true)
				on_sewing.call(b)
			if progress>=work:
				spend(stock,cost)
				if not lots.is_empty() and str(lots.back().get("target",""))==target_id and str(lots.back().get("finish",""))==finish_id:
					lots.back().count=int(lots.back().count)+n
				else:lots.append({"count":n,"quality":produced_quality,"designs":issued.duplicate(true),"target":target_id,"finish":finish_id})
				trim_lots(lots,pop)
				b.tailorProgressV1=0.
				b.tailorStatusV1="%d sets finished%s"%[n," · natural tone" if not dyes_removed.is_empty() else ""]
				changed=true
			break
	if not lots.is_empty() or initial.has("lots"):city.clothingV1={"lots":lots,"pop":pop}
	return changed

static func process_stock(stock: Dictionary,ingredient: String,output: String,amount: float,cap: float,ratio:=1.,wood:=0.) -> void:
	var n:=minf(amount,minf(float(stock.get(ingredient,0))/ratio,maxf(0,cap-float(stock.get(output,0)))))
	# Do not steal the last building timber from a new settlement.
	if wood>0:n=minf(n,maxf(0,float(stock.get("wood",0))-12.)/wood)
	if n<=0:return
	stock[ingredient]=maxf(0,float(stock.get(ingredient,0))-n*ratio)
	if wood>0:stock.wood=maxf(0,float(stock.get("wood",0))-n*wood)
	add_stock(stock,output,n,cap)
