# Campaign map

The campaign map and the detail map show the same world. Nothing here changes the simulation; every picture is derived from the saved campaign.

## Towns

- `scripts/world_city_layout.gd` builds a town from the buildings of the save at their true places (`x / 4.5`, `z / 3.9` atlas units). `layout()` never spreads or squeezes the plan.
- `scripts/world_towns.gd` enlarges the finished plan as a whole (`stretch`). The scale is 1 at the closest zoom and rises to a readable size. Single buildings may also grow, but only into free space (`growth`); a curtain wall gains height only, so it stays closed.
- `settle_on_land` moves or shrinks the enlarged plan when streets would lie in the sea or a river. Buildings that would still stand in water are not drawn from afar.
- `scripts/world_town_plan.gd` paints the ground of the town on a worker thread: streets from the saved footfall (`world.heat`), yards from the house plans, fields, squares and the court inside the walls. `world_terrain.gdshader` lays that picture on the terrain, so it follows every slope. Coverage above 0.86 marks streets and squares, where lamps burn at night.
- Trees under the enlarged plan are separate batches (`tree_band`) that are hidden only while the plan covers them.

## Land, water and the unknown

- Ground paint: eight swatches (meadow, steppe, desert, red rock, tundra, woodland floor, rock, snow) and one eroded relief, `assets/world/ground`. `scripts/atlas_ground.gd` tells the shader what each tile wears; the higher paint wins at a border. The relief bends the light and tints hollows and backs, it does not move the ground. Source: `tools/world_ground_bake.c`, packed with `tools/world_ground_pack.py`.
- Open country: `add_groves` plants copses on the same stand field as the trees of the detail map, `add_riverside` lines the banks, conifers climb to the snow line. Test: `tests/atlas_ground.gd`.
- The closest view of this map is zoom 21. Anything with a smaller `last_zoom` never shows.
- `atlas_view` is 0 beside the detail map and 1 on the strategic map. The strategic ground in `world_terrain.gdshader` keeps the biome and height of the tile and replaces the brush marks.
- Far trees are fewer and larger (`map_growth` in `painted_tree.gdshader`, `thin` in `world_vegetation.gd`).
- Realms: one texel per tile (`world_territory.gd`), border and tint in the ground shader.
- Unknown land: `world_fog.gdshader`. It is drawn after rivers and roads so that it does not give them away.

## Pointer and banners

- `scripts/world_banners.gd` draws banners, tags and shields; `scripts/world_cursor.gd` draws the tile outline, its facts and the planned march. The promised time uses `WorldMovement.duration` and `route_speed`, the same rules that move the army.
- `scripts/world_zoom.gd` glides to the new height and keeps the place under the pointer.
- Resource places and life: [RESOURCE_PLACES.md](RESOURCE_PLACES.md).
- Rivers and mouths: `river_mouth.gd` shapes the land, `world_river.gdshader` and `world_ocean.gdshader` share `river_tone.gdshaderinc`. See [NATURAL_ESTUARY.md](NATURAL_ESTUARY.md).

Check: `tests/world_map_look.gd`, `tests/river_mouths.gd`.
