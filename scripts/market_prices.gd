extends RefCounted
const UNIT_VALUE:={"grapes":1.1,"wine":3.5,"mead":3.,"pepper":4.,"ginger":3.5,"cloves":4.,"cinnamon":4.,"olive_oil":2.5,"cotton_cloth":2.5,"sugar":2.5,"tea":3.,"cacao_drink":4.,"plank":1.5,"flour":1.25,"bread":1.5,"pottery":2.,"cutstone":2.,"cloth":2.,"cheese":2.,"raw_hide":1.5,"tanned_hide":2.,"wool_cloth":2.5,"copper":2.,"tin":2.,"iron":2.5,"bronze":3.,"steel":3.,"weapons":4.,"carts":4.,"spices":3.,"silk":3.,"silkcloth":4.,"gems":5.,"jewelry":6.,"perfume":5.,"machines":5.,"vehicles":8.,"electronics":6.,"fine_weapon":12.,"fine_armour":16.,"travel_cloak":6.,"painted_pottery":5.,"fine_garments":6.,"spiced_wine":9.}

static func quote(key:String,held:float,target:float)->float:
	var fullness:=held/maxf(4.,target)
	return snappedf(float(UNIT_VALUE.get(key,1.))*clampf(1.6-.58*fullness,.55,1.6),.01)
