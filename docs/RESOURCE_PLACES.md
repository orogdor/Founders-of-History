# Resource places and life on the campaign map

Mineral hills, quarries and land where one valuable plant grows in plenty. They are presentation: deposits, saves, navigation and production do not change.

## One layout for both maps

`scripts/resource_grounds.gd` decides where a place is, how large it is and whether it is worked. The campaign map (`world_vegetation.gd`) and the detail map ask the same object.

- **Which tile.** Every tile picks one of its deposits by a weighted roll. Only the highest roll among its neighbours becomes a landmark, about one tile in ten to twenty.
- **Which plant.** Fruit, spices, coffee and silk follow the climate table of `MarketAccess.produce`: olives in dry land, vines in wet land, bananas under the monsoon, hazel in the cold.
- **Where in the tile.** The largest size that stays clear of water, roads, towns, cliffs, pools and other sites. A place may reach into the neighbouring tile; `over(tile)` lists every place that does.
- **Worked places.** A finished mine, quarry or plantation gets the hill or the field beside its building. The place gives way when the town needs the ground.

## Drawing

- `resource_art.gd` builds the meshes in code: hills with a natural and a cut variant, mine works for five ages, fifteen plants, a farmstead. Nothing is loaded from disk.
- `resource_ground.gdshader` paints them. Rock breaks up into scree towards the foot of a hill, so the real ground shows through and there is no outline.
- `resource_ground_view.gd` fills the batches of the campaign map and fits the meshes to the ground in the detail map. Each detail tile draws the part that lies inside it.
- `DetailView.display_height` includes the hill, so trees, people, buildings, clicks and a walking player use its surface.

## Life

`world_life.gd` draws herds on tiles with game, gulls and leaping fish on tiles with fish, whales in deep water, migrating birds by day, smoke over worked places and cloud shadows. It follows the simulation clock and stops when the game is paused.

## Check

`tests/resource_places.gd` covers the tables, dry ground, spacing, tiles that share a place, the hill surface, and that the game state is unchanged.
