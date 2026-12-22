# Household animals in towns

`scripts/town_animals.gd` adds household animals to the detail view of a human town. It is presentation only: the animals do not affect food, the economy or save games, and they cannot be eaten or traded. Whether livestock and poultry should become part of the economy is still an open decision.

- **Hens.** From the Bronze Age (chickens reached Europe in the Bronze and Iron Ages), each house has 0–3 hens in its yard (Iron Age and later, 1–4). The hens walk a few steps, peck and stop. If a person (worker, resident or builder) comes within 2.2 m, they run off flapping their wings but stay near their own yard. At night (21:00–06:00) they are in the coop and not shown.
- **Dogs.** In every era, about one house in three has a dog. It lies in front of the door. When someone passes within 3.5 m, the dog gets up, sits and watches them. Now and then it trots round the yard sniffing and returns to the door. The model is the same dog that follows the scout (`scripts/scout_dog.gd`); see [Animals, cavalry and war machines](ANIMALS_AND_WAR_MACHINES.md).
- **Where the yard is.** The yard is a free navigation cell 5–7.5 m from the house that is not a worn street, chosen as far from the door as possible. Without free land there are no hens.
- **Cost.** Animals more than 55 m from the camera are neither updated nor shown. Animals are created again only when the town's houses change.

## Check

```sh
godot --headless --path . -s tests/town_animals.gd -- <save.json>
godot --path . --resolution 1600x900 -s tests/town_animals.gd -- <save.json> <picture dir>
```

The test opens the player's town from a save and checks the following:

- There are hens and dogs.
- Hens are on open land.
- A hen runs from a person standing next to it.
- A dog looks at a passer-by.
- Hens are inside at night.

`tests/street_usage.gd -- <save.json> [seconds]` measures how much of the walking happens on worn streets and how far building doors are from the nearest street.
