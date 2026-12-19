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

## AI decisions and saves

Towns first try to grow around the same shore. An AI town with shipbuilding, suitable demand, materials and an available construction slot can survey an adjacent controlled coast. A busy neighbor may justify its first road. A new overflow quay normally keeps one watchkeeper after 15 idle game minutes. Incoming shipments, local fleet activity and construction can recall workers subject to the town's labor budget. Explicit staffing orders take priority. Player towns require orders for expansion.

District roads, projects and berth queues live in the campaign save. An existing untagged dock keeps its staffing policy. The road index is regenerated from controlled sections. The detail view reads the landing times to animate one local freight cart. Its arrival grants no cargo or income. The long walls protect the road through the merchant risk rules and have local collision geometry. They do not form a separately conquerable siege district.

## Reproducing the checks

Use a project imported with Godot 4.7.2. Run each check from the project root.

```sh
godot --headless --check-only -s res://scripts/main.gd
for suite in harbor_channel harbor_road harbor_access harbor_staff harbor_throughput harbor_growth maritime_harbors port_handling_view merchant_fleet coastal_buildings trade_network fishing_fleet era_trade_and_conflicts district_site_access economy_balance civic_town_growth
do
    godot --headless -s "res://tests/$suite.gd" || exit 1
done
```

The throughput fixture holds the arrival schedule and cargo constant. It measures the queue alone, verifies all 432 cargo units and repeats the two-berth run after serializing and reloading the queue. It cannot predict demand or tax income for a campaign.
