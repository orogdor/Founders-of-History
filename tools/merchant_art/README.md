# Merchant fleet

Generate the fourteen painted meshes from the repository root with Blender 4.3
and Godot 4.7. The Blender scripts use the existing sculpt helpers in
`tools/atlas_art`. Use a scratch directory outside the Godot project to keep
intermediates out of game exports.

```sh
blender -b --factory-startup --python-exit-code 1 --python tools/merchant_art/workshop.py -- /tmp/merchants
godot --headless -s tools/merchant_art/bake.gd -- /tmp/merchants/glb
godot --headless -s tests/merchant_fleet.gd
```

Open `/tmp/merchants/Merchants.blend` for the whole collection. For a hand edit,
use the individual GLB so that its origin stays at the wheel contact plane or
waterline. Retain the node names, pivots, one vertex-coloured surface per part
and the Pigment attribute. A fresh Blender generation replaces GLB edits.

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
shipbuilding. Military transports and fishing boats use their existing models.
