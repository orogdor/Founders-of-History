# Merchant fleet

Generate the seven wagons, seven merchant vessels and nine naval variants from the repository root with Blender 4.3
and Godot 4.7. The Blender scripts use the existing sculpt helpers in
`tools/atlas_art`. Use a scratch directory outside the Godot project to keep
intermediates out of game exports.

```sh
blender -b --factory-startup --python-exit-code 1 --python tools/merchant_art/workshop.py -- /tmp/merchants
godot --headless -s tools/merchant_art/bake.gd -- /tmp/merchants/glb
godot --headless -s tests/merchant_fleet.gd
godot --headless -s tests/maritime_harbors.gd
```

Append `--navy` to both generation commands to rebuild only the 16 ships.
Open `/tmp/merchants/Merchants.blend` for the whole collection. For a hand edit,
use the individual GLB so that its origin stays at the wheel contact plane or
waterline. Retain the node names, pivots, one vertex-coloured surface per part
and the Pigment attribute. Retain the Motion and Yard UV maps on vessels.
A fresh Blender generation replaces GLB edits.

The animation runs in Godot. `hulls.py` stores a part code and local anchor
in the first UV set. The integer codes are 0 for fixed geometry, 1 for square
sails, 2 for sheets, 3 for pennants, 4 and 5 for oars, 6 for lateen sails,
7 for parcels and 8 for lashings. Square sails encode yard angle as a
fractional offset and use the second UV set for the yard position. All
vertices of a parcel must have the same unload threshold. The paint shader
uses these values with the simulation clock and shipment progress, so
multiple instances can share a single mesh and team material.

| Era | Road | Water |
| --- | --- | --- |
| 0 Stone | Hand-drawn sledge | Dugout |
| 1 Bronze | Solid-wheel ox cart | Square sail and oars |
| 2 Iron | Spoked ox wagon | Corbita |
| 3 Medieval | Covered horse cart | Cog |
| 4 Renaissance | Four-wheel tilt wagon | Carrack |
| 5 Industrial | Steam lorry | Cargo steamer |
| 6 Modern | Container truck | Container ship |

The game loads the baked scenes from `assets/merchant_fleet`. Each has a
`Body` and an independently hidden `Load`. Axle height equals wheel radius.
The long axis is +Z in Godot. Vessels have a shared nominal hull length of
ten Blender units. The runtime sets the vessel length in metres and the
overview scale separately. Blue pigment marks the team-colour regions.
People, draught animals and animated steam are supplied by Godot.

The integration test drives an actual shipment from a feeder road to a dock,
reloads the shipment on water, and checks cargo conservation during unloading.
The river fixture exercises fishing-only trade, while sea routes require
shipbuilding. Fishing boats, transports, dispatch boats and warships have Bronze and Iron
Age hulls. The ram galley requires Iron Age navigation.

Generate the five fleet and five dock menu portraits using a graphical Godot
session after baking and importing the models. The destination directory must
exist. Reimport the WebP files in the editor afterwards.

```sh
godot --rendering-method gl_compatibility --resolution 320x320 -s tools/merchant_art/portraits.gd -- res://assets/ui/fleet
```
