class_name ResearchLayout
extends RefCounted

# Every dependency moves right. Keep the same horizontal channels
# between rows across era boundaries, including for sparse columns.
const NODE_W:=204.
const NODE_H:=91.
const COL_GAP:=50.
const ROW_GAP:=28.
const MARGIN_X:=20.
const TOP_GAP:=46.
const BOTTOM_GAP:=24.
const ERA_GAP:=32.

static func predecessors(techs: Dictionary,id: String,shown: Dictionary,era_ids: Array) -> Array:
	var t: Dictionary=techs[id]
	var result: Array=[]
	for p in t.get("requires",[])+t.get("oneOf",[]):
		if shown.has(p) and p not in result:result.append(p)
	var age:=int(t.age)
	var gate: String=era_ids[age]
	var has_same:=false
	for p in result:
		if int(techs[p].age)==age:has_same=true;break
	if age>0 and id!=gate and shown.has(gate) and not has_same and gate not in result:result.append(gate)
	return result

static func layout(techs:Dictionary,ids:Array,era_names:Array,era_ids:Array,rows:=4)->Dictionary:
	rows=maxi(rows,1)
	var shown:Dictionary={}
	var positions:Dictionary={}
	var bands:Array=[]
	var edges:Array=[]
	var parents:Dictionary={}
	for id:String in ids:shown[id]=true
	for id:String in ids:parents[id]=predecessors(techs,id,shown,era_ids)
	var x:=MARGIN_X
	for age in era_names.size():
		var remaining:=ids.filter(func(id):return int(techs[id].age)==age)
		if remaining.is_empty():continue
		if not bands.is_empty():x+=ERA_GAP
		var start:=x
		while not remaining.is_empty():
			# Fill one price tier at a time, including in filtered views.
			var ready:Array=[]
			var anchors:Dictionary={}
			for id:String in remaining:
				var total:=0.
				var pending:=false
				for parent:String in parents[id]:
					if not positions.has(parent):
						pending=true
						break
					total+=float(positions[parent].row)
				if pending:continue
				anchors[id]=total/parents[id].size() if not parents[id].is_empty() else (rows-1)*.5
				ready.append(id)
			if ready.is_empty():
				push_error("Circular technology dependencies in "+str(remaining))
				break
			var cheapest:=INF
			for key:String in ready:cheapest=minf(cheapest,techs[key].points)
			ready=ready.filter(func(key):return techs[key].points==cheapest)
			# Fill left columns with cheaper discoveries in this depth band.
			# Within each column keep related branches near their parents.
			ready.sort_custom(func(a,b):return techs[a].importance<techs[b].importance)
			if ready.size()>rows:ready.resize(rows)
			ready.sort_custom(func(a,b):
				if anchors[a]!=anchors[b]:return anchors[a]<anchors[b]
				return techs[a].branch<techs[b].branch if techs[a].branch!=techs[b].branch else a<b)
			var next_row:=0
			for i in ready.size():
				var id:String=ready[i]
				var row:=clampi(floori(anchors[id]),next_row,rows-ready.size()+i)
				if parents[id].is_empty():row=floori((rows-ready.size())*.5)+i
				row=clampi(row,next_row,rows-ready.size()+i)
				positions[id]={"x":x,"y":TOP_GAP+row*(NODE_H+ROW_GAP),"row":row,"age":age}
				next_row=row+1
				remaining.erase(id)
			x+=NODE_W+COL_GAP
		bands.append({"age":age,"start":start,"end":x-COL_GAP})
	for id:String in ids:
		for source:String in parents[id]:
			if not positions.has(source) or not positions.has(id):continue
			var t:Dictionary=techs[id]
			var optional:bool=source in t.get("oneOf",[])
			# Share the main lane for the many connections from an era gate.
			var lane:=0 if source in era_ids else posmod(hash(id),5)-2
			var points:=connector(positions[source],positions[id],lane)
			edges.append({"from":source,"to":id,"optional":optional,"implicit":not optional and source not in t.requires,"points":points})
	var height:=TOP_GAP+rows*(NODE_H+ROW_GAP)-ROW_GAP+BOTTOM_GAP
	return {"ids":ids,"positions":positions,"bands":bands,"edges":edges,"width":maxf(0,x-COL_GAP+MARGIN_X),"height":height,"rows":rows}

static func connector(source:Dictionary,dest:Dictionary,lane:int)->PackedVector2Array:
	var a:=Vector2(source.x+NODE_W,source.y+NODE_H*.5)
	var b:=Vector2(dest.x,dest.y+NODE_H*.5)
	var points:=PackedVector2Array([a])
	var offset:=lane*3.
	if b.x-a.x>COL_GAP+ERA_GAP+1.:
		var y:=a.y+(NODE_H+ROW_GAP)*(.5 if b.y>=a.y else -.5)+offset
		var x1:=a.x+17.+offset
		var x2:=b.x-17.+offset
		points.append_array(PackedVector2Array([Vector2(x1,a.y),Vector2(x1,y),Vector2(x2,y),Vector2(x2,b.y)]))
	elif a.y!=b.y:
		var x:=(a.x+b.x)*.5+offset
		points.append_array(PackedVector2Array([Vector2(x,a.y),Vector2(x,b.y)]))
	points.append(b)
	return points
