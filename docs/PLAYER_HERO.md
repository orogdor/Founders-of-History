# Playing as your hero

Found a capital, then select **Hero** or press **H** on the strategy map.
The first visit starts at the capital hall even if you have selected a different city.
Press Esc during creation to cancel. A later visit returns you to the last safe position.
The same campaign save contains the character, equipment, local reputation and journal.

## Your first trip

1. Choose a calling with the mouse or arrow keys. Use Tab to enter a name and Enter to start.
2. Select your ranged weapon with **2**. Aim at the straw guard with the right mouse button and fire with the left. Wait for the recovery indicator between shots. For melee, select **1**, close the distance and watch the range prompt.
3. Approach the hall door and press **E**. Choose gathering or hunting. You can also ask for field work without practising. Check the hall for a separate local contract.
4. For the gathering trail, use **F** at three different trees, berry bushes or outcrops. For hunting, follow wild game. Bring your report back to a friendly hall to earn the Oak pin.
5. Find two different types of workplaces or cross into another tile on foot. Report back for the Waystone. Choose which charm to wear in the pack.
6. Continue with local orders, hunting, defence and expeditions. Use Tab to track a known ruin. Examine the entrance in person. Close the book so the survey can advance, then read the inscription and choose how to settle the discovery. This choice affects the campaign.

## PC controls

| Key | In the field |
| --- | --- |
| W A S D, mouse | Move and look |
| Shift, Space, Q | Sprint, jump and dodge |
| Left mouse | Strike or shoot |
| Right mouse | Guard facing the attacker, time a parry or aim a ranged weapon |
| 1 to 4 | Initially melee, ranged, bandage and ration |
| R | Use the calling's special ability |
| E | Interact at a door, climb, survey or gather |
| F | Pick up a nearby sack or gather a resource |
| Tab | Cycle the compass target |
| I, C, K, J | Pack, skills, crafting and journal |
| T | Plan a journey to a known town or ruin |
| F1, P | Controls and pause |
| Esc | Close a page, then return to strategy |

The book pauses the simulation. In the pack, drag equipment to its slot or use Enter, double-click or right-click. Drag matching stacks together to combine them. Select an item and press a number to put it on the belt. Dropping requires confirmation. Recover dropped gear within 15 minutes of campaign time.

## Choosing a calling

All six skills are available to each calling. Spend points in **C**. Starting abilities last ten seconds and can be used again after 55 seconds.

| Calling | Starting skills | R |
| --- | --- | --- |
| Warden | Might and Guard | Hold fast adds armour and melee damage |
| Ranger | Marksmanship and Agility | Eagle eye increases ranged damage and reach |
| Wayfarer | Survival and Vigor | Second wind restores health and increases movement speed |

## Buying supplies and making equipment

Approach the entrance of a working business. Press **E**, then choose **Buy and sell**. The merchant shows the local price, how many you own and how many the business can supply. The town hall carries basic supplies. Try a smith for weapons, a tailor for clothing and armour, a hunter for hides and bows, a weaver for cloth and a market for provisions. Trade abroad requires friendly relations and an open market.

A purchase first uses pieces sold back to the town. Otherwise it takes the required finished goods or materials from public stores. The city receives your gold. A buyer pays from the same treasury and must be able to restore worn equipment for resale. Unwanted equipment must be unequipped before sale. Repairs require a suitable workshop, materials and payment. If a town cannot pay for a delivery, the contract and goods stay with you.

The pack holds personal items. Bags, purses, the capital chest, public stocks and household property are separate. A trail ration restores up to 8 health and 42 stamina before Survival bonuses. The ration stays in the bag if both are full. Bandages give much more health.

Open **K** to check skills, materials and recipe yields. Basic arrows, food, bandages and a flint knife can be made without training. Forged weapons require suitable workshops. Existing gear and wear survive an age change. Independent travellers share the item catalogue and the 18 recipes. They gather, visit shops, earn money, replace broken gear, change weapons when arrows run out and resume commissions. Inspect their pack and current activity in the hero ledger.

## Longer journeys

1. Open **T**. Select a discovered friendly town or unclaimed ruin. An open land route costs no fare. When the land route is blocked, the book checks available harbours and sea lanes.
2. Sea travel requires shipbuilding from the Bronze Age. Open ocean also requires the appropriate research and at least the medieval era. Check the departure and arrival ports, ship number, fare and travel time. Use the arrows to compare available sailings.
3. Confirm to return to the world map. Keep simulation time running. Your character covers each walking leg and waits at the port. An idle transport from your realm is reserved for one passenger booking. A waiting-list ticket allows up to three campaign minutes for a free vessel. Tides and the time needed to reach the pier can delay boarding.
4. Press **H** to see progress. You can cancel before boarding. The fare is held until safe landing and refunded when a crossing fails. A closed destination can send a ship back. Survivors of a sinking must reach the coast. After arrival press **H** to take control again.

The normal campaign save retains the ticket, reservation, ship, progress and held fare. Keep playing from that save. Heroes attached to an army use its transport instead. Each accompanying hero needs one of the six squad spaces. They cannot leave the army at sea.

## What belongs to whom

- Each campaign supports one player character from the Stone Age onward. Roaming heroes retain their own recruitment, relationships and combat orders.
- The yard pays experience for the first three successful practices per campaign day. Hunts affect local animals. Fighting an approaching bandit scout can reduce the strength of the raid. The player character operates on the detail map. Tactical army battles remain under strategy control.
- Turn contracts in at the issuing town. If it falls, recapture it or abandon the contract. The town gains trust only after delivery. A ruin gives personal experience once and directs the public reward to the realm.
- On defeat, Enter returns the hero to the capital at 60% health and costs 10% of carried gold rounded up. Gear, experience and the personal chest are retained. The brief protection on recovery ends if you attack.

## Reproducing the checks

Run from the imported Godot 4 project on a PC. Use an isolated user data directory for test campaigns.

```sh
for check in player_kit player_drops player_journey player_combat player_arms player_book_ui player_ruins \
    hero_outfitters hero_passage hero_shared_crossing hero_loadout player_travel
do
    godot --headless --script "res://tests/$check.gd" || exit 1
done
godot --headless --fixed-fps 8 --script res://tests/player_foundation.gd -- 4242
godot --headless --script res://tests/player_inventory_stress.gd -- 2101212 20000
```

The travel UI test sets up two islands, uses the book buttons to trade and board, and exercises the campaign save writer and reader at sea. The concurrent crossing test has two independent heroes and the player share one ferry in sequence.

For the following checks, use an existing save with a player town and no player character. The expedition also needs an accessible ruin. The input file is only read. The campaign test creates its own temporary save. The optional final number is the duration of the active patrol in wall-clock seconds.

```sh
godot --headless --fixed-fps 8 --script res://tests/player_campaign.gd -- "$SAVE" 300
godot --headless --fixed-fps 8 --script res://tests/player_eras.gd -- "$SAVE"
godot --headless --fixed-fps 8 --script res://tests/player_expedition.gd -- "$SAVE"
```

The era test changes the realm's unlocked age between character creations in the same town. The expedition stages the start near a border and skips the wait between survey steps. These cases test the controls, collision and game state. Fixed simulation steps give no estimate of frame rate on a gaming PC.
