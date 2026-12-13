# Faith: city traditions

Faith belongs to a city, not its ruler or a named hero. Its first choice comes from **Nature**, **Ancestors**, **Oaths** and **Stars**. Each later fork offers two alternatives. Confirming one spends the displayed amount once and closes the other path in this city only. A second city may follow a different tradition. Learning remains a separate national pool.

## Pace and decisions

| Tier | Earliest era | Faith price | Choices in the catalogue |
|---|---|---:|---:|
| Origin | Stone | 6 | 4 |
| Practice | Stone | 14 | 8 |
| Institution | Bronze | 24 | 16 |
| Tradition or gift | Bronze | 44 | 32 |
| Legacy | Iron | 66 | 40 |

There are 100 advances, not 100 purchases in a single city. Each of the four trees has 25 nodes and 13 endings. Twelve traditions end at a hero gift at tier 4; the other twenty tier-4 choices lead to two alternative Iron Age legacies each. A hero route therefore trades its later civic choice for earlier hero magic. Magic is never a troop type.

For example, Nature → River Spirit → Fishing Village Pact → Water Keeper earns **+8% food work, +15% fishing, +15% wells and +7% arrival progress**, plus accelerated recovery for a hero from this city if a place of worship is operational. The fishing workplace receives the food and fishing effects additively (+23%). High Water Festival instead of Water Keeper keeps two Iron Age choices open. These are passive work rates, not free stock, a new well, or a new resident.

### Earning Faith

The following starting values are tunable. Each active game minute gives an inhabited city 0.50 Faith plus 0.10 per occupied home, at most six homes. The hall houses its first four people. Only homes that can actually house residents count. An ongoing fair or performance at an operating, staffed venue adds 0.25, never twice. A ready, intact and enabled Standing Stones site adds 0.75, a Sun Shrine 1.00, a Hall of Scribes 1.25. Count a given worship venue type once city-wide, including districts. They do not consume permanent workshop labour. No hero or special building is required to begin.

The city can bank 99 points. Accrual stops when the path ends or the bank is full. A completed path retains its passive benefits. The HUD reads state; only the campaign clock advances it, including off camera. Research pause does not pause city life; game pause does. Rival cities can spend earned Faith at the same costs and era gates. Team 0 never chooses automatically.

## Simulation boundaries

- Bonuses from different selected nodes add within each category. Caps are 25% learning, 15% ordinary troop damage, 20% each for the other categories, 32% combined for food plus fishing. The actual highest possible addition on current paths can be lower.
- Food speeds berry gathering, hunting, fishing, farming and selected processing. Workshop bonuses cover the production chain in `CRAFT_WORK`. Inputs, material transport, storage limits and staff checks still apply. Wells, woodcutters and quarries have separate modifiers. District workplaces read the parent's path.
- Construction modifies work at the site, in both standalone and district builders. It cannot place a building or spend construction materials. Arrival progress is only earned with food, water and room. Faith adds no housing orders.
- Learning scales that city's contribution before cities are summed. It does not reduce costs, bypass a prerequisite or alter an era lock.
- Training accelerates actual land drills, not ship construction, kit fitting or movement. Field and garrison troops get a non-magical hometown bonus to tactical damage when their original city remains on their side. The current battle snapshots this once; existing battles keep their state. The modifier never multiplies campaign hit points or army experience.
- The twelve magical endings share four school mechanics and have different passive bonuses. The gift is checked against an active, era-legal place of worship in that city or its districts, and a real member of the roaming hero roster. Inactive, ruined, captured or virtual buildings cannot provide it. Activation never requires a hero to found the city or choose the path.
- Nature: a defeated hero from this city recovers in 120 seconds instead of 180. Ancestors: an actual completed local commission or successfully defended local raid grants the hero 25% more XP, rounded once, under the existing XP cap and receipt. Oaths: the hero must actually reach the local interception; one ward adds one cover, respecting the existing cap of six and excluding organized capital assaults. Stars: when joining a battle, a hero from this city deals 10% more personal damage (existing ×2.4 total cap); this does not change escorts or equipment.

## Save and verification

`city.faithV1` stores a path of stable IDs and an unspent balance. A short elapsed-time accumulator is kept alongside the normal campaign clocks. Legacy saves are neutral on load. Rebuild effects from the longest valid parent-first path; never load a second set of multipliers from the save. The English catalogue lives in `data/faith_tree.json`, with localized names, lore and effect text under the `FaithTree` translation context.

Run with Godot 4.7.2 after project import:

```sh
godot --headless --path . -s tests/faith_rules.gd
godot --headless --path . -s tests/faith_integration.gd
godot --headless --path . -s tests/roaming_heroes.gd
godot --headless --path . -s tests/hero_progression.gd
godot --headless --path . -s tests/hero_commission_pack.gd
godot --headless --path . -s tests/city_culture.gd
```

The first suite traverses every choice and both sides of each fork, checks serialization, source eligibility, localization and neutral old saves. The second uses real workplace, building, education, growth, training, campaign encounter and raid systems. Neither suite substitutes for long-run balancing of all routes.
