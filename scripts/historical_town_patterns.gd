extends RefCounted
const Aside=preload("res://scripts/aside.gd")

# Profiles translate relationships from historical maps into the smaller
# campaign tile. These distances are game metres, not measured street widths.
const HILL := {"row":28.,"alley":53.,"square":Vector2(12.,9.),"gateSetback":19.}
const ROMAN := {"row":25.,"alley":43.,"square":Vector2(16.,11.),"gateSetback":21.}
const MEDIEVAL := {"row":23.,"alley":36.,"square":Vector2(13.,10.),"gateSetback":18.}
const EARLY_MODERN := {"row":28.,"alley":48.,"square":Vector2(18.,12.),"gateSetback":25.}
const INDUSTRIAL := {"row":30.,"alley":48.,"square":Vector2(17.,12.),"gateSetback":24.}

static func profile(age:int)->Dictionary:
	match age:
		2:return ROMAN
		3:return MEDIEVAL
		4:return EARLY_MODERN
		5,6:return INDUSTRIAL
	return HILL

# Scriptorivm's Pompeii outlines give a typical domestic depth substantially
# greater than the frontage. These are compressed game lots, with the largest
# depth reserved for occasional long plots, not a row of identical rectangles.
static func frontage_depth(age:int,identity:Array)->float:
	if age<2:return [8.9,10.3,11.3][posmod(hash(identity),3)]
	return [8.9,9.7,10.3,10.3,11.3,12.8][posmod(hash(identity),6)]

# Street frontages of unequal width. Gournia's town houses were small and
# packed side by side, Pompeian shops measure about 5.8 m across their
# outline while houses are much wider (Scriptorivm Pompeii outlines, shop
# median 5.8 x 9.4 m, house median 14.7 x 29.5 m). The game keeps narrow
# shop-house plots, ordinary family plots and an occasional wide plot.
# Widths are compressed game metres and the Stone Age keeps one size.
const BRONZE_WIDTHS:=[6.6,7.6,8.8,9.8,10.9,12.6]
const IRON_WIDTHS:=[6.2,7.2,8.4,9.6,10.9,12.8]
const WIDE_LOT:=16.5

static func frontage_width(age:int,identity:Array,standard:float)->float:
	if age<1:return standard
	if posmod(hash(identity+["large"]),7)==0:return WIDE_LOT
	var widths:Array=BRONZE_WIDTHS if age==1 else IRON_WIDTHS
	return float(widths[posmod(hash(identity+["width"]),widths.size())])

# Inside a town wall, land was scarce. Gournia's houses filled small
# blocks between narrow lanes, and Pompeian insulae were built up to the
# street with little open ground behind the houses (Baikie pp. 129-132;
# Mau, Pompeii; Haverfield, Ancient Town-Planning on Timgad and Priene).
# Walled plots of towns founded with this survey are shallower and their
# streets closer together. Older towns keep their founding street network.
const WALLED_DEPTHS:=[7.6,8.2,8.9,9.6,10.3]
const WALLED_ROW_SHRINK:=3.
const WALLED_BRANCH_GAP:=23.

static func walled_depth(age:int,identity:Array)->float:
	return float(WALLED_DEPTHS[posmod(hash(identity+["walled"]),WALLED_DEPTHS.size())]) if age>=1 else frontage_depth(age,identity)

# A market is part of the street network. Leave an approach and a place
# where people can turn or gather, rather than filling it with private lots.
static func market_buffer(layout:Dictionary,existing_reserve:Variant)->Rect2:
	if int(layout.age)<1:return Rect2()
	var center:Variant=layout.get("market")
	if center==null and existing_reserve is Dictionary:center=Vector2(existing_reserve.x,existing_reserve.z)
	if not center is Vector2:return Rect2()
	var half:Vector2=profile(int(layout.age)).square
	return Rect2(center-half,half*2.)

static func near_trade_score(layout:Dictionary,kind:String,at:Vector2)->float:
	Aside.breathe()
	var age:=int(layout.age)
	if age==0:return 0.
	# Cart-facing trade needs space beside a gate approach. Retail still
	# belongs at the square. A planned gate's public corridor is separately
	# protected by the layout validator, so this is a preference, not access.
	if kind in ["trade_yard","road_depot","trading_post"]:
		var best:=INF
		for gate:Dictionary in layout.get("gates",[]):
			var entry:=Vector2(gate.x,gate.z)
			var inward:=entry.direction_to(layout.center)
			if inward.length_squared()<.5:continue
			var delta:=at-entry
			var side:=absf(delta.cross(inward))
			best=minf(best,absf(delta.dot(inward)-25.)*.34+absf(side-11.)*.30)
		if is_finite(best):return best
	if layout.get("market")==null:return 0.
	var market:Vector2=layout.market
	var distance:=at.distance_to(market)
	if kind in ["trading_post","taberna","merchant_house","inn","warehouse","guildhall"]:
		return absf(distance-(22. if age<=3 else 28.))*.28
	if kind in ["coal","smelter","pottery_kiln","tannery","bronze_foundry","refinery"]:
		return maxf(0.,35.-distance)*.45
	return 0.

# Keep the street edge fixed. A back garden consumes spare land beyond
# the town, while early homes share short lanes close to the hall.
static func garden_depth(age:int,identity:Array,walled:bool,outlying:bool,compact:=true)->float:
	Aside.breathe()
	var roll:=posmod(hash(identity+["garden"]),5)
	if walled and age>0:
		# Older, individually surveyed plots have deeper rear courts than
		# attached rows, but never consume a village garden's allowance.
		if not compact:return minf(11.6,frontage_depth(age,identity))
		return walled_depth(age,identity)
	if outlying:return [12.8,14.4,15.2,16.3,18.1][roll]
	if age==0:return [7.6,8.2,8.5,8.9,9.2][roll]
	return minf(frontage_depth(age,identity),[8.3,8.9,9.4,9.8,10.3][roll])
