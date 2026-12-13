# Founders: named roaming heroes and field battles

From Bronze onward a town can produce a named wanderer. Existing notice
requests and town-specific loyalty continue to work. A hero from your town,
or one who remembers previous aid, can escort a selected player army when
both are on the same tile and the hero is not on another assignment. The
**Heroes** ledger is next to a town's notice board. A hero can be released;
they go back to travelling on their own. An injured, downed hero returns
to recovery, not to the next battle immediately.

A field encounter adds exactly one separate controllable person for each
accompanying hero, without manufacturing a new permanent squad or
granting bonus army experience. Hero XP is awarded once per successful
mission or resolved battle win. A normal small victory gives 50 XP, two
reach level 2, and the initial progression stops at level 10. Gear
quality grades I–IV improve from milestones, starting with the weapon
at 50 XP. Level and actual weapon quality affect the individual's attack;
helmet, armour and shield ratings affect their health/protection.
Cosmetic metal tint, rims, braid, emblems and horns do not add combat
strength. The default troop outfit is visibly subdued unless the player
chooses or authors another kit.

A hero's age does not rollback with their original home: when a friendly
town has reached a later age, a level-2 hero in that town can refit for
three units of the appropriate resource. They keep XP and quality; their
previous authored kit is stored separately from the active one. Normal
army research and campaign age limits are unchanged. Stone-age hero and
later shapes shown in a preview are not an earlier or later campaign
unlock.

Validation: `tests/hero_progression.gd` covers rewards, equipment grades,
a stock simulation duel, and raid mission outcomes. `tests/hero_campaign_battle.gd`
starts a new seeded campaign and uses the actual ledger, army encounters
and post-battle save model. It stages armies after advancing the generated
test map to Iron Age, rather than pretending to be a completed live playthrough.
Give it a destination directory after `--` to capture actual game frames
from the field encounter (rendering display required).
