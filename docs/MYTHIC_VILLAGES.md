# Orc and goblin villages

A village has three dwellings, a common square, a chief's hall, a dry food
store, a material shelter, and a general workshop. A bucket cache marks the
direction of freshwater. House entrances and the resident schedules use the
same blueprint; the square stays open. Nomadic orcs use a larger hide tent as
their hall and become a permanent village at Bronze Age. Goblins reuse the
sod-roof prototype on dry banks and use the stilt-house version on low wet
banks; neither village uses a cave as a home.

## Water and supplies

* New sites and the destination of an orc migration are eligible only on
  walkable land adjoining a freshwater bank. New settlements are displaced
  toward that bank within their tile. Saltwater is not a water source.
* Rivers (including streams), inland lakes and flagged springs count. Lakes use
  the atlas's bounded, enclosed water-body rule. The water search follows
  walkable land to a shore; it does not route over mountains or through water.
* Existing saves keep their villages, discoveries, residents and loot. They
  may fetch from a bank up to three walkable tiles away; a village without a
  route lives on its initial stored water and can run out. No new wells appear.
* The water reserve is consumed by living members. A dry workshop does not
  produce tools, wounded orcs no longer heal from supplies and goblins do not
  leave on fresh raids. In-progress raids can still finish. The workshop spends
  wood to make a bounded local stock of everyday tools, separate from techniques
  that goblins only learn by successfully returning with stolen samples.
* The creature atlas reports water, food/timber and tools; no kingdom's stocks
  or construction lists are used to store tribal goods.

Godot regression: `godot --headless -s tests/mythic_villages.gd`; related:
`tests/mythic_world.gd`, `tests/mythic_campaign.gd`, and
`tests/mythic_village_view.gd`.
