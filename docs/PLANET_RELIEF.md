# Campaign landscapes

The map type, seed and dimensions determine a fictional world. The campaign still uses its existing rectangular grid and route rules. The presets keep their different land budgets and share the same climate, drainage and terrain rendering rules.

## Reconstructing a campaign

- A save without `landscapeVersion` follows its original generator. The fixed Uduoru scenario keeps its landmark positions. Imported web maps retain their stored geography.
- Version 1 reproduces the original highland, dry belt, ice and lake expansion.
- Version 2 uses the same uplift, then shapes coasts, island chains, passes and lowland lake basins before choosing starting locations. The map menu uses these same fields. The campaign then prepares starting plateaus, drainage, crossings, migration sites and resources.
- Changing any of these deterministic fields after release requires keeping the previous reconstruction path. Otherwise loading a save can move coasts under existing cities.

Preview workers can have a different map size from the running campaign. The relief pass only uses the requested dimensions, private arrays and local seeded noise. It never advances the simulation RNG. No relief pass runs in the frame loop.

## Coverage and climate

The generator measures open water with two distance sweeps and places curved chains in the largest gaps. Distances are scaled to the current map size. Sparse continental interiors are evaluated separately for elongated basins, and unusually broad mountain blocks can receive a pass.

Wind transports moisture in both directions. Latitude determines the prevailing direction. Neighbouring air columns mix, mountains remove moisture, and evaporation replenishes air over the sea. Upstream runoff accumulates before the stream threshold is applied. This lets a large river cross a dry region.

The world and detail shaders share one cell-centred texture. Red encodes the coast mask, green encodes shelf depth and blue encodes permanent frost. Rendered rivers share the same spline anchors with navigation. Fords, bridge stations and confluences remain fixed.

## Regression checks

Run from the imported Godot project.

```sh
godot --headless -s tests/world_variety.gd
godot --headless -s tests/planet_relief.gd
godot --headless -s tests/planet_relief.gd -- --sweep
godot --headless -s tests/migration_freshwater.gd
godot --headless -s tests/river_reaches.gd
godot --headless -s tests/period_river_crossing.gd
```

The default relief check runs nine combinations. The optional sweep uses 27 seeds across all three sizes and all three map types. It checks reproducibility, cached data isolation, coasts, climate, lake presence and six starting candidates. The eight-neighbour flood in this test independently bounds empty sea away from the polar caps.

For the comparison table, measure each water cell's Euclidean distance to the nearest land cell before the starting plateaus. Count cells farther than one tenth of the number of map rows, divide by the entire area of that map and average the per-map percentages with equal weight. Include polar waters in this measurement. In the 243-map sample, version 1 averaged 16.03% and version 2 averaged 0.50%. These are sample results, not guarantees for every seed.

For an end-to-end check, generate the game with six countries and check all positions after freshwater migration using the traversal components. Save and reload, compare land heights, river destinations and biomes, then verify shore and river rendering on the overview and in detail. See [Water and banks](WATER_AND_BANKS.md) for graphics tests.
