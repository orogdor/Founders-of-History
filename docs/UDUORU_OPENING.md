# Uduoru Pass

An opt-in 25-minute Stone Age opening, selectable from the title menu. The
ordinary New Game flow and its world generation are unchanged. The scenario
uses the real seed-12345 Uduoru valley and the same map, weather, settlement and
navigation systems as the normal game.

- **Escort caravans:** the first trader departs at 0:30. Two available workers
  can leave their regular jobs for each trip. Escort orders are set per future
  trip, so changing the order does not add workers mid-route.
- **Build watchtower:** reserve 18 wood and 8 stone immediately. The normal city
  builder carries supplies to the surveyed plot and builds the timber tower.
  The first caravan waits until trading is open, the tower is ready, and a
  worker is on duty. One guard watches the pass; it carries less cargo per
  trip but also protects the town stores.
- The nearby goblin settlement uses the existing water-dependent village
  system. In this scenario, an active patrol threatens every third caravan
  and threatens town stores every six minutes. If the nearby group has
  dispersed, run dry or been pacified, those incidents do not occur. These
  are scenario-level events, not a change to global goblin tactics.
- Cargo arrives in the actual city stock subject to market availability and
  storage limits. The scenario pauses with the game and has no separate
  speed control.
- The end-of-opening report does not end the campaign. Ordinary city play can
  continue. Uduoru has a separate autosave; manual save slots still work.

## Checks

Run the shipped-map checks with:
    godot --headless --path . -s tests/uduoru_opening.gd -- trade

Repeat for watch and risky. These enter from the title screen with the actual
seed and exercise the real labor allocator, settlement stocks and construction
workers. The clock is stepped for repeatability; this is not a claim of a
25-minute device playtest. For in-engine captures, run without --headless and
provide an output directory after the plan.
