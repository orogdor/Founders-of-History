# Town growth, households and economy

This revision reviews every building definition in `data/economy.json`, including era-specific workshops, food chains, housing and fortifications. `BUILDING_BALANCE.csv.txt` lists the original and revised prices, nominal construction times, jobs, inputs and outputs (the text suffix prevents Godot from importing this documentation as translations). Output rates are theoretical production per 60 game seconds at full staffing, before hauling, access, weather, happiness, research and resource availability. They are not promised warehouse delivery rates.

## Population and needs

The communal starting house supports four people; each ordinary home adds four places and an upgraded home adds six. Previously homes added only 1.5 places and the household consumption loop did not feed all upgraded or excess occupants. Shared occupancy now governs demographic consumption, resident homes and shoppers. Every inhabitant consumes 0.6 meal equivalents and 0.45 water per game minute, including people awaiting a home. Empty homes do not reserve food indefinitely. Household movement displays this consumption; it does not deduct meals a second time.

Food, water and housing shortages have separate state. Population grows gradually while supplied, with market variety, reserves and happiness influencing the rate. Recruited two-person founding groups remain two people, and shortage cannot create a free third inhabitant. Starting nomadic groups retain their original population. Wells add storage so a growing town can accumulate its drinking-water reserve.

Luxury goods were already present in the Godot port and affected production. This revision adds an explicit 0–100 happiness score, gradual adjustment, demographic effects and city-overview diagnostics. Food and water security, housing, diet, luxury, employment and staffed services contribute; luxury cannot erase hunger or thirst. Food forecasts use nutritional value, so coffee and spices cannot substitute for full meals.

The initial three-person party carries 44 bread. Recruited settlers keep their own cargo rules. Towns with work shifts build up a food target during the day to cover 15 hours after closing and the first hour of deliveries. At night, growth waits if the remaining food cannot support one more resident until deliveries resume. The town keeps its growth progress. Rival towns consider additional cellars as their population outgrows the existing stores.

## Work and production

Workplace production follows its assigned fraction of actual labor. Spreading one worker over many empty workshops no longer creates extra output. Completed construction does not retain phantom workers. Residents are assigned to genuine staffed jobs, including gathering and construction, or remain idle. Food and water shortages give essential production priority over optional building work. Food-production research now affects real food resource IDs.

On normal difficulty, the AI uses the same production-time multiplier as the player. Easy and hard retain explicit 0.8 and 1.1 AI modifiers. The AI no longer consumes at full speed while all its normal production silently runs at 0.8 speed and basic work at 0.75 speed.

Labor planning counts incoming goods across districts and releases workers when stores have no room. A gathering party keeps excess produce until there is space to unload. Basic gathering still requires real resources, travel and working time. Sawmills and stonecutters preserve raw construction stock once they have enough processed goods, subject to research orders and privately owned inputs. Rival towns allow for one basic house of wood and stone when recruiting settlers.

A construction site reserves materials once. Builders subtract active loads from the amount available to collect at the depot. A delivery reduces the remaining amount only when it reaches the site. Excess claims in older saves release builders for other work without changing the original cost.

## Home plots and slopes

Only the player can offer new home plots in player towns and districts. Loading an older game withdraws unclaimed housing plots marked as automatically issued. Manually offered land, existing titles, ongoing construction and the separate permission to extend a home remain intact. Rival towns can still survey their own land.

The movable home plot follows usable dry land around its anchor. Neighbouring lots, buildings, established roads and entrances to gates and towers constrain its shape. The preview and publication use the same survey. Explicitly drawn boundaries stay as drawn. A household still needs funds and a viable house plan.

On slopes, masonry follows the entire courtyard boundary, including recesses. The highest terrain point inside or along the boundary sets a common level for the house, yard, paths, furnishings and fence. The gate or entrance path opens directly onto a level stone landing. Stone steps descend along the retaining wall, turning to the other side when a corner or neighbouring entrance limits space. Plans without a courtyard retain support at the house walls and steps at the doors. Residents and the first-person view use the same walking surfaces, including during construction. The existing steepness limits still apply.

Selecting an explored neighbouring tile of the active town during placement moves the preview there. Confirm the site on that tile to place the building. Panning across the boundary retains the tool and orientation. County limits, material costs, prerequisites and ownership still apply. A hand-drawn plot stays within its tile.

## Settlement composition

AI housing uses actual capacity and a small growth reserve. Production duplicates need adequate staffing; optional workshops, services, military facilities and expansion depend on settlement size, supplies and labor. Necessary construction chains, including clay for Roman houses, remain available to young settlements. Essential education successors remain available even when older schools exist.

New plots favor street frontage, neighboring houses and the existing core. Later courtyard-house rows have room for their yards. House entrances face a street or village center; automatic Roman housing still prefers the medium design when it can be afforded and fitted. Wild vegetation is cleared from automatic courtyards. Existing saved buildings are not relocated or demolished to manufacture a prettier screenshot.

Fortifications preserve supplies and materials for essential homes, water and food buildings. New walls and upgrades retain at least 2.5 meal equivalents and 1.5 water units per resident; actual breach repairs use lower thresholds of 1.25 meals and one water unit per resident. Walls, gates, cliffs and agricultural separation retain their geometric checks. Streets account for accumulated traffic between sampled updates so small-settlement footpaths can survive normal decay. Their connected, sparse door-to-door network keeps established connections during growth and permits only occasional useful short loops. Routing favors existing paths. Early local paths use unkerbed earth; constructed world roads retain their era-specific surfaces.

Field clearing covers the full agricultural plot, including existing saved fields. Forestry and natural regrowth respect the entire field; permanently cleared resources cannot return through stale respawn timers. Peaceful village views clear vegetation from buildings and fields before rendering, without changing global resource stocks. Decorative pools are omitted only where their actual irregular bank intersects buildings, fields or worn streets; countryside pools, rivers and coasts remain.

Peaceful village landmarks use stable street/green layouts with service yards and small agricultural plots outside their inhabited core. These landmarks still have lightweight subsistence routines; they do not have the full city warehouse, production, luxury and demographic economy. AI-founded small settlements do use the full city economy.

## Validation and limits

Focused suites cover economic quantities, labor conservation, all-building catalogue consistency, nutrition, happiness, household cargo, saved residents, obsolete routes, AI development gates, wall budgets, frontage and village overlap. Existing construction, city-layout, wall, merchant and navigation regressions are retained. Native playtests use ordinary stocks and starting rules rather than grants of resources or completed construction.

The balance is a playable model, not an assertion that game units equal historical kilograms, money or households. A finite set of seeds and scenarios does not prove that every possible map or all seven eras are perfectly balanced. Existing sprawling towns keep their old built fabric; the new growth policy governs subsequent decisions and newly founded settlements.
