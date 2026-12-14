extends SceneTree

const Merchants=preload("res://scripts/world_merchants.gd")
const Policy=preload("res://scripts/trade_policy.gd")
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const Resolution=preload("res://scripts/battle_resolution.gd")
const Raids=preload("res://scripts/world_raids.gd")
var failures:=0
var checks:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func _initialize()->void:
	var economy:=Merchants.Economy.initial_state(4,"inland",2)
	var town:={"team":0,"id":1,"name":"Market","c":3,"r":3,"economy":economy}
	var realm:Dictionary=economy.realms[0]
	realm.pop=8.
	realm.resources={"stone":100.,"wood":100.,"bread":100.,"gold":100.,"plank":48.}
	var state:={"time":420.,"ages":[1,1],"cities":[town],"research":[{"ageWait":{"id":"iron"}}]}
	check(Merchants.demand(state,town).plank==48.,"Protect stocks without creating player orders")
	state.research[0].ageWait=null
	check(Merchants.demand(state,town).plank<48.,"Release stocks after the era payment")
	var recovery=preload("res://scripts/army_recovery.gd")
	var unit:={"team":0,"kind":Merchants.Economy.DATA.data.troops.keys()[0],"armyId":1,"hp":10.,"maxHp":100.}
	state.units=[unit]
	state.armies=[{"team":0,"id":1,"c":3,"r":3}]
	recovery.tick(state,100.)
	check(is_equal_approx(realm.resources.bread,99.5),"Ordinary recovery consumes half a ration per 12 HP")
	economy.buildings.append({"type":"infirmary","ready":true,"assigned":1.,"hp":100.})
	recovery.tick_infirmaries(state,48.)
	check(is_equal_approx(realm.resources.bread,99.),"Infirmary recovery also consumes half a ration")
	state.units=[]
	state.armies=[]
	var buyer:={"id":2}
	Policy.sale(state,11,town,buyer,"stone",12.,1.5,"public","family",2.)
	check(town.tradeTotals.public.sales==18. and buyer.tradeTotals.family.purchases==18.,"Keep private and public accounts separate")
	check(town.tradeTotals.public.freightIn==2. and buyer.tradeTotals.family.freightOut==2.,"Freight is separate from goods")
	for i in 70:Policy.sale(state,i+12,town,buyer,"stone",1.,1.)
	check(town.tradeLedger.size()==64 and town.tradeTotals.public.sales==88.,"Bounded history preserves totals")
	var village:={"kind":"village","c":3,"r":4,"id":"v"}
	while Raids.Discoveries.village_type(village)!="traders":village.id+="v"
	state.landmarks=[village]
	state.explored=[{"3:4":true}]
	var deal:=Raids.Discoveries.trade_with_village(state,village.id,"buy_wood")
	check(deal.has("ok") and town.tradeTotals.public.purchases==12. and town.tradeLedger[0].from==Merchants.Exchange.village_id(village),"Direct village purchases identify the actual partner")
	Policy.sale(state,-1,town,town,"wood",2.,2.,"public","merchant")
	check(town.tradeLedger[1].amount==20 and town.tradeTotals.merchant.purchases==4.,"Local sale books two accounts and one row")
	var camp:={"kind":"village","c":4,"r":3,"id":"x","raidClockV276":420.}
	while Raids.Discoveries.village_type(camp)!="raiders":camp.id+="x"
	state.landmarks=[camp]
	Raids.tick(state,1.,false)
	check(state.raidsV276.size()==1 and state.raidsV276[0].eta>=90,"Advance warning before a raid")
	state.time+=state.raidsV276[0].eta
	Raids.tick(state,1.,false)
	check(realm.pop==8. and realm.resources.stone==85.,"Small towns keep their residents and lose at most fifteen percent")
	camp.raidClockV276=420.
	state.time+=899.
	Raids.tick(state,899.,false)
	check(state.raidsV276.is_empty(),"No repeat raid while recovering")
	state.time+=1.
	Raids.tick(state,1.,false)
	check(state.raidsV276.size()==1,"Protection expires")
	Diplomacy.set_relation(state,0,1,"war")
	Diplomacy.set_relation(state,0,1,"war")
	var battle:={"cell":{"c":3,"r":4},"squads":[{"source":1,"team":0,"x":0.,"z":0.},{"source":2,"team":1,"x":1.,"z":1.}],
		"winnerTeam":0,"result":"victory","casualties":{"1":3}}
	Resolution.remember(state,battle)
	Resolution.remember(state,battle)
	Diplomacy.set_relation(state,1,0,"neutral")
	var history:Array=JSON.parse_string(JSON.stringify(state.conflictHistory))
	check(history.size()==3 and history[0].kind=="peace" and history[2].kind=="war","War and peace recorded once")
	check(history[1].losses["1"]==3 and history[1].winner==0 and history[1].r==4 and history[1].units.size()==2,"Battle survives save round trip")
	print("ERA_TRADE_CONFLICTS ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
