extends RefCounted

# Consumption only. Recipes, recruitment and era payments have their own costs.
const SCALE := .5
const PER_RESIDENT_MINUTE := .6 * SCALE
const PER_RECOVERY := 1. * SCALE # per 12 restored health

const Aside=preload("res://scripts/aside.gd")
const Fittings=preload("res://scripts/property_fittings.gd")

# Consumption, resident homes and shoppers all use the same occupancy order.
# Temporary camp residents also eat; exceeding housing never creates free food.
static func household_occupancy(buildings:Array,pop:float)->Array:
	Aside.breathe()
	var hall:Dictionary={};var houses:=[]
	for b:Dictionary in buildings:
		if b.get("virtual",false) or not b.get("ready",false) or float(b.get("hp",0))<=0:continue
		if b.type=="hall" and hall.is_empty():hall=b
		elif b.type=="house":houses.append(b)
	var result:=[];var left:=maxf(0,pop);var initial:=minf(left,4.)
	if initial>0:result.append({"building":hall,"occupants":initial,"kind":"hall"});left-=initial
	# Reserve the first household at each working village before filling
	# spare beds in the core. Keep a single occupancy record per building.
	var groups:={}
	for b:Dictionary in houses:
		if b.has("hamletKey") and not groups.has(b.hamletKey):groups[b.hamletKey]=b
	var booked:={}
	if not groups.is_empty():
		for b:Dictionary in groups.values():
			if left<2.:break
			var beds:=minf(2.,Fittings.house_capacity(b))
			if beds<=0.:continue
			booked[b.hamletKey]={"building":b,"occupants":beds,"kind":"house"}
			result.append(booked[b.hamletKey])
			left-=beds
	for b:Dictionary in houses:
		if left<=0:break
		var booking:Dictionary=booked.get(b.get("hamletKey",""),{})
		if not booking.is_empty() and is_same(booking.building,b):
			var extra:=minf(left,Fittings.house_capacity(b)-float(booking.occupants))
			booking.occupants+=extra
			left-=extra
			continue
		var count:=minf(left,Fittings.house_capacity(b))
		if count<=0:continue
		result.append({"building":b,"occupants":count,"kind":"house"});left-=count
	if left>0:result.append({"building":{},"occupants":left,"kind":"unhoused"})
	return result
