extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Sewing specifications are save data on the individual piece. All quantities
## are abstract city stocks per wearer, shared by quotes and finished orders.
const FASTENINGS:={
	"none":{"name":"Pullover / open front","first":0,"code":0},
	"tie":{"name":"Cord ties","first":0,"code":1,"stock":"cloth_fiber","amount":.050,"work":.12},
	"toggle":{"name":"Wooden toggles","first":0,"code":2,"stock":"wood","amount":.070,"work":.14},
	"pin":{"name":"Metal brooch","first":1,"code":3,"stock":"bronze","amount":.060,"work":.16},
	"buttons":{"name":"Buttoned front","first":3,"code":4,"stock":"wood","amount":.055,"work":.20},
	"zip":{"name":"Zip front","first":5,"code":5,"stock":"steel","amount":.055,"work":.17},
}
const LININGS:={
	"none":{"name":"Unlined","first":0,"code":0},
	"fur":{"name":"Fur facing","first":0,"code":1,"stock":"raw_hide","amount":.13,"work":.22},
	"linen":{"name":"Linen lining","first":1,"code":2,"stock":"cloth","amount":.14,"work":.18},
	"wool":{"name":"Wool lining","first":1,"code":3,"stock":"wool_cloth","amount":.16,"work":.22},
	"silk":{"name":"Silk lining","first":3,"code":4,"stock":"silkcloth","amount":.13,"work":.24},
	"quilt":{"name":"Quilted lining","first":2,"code":5,"stock":"wool_cloth","amount":.22,"work":.32},
}
const OPTIONS:={"closure":FASTENINGS,"lining":LININGS}

static func choice(field: String,key: String,age: int) -> Dictionary:
	var choices: Dictionary=OPTIONS[field]
	var spec: Dictionary=choices.get(key,choices.none)
	return spec if int(spec.first)<=age else choices.none

static func choices(field: String,age: int) -> Array:
	var result: Array=[]
	for key: String in OPTIONS[field]:
		var spec: Dictionary=OPTIONS[field][key]
		if int(spec.first)<=age:result.append([key,TranslationServer.translate(spec.name)])
	return result

static func stock_needs(fabric: Dictionary,age: int,count: int,cost: Dictionary) -> float:
	var work:=0.
	for key: String in OPTIONS:
		var spec:=choice(key,str(fabric.get(key,"none")),age)
		if spec.has("stock"):
			cost[spec.stock]=float(cost.get(spec.stock,0.))+count*float(spec.amount)
			work+=float(spec.work)
	return work

const STAGES:=["Cutting panels","Joining panels","Finishing edges"]

static func stage_index(progress: float) -> int:
	if progress<.25:return 0
	if progress<.75:return 1
	return 2

static func stage(progress: float) -> String:
	return TranslationServer.translate(STAGES[stage_index(progress)])

## Select the body panel being made, including the actual dye the town
## can supply. The observer receives a reference to the immutable order.
static func workpiece(issued: Dictionary,age: int,progress: float) -> Dictionary:
	Aside.breathe()
	for design: Dictionary in issued.values():
		var pieces: Dictionary=design.get("pieces",{})
		for slot: String in ["kuub","ule","seelik","alus","puksid"]:
			var piece: Dictionary=pieces.get(slot,{})
			if not str(piece.get("id","")).is_empty() and not piece.get("f",{}).is_empty():
				return {"fabric":piece.f,"stage":stage_index(progress)}
	var material: String=["fur","linen","wool","wool","linen","twill","cotton"][clampi(age,0,6)]
	var colour: String=["#956a46","#bda989","#657787","#80654f","#718366","#536075","#8d8471"][clampi(age,0,6)]
	return {"fabric":{"mat":material,"c1":colour},"stage":stage_index(progress)}
