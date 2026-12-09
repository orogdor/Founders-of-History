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
