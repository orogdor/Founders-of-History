# Uduoru terrain pass

The map uses the same seed, geographic anchors and resource data from the atlas
down to the detail view. This pass restores the earlier quieter painted ground
direction and changes how features are placed and read; it is not a map reset.
All six existing tree libraries were rebaked at their roots, without replacing
species, resource locations, materials, or the tree LOD contract.

## The fifteen changes

| # | In the game |
|---|---|
| 1 | Detail pasture and forest return to the palette direction restored in `ecb4f8f5f`; keep later climate, coast and relief data. |
| 2 | Shared broad regional marks and separate near texture break up repetition. Adjacent ground tiles use the same paint coordinates. |
| 3 | Meadow/litter/stone and shoreline/riverbank color blend into their habitat rather than using a square border. |
| 4 | Close texture relief is gentler; its direction and strength follow the visible surface. At atlas distances pigment is broader and flatter. |
| 5 | Footpaths do not have wagon ruts. Width, wear, surface and edging distinguish roads; junction arms share a continuous center without painted spokes. Roads curve around nearby rooted trees without relocating a resource. |
| 6 | Spring cascades are cuts behind a shared upper terrain bench and above the downstream river. Ordinary escarpments remain two attached land levels. |
| 7 | Tree spacing and size vary by grove. The existing harvestable population, ownership and save records are retained. |
| 8 | Wet edges get reeds, shaded woods lower ferns and litter, and exposed/dry areas more sparse tufts. The same environmental inputs reproduce placement. |
| 9 | Scree favors rock feet rather than the middle of paths; wood litter stays in woods and leaves open terrain readable. |
| 10 | River reaches show distinctions between wet banks, shallow gravel and fast/deeper water; coastal types remain distinct. A short spring feeder follows the actual upper bank. |
| 11 | Waterfall/river coordinates originate from the same world data in both views. A small vegetation opening leaves the landmark legible without clearing whole tiles. |
| 12 | Near vegetation keeps roads, building/field footprints and ford crossing open; remove decorations, not the underlying ownership or resource data. |
| 13 | Natural gravel marks a passable ford for workers and first-person movement; adjacent water and flood close the corridor. A bridge reopens only its deck. |
| 14 | Near-only ground detail batches, fewer distant fill instances, and existing tree LODs handle sparse atlases and dense detail views separately. |
| 15 | The reproducible native Uduoru capture measures a fixed camera route, records an actual worker movement, confirms all four tile borders, and produces matched screenshots. |

## Run the review fixture

Use Godot 4.7.2, a 1440 × 880 viewport and the same compatibility renderer
for both checkouts. Run the new script by its absolute path against the
old checkout and by either path against this one:

```sh
godot --path /path/to/checkout --rendering-method gl_compatibility \
  --audio-driver Dummy --resolution 1440x880 \
  -s /path/to/uduoru_terrain_capture.gd -- /path/to/output 89 140 12345 \
  --eye=-149.3997,7.075009 --verify
```

- **Seed 12345** is naturally generated. Coordinates passed on the command
  line are zero-based; in the game the waterfall is on **90:141**, the
  nearby ford on **89:141**, and the forest-edge fixture on **91:137**.
- The atlas scene waits for real decoration chunks. The first-person
  camera uses the same ground point, eye height, aim and gameplay view.
  The junction has prescribed test traffic on four arms to compare identical
  traffic levels. Other views use the generated geography directly.
- `--bench` optionally samples 120 frame intervals along a fixed detail-camera
  path. `--bench-only` skips the screenshots and times that path at two zooms
  after warm-up; initial world build and detail open are recorded separately.
  Compare results only on the same renderer, machine, viewport and workload.
  Linux software-rendered values do not predict Windows or Android FPS.
- `--verify-after` additionally checks the support gap under the upper feeder
  on the new geometry. Use it only with the candidate; the old terrain had
  the inlet suspended over the imported cliff. `--worker-shot` adds a camera
  beside the actual worker while its tested ford route passes through water.
- The harness runs the normal citizen movement routine on an agent with the
  seeded ford's nav mask. The game must allow that agent to actually enter
  the ford and arrive on the other side, but the off-ford river point
  remains blocked. It also checks camera/world alignment across an explored
  tile and rejects entrance into an unexplored tile.
- To compare a previous save, run `uduoru_terrain_save.gd -- record PATH` on
  the baseline and `uduoru_terrain_save.gd -- load PATH` on the candidate,
  using `--` before script arguments. Compare their `UDUORU_SAVE` records.
  `legacy-record PATH` makes a separate synthetic copy with the old cave/spring
  format, and `legacy-load PATH OUTPUT` tests the migration, coordinate
  agreement and upper feeder in the candidate. A regular reloaded save and
  the synthetic legacy case are distinct.
- `uduoru_live_walk.gd -- OUTPUT 60` drives the normal main loop and first-person
  keyboard input across the ford and back, verifies ordinary water blocks it,
  and keeps the game running for at least 60 wall-clock seconds.
- Additional focused checks: `cascade_terrace.gd`, `landform_tiles.gd`,
  `river_reaches.gd`, `terrain_paint_seams.gd` (non-headless),
  `detail_road_junction.gd`, and `woodland_ecology.gd`.

## Results from the matched review run

The native Uduoru run rendered seven original game views at seed 12345,
including the scene's actual atlas, detail and first-person cameras.
The captured upper feeder is about 0.31 scene units from the ground at the
measured point (previously 35.67); lower pool height is unchanged. The four
shared terrain borders match, and the renderer's two pixel seam tests found
no discontinuity versus the one-piece control. A deliberately broken texture
origin was visible in both control axes. A second natural source (seed 3141) also
rendered with shadows enabled: its upstream bank was a little higher and the
short feeder emerged against the cut rather than floating over it.

The worker reached the far bank via 39 route nodes in 14 simulation seconds.
A 60.07-second rendered playtest walked the same ford in both directions
through the main loop, then stopped at deep water. Separate tests exercised
an actual flood, a bridge across the proper deck and the impassable cliff
face beside a dry path. A Build-110 save reopened with four cities, the same
cascade position, discovery and the same 39 mythic records. The copied
legacy-schema spring kept its world/detail anchor and the through-river; its
measured gap to the fitted upper bank was about 1.09 scene units.

### Performance on the same Linux cloud computer

Godot 4.7.2 Compatibility with Mesa llvmpipe, 1440 × 880, shadows disabled,
seed 12345, two runs per version in ABBA order. Each route used 120 frames
per run after warm-up. Numbers in this table average the two per-run results.

| Operation | Baseline | Updated |
|---|---:|---:|
| Initial world build, elapsed | 38.94 s | 38.15 s |
| Initial detail open, elapsed | 601 ms | 566 ms |
| Wide camera route, median frame interval | 397 ms | 312 ms |
| Wide camera route, p95 frame interval | 437 ms | 364 ms |
| Near camera route, median frame interval | 260 ms | 213 ms |
| Near camera route, p95 frame interval | 286 ms | 266 ms |
| Wide / near median draw calls | 346 / 265 | 347 / 267 |

The isolated CPU rebuild of the ford's water/crossing mesh was 57.3 → 25.1 ms
(median of eight warm mesh builds). Frame intervals on a software renderer
are not FPS estimates for a Windows GPU or an Android phone. No device build
was installed during this comparison.
