# Dry-land relief pass

Follow-up to [Uduoru terrain](UDUORU_TERRAIN.md). Existing world seeds, province
boundaries, terrain categories, rivers, resource positions and save format are
unchanged. This pass reshapes the rendered ground and its paint, not the
generator rules for settlement, travel or flooding. Old saves can display the
new ground, but the terrain geometry is not claimed to be pixel-identical.

- Long, slightly bent hill shoulders and shallow hollows use one seeded atlas
  field. Groups of hills are separated by quieter land instead of placing
  the same hummock across every tile. The atlas and detail map read that field;
  each retains its existing height exaggeration and mesh resolution.
- Close terrain adds smaller ribs and grassy dips only on dry land. Relief
  fades out on the approach to riverbanks, leaving the crossing and water-bed
  profile in the river system's control. There is no new collision layer.
- Existing cliff faces still join two terrain levels. Broken bedding and
  lighter exposed lips make the difference in levels clearer. The adjacent
  dry slopes exchange some grass for clustered scree rather than turning
  gray across an entire hillside. No new mesh subdivisions or props were added.

## Reproduce

```sh
godot --headless --path . -s tests/dry_land_relief.gd
godot --headless --path . -s tests/river_reaches.gd
godot --headless --path . -s tests/cascade_terrace.gd
godot --path . -s tests/uduoru_terrain_capture.gd -- /tmp/uduoru-relief 89 140 12345 --eye=-149.3997,7.075009 --verify --shadows
```

The dry-land fixture checks 1,365 fixed points across two seeds, dry/wet
falloff, continuity of the fine grade, and nonzero lowland relief in the
atlas. A measured maximum cross-grade of approximately 0.166 is the fine
relief contribution on the flat fixture, not a global slope limit. Windows
and Android performance require separate hardware testing.

## Verification for this pass

- Seed 12345, Uduoru (atlas tile 90:141): adjacent detail meshes matched
  on all four edges (maximum numerical residual below 0.000001).
  The waterfall remained seated at its upper step (0.313 gap), and the
  water level at its lower pool was unchanged from the baseline.
- The worker crossed the ford via 39 route nodes in 14 simulation seconds;
  the neighboring deeper reach remained closed. All 139 river reach checks
  passed. The same test also confirmed that known tiles stream without
  moving the camera and that unknown tiles remain blocked.
- A generated save recorded on the parent commit loaded with matching seed,
  discovery, waterfall coordinates, four cities, and all 39 encounter records.
- GPU terrain texture seams were zero on both axes with the aligned
  projection. Deliberately offset controls measured 7.812 and 14.679
  mean RGB levels, so the comparison detected mismatches.
