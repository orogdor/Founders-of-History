# Mängu ilusamaks tegemine (10 punkti)

Ilm mõjutab lisaks maastiku ja hoonete välimusele ka taimekasvu ning elanike veevajadust. Kella juures oleva ilmaikooni puudutamine näitab aastaaega, kohalikku ilma, taimekasvu muutust ja veekulu elaniku kohta.

## 1. Valgus ja ilm

- `scripts/local_weather.gd` arvutab ilma maailma seemne, asukoha, temperatuuri, niiskuse ja mänguaja järgi. Aastaaeg kestab kolm mängupäeva. Sademed liiguvad üle naaberruutude. Taigas võib suvel sadada vihma ja talvel lund. Mussoonkliimas on suvi märjem. Kõrbes, mesal ja avamerel kehtib senine sademeteta reegel.
- Sadu ja tuul liiguvad mänguaja järgi ning peatuvad pausil. Detailvaate vahetamine või vana salvestuse laadimine taastab asukohale vastava ilma. Valguse seadistuse muutmine mõjutab üksnes valgust. `FOH_RAIN=1` on pildistamise abivahend ja ei muuda linna majandust.
- Üks 3200 osakesega võrk katab lähi- ja kaugvaate. Osakeste asukoht sõltub maailmakoordinaatidest ja mängukellast. Kaamera liigutamisel kordub sadu nähtava ala servades, kus piisad ja helbed hajuvad. Lörtsis on korraga näha mõlemat. Tuul suunab vihmapiisku ning paneb eri suurusega helbed keerlema.
- `founders_rain` juhib vedelaid sademeid. Tänavakivid ja roopad jäävad läbi madala vee nähtavaks. Lombis peegeldub taeva toon, piisa langemisel ilmub esmalt hele täpp ja siis kaks vaibuvat ringi.
- `founders_snow` lähtub maapinna temperatuurist ja hiljutistest sadudest. Lume jaotust mõjutavad katuse kalle ja materjali reljeef. Teepervedele koguneb rohkem lund kui rööbastesse. Lume saavad ka viljapuude võrad ja istutuskastid. Toamööbli materjal jääb puutumata.
- Saju tugevus ja liik mõjutavad pilvede tooni, varjude pehmust ja udu. Udu kaugus muutub koos suurendusega ja öösel on sademed tuhmimad. Ükski visuaalne efekt ei muuda saagikuse ega veetarbimise arvutust.
- Aastaaeg ja sademed mõjutavad teravilja, viljapuude, aedvilja, lina, värvi- ja vürtsitaimede ning kohvi-, kakao- ja kummipuude tootmiskiirust kuni 8% mõlemas suunas. Iga linnaosa kasutab oma ilma. Kauba kogus ühe tootmistsükli kohta ja laoseisud jäävad samaks.
- Linna leibkondade veekulu arvutatakse igal tarbimiskorral keskasula ilma järgi. Tavapärane 0,45 ühikut elaniku kohta mänguminutis jääb vahemikku 0,43–0,47. Arvesse lähevad juba kodudesse toodud vesi, ladu ja puudujäägi korral kohapealt toodav vesi. Vana salvestuse puhul kasutatakse esimese arvestuseni varasemat 0,45 ühikut.
- Kevadise suurvee ja koolmete senised läbipääsureeglid säilivad. Kohalike sadude jaoks ei lisandu liikumiskaristust.
- `godot --headless -s tests/local_weather.gd` kontrollib kliimade aastaringi, riietust, veekulu, viljapuuaia tootmist ja tõlget. `tests/beauty_details.gd` kontrollib ka sademete vahetumist vaadete vahel.
- Vihmaga on päike nõrgem, udu tihedam ja taevas hallim; tuul on tugevam (puud, rohi, lipud ja suits liiguvad rohkem).
- **Kuldne tund** (`scripts/landscape_lighting.gd`): madala päikese valgus on soojem ja tugevam, hajuvalgus saab sooja peegelduse. Õhtune vaade (`daylight_hour("evening")`) on nüüd 17.4, kuldse tunni sees.
- **Laagrilõkked** (`scripts/campfire_light.gd`): orkide, goblinite ja trollide lõkkel on varjudeta värelev valgus, mis on öösel ja hämaruses tugev ning päeval peaaegu kustunud.

## 2. Maapind lähedalt

- Vihmaga maa tumeneb ja läigib; tasastesse lohkudesse ja paljale mullale tekivad lombid, kuhu langevad vihmarõngad (`detail_terrain_paint.gdshaderinc`). Liival, kaljul ja metsa all lompe peaaegu ei teki.
- Teed ja rajad (`detail_road_surface.gdshader`) on vihmas tumedad ja libedad, rööbastesse ja tallatud keskele kogunevad lombid.

## 3. Rohi ja taimed

- Üle rohu veerevad tuulepuhangu lained (`gust_wave` failis `founders_wind.gdshaderinc`): rohi painub rohkem ja laine hari helgib. Puulehed liiguvad samas laines veidi kaasa.
- Märg rohi ja märjad lehed on tumedamad ja läikivamad.
- Metsaserva noored puud olid juba olemas (`forest_scatter.gd`); neid ei muudetud.

## 4. Järeltöötlus

- Ajastu värvitoon (`LightLook.era_grade`): kiviaeg soe ja maaläheda, pronksiaeg kuldsem, rauaaeg jahedam, hilisemad ajastud peaaegu neutraalsed. Ainult lähivaates (detail- ja lahinguvaade).
- Pehme kuma heledatel kohtadel (`LightLook.apply_glow`, Compatibility-renderdajas toetatud) ja kerge vinjett ekraani servades (`screen_vignette.gdshader`, mitte esimese isiku vaates).

## 5. Olendite käed

Orkide, goblinite ja trollide mudelid on A-asendis (käed ~40° väljas). Seismise, kõnni ja jooksu klippides tuuakse õlavars keha poole (`Motion.relax_arms`); tuletatud tegevusklipid arvestavad seda.

## 6. Tööriistad

Olendite tööriistad on kujuga (`mythic_creature_motion.gd tool_mesh`): kirvel tera, mõõk ja nui kivinaastudega, kõver sarv, hammasratastega vidin, rihmaga palginipp, rauast vitsaga ämber, ovaalne kivirahn; materjalid on hoonete maalitud tekstuuridest.

## 7. Hoonete elu

Kivi-, pronksi- ja rauaaja **valmis** eluasemetest ja töökodadest tõuseb kolde suits katuse kõrgeimast kohast (`detail_view.add_hearth_smoke`), kui mudelil endal suitsu pole. Iga kolmas maja ei küta. Ehituses hoonel, ehituse eelvaatel ja kaardiikoonil suitsu ei ole. Kasutab olemasolevat korstnasuitsu varjutajat (uus heledam toon `hearth`, et ülalt vaadates katuse kohal paista); üle 90 m kaugusel suitsu ei joonistata.

## 8. Vesi

Vihmaga tekivad jõe- ja merepinnale laienevad vihmaringid (`rain_rings.gdshaderinc`). Kahlajate ümber laineid ei lisatud: veesügavuse päringut seal pole.

## 9. Lahinguvaade

`scripts/battle_effects.gd`: liikuvad sõdurid tõstavad tolmu (kuni 160 pahvakut, ainult kuni 70 m kaugusel), maha kukkunud nooled jäävad 14 sekundiks maasse ja vajuvad siis ära (kuni 140), tabatud sõdur nihkub löögist 0,32 m eemale. Lahingu olekut ei muudeta.

## 10. Kaugvaade ja jõudlus

- Kaugelt vaadates oli metsaalune ühtlaselt sinakasroheline; nüüd on seal suured heledamad ja tumedamad laigud ning soojem lehekõdu (lähedal ei muutu midagi).
- Kaugel olevate inimeste liigutust arvutatakse harvem (`HumanMotion.skip_far_frame`): alla 55 m iga kaader, 55–110 m iga teine, kaugemal iga neljas; pööre ja aeg jäävad sujuvaks, sammud ei libise. Välja lülitamiseks `HumanMotion.far_lod=false`. Proovis `tests/human_motion_bench.gd` (150 inimest, 2-tuumaline proovimasin) kulus kaugelt vaadates 1,3 ms kaadris senise 3,4 ms asemel; lähedal jääb kulu samaks (3,1 ms).
- Mootori nähtavusvahemiku sujuv üleminek (fade) Compatibility-renderdajas ei tööta, seetõttu seda ei lisatud.

## Kontroll

```sh
godot --headless --path . -s tests/beauty_details.gd
godot --headless --path . -s tests/landscape_sky_modes.gd
godot --rendering-method gl_compatibility -s tests/weather_render.gd
godot --rendering-method gl_compatibility -s tests/terrain_paint_seams.gd
godot --headless --path . -s tests/human_motion_bench.gd
godot --path . --resolution 1600x900 -s tests/beauty_capture.gd -- make 7 0 6 /tmp/kivi.json
godot --path . --resolution 1600x900 -s tests/beauty_capture.gd -- shoot /tmp/kivi.json out/ilu
```

`beauty_capture` teeb samast salvestusest pildid: kaugvaade, lähivaade, õhtu, öö, vihm ja metsaserv (`FOH_RAIN=1` sunnib vihma, `FOH_SHOT_AT="x,z"` seab vaate keskpunkti).
