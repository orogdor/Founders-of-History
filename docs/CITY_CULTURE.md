# City culture (first playable slice)

Culture strength belongs to a city. The city overview separates permanent stories and legends, staffed venues and temporary events. A first founding, growth to eight residents, bridge, defended raid, fair and accepted fair delivery each count once. Unstaffed, disabled or lost venues do not count. Duplicate venues of one type do not multiply their points. Active libraries and guildhalls can contribute alongside the new Stone Age Story Circle and Iron Age Theater. An open-air theater gains a stage canopy from the Renaissance onward.

A theater can stage an actual recorded story. A performance costs 4 gold, lasts four game minutes and adds 6 temporary culture strength while staffed. The market can open a three-minute fair for 2 bread while keeping one minute of bread for residents. The fair boosts culture without requiring any external customer. Both actions have separate cooldowns, advance in the ordinary simulation and save with the city.

Where a staffed tailor and a discovered solvent trade village with a land route are available from the Bronze Age, the fair can create one order for ten wool garments. Residents come first by default. The city overview offers a switch to work on the export instead. The order uses the local workshop's actual labor and a frozen bill of materials, including wool cloth. It does not remove any outfit already worn by a resident. Collection is modeled as a transaction, not shown as a moving merchant. No materials or gold transfer until the buyer is reachable and can pay from the village's real reserves. Expired orders release the tailor without charging materials. Only one order per city can be open at a time.

Beyond the three founding points, each point adds 0.5 percentage points to growth progress, capped at +20%. Culture cannot bypass the existing food, water, and housing checks. The panel separates last applied growth from the current potential. The system uses serializable city state and no independent camera or UI tick. It does not add faith, cultural borders, a touring troupe, or new national policies.

Headless regression: `godot --headless --path . -s tests/city_culture.gd`.
