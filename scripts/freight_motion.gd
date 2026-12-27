extends RefCounted

# Shared normalized progress for simulation, the world marker and the detail
# model. A diversion starts a new leg from the aircraft's current altitude.
static func progress(cargo:Dictionary)->float:
 var duration:=float(cargo.get("flightDuration",0.))
 if duration<=0.:return 1.
 return clampf(1.-float(cargo.get("flightLeft",duration))/duration,0.,1.)

static func climb(cargo:Dictionary)->float:
 var t:=progress(cargo)
 var from:=clampf(float(cargo.get("flightClimbStart",0.)),0.,1.)
 var departure:=t+(.025+.225*from if from>0. else 0.)
 return clampf((minf(departure,1.-t)-.025)/.225,0.,1.)

static func rotor(cargo:Dictionary)->float:
 var elapsed:=progress(cargo)*maxf(0.,float(cargo.get("flightDuration",0.)))
 return fposmod(float(cargo.get("flightRotorStart",0.))+elapsed*38.,TAU)
