extends SceneTree
## Rented workshop with an empty purse can start work on town credit and repays it later.
const LandMarket=preload("res://scripts/land_market.gd")
func _initialize():
	var fails:=0
	var city:={"team":0,"economy":{"realms":[{"resources":{"wood":100.,"gold":500.}}]},"familyAccounts":{"7":{"gold":0.}}}
	var saw:={"type":"saw","tenure":"rented","ownerFamily":7}
	var wallet:Dictionary=city.familyAccounts["7"]
	var town:Dictionary=city.economy.realms[0].resources
	if not LandMarket.supply(city,saw,{"wood":4.},false):fails+=1;print("FAIL probe refused with empty purse")
	if not LandMarket.supply(city,saw,{"wood":4.},true):fails+=1;print("FAIL commit refused")
	if absf(float(wallet.get("debt",0))-4.)>.01 or absf(float(town.wood)-96.)>.01 or absf(float(town.gold)-500.)>.01:fails+=1;print("FAIL ledger ",wallet," ",town)
	for i in 10:LandMarket.supply(city,saw,{"wood":4.},true)
	if float(wallet.get("debt",0))>LandMarket.TENANT_CREDIT_LIMIT+.01:fails+=1;print("FAIL credit over limit ",wallet)
	if LandMarket.supply(city,saw,{"wood":4.},false) and float(wallet.debt)+4.>LandMarket.TENANT_CREDIT_LIMIT:fails+=1;print("FAIL accepted beyond limit")
	wallet.gold=50.
	var debt:=float(wallet.debt)
	LandMarket.supply(city,saw,{"wood":4.},true)
	if wallet.has("debt") or absf(float(wallet.gold)-(50.-debt-4.))>.01:fails+=1;print("FAIL repayment ",wallet)
	var town_only:={"type":"saw"}
	if not LandMarket.supply(city,town_only,{"wood":4.},false):fails+=1;print("FAIL town-owned")
	print("TENANT_CREDIT ","OK" if fails==0 else "FAIL %d" % fails)
	quit(fails)
