extends RefCounted
## Only the fittings purchased by households. Ordinary plan furnishings have
## their own availability rules but use the same models in the editor and city.
const Models=preload("res://scripts/household_models.gd")
const INDOORS:=["reedStool","paintedCoffer","wovenCarpet","diningCouch","scrollPress","panelSettle","trestleTable","linenPress","writingBureau","enamelStand","springSofa"]
const OUTDOORS:=["jarCradle","arbor","herbTrough","dryingFrame","gardenSeat"]

static func known(kind:String)->bool:
	return kind in INDOORS or kind in OUTDOORS

static func create(kind:String)->MeshInstance3D:
	return Models.create(kind,0,0) if known(kind) else null
