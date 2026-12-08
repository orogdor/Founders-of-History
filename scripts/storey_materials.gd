extends RefCounted
## An upper storey may not be heavier than the walls that carry it.
##
## A timber or wattle ground floor cannot carry stone, brick or rendered
## masonry above it, and a mud-brick ground floor cannot carry stone. The
## heavier walls belong below: Pompeian upper rooms (pergulae) were light
## timber-framed rooms over masonry shops (Mau, Pompeii). When a household wants
## a masonry upper floor on a lighter ground floor, the ground floor is
## rebuilt in masonry first. If that is not affordable, the upper floor is
## built in the ground floor's own material instead.

const LIGHT:=["wood","plank","stave","bamboo","weave","hide","norseTimber","norsePaint","lappedPine","navalPlank","maritimePaint","modernCedar","darkCladding","corrugation","khakiCanvas","shippingBoard","cedarTrim"]
const EARTHEN:=["clay","mudbrick","earth","turf","halftimber","aegeanPlaster"]
const REBUILD_SHARE:=.6

## 0 timber or wattle, 1 earthen, 2 masonry.
static func weight(style:String)->int:
	if style in LIGHT:return 0
	if style in EARTHEN:return 1
	return 2

static func allowed(ground:String,upper:String)->bool:
	return weight(upper)<=weight(ground)

static func upper_style(plan:Dictionary)->String:
	var upper:Variant=plan.get("upper")
	if not upper is Dictionary:return ""
	var style:=str(upper.get("wallStyle",""))
	return style if not style.is_empty() else str(plan.get("wallStyle",""))

static func valid(plan:Dictionary)->bool:
	return not plan.get("upper") is Dictionary or allowed(str(plan.get("wallStyle","")),upper_style(plan))

## Extra materials for rebuilding the ground floor in masonry.
static func rebuild_cost(quote_cost:Dictionary)->Dictionary:
	var timber:=float(quote_cost.get("wood",0))+float(quote_cost.get("plank",0))+float(quote_cost.get("clay",0))
	return {"stone":maxf(6.,ceilf(timber*REBUILD_SHARE))}

## Settle a new house design. Returns "rebuilt", "matched" or "".
static func settle(plan:Dictionary,quote_data:Dictionary,stock:Dictionary,savings:float,price:Callable,can_afford:Callable)->String:
	if valid(plan):return ""
	var upper:Dictionary=plan.upper
	var combined:Dictionary=quote_data.cost.duplicate()
	for good:String in rebuild_cost(quote_data.cost):
		combined[good]=float(combined.get(good,0.))+float(rebuild_cost(quote_data.cost)[good])
	var fee:float=price.call(combined)
	if savings>=fee and can_afford.call(stock,combined):
		plan.wallStyle=upper_style(plan)
		plan.masonryGroundFloorV1=true
		quote_data.cost=combined
		quote_data.fee=fee
		quote_data.label=str(quote_data.get("label",""))+" · "+TranslationServer.translate("masonry ground floor")
		return "rebuilt"
	upper.wallStyle=str(plan.get("wallStyle",""))
	return "matched"

## An existing automatic house built before this rule: show the masonry
## ground floor the upper storey requires. Player designs are not changed.
static func repair_existing(building:Dictionary)->bool:
	var plan:Dictionary=building.get("houseDesignV354",{})
	if plan.is_empty() or valid(plan):return false
	if not building.get("ownerAuto",true) and not building.get("aiAutoHouse",false):return false
	plan.wallStyle=upper_style(plan)
	plan.masonryGroundFloorV1=true
	return true

static func editor_error(plan:Dictionary)->String:
	if valid(plan):return ""
	return TranslationServer.translate("A lighter ground floor cannot carry this upper floor. Rebuild the ground floor in masonry first.")
