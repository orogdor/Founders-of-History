# Müüride ehitamine ja ajastute välimused

## Kasutamine

- Vali ehitusmenüüst müür ning hoia kaardil hiire vasakut nuppu all. Lohista soovitud joon ja vabasta nupp. Üks klõps teeb ühe lõigu.
- **C** vahetab sirge ja kõvera joone vahel, **T** vahetab puitvalli kõrgust. Müüri tõmbamine järgib kursorit; Ctrl + hiirerull pöörab üksikut klõpsuga paigutatavat lõiku.
- Roheline ruumiline eelvaade näitab sobivat kohta, punane takistust. Hind ja ehitusjärjekorra piirang arvestavad kogu tõmmet. Ühe tõmbega saab ehitada kuni 10 lõiku, ühises ehitusjärjekorras on kuni 12 tööd.
- Järgmise lõigu saab kohe edasi tõmmata. **Esc** lõpetab ehitusrežiimi. Nupu vabastamine kasutajaliidese kohal tühistab poolelioleva tõmbe.
- Lõigu ots haakub olemasoleva müüri, värava või torniga. Värava keskelt ei lubata müüri läbi tõmmata.
- Torni saab lisada valmis müürile. Asukoht ja suund haakuvad müüriga; varasem käsitsi pööramise nurk seda ei riku. Müür jääb ehituse ajaks alles ja kaetakse ainult valmis torni tegeliku jalajälje ulatuses. Torni eemaldamine toob alles oleva müüri taas nähtavale.
- Valmis rajatise infopaneelis on kolm pildiga viimistlusvalikut. Muutus salvestatakse ehitisega. Varasem käsitsi tehtud kujundus säilib, kuni mängija valib uue viimistluse või muudab kujundust ise.

## Hooldus ja ülevaade (24.12.2026)

- **Paranda** ilmub kahjustatud lõigu paneelile koos hinnaga. **Paranda kõik müürid** tellib tööd kõige rohkem kahjustatud lõigust alates, kuni materjali jätkub. Ehitajad toovad materjali kohale nagu müüri uuendamisel. Lõik jääb töö ajaks alles ja kaitseb edasi.
- **Müüriring** näitab, kas ring ümber peamaja on suletud, ning avauste, pooleli ja varisenud lõikude arvu. **Näita avaust** viib kaamera järgmise avause juurde. Punane ring tähistab kitsast avaust; laial avausel on ring mõlemas otsas.
- **Valve** ütleb, kas torn on mehitatud ja kui kaugelt ta röövlite teed katab. Sama ala on maapinnal katkendliku ringina: roheline tähendab mehitatud, kollane mehitamata torni. Ring on näha ka torni paigutamisel.
- Väravapooled sulguvad öösel ja ohu korral. Need ei muuda läbipääsu reegleid.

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

## Blenderis modelleeritud müürilõigud

Vaikimisi kasutab mäng 21 moodulit. Puitvalli kolmel kõrgusel on igaühel kolm ehitusviisi. Kivi- ja pronksiajal on valdav sidemetega ümarpalk, rauaajal ja keskajal tahutud diagonaaltoed ning renessansist alates tugevdatud kinnitused. Tavaline ja tugevdatud kivimüür saavad igal ajastul alates pronksiajast oma kõrguse ja ehitusviisi. Salvestatud ehitusajastu jääb alles. Mängija eriprojektid ja klassikaline vaade säilitavad varasema mudelitee.

| Ajastu ja tavaline lõik | Visuaalne eeskuju | Lähivaate kolmnurki enne → nüüd | Kaugvaates enne → nüüd |
|---|---|---:|---:|
| Kiviaeg | Teritatud postid, vitsad ja tappidega laudkäik | 2744 → 20 056 | 664 → 626 |
| Pronksiaeg | Argolise suured sobitatud rahnud, vahekivid ja lihtne rinnatis | 6024 → 37 618 | 588 → 82 |
| Rauaaeg | Rooma-aegse Britannia kiviread, põletatud telliste vahevööd, lubjatud kaitsesakid | 1604 → 26 010 | 228 → 214 |
| Keskaeg | Toendkivid, veesülitid ja müüri läbivad ristjad laskeavad | 1936 → 17 430 | 228 → 202 |
| Renessanss | Kaldus tugisein, ümar kivivöö ja väljapoole avarduv laskeava muldrinnatises | 388 → 8610 | 196 → 144 |
| Tööstusajastu | Tellisvooder, metallankrud, äravool ja murukate | 388 → 19 874 | 196 → 180 |
| Tänapäev | Betoonpaneelide liitekohad, raketise jäljed, kaldpostid ja okastraat | 412 → 5804 | 340 → 272 |

Mõõtmise ühik on üks seitsmemeetrine valmis moodul ilma eraldi trepi, rannavundamendi, torni ja väravata. Test võrdleb ühe ja sama liigi, kõrguse ja ajastu geomeetriat. Kolmnurkade hulk kirjeldab geomeetria detailsust. See ei mõõda ajaloolist täpsust, tekstuuride eraldusvõimet ega kaadrisagedust.

Mõõtkava arvestab olemasolevaid müürikäike ja ehitusala. Pronksiaja kivide paigutuse täiendav eeskuju on Jennie Halli [Buried Cities, III, Mycenae](https://www.gutenberg.org/ebooks/9627) illustratsioon 44. Rooma tellisevööde eeskuju on Londinium. Keskaegne ristava on üks piirkondlik variant. Hilisemate vallide puhul on esitatud tugiseina ja rinnatise lõik. Bastioni tervikplaan ja muldvalli tegelik laius on mängu mõõtkavas lihtsustatud. Laskeavad ja traat täiendavad mudelit. Samad piiramise, laskude blokeerimise ja kahjustuste reeglid kehtivad edasi.

## Dressing, gates and yard fences in code

- `rampart_dressing.gd` adds the earth bank, stakes, banners, shields, spear racks, stones, firewood, ivy and gate thresholds after the ground cover is known. Everything is batched in cells of 44 m and is appearance only.
- `gate_leaves.gd` hangs two leaves on each gate of the detail map and removes the fixed leaves baked into the early gate meshes. `gate_watch.gd` decides when they shut (`night`, `danger`).
- `wall_report.gd` finds loose ends of the standing walls and pairs them into openings. `wall_overlay.gd` draws the openings and the reach of a tower. The reach comes from the raid rules (25 m watchtower, 31 m stone tower, keep and gatehouse).
- `BuildingOperations.wall_repair_plan`, `repair_wall` and `repair_all_walls` hold the repair rules. `ai_stone_defenses.gd`, `mend_walls`, uses the same orders for computer towns.
- `yard_enclosure.gd` draws the fences and garden walls of houses with the heritage materials. The line, height and gate still come from the house plan, so navigation and party walls are unchanged. Reinforced concrete yards of the modern age keep the older pieces.
- `garden_plants.gd` makes one shared mesh for each kind of fruit tree, bed, jar and arbour.
- `tests/wall_upkeep.gd` covers repair, the report, gate hours and the fences.

## Building the assets

Run the following from the project root using Blender 4.3 and Godot 4.7. Use a fresh temporary directory for the intermediate files.

```sh
out=$(mktemp -d)
blender -b --factory-startup --python-exit-code 1 --python tools/build_period_walls.py -- "$out" --save
godot --headless -s tools/pack_period_walls.gd -- "$out"
godot --headless -s tests/period_walls.gd
```

The optional `--save` writes an editable `Curtains.blend` to the temporary directory. The game loads the 42 compressed meshes under `assets/town_life/curtains/`. Use the Blender generator to make persistent geometry changes. Its intermediate streams hold the foundation, body, deck and parapet in that order. The packer stores offsets for the construction steps. Every module is one surface. Nearby finishes share a mesh and use material overrides. Overview meshes batch by material and shape on the world map. Cameras switch to the overview at 28 metres on desktop or 20 metres on mobile with a two-metre margin. The shader reuses the 4096-pixel wall relief map for lime, stone and timber and the game's rain and snow effects.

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

### Müürikäigu pöörded ja tornide viimistlus

Detailkaardi valmis müüril ja ehituse eelvaates määrab
`curtain_joints.gd` sama meeskonna naaberlõikude ühise lõikejoone. Loogiline
ehitusvaru säilib. Sirgel ühendusel jagavad otsad sama ristlõiget, pöördel
lõigatakse need nurga poolitaja järgi. Väike kõrguste erinevus jaotub mööda
mõlemat lõiku. Mõlemad detailsusastmed kasutavad sama lõiget ning sama
kõrgusega arvestavad esimese isiku liikumine, tänavatrepi ülaots ja patrull.
Eri kõrgusega kindlustustasandite ühendustel jäävad alles astmed. Torni ja
kalju tõttu lühendatud otste, lahtiste müüriotste ja eri meeskondade vahele
uut läbipääsu ei looda.

`tower_finish.gd` kasutab Blenderi müürimoodulitega sama värvipaletti ja
materjalikanaleid. Müüriga ühendatud torn pärib sama materjali kasutavate
müürilõikude levinuima viimistluse, kui mängija pole torni viimistlust ise
määranud. Torni enda ehitusajastu säilib. Kiviread, tellisvööd, kaldtoed ja
kinnitused arvestavad ukseavadega. Trepid jäävad torni sisse ning
külguksed avanevad müürikäigule.

Müürilõigud ja tornid jagavad tekstuure ja varjutajat. Pöördega moodul
hoiab oma lõikeandmeid kohalikus materjalis, et suures linnas ei saaks
OpenGL-i jagatud parameetripuhver täis. Pöörde kadumisel võetakse uuesti
kasutusele algne materjal.

Ühendusi, eelvaadet, materjali pärimist ja viimistluse käsitsi muutmist kontrollib
`godot --headless -s tests/curtain_joints.gd`. Treppide, ukseavade ja valvurite
liikumist katab `tests/tower_storeys.gd`.
