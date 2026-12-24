# Landscape detail near the camera

The rules are in sections 5 and 6 of [GAME_DESIGN.md](GAME_DESIGN.md). Everything here is appearance: resources, navigation and saves are untouched.

| File | Part |
| --- | --- |
| `tools/heritage/bake_ground.py` | models turf, leaf litter, earth, gravel, basalt paving and setts piece by piece and packs them |
| `scripts/ground_layers.gdshaderinc`, `ground_layers.gd` | two array textures (colour + height, normal + roughness + shade) shared by terrain, roads, yards and rocks |
| `scripts/detail_terrain_paint.gdshaderinc` | mixes the layers into the painted land within 58 m, using its own soil and woodland masks |
| `scripts/detail_road_surface.gdshader` | layer by age, depth of the stones within 24 m, whole stones at the edge of a street |
| `scripts/near_meadow.gd` | grass within 46 m of the camera, only below 34 m of height; the `sward` layer of broad tufts and blooms reaches 78 m and stays up to 82 m of height; reads the roads, floors, yards, water and footways of `detail_ground_cover.gd` |
| `scripts/detail_street_paving.gd` | one soft mask (2 px per metre) for all streets; before stone paving the lanes of rank 3 join it (`joined`), so corners curve and lanes have no separate ribbon |
| `scripts/deposit_paint.gdshader` | stone grain, moss and damp foot of mineral deposits; the clay pit |
| `tools/heritage/bake_leaves.py`, `scripts/painted_tree_models.gd` | modelled twigs of six species; the detail map adds small twigs to the stored crowns, the world map does not |
| `scripts/weathered_rock.gd` | carves the coarse rock blanks |
| `scripts/field_grain.gd` | barley, wheat, rye and beans at real height near the camera |
| `tests/landscape_detail.gd` | sizes, layer order, bare streets, crown outline, face budgets |

`stone_centres.png` stores the way from each point to the middle of its stone. The road shader reads the paving mask there, so a stone is drawn whole or not at all. Keep this file uncompressed and without mipmaps.

`detail_view.gd` collects the real outlines of floors and trodden yards (`note_worn_ground`). Grass keeps clear of those and not of the whole plot. Beach turf follows the distance to the sea (`sea_share`, the same value the terrain shader uses), because the shore is almost level.

Turf layers are brought to one family of green at the end of `detail_terrain_paint.gdshaderinc`, after the season tint. Change that line first if the grass looks too yellow or too blue.

Rebuild:

```sh
python3 tools/heritage/bake_ground.py assets/heritage/ground
python3 tools/heritage/bake_leaves.py assets/heritage/leaves
```

The array textures are imported as `2d_array_texture` with 1 x 6 slices, VRAM compression and mipmaps.

Paving follows the age and not the region: polygonal blocks stand for the Roman streets of the Iron Age towns ([street plans](ajaloolised-tanavad.md)). How many side streets of a small town were really paved is an open question; the game paves the busy ones.
