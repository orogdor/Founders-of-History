# Resource places and life on the campaign map

Mineral hills, quarries and land where one valuable plant grows in plenty. The hills and fields are presentation: deposits, saves, navigation and production do not change. The equipment of a mine (below) is part of the simulation.

## One layout for both maps

`scripts/resource_grounds.gd` decides where a place is, how large it is and whether it is worked. The campaign map (`world_vegetation.gd`) and the detail map ask the same object.

- **Which tile.** Every tile picks one of its deposits by a weighted roll. Only the highest roll among its neighbours becomes a landmark, about one tile in ten to twenty.
- **Which plant.** Fruit, spices, coffee and silk follow the climate table of `MarketAccess.produce`: olives in dry land, vines in wet land, bananas under the monsoon, hazel in the cold.
- **Where in the tile.** The largest size that stays clear of water, roads, towns, cliffs, pools and other sites. A place may reach into the neighbouring tile; `over(tile)` lists every place that does.
- **Worked places.** A finished mine, quarry or plantation gets the hill or the field beside its building. The place gives way when the town needs the ground.

## Drawing

- `resource_art.gd` builds the meshes in code: hills with a natural and a cut variant, mine works for five ages, fifteen plants, a farmstead. Nothing is loaded from disk.
- `resource_ground.gdshader` paints them. Rock breaks up into scree towards the foot of a hill, so the real ground shows through and there is no outline.
- `resource_ground_view.gd` fills the batches of the campaign map and builds the places of the detail map. Each detail tile draws the part that lies inside it.
- `rock_kit.gd` holds broken rock: nine loose stones, five crags and four squared blocks, each with a light model for the distance, and the heaps they fall into. `tools/heritage/build_rocks.py` (bpy) breaks the stones and lets them fall, `tools/heritage/pack_rocks.gd` packs them, `tools/heritage/bake_rock_face.py` paints the surface. `broken_rock.gdshader` gives each mineral its colour, crusts and veins.
- `mine_ground.gd` is the layout of a mineral place in metres, in three sizes: a gentle rise of the ground, crags around a yard cut into it, stones and quarried benches. Both maps use it. `mine_map.gd` draws it enlarged on the campaign map.
- `mineral_hill.gd` draws the rise and the yard in the ground paint of the tile. `mine_works.gd` builds what the miners made, in true size and for the age of the town. Trees in the yard are felled, and a walking player goes around the crags.

## Three sizes

| | Deposit | Mine | Stock of a new deposit |
| --- | --- | --- | --- |
| Small | about 3 m wide | a hollow 10 m wide with a shaft | 5600 |
| Middling | about 6 m, one crag | a knoll 30 m wide with a gallery | 8400 |
| Large | about 9 m, two crags | a rocky hill 46 m wide with a large yard | 12600 |

`MineralSites.size_of` reads the stock: below 7000 small, up to 12000 middling, above large. Deposits of older games that all hold 8400 take the size of their tile (`tile_size`: 40, 35 and 25 of 100); their stock does not change. If the largest size finds no room beside a mine, the next smaller one is drawn.

## Equipment of a mine

`mine_gear.gd` lets a quarry, a clay pit or a mine take four parts. The inspector of the building offers those that the age and the known techniques allow. The numbers are provisional.

| Part | In a quarry | In a clay pit | Earliest age | Faster work | Material |
| --- | --- | --- | --- | --- | --- |
| Pit timbering | Scaffolding | Pit walls | Bronze | 12% | 26 wood, 6 planks |
| Shaft and windlass | Quarry crane | Clay hoist | Bronze | 15% | 22 wood, 10 planks, 6 stone |
| Cart track | Stone wagons | Barrow way | Iron | 15% | 28 wood, 18 planks |
| Drainage | Drainage ditch | Water channel | Iron, with Mine drainage | 12% | 20 planks, 24 stone |

The parts add up and act on that one building (`mineGear` in the save, applied in `lumber_production.gd`). AI towns add one part at a time, at most every 150 s, when they have two and a half times its cost and no shortage of food.

## Life

`world_life.gd` draws herds on tiles with game, gulls and leaping fish on tiles with fish, whales in deep water, migrating birds by day, smoke over worked places and cloud shadows. It follows the simulation clock and stops when the game is paused.

## Check

`tests/resource_places.gd` covers the tables, dry ground, spacing, tiles that share a place, the hill surface, and that the game state is unchanged. `tests/waterfront_and_mines.gd` covers the closed hill surface, the mine yard and the equipment.
