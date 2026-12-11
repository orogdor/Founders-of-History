extends RefCounted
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

static func stage(progress: float) -> String:
	if progress<.25:return TranslationServer.translate("Cutting panels")
	if progress<.75:return TranslationServer.translate("Joining panels")
	return TranslationServer.translate("Finishing edges")
