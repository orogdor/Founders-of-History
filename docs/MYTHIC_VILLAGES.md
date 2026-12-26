# Orc and goblin villages

*Rebuilt 26 December 2026: bodies, clothes, weapons, tools, buildings, movements and behaviour are the game's own.
See [The people](#the-people), [Buildings and things](#buildings-and-things) and [What they do](#what-they-do).*

A village has three dwellings, a common square, a chief's hall, a dry food
store, a material shelter, and a general workshop. In the detail view a worn path runs all the way to a surveyed freshwater
bank; the pots are set back from the waterline. House entrances and the resident schedules use the
same blueprint; the square stays open. Nomadic orcs use a larger hide tent as
their hall and become a permanent village at Bronze Age. Goblins dig burrows
under turf on dry banks and build on stilts on low wet
banks; neither village uses a cave as a home. A troll does: heaved boulders or
the roots of a fallen giant.

## Reading a settlement from above

The layouts are different plans, not a rescaled grid. Orcs use a broad
horseshoe around the meeting fire; when the map offers both wood and open
country they prefer a woodland margin. Goblins stagger houses around a shorter
service lane. The food store, material shelter and general craft bench have
separate doors.

Trodden earth (`scripts/folk_ground.gd`) follows the ground, wears each footway into it and keeps the grass away.
The plaza, seven doorways, direct store-to-workshop lane and waterside path
share the same entrance geometry as the residents. The hearth, the kettle and
everything that has been put up stand in the way of feet: residents walk round
them (`block()` in `scripts/mythic_village_trails.gd`). The route and buildings
avoid existing resource trunks, solid deposits, boulders, cliff faces, steep steps and
wet ground. A gently sloping freshwater beach may have a short terminal
footway on the **exposed** foreshore between the ordinary +5 cm navigation
margin and the visible waterline. The actor stops on dry terrain; the visual
water surface must connect to the classified lake. There is no new bridge or ford. If the original anchor is
obstructed the detail view seeks a nearby clearing on the **same world tile**,
then tries small individual parcel adjustments. This does not move the tribe
in the campaign, fell a tree or modify a save.

Water runners pause to scoop on land beside the actual water surface and carry
the load home; distance does not cause a turnaround half-way down the path.
Guard duty, sleep, raids and migration retain priority. Surveyed paths are
visual: they do not depend on watching the village to produce water. A local
reach or an adjoining source tile can be surveyed. A legacy long-distance
source, a spring with no rendered stream, or a wholly obstructed bank is not
represented by a fake water pickup. On such sites the worker stays on the
village side and the established atlas supply rule remains unchanged.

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

## The people

`scripts/folk.gd` puts a figure together from a body, clothes and a skeleton with the people's own movements.
All of it is made by `tools/mythic_assets` (see its README) and lies in `assets/mythic/people`.

* **Bodies.** Orcs are broad and heavy with tusks, goblins small with long ears and noses, trolls huge with long arms and
  mossy hide. Orc women have a body of their own; old ones are grey; children are small with a large head. Five skin tones,
  war paint and scars differ from one to the next.
* **Clothes go by people, rank and age.** Ranks are chief, shaman, warrior, hunter and hand. Stone Age orcs wear hides,
  furs and teeth; from the Bronze Age come woven cloth, scale and bronze; from the Iron Age mail and lamellar. Goblins wear
  patched cast-offs, a cooking pot for a helmet, a pack full of things. Trolls wear hides, chains and bones. Every piece is
  chosen by the resident's own number, so one looks the same after loading.
* **Weapons and shields** (`docs/WEAPONS.md` for the shapes of humans; `scripts/mythic_equipment.gd` for these) follow the
  rank and the age as well, and each family of weapons has its own stance, walk, blows and guard.
* **Women take every part in a camp.** `SISTER` in `folk.gd` gives a share of warriors, hunters, shamans and workers a
  woman's figure and clothes. The rank, the gear and the strength stay as they were.
* Fallback: the older generated models in `assets/mythic/models` are used only if a new file is missing.

## Buildings and things

`scripts/folk_camp.gd` stands the models of `assets/mythic/village` at the places of the blueprint; free places round them are filled with
what the people would have: totem, war drum, drying lines, bones, watchtower, tusk gate and palisade (orcs); lamp posts, crooked
tower, stolen cart, junk, washing, mushrooms (goblins); cauldron, tree trunks, clubs, cairns, ribs (troll). Lamps and fires
light the ground at night. Every model `<name>.glb` has a light copy `<name>_far.glb` for the distance; the campaign map
merges those copies into one mesh (`sketch()`). A new piece therefore needs both files.

## What they do

Residents follow a day plan (`scripts/mythic_village_life.gd`); how they carry themselves is in `scripts/folk_manners.gd`.
Orcs work by day, goblins and trolls by night. The guard, the craftsperson and the water
runner are assigned as before, so workshop production and the choice of the
goblin raider still follow the same duties (`trap` counts as outdoor work for
the raider, like `loot`, `sneak`, `patrol` and `carry`).

| Kind | Leaders | Work | Together |
|---|---|---|---|
| Orc | the chief looks over the work, holds council, drills, patrols; the shaman brews at the kettle, tends the grove, holds rites | chop wood, scrape hides, haul loads, march on patrol, spar with the dummy, hammer and hone | meals; in the evening the chief tells a tale, then the shaman drums and the others dance |
| Goblin | the boss counts the loot and hurries the others; the shaman brews and salvages | rummage, count, sneak from cover to cover, set traps, tinker with a stolen gadget | meals, laughter, coins |
| Troll | – | smash rocks, carry and push boulders, stomp round its ground | gnaws at its fire, stretches, scratches |

**Families** (`scripts/folk_kin.gd`): two orc women, an old one and two children; a goblin mother, an old one and three
children; a troll's cub. They cook, grind grain, wash, hang things up, carry wood, talk with each other; the old one sits on a log and tells, and the children
come to listen, chase each other, fence with sticks, practise sneaking or take something from the heap and run. They are there to be seen only:
no strength, no stores, no raids, nothing in a save. They come into view one figure a frame and rest beyond 165 m.

**Alarm** (`scripts/mythic_village_defence.gd`). When an army comes near, the families run indoors. Orcs run to a line of shields
towards the enemy, one blows the horn and they shout. Goblins start, hide behind huts, feint and lunge. A troll stands before its hearth,
roars and stamps. Blows, guards and reactions follow the weapon in hand. The rules of a raid and of a battle are unchanged.

Movements are baked by `tools/mythic_assets/moves.gd` into `assets/mythic/people/moves_<kind>.res`, 178 for orcs and for goblins, 136 for trolls; the feet follow the measured pace of
each step (`Manners.gait`). Tools are models of `assets/mythic/tools`, shown in the fist or carried by the body
(`TOOLS`, `BODY` in `scripts/mythic_creature_motion.gd`).

All of this is visual. Resources, raids and saves are unchanged.

### Movement and gaze

`scripts/mythic_villager_motion.gd` makes how residents move more natural. The day plan stays the same.

- **Pace.** Each resident has an individual pace (±12 %). They speed up from a standstill, brake before the destination, and the walk clip plays at the actual speed, so the feet do not slide.
- **Spacing.** A walking resident keeps about a metre from others instead of walking through them.
- **Pauses.** On arrival a resident stands for 0.8–2.2 s before starting work. Someone who was sitting gets up (0.7 s) before walking off.
- **Gaze around the fire.** One resident at a time is the speaker (the role changes every 5.5 s), and the listeners look at the speaker. The speaker looks at the listeners in turn.
- **Other gaze.** A walking resident sometimes glances at someone passing nearby. A resident who has just stopped looks around. During work the head stays on the task.
- **Implementation.** The neck and head are turned after the animation: in the village, the animation is advanced manually so the order is fixed. When a resident leaves village life (alert, raid, migration, death), the animation runs automatically again.

Tests: `tests/mythic_villager_motion.gd` (pace, acceleration, spacing, pauses, gaze, head turn on an orc model) and `tests/mythic_village_behaviour.gd` (a real world with an orc and a goblin village; `-- <dir>` writes pictures).

Godot regression: `godot --headless -s tests/mythic_villages.gd`; related:
`tests/mythic_world.gd`, `tests/mythic_campaign.gd`,
`tests/mythic_village_view.gd`, `tests/mythic_activity_schedule.gd` (every
activity appears in two game days and has a clip), `tests/mythic_folk.gd` (every garment, tool and
camp model exists, families live by the hour and change nothing in the game), and
`tests/mythic_activity_showcase.gd` (each clip with its tool; with an output
folder it renders `tegevused_<kind>.png`).

Additional focused checks: `tests/mythic_village_trails.gd` (dry corridors,
obstacles, parcel density and waterline) and
`tests/mythic_village_identity_view.gd -- OUTPUT_DIR 3141` (real seeded
campaign, standard atlas -> detail control; omit a display for headless
assertions, or use one to capture the village and its bank).
