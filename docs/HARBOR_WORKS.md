# Harbors and inland connections

This is an implementation note for the trade and fishing rules in section 7 of the game design. The numerical values below are tuning choices. The long walls draw inspiration from the connection between Corinth and Lechaion. Other cities and periods use the same simplified simulation.

## Building a working port

Start with a dock. It can receive goods by itself. Buy the optional harbor office for staffed handling and duty collection. Build the shipyard separately to launch new ships. Select a dock in the detail view to check its depth, queue, condition and construction options.

| Earliest age | Project | Prerequisites | Material and time |
| --- | --- | --- | --- |
| Bronze | Mark fairway | Office and a surveyed sea approach | 6 wood, 3 planks, 50 s |
| Bronze | Harbor road | District office and cargo yard with a continuous route through the home town's territory | 2 wood, 5 stone, 32 s per section |
| Iron | Deepen turning basin | Marked approach and cargo yard | 8 wood, 10 planks, 22 stone, 120 s |
| Iron | Fortify harbor road | Completed harbor road | 3 planks, 16 stone, 62 s per section |

Materials come from the parent town when an order is accepted. A siege, a missing crew or a lost crossing pauses road construction. Completed sections can carry traffic while the rest are under construction. Road guards protect friendly merchants only while the link has staff and is open. A gate and its harbor share a single visit for tax purposes.

The survey samples nearby terrain on both sides of tile boundaries. The simplified tide changes *navigable depth* at sea. It leaves river levels and the rendered shoreline unchanged. A ship that can enter at high water may wait offshore. A ship already unloading can finish as the tide falls. Markers cut mooring time from 2.4 to 1.2 seconds. A deepened basin adds 0.8 m of clearance and cuts mooring to 0.6 seconds. Maintenance still matters after construction.

## Drawing the waterfront

`waterfront.gd` holds the rules, `harbor_builder.gd` the player's drawing tool, `waterfront_models.gd` and `harbor_kit.gd` the models. All numbers are provisional.

| Structure | Earliest age | Technology | Material and time | Effect |
| --- | --- | --- | --- | --- |
| Quay, per 8 m section | Bronze | Shipbuilding | 8 wood, 12 stone, 18 s | Ships lie alongside. Unloads 25% faster per worker than a dock, +0.6 m of depth |
| Harbor crane | Bronze | Shipbuilding | 28 wood, 14 planks, 40 s | Works for every berth within 15 m, the same lift as a dock hoist |
| Breakwater, per 8 m section | Iron | Masonry | 18 stone, 2 wood, 22 s | Keeps up to 72% of the wave damage from berths within 75 m behind it |
| Lighthouse | Iron | Harbour beacons | 70 stone, 18 wood, 8 planks, 90 s | Sees six tiles of sea. Every berth of the harbor gets the short mooring time of a marked fairway |

- A stroke follows the water's edge and is cut into straight runs that stray at most 2.6 m from it. One stroke places up to ten sections. The front must reach the sea, the back must rest on the shore, and dry ground must lie behind it. Cliffs, other buildings and the approach of a berth stay free.
- A berth needs a straight run as long as the ships of the age (12 m in the Bronze Age, 31 m in the Modern Age) with no jetty in front. Sections of one berth share its queue. The sea bed in front of a quay is deepened in the drawn water as well.
- A breakwater may reach 34 m into the neighboring *water* tile. The shelter of a berth follows from the directions of open sea that the breakwater covers.
- Porters of the harbor office serve the quays too. A crane moves cargo before porters arrive.
- `coastal_placement.gd` accepts a dock whose first dry ground (0.07 above the sea) lies up to 44 m inland and lays a plankway to it. A survey of 154 coast tiles found a place for a dock on 153, against 99 before.
- `shore_repair.gd` checks the jetties of a loaded game once. A jetty whose head no longer reaches the sea moves to the nearest free beach of its tile and keeps its office, fittings and crew. Its breakwater arm, channel and wear are surveyed again. Raise `SHORE` when the shape of the coast changes.

## AI decisions and saves

Towns first try to grow around the same shore. An AI town with shipbuilding, suitable demand, materials and an available construction slot can survey an adjacent controlled coast. A busy neighbor may justify its first road. A new overflow quay normally keeps one watchkeeper after 15 idle game minutes. Incoming shipments, local fleet activity and construction can recall workers subject to the town's labor budget. Explicit staffing orders take priority. Player towns require orders for expansion.

District roads, projects and berth queues live in the campaign save. An existing untagged dock keeps its staffing policy. The road index is regenerated from controlled sections. The detail view reads the landing times to animate one local freight cart. Its arrival grants no cargo or income. The long walls protect the road through the merchant risk rules and have local collision geometry. They do not form a separately conquerable siege district.

## Reproducing the checks

Use a project imported with Godot 4.7.2. Run each check from the project root.

```sh
godot --headless --check-only -s res://scripts/main.gd
for suite in waterfront_and_mines harbor_channel harbor_road harbor_access harbor_staff harbor_throughput harbor_growth maritime_harbors port_handling_view merchant_fleet coastal_buildings trade_network fishing_fleet era_trade_and_conflicts district_site_access economy_balance civic_town_growth
do
    godot --headless -s "res://tests/$suite.gd" || exit 1
done
```

The throughput fixture holds the arrival schedule and cargo constant. It measures the queue alone, verifies all 432 cargo units and repeats the two-berth run after serializing and reloading the queue. It cannot predict demand or tax income for a campaign.
