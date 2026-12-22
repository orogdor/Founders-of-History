# Animals, cavalry and war machines

Presentation only: health, damage, food, speed and saves are unchanged.

## Animals

- **Models.** `assets/beasts/<species>.scn` holds 25 species: horse, ox, cow, sheep, ram, goat, pig, dog, hen, cock, wolf, fox, bear, polar bear, tiger, stag, hind, reindeer, moose, antelope, boar, bison, camel, elephant and hare. Real size in metres, nose along +Z, feet on y=0. Each has a skeleton, three levels of detail (0–16 m, 16–48 m, beyond) and layers of fur or wool that show within 11 m. The monkey, lizard, snake, walrus and seal still use the older painted meshes; `atlas_fauna.gd` turns them to +Z.
- **Coats.** `beasts.gd` picks the colour from the animal's own number: bay, black, grey, dun and pied horses, pied cows, white and dark sheep and so on. Animals of one colour share a material.
- **Movement.** `animal_motion.gd pose()` takes `idle`, `alert`, `graze`, `walk`, `pull`, `run`, `lie`, `hit`, `attack` or `death` (dogs and other paws also `sit` and `sniff`). A step lasts as long as the animal needs to cover its stride, and the trot is chosen from the real speed, so hooves do not slide. Lying down and getting up are movements of their own. Beyond 45 m poses are renewed less often.
- **Where.** Wild game and herds, hares, prey of beasts, pasture herds, plough and cart animals, yard hens, house dogs and scouts' dogs.

To rebuild: `python3 tools/beasts/build.py [species]` (needs numpy, gcc and Blender's `bpy`), then `godot --headless --path . -s tools/beasts/bake.gd [-- species]`.

## Cavalry

`cavalry.gd` cuts the painted horse out of a mounted soldier's figure and seats him on the new horse. `horse_tack.gd` measures the horse's skin and lays the harness on it: pad and cloth (early cavalry), horned saddle (Iron Age), war saddle, chanfron and a caparison in the owner's colours (knights; heavy cavalry also wears iron plates), dress saddle, holsters and bedroll (cuirassier, dragoon).

## War machines

`war_machines.gd` builds chariot, ram, siege tower, catapult, early catapult, tower bolt-thrower, field cannon, industrial artillery, machine gun, motor lorry and tank from the house builder's timber, iron, hide and cloth. Colours and badges follow the owner.

- Wheels, tank tracks and road wheels turn by the ground covered.
- The ram is drawn back and strikes; catapult arms loose, are wound down in three heaves and loaded again; the field gun rolls back and is run up; the rifled gun's barrel recoils on its cradle; the tower lowers its bridge.
- `vehicle_crew.gd` places the crew where the hands of their movements meet reins, ropes, handspikes, breech and wheel. Past 60 m plain figures in the owner's colour replace them.
- A destroyed machine settles with a wheel off (`wreck()`); chariot and cavalry horses fall.

## Check

```sh
godot --headless --path . -s tests/livestock_assets.gd
godot --headless --path . -s tests/war_machines.gd
```
