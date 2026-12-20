# Building footprints

For the first four eras, new buildings use the [historical ground plans](HISTORICAL_BUILDING_PLANS.md). They override the area, form and wall height defaults in `data/building_proportions.json`. The latter table defines all roles including later eras and outdoor works. Its seven nominal reference areas are gameplay baselines. Only roles without a historical brief use the old percentage rule. In the Iron Age the standard 32 m² home, 64 m² forge, 128 m² hall and 160 m² warehouse still give a 1:2:4:5 ratio.

The generator retains the original Stone Age round home and varies later homes across five area bands (50%, 75%, 100%, 150% and 225%). Narrow and deep sites can use a different combination of bays. Roof ridges, openings and supports are generated after the walls are positioned.

## Geometry

- The 76 floor-area briefs describe the type, starting aspect ratio and wall height. The generator assembles bays and wings before solving their total area. Width and depth describe a starting bay. The final extents include attached wings. Ground area uses the union of the floors after the model fit transform, excluding roof overhangs, uncovered yard and upstairs rooms.
- Fourteen outdoor types use the dimensions of their working area. Twelve special types keep their own generators for seating, field edges, bridges, quays and fortifications.
- A generated plan is stored under the existing `houseDesignV354` with `proportionsV1`. Saved plans and commissioned templates take precedence. No backfill is required for buildings that predate this change. Compact legacy home layouts remain available when a street parcel cannot fit a new automatic plan.
- The plot, yard, building, gate and foundation stay separate. Local navigation uses the occupied polygons and transformed door or site frontage. A titled entrance and shore landing take priority. Both warehouse loading faces are checked on open sites.
- The map batches equal saved plans and projects their metre dimensions into the tile. The editor uses the installed fit for dimensions. Construction prices, capacity, progression and property rights keep their existing rules.

## Verification

Run the following from an imported Godot project.

```sh
godot --headless -s res://tests/building_proportions.gd
godot --headless -s res://tests/historical_building_plans.gd
godot --headless -s res://tests/historical_building_access.gd
godot --headless -s res://tests/build_preview_in_game.gd
godot --headless -s res://tests/land_market.gd
godot --headless -s res://tests/household_lots.gd
```

Running the first script with a live renderer also checks the map instance transforms. The procedural catalogue exercises later age variants for preview even when research is capped at the Iron Age.
