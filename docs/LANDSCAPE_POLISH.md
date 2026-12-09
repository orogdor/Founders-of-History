# Landscape polish: northern shore, woodland, and Uduoru

This pass builds on the relief and water/bank review branch, rather than replacing its geography. No changes to player routes, settlements, resource ownership, fog of war, or saved-game schema are needed.

## Art direction and implementation

- **Sea and rivers.** The atlas and detail view use a seeded prevailing swell in absolute atlas coordinates. Wind changes the character of the surface without rotating kilometres of wave phase under the camera. The detail sea has one cached 16×16-quad mesh reused by each wet tile, with small vertical swells tapered before the shoreline. Dry tiles do not submit an ocean plane. Broken foam and shallows, a cooler offshore palette, and a second oblique ripple scale keep the beach distinct from the open sea. River strokes follow the reach and branch into smaller currents in fast water; silt pools stay quieter. The ford gravel and its visual/walkable limits are unchanged.
- **Sand and cliffs.** The nine habitat swatches retain their wrapped aprons. Sand includes fainter, interrupted ripple patches; dry dunes are warmer than the wetted strand. Explicitly wrapping both taps of the grazing filter prevents bleed from neighboring atlas images. Coastal cliff feet are wider and less deeply scalloped so the underlying slope does not poke through in large triangles. Their cap and seam endpoints remain fixed across spans and LODs. A thin wet band uses actual sea height. Broken slate, rounded cobbles, and tiered limestone look different rather than sharing a scaled silhouette.
- **Land and scenery.** Seeded asymmetric glacial knolls and shallow adjacent hollows add relief between the larger hills, with quieter stretches in between. Water channels and low foreshores remain excluded. Existing road and yard overlays follow the actual terrain; scenery is excluded from reserved plots. Forest-floor pigments read the same stand field as the canopy. Shale fragments, driftwood, rooted fallen trunks, riverbank gravel, glacial erratics and boulders use cached meshes and existing batches. Path, plot, wetland, ford, and deposit clearance tests still apply. The small strand/river details do not submit full-detail batches in outer streamed rings.
- **Air and falling water.** Stone Age detail view uses the existing sky system with a lightly clouded coastal palette. The atlas and tactical modes retain their prior background. Waterfall ribbons, lower spray, and small woodland pool ripples use the existing surfaces, with no simulation or additional particle pass.

## Verification

Run the headless suites in Godot 4.7.2:

```sh
godot --headless --path . -s tests/scenic_landscape.gd
godot --headless --path . -s tests/glacial_landforms.gd
godot --headless --path . -s tests/woodland_ground_pigment.gd
godot --headless --path . -s tests/landscape_sky_modes.gd
godot --headless --path . -s tests/uduoru_terrain_capture.gd -- out/uduoru 89 140 12345 --verify --verify-after
```

With a native graphics driver:

```sh
godot --path . --rendering-method gl_compatibility -s tests/landscape_showcase.gd -- out/gallery all
godot --path . --rendering-method gl_compatibility -s tests/landscape_showcase.gd -- out/breakers rocks --animate
godot --path . --rendering-method gl_compatibility -s tests/water_material_views.gd -- out/water
godot --path . --rendering-method gl_compatibility -s tests/coastal_swatch_wrap.gd
godot --path . --rendering-method gl_compatibility -s tests/terrain_paint_seams.gd -- out/ground
godot --path . --rendering-method gl_compatibility -s tests/uduoru_live_walk.gd -- out/play 60 --no-shadows
```

The showcase uses the real Godot main scene with seed 12345. It writes matched world/detail captures of a sandy shore, two headlands, Uduoru and its ford, and grassland/steppe. Reveal scope, cameras and wind clock are fixed for comparisons. The comparison does not imply a performance result for Windows or a physical Android device.

### Checked on this pass

- Existing-save check: seed 12345, the Uduoru spring, four towns, discovered state, and all 39 encounter-site IDs/locations matched after loading the previous branch's save in this branch.
- Uduoru native keyboard-controller test crossed the ford in both directions. The deep channel was rejected. The parallel worker-route fixture had 39 nodes and took 14 simulation seconds. Explored neighbors streamed without camera drift; undiscovered terrain stayed blocked.
- Native water shader control had no dry leakage. Adjacent wet meshes matched within 0.0016 display RGB levels on both axes at the sampled seams. The packed-swatch grazing control returned zero contaminated pixels in the final sampler, compared with 14,109 in the old sampler (a deliberately separated-color test, not a beach pixel count).
- Real capture session: 15 stills at 1440 × 880, with the world and detail shore, headlands and hillside rendered by Godot's Compatibility driver in a Linux software graphics environment. No Windows or Android release was built or tested in this pass.

### Matched frame cost

Godot 4.7.2 Compatibility / Mesa llvmpipe, 1120 × 700, same two detail cameras, shadows off, two old and two new launches in A/B/B/A order. Each run records 34 frames after four warm-up frames. Rows use the median of the two per-run frame statistics, not an FPS estimate for player hardware.

| Camera | p50 | p95 | Median draw calls |
|---|---:|---:|---:|
| Dune shore | 124.6 → 127.6 ms (+2.5%) | 134.4 → 141.3 ms | 176 → 177 |
| River ford | 296.2 → 289.5 ms (-2.3%) | 332.1 → 322.9 ms | 194 → 189 |
