# Beast life around the lair

`scripts/mythic_beast_life.gd` gives the wild mythic creatures a daily life near their lair in the detail view. Orcs, goblins and trolls are not covered here: their village life is in `docs/MYTHIC_VILLAGES.md`.

This is presentation only:

- The simulation's sites, raids, alerts and attacks work exactly as before. While a lair is alerted, attacking, migrating or fleeing, the old behaviour is shown.
- The prey (a hare; a small goat herd for the dragon) exists only in the view. It does not take anything from the game's wildlife stocks. Monsters actually hunting the game's animals would be a balance rule, and that decision is still open.
- Every activity follows from the game clock (one game hour is one game minute, as in the villages). Because of this, the same moment always looks the same, and saving and loading change nothing.

| Creature | Day | Night |
| --- | --- | --- |
| Wolf | The pack rests in front of the den, lying down. One wolf keeps watch and the watch changes every 2 minutes; young wolves chase each other; others groom. | The pack hunts. Each hunt is a sequence: leave the den, stalk low, chase a hare, then either catch it or let it escape (about one hunt in three fails). After a catch the pack eats it. Then the pack walks home, howls and lies down. A hunt starts only in a cycle that began at night, and it is finished even after dawn. |
| Griffin, harpy | The creature leaves the nest, circles high and dives at a hare. It either catches it (about three dives in four) or the hare runs away. A catch is carried to the nest and eaten. Between flights it preens, keeps watch or looks around. A flight that has started is always finished at the nest. | Sleeps at the nest (the griffin lies down). |
| Unicorn, forest spirit | Moves slowly from place to place as a herd. At each place it grazes or tends the plants, sometimes raising its head to listen. | The unicorn lies down. When it moves to the next place, it walks slowly. |
| Bog beast | Waits motionless and creeps closer. When a hare comes to drink, it lunges at it. Sometimes the hare escapes. A bog beast may move over wet ground. | Same as day. |
| Dragon | Sleeps on the hoard, then wakes and looks around. It walks around the hoard and roars a flame at the sky. Then it flies freely over its territory in a figure eight at about 24 m, rising and falling. In most flights it hunts a herd of three goats grazing on dry open ground 30–45 m from the hoard. It turns in from the side, swoops lower and dives. It then either grabs a goat or misses it (about one hunt in three fails); the herd scatters either way. After a catch it flies the goat back in its claws and eats it beside the hoard. After a miss it lands, keeps watch and goes back to sleep. A cycle takes 7 minutes; a cycle that starts between 22:00 and 05:00 is slept through. | Same as day. |
| Stone gargoyle | Sleeps for a long time. Then it wakes, looks around, takes a few steps and lies back down. | Same as day. |

Routes stay on dry land inside the tile, using `Terrain.dry_ground` and `contains_local`. Before each hunt, the wolf pack checks 8 directions until the whole route is dry. If no direction works, the pack rests.

Prey grazes and flees. A flying hunter carries its catch in its claws (`carried`), and the catch lies on the ground while it is eaten (`carcass`).

New creature clips are made in `mythic_world.gd` (`prepare_creature_clips`) from each model's own clips:

- `feed`: eating at the prey (wolf, griffin, harpy, bog beast, dragon).
- `howl`: the wolf howls.
- `rest`: four-legged creatures lie down. The model's own `sleep` clip only lowers the head. A unicorn folds its front legs under its body.
- `forage`: preening for the harpy, tending plants for the forest spirit.

## Checks

```sh
godot --headless --path . -s tests/mythic_beast_life.gd
godot --headless --path . -s tests/mythic_beast_view.gd
godot --path . --resolution 1600x900 -s tests/mythic_beast_life.gd -- out/beasts
godot --path . --resolution 1600x900 -s tests/mythic_beast_view.gd -- out/beasts
```

`mythic_beast_life` runs each creature's plan over two game days and checks the following:

- Movement is continuous (at most 4.5 m per 0.25 s step).
- Every clip the plan uses exists on the model.
- Wolves, griffins, harpies, bog beasts and dragons sometimes catch their prey and sometimes miss it.
- Wolves never start a hunt during the day.
- A wolf never enters water.

`mythic_beast_view` creates a world and opens real lairs through the player's map selection, then advances the game clock. It checks that wolves, griffins, harpies, a dragon, a unicorn and a bog beast actually move away from the lair, that the flying creatures take off, and that the prey appears and disappears. The dragon is followed for 4.7 minutes so that its whole flight and hunt are covered.
