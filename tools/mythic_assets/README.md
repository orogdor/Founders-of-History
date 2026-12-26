# Creature authoring

Runtime assets are in `assets/mythic/`. They require no online service. Five appearances per species are already exported, rigged and animated. Do not overwrite reviewed meshes with an unreviewed generation batch.

The authoring scripts use Blender 5.2 and a separate workspace selected through `FOH_MYTHIC_WORKSPACE`. Expected subfolders are `raw/` (reviewed source GLBs named by the source keys in `variant_looks.py`), optional `repaired/`, `processed/` and `game-assets/models/`. Original generation requests and SHA-256 source identities are recorded in the shipped provenance manifest; ephemeral HF download links may expire.

1. With Python, NumPy, Pillow and SciPy installed, run `repair_raw_textures.py`. It pads unassigned transparent texels without modifying the original inputs.
2. Run Blender in background mode with `--python tools/mythic_assets/rig_assets.py -- orc_1 orc_2` (or any of the recorded keys). Add `--blend` to retain an editable Blender scene. `variant_looks.py` is imported from this script directory.
3. Copy the reviewed outputs into `assets/mythic/models/`, retaining their `.import` files. Near models target 24,000 triangles; overview models target 1,800 triangles. Check all views and motion before accepting a new source.
4. Import the project with Godot, then run `--script res://tools/mythic_assets/render_portraits.gd -- orc_1 orc_2`. Portraits are written to the project; review captures go to `FOH_MYTHIC_QA`, or `user://mythic-previews` when it is unset.
5. Run `--headless --script res://tests/mythic_assets.gd` and `--headless --script res://tests/mythic_world.gd`.

`fix_far_ground.py` is a repair utility for existing overview meshes. The main exporter already includes the same grounding correction. Grounding is based on actual vertex bounds after decimation, not stale object bounding boxes.

All six standard clips are authored locally: idle, walk, run, attack, sleep and death. Flying species also have fly. These are stylized procedural animation curves and anatomical skin weights, not motion capture or hosted automatic-animation output.

## Orcs, goblins and trolls (December 2026)

These three no longer use the generated models. Everything below is made here with Python and NumPy (and Godot for the movements), without any online service.

| Script | Makes |
|---|---|
| `shapes.py`, `parts.py`, `bodies.py OUT [kinds]` | bodies from the CC0 human base: clay strokes, bone proportions, ears, tusks, claws, eyes (`<kind>_body.glb`; `orcwoman` from the female base) |
| `cuts_folk.py`, `dress.py OUT kind [garments]` | clothes: own cuts and pieces of the human wardrobe fitted to the body, each with a `_lite` copy; facts for layering in `fit_<kind>.json` |
| `gear.py` | weapons and shields of `assets/mythic/gear` |
| `moves.gd`, `folk_moves.gd` | all movements, one library for each people |
| `minis.gd`, `folk_portraits.gd` | small figures for the campaign map, portraits |
| `campkit.py`, `camps.py OUT [names]`, `camps_orc.py`, `camps_goblin.py`, `camps_troll.py` | buildings and things of the camps, `<name>.glb` with `<name>_far.glb` |
| `toolbox.py OUT [names]` | hand tools and work pieces |
| `bake_rawhide.py` | the rawhide surface in `assets/heritage` |

A garment must be named in `DRESS` of `scripts/folk.gd` to be worn. `tests/mythic_folk.gd` finds names without a file.
