# Müüride ehitamine ja ajastute välimused

## Kasutamine

- Vali ehitusmenüüst müür ning hoia kaardil hiire vasakut nuppu all. Lohista soovitud joon ja vabasta nupp. Üks klõps teeb ühe lõigu.
- **C** vahetab sirge ja kõvera joone vahel, **T** vahetab puitvalli kõrgust. Müüri tõmbamine järgib kursorit; Ctrl + hiirerull pöörab üksikut klõpsuga paigutatavat lõiku.
- Roheline ruumiline eelvaade näitab sobivat kohta, punane takistust. Hind ja ehitusjärjekorra piirang arvestavad kogu tõmmet. Ühe tõmbega saab ehitada kuni 10 lõiku, ühises ehitusjärjekorras on kuni 12 tööd.
- Järgmise lõigu saab kohe edasi tõmmata. **Esc** lõpetab ehitusrežiimi. Nupu vabastamine kasutajaliidese kohal tühistab poolelioleva tõmbe.
- Lõigu ots haakub olemasoleva müüri, värava või torniga. Värava keskelt ei lubata müüri läbi tõmmata.
- Torni saab lisada valmis müürile. Asukoht ja suund haakuvad müüriga; varasem käsitsi pööramise nurk seda ei riku. Müür jääb ehituse ajaks alles ja kaetakse ainult valmis torni tegeliku jalajälje ulatuses. Torni eemaldamine toob alles oleva müüri taas nähtavale.
- Valmis rajatise infopaneelis on kolm pildiga viimistlusvalikut. Muutus salvestatakse ehitisega. Varasem käsitsi tehtud kujundus säilib, kuni mängija valib uue viimistluse või muudab kujundust ise.

## Ajalooline suund

Need on mängumõõtkavasse kohandatud Euroopa ja Vahemere kindlustustüübid, mitte ühe konkreetse kindluse mõõdistatud rekonstruktsioonid. Ajastut määravad nii kuju kui ka materjal. Uurimiste ja hoonete senised avamisreeglid jäävad kasutusse.

| Ajastu | Põhiline kivikindlustuse välimus |
|---|---|
| Kiviaeg | Puitvall, seotud palgid, puidust värav ja vahiplatvorm; kivikindlustused ei ole veel avatud |
| Pronksiaeg | Jämedast kivist müür ja lihtne sillusvärav |
| Rauaaeg | Rooma eeskujul kivimüür, müürikäik, nelinurksed tornid, lubjakivi ja lubjatud viimistlus |
| Keskaeg | Kõrgem kaitsemüür, rinnatised ja laskeavad |
| Renessanss | Madalam muldtäitega vall, kaldus kivist tugisein ja nurgeline suurtükiplatvorm |
| Tööstusajastu | Madal kaitsevall ja betoonist laskepesa |
| Moodne ajastu | Betoonist piire, traattõke, tasase katusega kaitsepost ja värav |

Puitrajatised jäävad ka hilisemates ajastutes puidust. Kolm viimistlust ei muuda ehitise tugevust, hinda ega navigeerimise jalajälge.

Konstruktsioonide võrdluseks kasutatud allikad:

- [English Heritage: Avebury ja hilisneoliitilised palkpiirded](https://www.english-heritage.org.uk/visit/places/avebury/avebury-world-heritage-site/).
- [UNESCO: Mycenae ja Tirynsi kindlustused](https://whc.unesco.org/en/list/941/).
- [English Heritage: Hadrianuse müüri kivist ja mätastest lõigud, väravad ning tornid](https://www.english-heritage.org.uk/visit/places/hadrians-wall/hadrians-wall-history-and-stories/history/description/).
- [English Heritage: puitpalissaadidega keskaegsed kindlused](https://www.english-heritage.org.uk/visit/inspire-me/blog/blog-posts/how-to-spot-a-castle-hiding-in-plain-sight/).
- [UNESCO: Veneetsia 16.–17. sajandi bastionkindlustused](https://whc.unesco.org/en/list/1533/).

## Implementation and validation

`fortification_profile.gd` centralizes orientation, spans, legacy compact tower footprints and guard elevations. `fortification_models.gd` batches geometry by material and caches mesh prototypes. The detail view, construction ghost, inspector thumbnails and world map use the same model family and finishes. Existing painted project textures are reused; no new external asset licence is introduced.

Tower insertion clips only visible wall spans. Covered sections are excluded from guard walk routes; partially exposed sections have proportionate guard slots. Assigned guards move onto the inserted tower when their previous wall walk is covered. It does not delete or reindex simulation buildings, refund resources, or discard construction progress. Navigation uses the effective rotation, including rotated gates and long stone walls. District geometry is translated into a common coordinate system for attachment and collision checks. Rural wall segments no longer consume the three ordinary building slots; construction queue, terrain, technology and ownership limits still apply.

`tests/wall_construction.gd` checks drawing and curved joins, duplicates, ownership, later tower insertion/removal, gate clearance, rotation, guard ranks, saved district coordinates, legacy dimensions and indexed geometry for all unlocked era/finish combinations. It runs in CI.

Native viewport tests additionally exercise an actual city on generated terrain: valid drag/preview, resource-safe rejection, tower placement through the normal building action, appearance persistence, real viewport mouse events ending over the HUD, and Escape. Screenshots are taken from the game and a native Godot model comparison scene. Test resources and completed construction are supplied only in an isolated test-save copy.

## Vallide visuaalne täiendus · 02.12.2026

Kivimüüridel on nihutatud vuukidega kiviread, väikese toonierinevuse ja kaldservaga kivid, sokkel ning kattekivid. Tornide avad on süvistatud; uksedel on puidust lehed ja rauast sidemed. Müürikäiku katavad suuremad kiviplaadid. Rooma ja keskaegsed väravad kasutavad läbivat võlvkaart. Puitkindlustustel on nähtavad köiesidemed, diagonaaltoed ning katuse serva- ja harjatalad. Hilisematel vallidel eristuvad tugisein, muldtäide, vuugid ning betoonist laskepesa. Laskepesa katus ei lõika keskel seisvaid valvureid.

`fortification_surface.gdshader` reuses the existing painted texture and height maps with restrained stone colours, triplanar grain, ground weathering and flagstone joints. Detailed masonry is built only for the near view. Shared, cached world-map towers keep the silhouette and shader joints: Roman and medieval towers use 456 triangles each (previously 684), while the close model carries the recessed openings and individual stones. This is a geometry comparison, not an FPS benchmark. Construction, prices, damage, navigation footprints, saved finishes and guard floor heights are unchanged.

Validation: 809 wall checks pass, including a 1000-triangle ceiling for distant stone towers and mesh-intersection checks for guard headroom. Seven era galleries and a native city test cover drawing, tower insertion, appearance thumbnails, save persistence and mouse/Escape controls. Windows package checks are recorded alongside the local deliverable.

## Puitkindlustus mängija pildinäidiste järgi · 02.12.2026

Puitvallid kasutavad nüüd tihedat teritatud palkidest välisseina. Kõrgel variandil on sisemine plankudest käigutee, tugitalad, käsipuuga trepp ja madal muldkeha. Vahitorni alaosa on kinnine palkehitis; ülal on avatud laskevahed ja neljakaldeline laastkatus. Torni siseküljel on trepp ning külgedel läbipääsud ühendatud müürikäigule. Puidust väraval on kaks väikest katusega vahikohta ja avatud puidust väravalehed. Kolm puiduviimistlust säilivad.

Kasutamine: vali puitvall ning lohista. **T** vahetab madala palktara ja kõrge käiguteega puitvalli vahel. Vahitorni saab lisada juba valmis vallile. Sirge ja kõver vall kasutavad samu mooduleid.

`timber_fortifications.gd` generates original parametric meshes from the supplied visual reference; it does not redistribute the pictured commercial miniature or an external model. It reuses the project's existing painted wood textures. The near mesh has individual logs, cut-out entrances, plank floors and overlapping roof shingles over closed boarding; the map version uses simplified logs and a closed four-face roof. Gameplay footprints, construction costs, saved tier values and guard elevations are retained.

Validation: 941 checks pass. Added geometry checks cover guard foot support and headroom on high timber walls, towers and gates, unblocked tower side doors and stair landings, and the ground-level gate passage. Native city tests cover high-wall dragging, insertion of a watchtower, appearance persistence and mouse/Escape controls. Low/high, inside/outside, close-up and curved-wall images are captured from Godot.

## Väike puitvall · 02.12.2026

Lisatud on kolmas kõrgus **Väike**: umbes 1,7 m kõrgused, peenemad teritatud palgid, rõhtlatid, sidemed ja lihtsad tagatoed. Väikesel vallil puuduvad kõrgendatud käigutee ja suured trepid. Valik kasutab sama sirge/kõvera joonega ehitamist, torniga ühendamist ja kolme puiduviimistlust.

Kõrguse nupp ning **T** vahetavad valikuid **Madal → Kõrge → Väike → Madal**. Nupp, eelvaate olekurida ja ehitise infopaneel näitavad suurust nimega. Olemasolevad madalad ning kõrged vallid säilitavad senise kuju. Väike variant kasutab eraldi salvestatud tunnust `woodFortTierV1757=3`; ehitusmaksumus ja navigeerimise jalajälg järgivad madala palktara senist reeglit.

Väikese valli valvurid seisavad maapinnal ning lahingu kõrgendatud müürikäikude võrgustik seda varianti ei kasuta. Füüsiline varjekõrgus on valvuri jalgealuse kõrgusest eraldi. Rahuaegne palissaadivalvurite kuvamine loeb samuti ühist kõrgusprofiili.

Validation: 962 wall checks pass, including the three-size cycle, all compact finishes in close and map geometry, saved size, tower attachment, ground guard positioning and persistence during a simulation tick. Native viewport tests additionally press T through all three sizes, verify the HUD label, build the small variant through a real drag and verify its saved field. Size-comparison images are native Godot renders.


## Small wooden watchtower (2026-12-02)

The wooden watchtower size button and T key switch between **Tavaline** and
**Väike**. The choice is independent of the three palisade heights. A small
tower stores `woodFortTierV1757=3`; existing towers and manual designs retain
their dimensions. The new tower has a 2.1 m gallery, approximately 4.8 m roof
peak, 3.5 m wide deck, enclosed log base, side stairs and wooden shingles.
It uses the same three timber finishes and can be inserted into an existing wall.
Wall clipping, navigation, construction entrance, previews, map models and guard
elevations use the selected size. Guard slots and patrols rotate with the tower.
The size is an architectural option; cost, health, staffing and combat values
remain those of the wooden watchtower. No external asset or new license is used.

Validation: `tests/wall_construction.gd` checks compact geometry in both LODs,
adult headroom and floor support, stair landing, saved dimensions, custom-model
compatibility, rotated navigation and patrols, wall clipping and separate caches.
Native game review additionally exercises T, actual placement and appearance UI.


### Compact tower correction

The small watchtower body is now about one quarter narrower and its roof peak
one quarter lower than the initial small version. The stairs move to the right
side, entirely behind the palisade line, leaving the front ground-level doorway
clear. Normal and custom towers retain their dimensions. Compact guard slots,
patrol limits and saved guard positions follow the resized deck; five guards
remain active. Body clearance, the front doorway and saved guard migration are
covered by geometric and simulation checks, alongside native-game placement QA.

## Towers and gates rebuilt for the Stone and Bronze Ages (2026-12-11)

Decision confirmed by the player: **the Stone Age builds only the small
watchtower.** The size toggle (T) stays on *Väike* until the Bronze Age and
explains why. AI defence plans, the general AI builder and the Uduoru opening
create the small tower as well (`FortificationProfile.watchtower_tier` /
`apply_watchtower_era`, applied only when a tower is created). Large Stone Age
towers that already exist in saves are kept.

The small watchtower is also physically smaller:

| | before | now |
| --- | --- | --- |
| base footprint | 3.7 × 3.6 m | 2.8 × 2.6 m |
| deck (rim) | 3.2 × 3.0 m | 2.6 × 2.3 m |
| guard places on the deck | 8 (4 × 2) | 6 (3 × 2); five guards are still posted |
| wall cut-out radius | 1.65 m | 1.2 m |
| navigation footprint | 2.65 × 3.6 | 2.2 × 3.1 |

The deck height (2.1 m), cost, health and staffing are unchanged. Saved guard
positions on small towers move to the new deck (`fortificationVisualVersion` 3).

All timber towers are new models (`scripts/timber_towers.gd`); dimensions still
come from `timber_tower_layout`:

- **Stone Age lookout:** slender bark-covered posts with stones packed around
  their feet, a low wattle fence at the foot, cross-braces, a split-pole deck,
  a wattle parapet with a lashed top rail and a small thatch roof. It also has
  a lashed pole ladder, a cattle skull on the parapet, a hide drying on the
  side and two torches. It is built from wood, withies, hide and straw only.
- **Bronze Age and later:** the lower storey is horizontal logs with crossing
  corner ends (Blockbau) on a stone sill. It has a hewn door frame, a deck with
  projecting beam ends and a cleft-plank parapet. Bronze Age towers have a
  thatched roof and bronze shields; later eras use wooden shingles.

Stone towers (`round_tower` in `fortification_models.gd`):

- **Stone Age:** a Jericho-style dry fieldstone tower. It has a flat top and a
  low stone parapet; there is no thatch or stake ring, which nothing attests.
  Stone fortifications unlock in the Bronze Age, so this model appears only in
  old saves.
- **Bronze Age:** a nuraghe built of cyclopean courses. The door has a lintel
  and a relieving window, and there are slit windows. Long corbels carry a
  projecting parapet around a flat terrace that holds an unlit beacon pile.
  The earlier cone roof was removed.
- The small Bronze Age tower (`bronzeWall`) is built at its real 2.25 m radius
  instead of being squeezed sideways.

Gates and walls of the Stone and Bronze Ages:

- Stone Age stone walls use dry fieldstone and Bronze Age walls use cyclopean
  blocks; later eras keep ashlar.
- The Stone Age parapet is a low stone breastwork with a stake fence; it has no
  merlons.
- The Stone Age stone gate has a log lintel and deck, a stake breastwork, a
  cattle skull and two standing stones with torches.
- The Bronze Age gate follows the Lion Gate: a monolithic lintel, a relieving
  triangle with a relief, horns of consecration and torches.
- Timber gates have plank leaves with braces, carved gateposts with rope
  rings and stone footings.

Validation:

- `tests/stone_age_watchtower.gd` covers the era rule for players and the AI.
  It also checks the AI defence plan in the Stone Age, the small footprint,
  the six guard places and the lookout's size.
- `tests/wall_construction.gd` now reads compact guard places and the wall
  cut-out from the profile. All 1502 checks pass.
- These tests also pass: `wall_security`, `historic_city_layout`,
  `walled_town_density`, `ai_perimeter`, `ai_town_growth`,
  `build_placement_guide`, `household_lots`, `economy_balance`,
  `settlement_residents`, `mythic_world`, `battle_targeting`, `battle_full`
  and `uduoru_opening -- watch`. The Uduoru tower is built small and keeps the
  route safe.
- `tests/fortification_showcase.gd` renders 18 scenes, including outside views
  and the far LOD with `far`.

Triangle counts (near / far):

| | before | now |
| --- | --- | --- |
| small Stone Age tower | 6.4k / 2.6k | 8.8k / 1.2k |
| large Bronze Age tower | 10.8k / 3.4k | 11.0k / 3.2k |
| Bronze Age stone tower | 3.3k / 0.5k | 3.3k / 0.5k |

Fortification posts no longer build hidden end caps, so palisades are cheaper:
2.1k / 0.8k became 1.7k / 0.6k.
