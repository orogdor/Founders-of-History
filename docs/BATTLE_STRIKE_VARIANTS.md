# Soldier strikes and hero power attacks
* Human weapon families cycle three actual rig animations per attack mode.
  The deterministic per-actor start and direction make neighbouring fighters vary.
  Mixed melee/ranged weapons select from physically compatible separate pools.
  Catapults and other machine-specific attacks retain their original animations.
* A hero alternates two basic melee hits with a power hit. Power hits rotate:
  high crush (+30%), driving diagonal (+42%), rising blow (+54%).
  The longer recovery adds 0.18 / 0.24 / 0.31 simulated seconds respectively.
  The normal damage calculation, equipment, resistance and fatigue still apply.
  The extra damage affects a hostile fighter, not walls, allied fighters or arrows.
* At contact a solo hero plants their feet and finishes turning before attacking.
  The battle view retains the actual target direction throughout the swing.
  Explicit defensive formations, movement and retreat orders remain available.
* A solo hero is not automatically pushed into a multi-person defensive formation.
* Existing saves can leave all new strike data absent; defaults preserve loading.

Checks: Launch tests/battle_strike_variants.gd in Godot 4.7.2. The packaged
battle fixture in tests/packed_battle_strikes.gd is started with the new
preview as the main PCK and the exact game PCK as its first user argument.
It checks three consecutive variants and nine simulated strikes against a
durable opponent, and loads the power clips on the actual Infantry skeleton.
