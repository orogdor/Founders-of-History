# Stone and Bronze Age construction

The house plan is authoritative. The Blender library supplies 23 reusable mesh parts for eligible plans in periods 0 and 1. The existing room, roof, wall, opening, yard and navigation code still owns the building dimensions. The base storey uses the kit. The construction sequence also includes the upper storey where present. The detail map chooses its finish from the existing location variant.

## Edit and rebuild

1. From the project root, run `blender -b --factory-startup --python-exit-code 1 --python tools/build_early_houses.py -- ../early-art`. This replaces the generated GLB and the 1024 px atlas in `assets/domestic/early`. It also saves the editable Blender collection outside the project. Its unpacked grid is for inspection. The exporter writes the parts at their original local origins before arranging the grid.
2. Keep the mesh names, UVs and local axes when modifying parts. The game places the named meshes using their vertex data. The atlas stores relief in the alpha channel. Preserve the texture import settings. A GLB viewer alone will show unpainted pieces because Godot attaches materials during assembly.
3. For an optional entrance study, run `blender -b ../early-art/Kivi-Pronks-Moodulid.blend --python-exit-code 1 --python tools/early_entry_study.py -- ../early-art`.
4. Run `godot --headless --import` and `godot --headless --script tests/early_houses.gd`. The test includes a city sync, edited and default plans, job progress, model caching, navigation walls and a later-period control.

## Town parts and fittings

The 72 early catalogue plans (22 Stone Age and 50 Bronze Age) include homes, production sites, open lots, waterfront buildings and defensive structures. The catalogue includes variants of the same building type. The number of plans is different from the number of technology unlocks. The civic watch house uses its barracks shell.

- For the staged wall, gate, tower, jetty and site parts run `blender -b --factory-startup --python-exit-code 1 --python tools/build_early_town.py -- ../early-art`. This writes `Kula-ja-muurid.blend`, the shared town GLB and the 2048 px atlas. Wall runs follow the planned endpoints. The town meshes provide four stages and two levels of detail.
- For the two ages of exposed rock and clay, run `blender -b --factory-startup --python-exit-code 1 --python tools/build_early_banks.py -- ../early-art`. The outcrops use the same pigment atlas as the town. Each working face has a smaller distance mesh.
- To inspect all furniture, create an output directory outside the project. Run `blender -b --factory-startup --python-exit-code 1 --python tools/atelier/workshop.py -- ../early-art/Moobel.blend ../early-art --reuse` from the project root. This reuses the tracked atlas. The two additional exports for trades and yards use the same material as the existing household sets. The editable file contains 140 models across periods, including variants.
- After import, run `godot --headless --script tests/early_town.gd` and `godot --headless --script tests/household_models.gd`. The town checks cover stock and serialized plans and per-period construction jobs. Use `tests/wall_construction.gd` and `tests/bronze_world_map.gd` for alignment and world views.
- A new Stone Age timber watchtower defaults to the village size. An explicit size stored on a built structure takes precedence. The Bronze Age keeps a separate size preference. Existing saves require no migration.

## Preview

- Run `godot --windowed --resolution 1050x700 --script tools/visit_town.gd -- watchtower` for the whole catalogue. The arrow keys browse. Space advances construction. T changes tower size on the Stone Age watchtower. R switches house roofs and H hides the controls.
- Run `godot --windowed --resolution 1260x790 --script tools/village_streets.gd -- interactive` to see 19 structures together. Keys 1 and 2 change period. The arrow keys cycle through seven positions. Space advances all jobs. Drag and scroll to inspect details. The village uses a temporary city and calls the detail renderer. It does not open a campaign.
- For repeatable pictures, run `godot --windowed --resolution 1050x700 --script tools/town_gallery.gd -- ../early-art/gallery all` or `godot --windowed --script tools/village_streets.gd -- ../early-art/streets`.

### Residential comparison

Run `godot --windowed --resolution 1280x720 --script tools/visit_early_houses.gd`. Press 1 or 2 for the period, Space for the stage, Tab for the plan, V for the variation and R for the roof. Drag to orbit and scroll to zoom. Escape closes the viewer. Camera and foliage are specific to this inspection scene. It reads no saved city.

For screenshots run `godot --script tools/early_village.gd -- ../early-art Ehitus- stages`. Omit the final argument to capture completed homes. Both paths use the game's detail model factory.

## Construction and performance

| Job progress | Visible components |
| --- | --- |
| Below 20% | Footing and floor |
| 20% to under 55% | Temporary frame |
| 55% to under 85% | Envelope and roof |
| From 85% | Furnishings and exterior details |

Progress stays under the normal economy rules. The finished state is set by the simulation. The frame belongs only to a work in progress. Kit parts are batched by stage and use smaller index sets at distance. Small details are culled for distant views. Stone window nodes stay individually addressable.

For the previous presentation, run `godot -- --classic-homes`. For an isolated A/B test, run `godot --disable-vsync --script tools/early_house_bench.gd` twice, adding `-- --classic-homes` on the second run. The test samples 300 frames per population after 40 warmup frames and reports setup separately. It excludes AI, pathfinding, battle and terrain simulation.
