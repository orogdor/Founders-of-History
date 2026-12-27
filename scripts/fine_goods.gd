extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Fine goods: master-made pieces that cost more than everyday goods.
## Workshops a town already has turn ordinary stock into them once a minute,
## always leaving a reserve of the ordinary good for everyday use. Heroes buy
## the gear with their own earnings; households use the luxuries at market.
## Recipes change with the era: a Bronze Age town makes a master weapon from
## bronze at its foundry, an Iron Age town from finished weapons at the smithy.

## product -> list of {age, works, inputs}; the latest variant the era allows is used.
const RECIPES:={
	"fine_weapon":[
		{"age":1,"works":["bronze_foundry","smith"],"inputs":{"bronze":3.0}},
		{"age":2,"works":["smith","armor_workshop"],"inputs":{"weapons":2.0}},
	],
	"fine_armour":[
		{"age":1,"works":["tannery","bronze_foundry"],"inputs":{"tanned_hide":3.0,"bronze":1.0}},
		{"age":2,"works":["armor_workshop","smith"],"inputs":{"iron":3.0,"tanned_hide":1.0}},
	],
	"travel_cloak":[{"age":1,"works":["tailor"],"inputs":{"wool_cloth":2.0}}],
	"painted_pottery":[{"age":1,"works":["pottery_kiln"],"inputs":{"pottery":2.0}}],
	"fine_garments":[
		{"age":1,"works":["tailor"],"inputs":{"cloth":2.0}},
		{"age":2,"works":["tailor","weaver"],"inputs":{"cloth":1.0,"wool_cloth":1.0}},
	],
	"spiced_wine":[
		# Cloves are traded in the Middle Ages. The mixed spice crop
		# and its dedicated garden only arrive in the Renaissance.
		{"age":3,"works":["inn","taberna"],"inputs":{"wine":2.0,"cloves":1.0}},
		{"age":4,"works":["inn","taberna"],"inputs":{"wine":2.0,"spices":1.0}},
	],
}
## Hero gear is made to order in small numbers; luxuries in market lots.
const CAP:={"fine_weapon":3.0,"fine_armour":3.0,"travel_cloak":3.0,"painted_pottery":12.0,"fine_garments":12.0,"spiced_wine":12.0}
## Units of each ordinary input a town always keeps for everyday work.
const RESERVE:=4.0
## Gold a hero pays for a cloak. Master weapons and armour are priced by the
## tier they raise a hero to (see hero_arms.gd).
const HERO_PRICE:={"travel_cloak":8}
const HERO_GEAR:=["fine_weapon","fine_armour","travel_cloak"]
const NAMES:={"fine_weapon":"Masterwork weapon","fine_armour":"Masterwork armour","travel_cloak":"Fine travelling cloak","painted_pottery":"Painted pottery","fine_garments":"Embroidered garments","spiced_wine":"Spiced wine"}
const LUXURIES:=["painted_pottery","fine_garments","spiced_wine"]

static func recipe(product: String,age: int) -> Dictionary:
	var chosen: Dictionary={}
	for variant: Dictionary in RECIPES.get(product,[]):
		if int(variant.age)<=age:chosen=variant
	return chosen

## Runs once per simulation minute from the market production step.
## `shops` counts open workplaces by building type.
static func produce(city: Dictionary,age: int,cycles: int,shops: Dictionary,stock: Dictionary) -> void:
	Aside.breathe()
	if cycles<=0:return
	var products: Array=RECIPES.keys()
	products.sort()
	for product: String in products:
		if city.get("pausedLines",{}).get(product,false):continue
		var variant:=recipe(product,age)
		if variant.is_empty():continue
		var workplaces:=0
		for site: String in variant.works:workplaces+=int(shops.get(site,0))
		if workplaces==0:continue
		var count:=minf(float(CAP[product])-float(stock.get(product,0.0)),float(cycles*workplaces))
		for good: String in variant.inputs:
			count=minf(count,floorf((float(stock.get(good,0.0))-RESERVE)/float(variant.inputs[good])))
		if count<1.0:continue
		for good: String in variant.inputs:stock[good]=float(stock[good])-count*float(variant.inputs[good])
		stock[product]=float(stock.get(product,0.0))+count

## A short English description of the recipe for panels.
static func describe(product: String,age: int) -> String:
	var variant:=recipe(product,age)
	if variant.is_empty():return ""
	var parts: PackedStringArray=[]
	for good: String in variant.inputs:parts.append("%d %s" % [int(variant.inputs[good]),good])
	return " + ".join(parts)
