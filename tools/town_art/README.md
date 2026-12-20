# Town life

Open **Build → Town life** in the detailed view of a player's town or one of its districts. The second medallion shows the gathering place of the current age. Each card shows what the item costs at that time. The town pays from the same public stock in every district.

* Choose a spot with the mouse, or tap to preview and confirm on a touchscreen. Rotate a point item with **R** or the rotation button.
* For a street or a fence choose a start and an end, 1–36 m apart. Continue from the last point or choose **New line**. Roads can cross. A fence blocks movement, so leave a way through. Gates need an open approach.
* **Esc** or right click cancels the current preview or line. Use **Remove** and then confirm to take down an item. Spent materials are not returned.
* A town can build one large gathering place across its districts. The fire circle takes 30 seconds in the Stone Age. A new square in a later age takes 60 seconds. Existing places change appearance when the age changes. The town pays once.

## What to look for

A musician, customer or player is a resident of the settlement. With very few residents, no free time, a shortage of food, a school day or a local alarm, a site can be quiet. The physical locations and routines are shared with the offscreen simulation. Reserving an activity does not manufacture people or give the owner extra income.

| Age | Gathering place | Game | Children's play | Music | Street lighting |
|---|---|---|---|---|---|
| Stone | Campfire circle | Counting stones | Hoops | Drum | Pine torch |
| Bronze | Sun court | Twenty squares | Hoops | Bull lyre | Bronze brazier |
| Iron | Forum | Mill game | Quoits | Kithara | Oil lamp |
| Medieval | Market square | Nine men's morris | Skittles | Psaltery | Watch lantern |
| Renaissance | Fountain square | Chess | Skittles | Hammered dulcimer | Glass lantern |
| Industrial | Clock square | Chess | Bowling | Street piano | Gaslight |
| Modern | Civic plaza | Chess | Ball court | Keyboard | Streetlight |

From the Bronze Age, neighbours set out a stall from 07:00 to noon and from 17:00 to 18:00. Households can visit the existing market buildings as well. People eat before a morning visit. The work shift, school, food shortages, emergencies and attendance at scheduled events take priority. A visit is a visible activity, separate from the trade ledger.

The board at the edge of the square opens the existing hero commissions window. An available visiting hero can stop there. A board does not create assignments, reveal private information or take control of a hero. The Stone Age gathering place uses seats and firelight without a written notice board.

The watch uses the existing guard count. Depending on the town's defences, guards may take posts beside gate passages, walk on a usable section of rampart, scan the approaches, or patrol the streets. A small town may need a staffed watch house for all three duties. The lights on their equipment follow the time of day.

## Happiness

A completed gathering place contributes 1.5 points to the happiness target. A play area adds 1, music and board games add 0.75 each, a garden adds 0.5, and seating and lighting add 0.25 each. Each kind counts once across all districts. Roads and fences only affect access. Residents socialising in the square, tending its stall, resting, gardening, playing or enjoying music add up to one more point when a quarter of the population participates.

The town overview shows the bonus before the existing limits for unmet needs. The shared simulation samples activities every ten game seconds and after construction or removal. Happiness follows the target gradually, including while the camera is elsewhere.

## Regenerating the art

Use the repository's **Town life Blender pack** workflow or run the same process locally with Blender 4.3.2 and Godot 4.7.2 on PATH. The card stage requires an OpenGL display. Pass a new or empty output directory.

```sh
xvfb-run -a bash tools/town_art/make.sh /tmp/foh-commons
```

The build only uses the town, atlas and merchant art tools. The output contains an editable Blender scene and seven GLBs under `source/`. The `assets/town_life/` directory contains 123 compact Godot meshes, 70 illustrated cards and 13 mono sound samples. Copy the generated assets over the same paths while retaining the existing icon import files. The models are measured in metres with +Z facing the public and Y up in Godot. Vertex colours supply the paint. Streets and the shaped ground under the furniture are generated in Godot. The audio generator uses damped modes, harmonics and short noise transients, with no external recordings.

## Regression checks

Run in a Godot project with assets already imported. Interactive checks should also cover a district, advancing age, saving, reloading, changing maps, dusk, dawn and a paused simulation.

```sh
for check in public_spaces civic_life civic_patrol civic_contacts civic_sounds
do
  godot --headless -s "res://tests/$check.gd" || exit 1
done
```

`publicWorksV1` lives in each district's world data. Local transforms and completion times are numeric. `CivicCatalog` defines geometry for placement, walkability and seating. A revision invalidates affected navigation and resident planning. The rendered furniture is batched per district. There are at most four live street or fire lights, two mobile guard lights and five simultaneous effect voices per district. Character rendering keeps the existing resident limit.
