# Historical ground plans

See [the roof schedule and evidence](HISTORICAL_ROOFS.md) for the Bronze, Iron and Medieval coverings.

## Scope and evidence

These are playable interpretations, with independent choices of building envelope, yard, structural detail and furniture. The first four era indices are Stone (0), Bronze (1), Iron (2) and Medieval (3). The game exposes Medieval through model and plan previews while the campaign research cap remains in place. The examples combine sites across regions within each era. An era does not imply one universal style or a common date for all sites.

[The catalogue](../data/historical_building_plans.json) records the source behind each plan. Each entry has a primary reference. The reference describes the part used, which may be one room or one repeat of a large building. A survey of an entire archaeological property can include yards. A floor measurement can be internal or external. Wall thickness and historic foundations are only approximated here. Even a measured plan has reconstructed elements such as windows, roof pitches, door positions, furnishings or the size of its title.

| Era | Plans | Dimensions | One axis | Area | Scale reading | Ratios | Type analogy |
|---|---:|---:|---:|---:|---:|---:|---:|
| Stone | 13 | 3 | 1 | 2 | 0 | 0 | 7 |
| Bronze | 31 | 6 | 4 | 0 | 0 | 3 | 18 |
| Iron | 43 | 8 | 5 | 0 | 11 | 10 | 9 |
| Medieval | 60 | 3 | 3 | 1 | 6 | 5 | 42 |

- `dimension`, `axis` and `area` correspond to published dimensions, a single span, or a floor area. For example, the small square keep uses the 29 ft side at Goodrich and borrows four corner lookouts from the plans of Provins. Its two accessible levels simplify the original structure.
- `scale` and `ratio` indicate a reading from an illustration, mapped polygon or relative layout. Mapped Pompeii outlines were approximated in local metres using longitude times 111,320 × cos(latitude) and latitude times 111,132 relative to a local origin. Fine boundary details are simplified. Five Iron Age and four Medieval outlines use non-rectangular vertices directly.
- `type` identifies an analogy where the evidence supports an activity or arrangement without fixing the full dimensions. Most specialised craft buildings are in this category. The additional span in `measures` can come from another building with a documented bay. The inherited round Stone Age house keeps its original fitted dimensions.
- The 1556 publication of Agricola is explicitly a later comparison for working equipment and shed layouts. It cannot establish the date or exact dimensions of a medieval building.

The plan set covers every unlocked floor-area role in the first four catalogue eras. The following systems still build terrain, outdoor activity areas or connected structures with their own geometry. Their sizes depend on field boundaries, the shore, the stage, the crossing or the adjacent defensive line. They are outside the 147 house plans.

‘story_circle’, ‘theater’, ‘well’, ‘dock’, ‘bridge’, ‘field’, ‘vegetable_garden’, ‘orchard’, ‘flax_farm’, ‘dye_garden’, ‘quarry’, ‘claypit’, ‘archery’, ‘crossbow_range’, ‘palisade’, ‘woodgate’, ‘watchtower’, ‘stonewall’, ‘stonetower’, ‘gatehouse’, ‘reinforced_wall’.

## Measurement and construction

1. Read `eras[age][kind]` after checking unlocks. A bay contains `[x,z,width,depth]` in fitted metres, with positive Z towards the street. A one-number bay is a diameter. With an `outline`, the ordered vertices supply the real polygon. Its bounds only guide placement. All room areas use the same polygons as the editor, including the 32 segments of a round house.
2. Each optional measure is `[source ID, zero-based bay, axis, reference metres, multiplier]`. The axis is `w`, `d` or `diameter`. The multiplier expresses a portion or repetition used in the adaptation. For example a grange can yield the pitch of a smaller workshop. Other references are listed in `secondary` where a separate building supplied an architectural feature.
3. `wall` is the nominal eave height in metres. Wings may be lower. `yard` lists the left, rear, right and front margins. The default chamfered boundary can change with the actual lot. Ground coverage excludes stairs, towers carried on corbels, roof overhangs, open courtyards, gardens and upper floors. A second storey has its own floor plan.
4. `BuildingProportions.fresh` caches a base draft and returns a deep copy. The normal historical draft uses the recorded spans. For a narrow frontage, the two non-residential alternatives use reciprocal plan factors of 0.94 and 1.065. Wall height, doors and fixtures have independent sizes. Alternate house bands are new layouts around the reference area. Compact homes remain available on small street lots. Sites that use a saved design keep that design. The stock Stone Age dwelling continues to use the original kit.

   On rectangular or corner-cut commercial concessions a family can move a whole yard within its title. Intersecting the title translated by each negative yard vertex gives the possible anchors. The placement check still rejects an invalid result. Street-front, hand-drawn, mining and shore placement keep their own anchors.
5. The generated plan uses the existing `houseDesignV354` save field and stores `historicalPlanV1` for identification. Terrain, route and household logic read the saved geometry. Editing or loading does not require the original book. Legacy plans remain unchanged. No new resource, technology, permit, owner, population or price rule is introduced here.

## Review checklist

- Keep the street gate, whole yard foundation, landing, warehouse entrances and public route available. The location of furniture is checked independently of the visible roof. An article and its cover can occupy the same space, as when a net hangs under a side shelter.
- Check all three visible states of a storey building in the editor, including the stair and the furnished room. Inspect a detached property and a tight street lot on sloping terrain.
- Use the headless scripts in [Building footprints](BUILDING_PROPORTIONS.md). The historical access test exercises 445 variants on isolated ground in 12 orientations plus 60 rotated commercial plots. A passing result says nothing about a particular neighbouring wall, road or hill. Also run `tests/historical_world_models.gd` and `tests/historical_periods.gd` when changing detail meshes.
- The JSON file contains references and derived numbers. Source scans and geographical data are external. No scans or remote services are required at run time.

## Works and data

The reference IDs and the `location` fields in the catalogue disambiguate figures, sites, individual measurements and later comparisons. The following keys are the `work` values.

| Key | Work | Reference IDs |
|---|---|---|
| 11744 | [L'Oppidum de Bibracte, guide historique et archéologique](https://www.gutenberg.org/ebooks/11744) | furnace, fort-work |
| 14400 | [G. Maspero · Manual of Egyptian Archaeology](https://www.gutenberg.org/ebooks/14400) | karnak, medinet-west, medinet-u, thebes-garden |
| 18212 | [J. de Wolf Addison · Arts and Crafts in the Middle Ages](https://www.gutenberg.org/ebooks/18212) | workbench, florence, smithcraft, seville |
| 19115 | [F. Haverfield · Roman Britain in 1914](https://www.gutenberg.org/ebooks/19115) | guard, slack, vault, kiln, hut-r, wood-r, holt, veterans, holt-cell |
| 19328 | [J. Baikie · The Sea-Kings of Crete](https://www.gutenberg.org/ebooks/19328) | gournia-tools, gournia-small, knossos, villa, square, knossos-mag, knossos-records, knossos-way, knossos-yard |
| 20239 | [Vitruvius · The Ten Books on Architecture](https://www.gutenberg.org/ebooks/20239) | wheel, farm-r, cattle-r |
| 25731 | [H. Ling Roth · Ancient Egyptian and Greek Looms](https://www.gutenberg.org/ebooks/25731) | thebes-loom |
| 26378 | [J. W. Clark · The Care of Books](https://www.gutenberg.org/ebooks/26378) | citeaux, canterbury, oxford, queens, college |
| 27102 | [A. H. Thompson · The Ground Plan of the English Parish Church](https://www.gutenberg.org/ebooks/27102) | steeple |
| 30784 | [E. Viollet-le-Duc · Dictionnaire raisonné de l’architecture française, IV](https://www.gutenberg.org/ebooks/30784) | oven |
| 30785 | [E. Viollet-le-Duc · Dictionnaire raisonné de l’architecture française, V](https://www.gutenberg.org/ebooks/30785) | provins-plan |
| 30786 | [E. Viollet-le-Duc · Dictionnaire raisonné de l’architecture française, VI](https://www.gutenberg.org/ebooks/30786) | vitteaux, st-antonin, montreal, cluny, cluny-shop, montpazier, tortoir, bagas, melun, wind, longchamp, stall, market-hall, provins, vosges, masure, bourgogne, limoux, longchamp-bay |
| 38015 | [G. Agricola · De re metallica (1556)](https://www.gutenberg.org/ebooks/38015) | shaft-house, pit-house, washed, ore-fire, cornwall, saxon-pit, charcoal-yard, barrel-house |
| 40149 | [G. Perrot & C. Chipiez · A History of Art in Ancient Egypt, II](https://www.gutenberg.org/ebooks/40149) | benihasan, thebes-cattle, abydos |
| 41649 | [J. M. Tyler · The New Stone Age in Northern Europe](https://www.gutenberg.org/ebooks/41649) | round, campigny, schussenried, stock |
| 42715 | [A. Mau · Pompeii, Its Life and Art](https://www.gutenberg.org/ebooks/42715) | curia, macellum, taberna, tannery, bread, mill, atrium, pom-court |
| 48514 | [R. Munro · The Lake-Dwellings of Europe](https://www.gutenberg.org/ebooks/48514) | robenhausen, niederwil |
| 49832 | [A. H. Thompson · English Monasteries](https://www.gutenberg.org/ebooks/49832) | netley, porter, under, york, gloucester, guest-stable |
| 52570 | [W. M. F. Petrie · Ten Years’ Digging in Egypt](https://www.gutenberg.org/ebooks/52570) | kahun |
| 54701 | [É. Corroyer · Gothic Architecture](https://www.gutenberg.org/ebooks/54701) | guild, garrison, wallwork, siege |
| 56940 | [H. Schliemann · Mycenæ](https://www.gutenberg.org/ebooks/56940) | mycenae |
| 63832 | [W. Beattie · Castles and Abbeys of England, II](https://www.gutenberg.org/ebooks/63832) | goodrich, goodrich-k, raglan, llanthony, goodrich-tower |
| 74360 | [E. van Konijnenburg · Shipbuilding from Its Beginnings, I](https://www.gutenberg.org/ebooks/74360) | ships-b, port-r, venice |
| Bruvoll | [H. Bruvoll · Bruvoll_Frontiers_24 / my_settlements.csv](https://github.com/hallvardbruvoll/Bruvoll_Frontiers_24/blob/main/Data/my_settlements.csv) | long |
| Domi | [scriptorivm · Pompeii / GeoJSON](https://github.com/scriptorivm/pompeii/tree/master/geojson) | domus, merchant, weights, smith-p, wood-p, gold-p, bronze-p, dye-p, fuller, stable, shop, severus, pascius, balm |
