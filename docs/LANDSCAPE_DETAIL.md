# Landscape detail near the camera

The rules are in sections 5 and 6 of [GAME_DESIGN.md](GAME_DESIGN.md). Everything here is appearance: resources, navigation and saves are untouched.

| File | Part |
| --- | --- |
| `tools/heritage/bake_ground.py` | models turf, leaf litter, earth, gravel, basalt paving and setts piece by piece and packs them |
| `scripts/ground_layers.gdshaderinc`, `ground_layers.gd` | two array textures (colour + height, normal + roughness + shade) shared by terrain, roads, yards and rocks |
| `scripts/detail_terrain_paint.gdshaderinc` | mixes the layers into the painted land within 58 m, using its own soil and woodland masks |
| `scripts/detail_road_surface.gdshader` | layer by age, depth of the stones within 24 m, whole stones at the edge of a street |
| `scripts/near_meadow.gd` | grass within 46 m and colonies of real flowers within 24 m of the camera, only below 34 m of height; the `sward` layer of broad tufts and blooms reaches 78 m and stays up to 82 m of height; reads the roads, floors, yards, water and footways of `detail_ground_cover.gd` |
| `scripts/detail_street_paving.gd` | one soft mask (2 px per metre) for all streets; before stone paving the lanes of rank 3 join it (`joined`), so corners curve and lanes have no separate ribbon |
| `scripts/deposit_paint.gdshader` | stone grain, moss and damp foot of mineral deposits; the clay pit |
| `tools/heritage/bake_leaves.py`, `bake_bark.py` | four modelled twigs for each of ten tree species, bushes, herbs and palm fronds in 2048² pictures; eleven tiling barks (one metre of trunk) |
| `tools/heritage/build_trees.py`, `pack_trees.gd` | grows the trees: clumps of foliage inside the outline of the species, branches to every clump, twig cards on every clump. Five forms in four tiers (`close`, `near`, `mid`, `far`: about 13 000, 2 000, 350 and 80 triangles); bushes and herbs in one |
| `scripts/painted_tree_models.gd`, `painted_tree.gdshader` | loads those meshes; light, wind, autumn colour, bare winter crowns, snow, moss and rain |
| `scripts/forest_scatter.gd` (`kind`) | which tree grows in which climate, for both maps |
| `scripts/detail_ground_cover.gd` (`SHRUBS`, `CARPETS`) | bushes and low plants of each landscape |
| `scripts/wild_flora.gd`, `wild_flora.gdshader` | flowers, mushrooms, fallen leaves, marram, thrift, heather at their natural size |
| `scripts/fallen_wood.gd` | trunks and stumps with the bark of the trees and year rings |
| `scripts/plantation.gd` | vines, orchards, tea, bananas and other plants of the resource places within 62 m, and the berry bush |
| `scripts/weathered_rock.gd` | carves the coarse rock blanks |
| `scripts/field_grain.gd` | barley, wheat, rye and beans at real height near the camera |
| `tests/landscape_detail.gd`, `painted_trees.gd` | sizes, layer order, bare streets, crown outline, tiers and face budgets, natural size of the undergrowth |

`stone_centres.png` stores the way from each point to the middle of its stone. The road shader reads the paving mask there, so a stone is drawn whole or not at all. Keep this file uncompressed and without mipmaps.

The scene keeps the open tile in its middle. When the camera is 10 m past a border (a walker 6 m), the middle moves to the next tile. A pattern that depends on the place must therefore use `ground_place()` or `plant_roll()` of `scripts/scene_place.gdshaderinc` and not bare scene coordinates; `tests/tile_crossing.gd` checks this. `near_meadow.gd` belongs to the whole scene and grows across borders. `weather_in_view()` blends the weather of the tiles near a border, for the picture only. A finished bridge or a flooded ford rebuilds only the tiles around it (`note_crossing`).

A crossing must not stop the game. `prepare_tile()` hands the ground, water, banks, mineral hills and fields of the next tiles to the worker of `aside.gd` while the camera is still on its way; `detail_neighbors.gd` sets up one finished tile a frame. Long loops in this work need `Aside.breathe()`. `detail_view.gd` keeps the stamp of the houses that it shows (`refresh_buildings`) and rebuilds only the house that has changed and those whose plots it touches; `sync_buildings` alone is for a change that the player has just made. Streets (`detail_trails.gd`) belong to their tile and are laid before the camera arrives. `move_wild_neighbours()` keeps the animals of the tiles around moving.

The worker makes the whole ring two tiles from the middle ready, the way the camera moves first (`prewarm_ring`). A tile reached on foot or by camera must look like the same tile opened from the world map: miners' yards are cleared of trees on neighbours too, and a hill or field that opens later clears the wood in it (`open_glades`).

`detail_view.gd` collects the real outlines of floors and trodden yards (`note_worn_ground`). Grass keeps clear of those and not of the whole plot. Beach turf follows the distance to the sea (`sea_share`, the same value the terrain shader uses), because the shore is almost level.

Turf layers are brought to one family of green at the end of `detail_terrain_paint.gdshaderinc`, after the season tint. Change that line first if the grass looks too yellow or too blue.

Rebuild:

```sh
python3 tools/heritage/bake_ground.py assets/heritage/ground
python3 tools/heritage/bake_leaves.py assets/heritage/leaves
python3 tools/heritage/bake_bark.py assets/heritage/bark
python3 tools/heritage/build_trees.py /tmp/plants
godot --headless --path . -s tools/heritage/pack_trees.gd -- /tmp/plants
```

The array textures are imported as `2d_array_texture` with 1 x 6 slices, VRAM compression and mipmaps.

Paving follows the age and not the region: polygonal blocks stand for the Roman streets of the Iron Age towns ([street plans](ajaloolised-tanavad.md)). How many side streets of a small town were really paved is an open question; the game paves the busy ones.
