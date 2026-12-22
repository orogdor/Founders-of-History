# Living atlas

New, randomly generated campaigns carry `ecologyVersion = 1`. The landscape version stays at 2. A campaign without the ecology flag retains its original seed reconstruction, deposits, wildlife and landmarks. This includes the fixed Uduoru scenario. Never infer the ecology version from the landscape version.

## Map and detail views

The generation worker deepens narrow cold inlets outside starting plateaus, runs drainage, then classifies terrain and names connected regions. World and detail renderers share the same coordinates for each natural feature. Local roads and buildings take precedence over scenery. Features that would obstruct the view of a settlement or a river are omitted. These are landscape meshes, not new collision volumes. Glaciers mark cold uplands and do not simulate moving ice.

Open an explored tile to see the region, resources and current weather event. Known regions also appear in diplomacy tooltips. Explore a marked site with an explorer or settler, then collect the find or preserve the site. Site IDs and resolutions remain in the campaign's landmark records. Some sites represent natural history rather than a ruined structure.

## Economic effects

| Condition | Effect |
| --- | --- |
| Spring high water in a marsh or delta | Movement speed ×0.72. Crops here and by rivers grow at ×0.86. Existing bridge and ford rules still apply. |
| Summer on alluvial soil | Crop growth ×1.08. |
| Dry summer outside an oasis | Crop growth ×0.79 and water demand increases by 0.06 per person per minute. |
| Volcanic ash | During a four-minute eruption, adjacent land has ×0.72 crop growth and ×0.74 movement speed. |
| Coral reef | A ship takes 3.6 seconds to enter the tile. The normal interval is 3 seconds. |
| Alluvial gold | Each unit of ore delivered yields 0.075 gold. |
| Amber coast | Each unit of quarried stone delivered yields 0.035 amber. |
| Coastal salt | Locally bartered for 0.045 gold per unit of quarried stone delivered. |
| Bog iron | Existing ore mines can exploit the deposit. |

These numbers are initial balance settings. The crop factor applies to the result of the existing Vulkan or CPU work batch, including districts founded later in the same update. Associated minerals follow the original cargo's ownership and taxes. Only unloaded amounts count.

## Ecology and rendering

Herd growth and predation use saved game-resource quantities. In summer and winter up to 18% of herd capacity may move to another simulated tile towards the pole or equator respectively. The adjoining tile must already support the species and have spare capacity. A seasonal transfer conserves total stock. Detailed navigation and tracks run near the camera. Distant surveyed wilderness updates in small batches. City districts keep their existing production updates.

The world renderer batches features by mesh and chunk. The detail camera gets higher resolution shapes and painted materials. The climate field uses the spare alpha channel of the existing coastal texture. Seasonal shading and volcanic plumes use simulation time. Surface ice is visual and grants no crossing permission. Battle debris fades over one season. Excavation rims follow finite deposit depletion without modifying the navigation height field.

## Verification

Run `godot --headless -s tests/living_atlas.gd` from the Godot project. This covers seed determinism, climate and feeding, starting supplies, survey serialization, travel, crop batches, herd transfers, wildlife models and the shared landscape mesh library. For rendered checks use the existing terrain, water and weather tests with a graphics driver. When changing seed reconstruction, compare the pre-change landscape checksum and run a full save and reload of a new campaign.

## Art and mesh generation

The game uses the compressed meshes in `assets/living_atlas`. No copy of Blender is required to play. There are 18 wildlife species, 18 landscape and discovery models, and 18 separate lightweight silhouettes for the world map. Most wildlife is now drawn with the animals of [Animals, cavalry and war machines](ANIMALS_AND_WAR_MACHINES.md); of these meshes the game still shows the monkey, lizard, snake, walrus and seal.

The source is in `tools/atlas_art`. To regenerate, run the following commands at the project root using Blender 4.3.2 and Godot 4.7.2. Choose a dedicated output folder outside the Godot project. The Blender command creates the editable scene and one GLB per mesh. The Godot command replaces the baked resources.

```sh
blender -b --factory-startup --python-exit-code 1 --python tools/atlas_art/build.py -- ../atlas-output
godot --headless -s tools/atlas_art/bake.gd -- "$PWD/../atlas-output/glb"
godot --headless -s tests/atlas_models.gd
godot --headless -s tests/living_atlas.gd
```

Author in gameplay coordinates, with +Y up, animals facing +X and entrances facing +Z. Wildlife scale is the approximate length from nose to rump in metres. Roots at ground level allow the same placement on adjoining detail tiles. Terrain models have buried skirts for uneven ground. Each asset has a single indexed surface with vertex colour and baked contact shading. The importer adds distance-based levels of detail to the full meshes. The game applies the paint and movement shaders at load time. Gait and seasonal effects are driven by simulation time.
