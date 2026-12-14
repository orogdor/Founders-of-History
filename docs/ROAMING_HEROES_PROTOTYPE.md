# Roaming heroes prototype

This is a balancing prototype, not an agreed design for later eras. At Bronze Age, up to two independently travelling heroes emerge from different settlements and follow the existing world land routes. A hero scouts when unoccupied and can recognize an existing bandit raid near a town or an affiliated settlement. Heroes cannot reinforce organized capital assaults. Equivalent nearby incidents favor towns that previously provided help.

An ordinary low-pressure raid can be supported autonomously. For greater pressure, the player receives a non-modal notice with three choices: deliver four bread, commission the hero for the quoted fee, or decline. The hero collects provisions or payment in person before travelling to the raid's destination. Stock is rechecked on arrival, and a declined or expired request has no relationship penalty. Actual supplies raise the hero's loyalty to that settlement, lowering the next commission from twenty to fifteen to ten gold. A protector can volunteer against moderately stronger threats. The hero's limited defensive strength only applies once they reach the raid target.

Loyalty, route, request state and read status persist in the existing game save. Only player-owned towns receive actionable notifications; an AI town can provide supplies if available. The character is represented on the explored world map. Dedicated detail-view animations, military assistance orders, wolf and monster incidents, and campaign balancing are outside this first prototype.

Run the simulation and notice interaction checks with Godot:
- `godot --headless --path . -s tests/roaming_heroes.gd`
- `godot --headless --path . -s tests/roaming_heroes_ui.gd`
