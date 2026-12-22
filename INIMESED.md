# Inimesed: kehad, riided ja ajastud

## HumanCreatori inimesed (praegu kasutusel)

Mängu inimesed tulevad nüüd HumanCreatorist: Quaterniuse baaskeha (CC0, stiliseeritud nägu), kulmud, soengud, habe ja ise tehtud ajastu riided samal luustikul. Kood: `scripts/hc_body.gd`; `scripts/human_factory.gd` kasutab seda automaatselt, kui failid `assets/people/hc/base/base_male.glb` ja `base_female.glb` on olemas (muidu jääb kehtima allpool kirjeldatud MPFB2 süsteem).

- Kehad: `assets/people/hc/base/` (mees, naine; laps = sama keha 0,62 korda väiksem ja suurema peaga)
- Soengud ja habe: `assets/people/hc/hair/`
- Riided: `assets/people/hc/outfits/<riietus>_<sugu>.glb`, tekstuurivariandid `outfits/textures/<materjal>_<n>.jpg`. Riidefailis on `BodyCut`, keha, mille riiete alla jäävad kolmnurgad on eemaldatud (nahk ei paista läbi).
- Liigutused: `assets/people/hc/animations/moves_{man,woman,child}.res` – oma töö. Iga liigutus on kirjeldatud kaustas `tools/human_moves/` (kus on jalad, kust käed tööriista hoiavad, kuhu keha kaldub) ja küpsetatakse käsuga `godot --headless --path . -s tools/human_moves/bake.gd [-- nime osa]`. Lihtsate sõdurikujude samad relvaliigutused lähevad faili `assets/soldiers/arms_moves.res`.
  - `gaits.gd` kõnnid ja jooksud, `rest.gd` seismine ja langemine, `work.gd` tööd tööriistadega, `life.gd` istumine, lõke, söök, vestlus, tants ja mängud, `arms.gd` 12 relvaliiki, `crew.gd` sõjavankrid, piiramismasinad, suurtükid ja vankrijuhid.
  - Pilt valitud liigutustest: `godot --path . -s tools/human_moves/sheet.gd -- pilt.png man 8 chop@bronze_axe sit@seat`. Kontroll: `tests/human_moves.gd`.
  - Mis tegevuses ja tööriistaga mida mängitakse: `scripts/human_clips.gd` (`ROUTINES`, `TOOL_ROUTINES`, `weapon_routine`).
- Välimus (pikkus, kehaehitus, nahk, juuksed, soeng, habe, riiete tekstuurivariandid) valitakse inimese seemne järgi püsivalt.

Linnavaate ajasturõivad

| Ajastu | Mees | Naine |
|---|---|---|
| Kiviaeg | karusnahast kütiriided | karusnahast kütiriided |
| Pronksiaeg | villane kuub, nöörseelik/villane seelik, pronksketas | pronksiaja riided või Vana-Kreeka pikk kleit |
| Rauaaeg | kuub ja mähistega püksid | särk, villane seelik, põll ja sõba |
| Keskaeg | linane särk, villane kuub, sukad | alusrõivas, villane kleit, linane peakate |
| Renessanss | särk, vammus, põlvpüksid, barett | piht, seelik, põll või õlarätt |
| Tööstusajastu | traksidega püksid, vest, mantel | pluus, pikk seelik, kampsun |
| Moodne ajastu | T-särk, teksad, tööjakk | pluus või T-särk, pikad püksid, jakk |

Värbamisakna varustuse töökojas saab enne tellimist valida ajastule sobiva peakatte, rüü, kinnituse, voodri ja kandi. Valitud lõiked ja nende lisamaksumus lähevad värbamistellimusele. Valminud üksus kannab sama komplekti detailkaardil ja lahingus.

Proovipilt: `godot --path . --resolution 1600x900 -s tests/hc_showcase.gd -- pilt.png <ajastu 0-6>`


## Linnaelanike rõivad ja proovimine

Rätsepa majas avab **Proovi komplekti** kolm valikut. Igapäevariided jätavad nähtavale särgi või kuue. Turupäev lisab ajastu peakatte ja õlarõiva. Reisiriietel on soojem pealiskiht. Valik muudab eelvaates ainult valitud tegelase rõivaid. Särgi või kuue juures saab menüüst **Rõivaesine** valida kolme kaunistuse vahel või jätta esise kaunistuseta. Nende toonid valitakse koos paelavärvidega. Tellimuse eest tasub linn tavapärase tootmise käigus.

| Ajastu | Uus peakate | Uus õla- või kaelarõivas | Rõivaesise näide |
|---|---|---|---|
| Kiviaeg | Karusnahkse äärisega müts | Karusnahkne õlakate | Nahkpaelad |
| Pronksiaeg | Kiripaelaga viltmüts | Volditud õlarätt | Kaks ketassõlge |
| Rauaaeg | Murtud tipuga villmüts | Sõlega õlamantel | Rombikirjas kinnis |
| Keskaeg | Ülespööratud servaga kübar | Sakilise servaga keep | Ristpaelad |
| Renessanss | Kroogitud barett | Kurrutatud krae | Punutud kinnised |
| Tööstusajastu | Paelaga õlgkübar | Sõlmitud kaelarätt | Uurikett |
| Tänapäev | Soonikkoes müts | Triibuline kaelasall | Rinnatasku |

Need on ajaloolistest eeskujudest inspireeritud mängulõiked. Rõivakataloog ja proovivaade hõlmavad ka ajastuid, kuhu kampaania veel ei jõua.

### Kuidas valik tekib

- `town_wardrobe.gd` kasutab elaniku püsivat juhuseemet. Põhilõike, peakatte, väikeste detailide ja värvide valikud on eraldi. Sama värvirühma põhitoon, kant, niit ja alussärk sobivad omavahel.
- `tailor_outfits.gd` lisab ilmastiku ja ameti järgi vajalikud kihid. Lastel on igapäevariided ka siis, kui tegelasele on määratud amet. Ilma vaheldudes jäävad tellimusega määratud esemed ja värvid alles. Vaba kohta saab kasutada lisakihi jaoks.
- Kataloogi uued esemed on olemasolevate valikute lõpus. Püsitunnused ja varasemad tellimused jäävad loetavaks. Rõivaid vahetades kasutatakse uuesti neid osi, mille lõige, saapasse suunatud säär ja katvate kihtide maskid ei muutu.
- `facings.svg` sisaldab 21 joonistatud esiosa. Igas tulbas on ühe ajastu kolm varianti. Punane kanal määrab varju, roheline teise kanga ja sinine niidi. `portrait_wash.svg` lisab näo varjud, valguslaigud ja soojad toonid. Mõlemad kasutavad kaugvaateks vähendatud tekstuuritasemeid. `portrait_fit.gd` kohendab kulmukaart ja kübara esiserva üks kord, enne liigutuste rakendamist.

### Mudelite taastootmine ja kontroll

Käivita projekti juurkaustas. Mudeligeneraator vajab Blenderit koos NumPy ja SciPyga ning kasutab projekti enda HC-luustikku. Viimane parameeter salvestab ka eraldi muudetava Blenderi faili. Blenderit on vaja mudelite loomiseks, mäng kasutab valmis GLB-faile.

```sh
blender -b --factory-startup --python-exit-code 1 --python tools/wardrobe/town_tailor.py -- /tmp/linlased.blend
godot --headless --import
godot --headless -s tests/town_wardrobe.gd
godot --headless -s tests/town_fitting_room.gd
godot --resolution 1600x960 -s tests/town_fitting_room.gd -- /tmp/proov et
godot --resolution 1800x900 -s tests/resident_lookbook.gd -- /tmp/roivad all
godot --resolution 900x830 -s tests/resident_lookbook.gd -- /tmp/naod portraits
```

## Maalitud nahk, juuksed ja rõivad

Linlase, sõduri ja rätsepa eelvaate mudel kasutab sama rõivamaali. Näo ja jäsemete pintslitõmbed on keha tekstuuris. Soengutel on eraldi maalikoordinaadid ja ripsmetel oma ala kulmukaardil. Läbipaistvatel juuksekaartidel järgib pintslijälg iga loki, patsi ja habemekarva suunda. Rõiva esi- ja seljapaani voldid järgivad lõiget, muster ja värv tulevad tellimusest. Maailmakaardi neljal kaugmudelil on nende enda pinnale maalitud tekstuurid.

Maali uuendamiseks käivita projekti juurkaustas Pythoniga vastav fail kaustast `tools/wardrobe`. `portrait_pigment.py` loob nahatekstuurid, `groom_pigment.py` soengud ja silmad, `costume_pigment.py` rõivapaanid ning `marker_pigment.py` kaugmudelite maali. Skriptid kasutavad Pillow’, NumPy, SciPy ja VTK teeke. Uue soengu esimeste maalikoordinaatide tegemiseks kasutatakse lisaks xatlas 0.0.11. Godot impordib valmis rõivapaanid 32-kihilise tekstuurina ja loob igale kihile eraldi kaugvaate tasemed.

## Rätsepa riided (rõivadisainerist)

Kõigi seitsme ajastu linlased kannavad rätsepa kujundatud rõivaid. Need on samal HC-luustikul nagu kehad. Kood: `scripts/tailor_outfits.gd`, varjutaja `scripts/tailor_cloth.gdshader`.

- Failid: `assets/people/hc/tailor/<ajastu>_<sugu>_<pesa>_<n>.glb` ja `catalog.json`. Kataloogis on pesad (särk, kuub, püksid, seelik, põll, mähised, jalanõud, vöö, üleriie, peakate, kaelaehe, sõlg, käeehted), iga ajastu ja soo rõivavariandid, nende kangas ning kangatabelid (materjalid, värvid, mustrid, äärepaelad, pisted, niidid, kudumisviisid).
- Iga variant on tehtud selle ajastu standardkomplekti sees, nii et kihid ja vöö kokkutõmme klapivad. Keha osad, mis jäävad riiete alla, eemaldatakse (`BodyCut`, kolmnurkade keskpunktide järgi).
- Standardriietus = iga pesa esimene variant. Linlastel varieeruvad värvid (ajastu looduslikud värvid, nahatoonid) inimese seemne järgi.
- **Rätsepa maja** (`tailor`, kiviajast alates): valmis hoone infopaneelis on nupp **„Disaini riideid“**. Kujundaja on mängusisene rõivadisaineri versioon: 3D eelvaade (pööramine lohistades, suum rulliga), igas pesas rõiva valik ning kangas: materjal, põhivärv, muster ja teine värv, äärepael ja selle värvid ja laius, õmbluste pistetüüp ja niit, kudumisviis (villane või linane kangas) ning kulumine. Kujundus salvestub hoonesse (`tailorOutfits`, mängu salvestusega kaasas) ja kehtib selle linna meestele ja naistele.
- Rätsepa põhilõiget täiendavad ameti- ja kliimakihid. Rätsepa tellitud rõivas ning selle värv ja muster jäävad alles. Vajadusel lisab elanik vaba üleriide- või põllepesa kaudu tööpõlle või ilmastikule sobiva mantli.
- Turvisetöökoja pinnaviimistlused sõltuvad tellitud peakattest ja rüüst. Mäng kuvab tellimise eel viimistluse materjalikulu ja lisatööaja. Viimistlus on nähtav töökoja alusel, linna jõudnud üksusel ja lahinguvaates.
- Kauguses kasutavad lõigatud kehavõrgud ja rõivad lihtsamaid geomeetriatasemeid. Algsete kangaste kaugvaate indeksid genereerib `godot --headless -s tools/wardrobe/early_lods.gd`. Lähivaates jäävad alles algsed õmblused ja sama luustik.
- Rätsep arvestab eraldi voodri ja kinnituste materjali ning tööaega. Kohaliku töökoja viimistletud partii jõuab selle linna elanikeni. Valitud pikematel rõivastel saab muuta ka allääre pikkust või laiust.
- Hilisemate lõigete ehitamiseks käivita projekti juurkaustas `python tools/wardrobe/patterns.py`, `python tools/wardrobe/panels.py`, `python tools/wardrobe/preserved_textiles.py` ning seejärel `python tools/wardrobe/fit.py` ja `python tools/wardrobe/layers.py`. Juba küpsetatud võrgud, lõikevariandid ja naha katvuse andmed asuvad kaustas `assets/people/hc/tailor/fitted/`. Mäng kasutab neid otse.

Uute riiete eksport (rõivadisaineri kaustas): `python3 tools/export_game.py <mängu kaust>` (vajab käimas `web/` serverit) ja varjutaja `python3 tools/export_shader.py <mängu kaust>`. Pärast eksporti pane uute `.glb.import` failide sisse `meshes/force_disable_compression=true` ja `meshes/generate_lods=false`, siis seamete täpsus jääb alles.

Töötava rätsepa käes on tellitud kangas. Lõikamisel, ühendamisel ja viimistlemisel muutub töödeldava detaili kuju. Rätsep töötab linna päevakava järgi. Materjalipuuduse, lõuna või öö ajal jääb pooleliolev töö järgmise vahetuseni ootele. Väliskleidi ja kuue all peidab mäng kaetud aluskanga kolmnurgad ning jätab kaeluse, kätised ja palistuse nähtavale vastavalt valitud lõikele.

Valmis turvisetöökoja infopaneelist ja linna väljaõppemenüüst saab avada varustuse töökoja. Valitud kiivri, turvise, kantide ja voodri hind arvestatakse üksuse tellimisel. Eritellimus sisaldab sobitamisaega. Väljaõpetaja läheb esmalt võimaluse korral turvisetöökotta ja seejärel harjutama. Töö ajal on komplekt nähtav puidust alusel.

Proovid: `tests/tailor_showcase.gd` (inimesed ajastu kaupa), `tests/tailor_panel.gd` (kujundaja), `tests/tailor_house.gd` (hoone mudelid), `tests/tailor_game.gd` (rätsepa maja mängus).

## MPFB2 süsteem (varu)

Süsteem asub failides `scripts/human_factory.gd` (kehad, riided, tööriistad), `scripts/human_rig.gd` (luustiku sobitus) ja `data/human_outfits.json` (riidekomplektid). Kuni MPFB2 kehasid pole, kasutab mäng edasi vana mudelit `human_far.glb`; uued failid hakkavad kehtima kohe, kui need on õiges kohas.

## Failide asukohad

- Kehad: `assets/people/bodies/man.glb`, `woman.glb`, `boy.glb`, `girl.glb`
- Riided: `assets/people/clothes/<eseme_id>/<keha>.glb`, näiteks `clothes/iron_wool_tunic/woman.glb`
- Soengud, habemed ja peakatted on samuti riided: `clothes/mh_braid/woman.glb`, `clothes/mh_beard_long/man.glb`
- Sõdurite relvad, kilbid ja hobused: `assets/soldiers/split/<väeliik>.glb` (vt „Sõdurid”)
- Tööriistad: `assets/people/equipment/<nimi>.glb` (nimed on JSON-i `tools` all, nt `bronze_axe`)

Kui mõne keha jaoks riidefail puudub, jäetakse see ese vahele ega peideta selle all olevat kehaosa.

## Keha eksport MPFB2-st (Blender)

1. Loo inimene MPFB2-ga. Laste jaoks vähenda vanust, nii et keha proportsioonid muutuvad.
2. Lisa luustik **Game engine**. Sama luustikutüüp peab olema kõigil neljal kehal.
3. Lõika kehavõrk tsoonideks ja anna objektidele nimed `body_head`, `body_neck`, `body_torso`, `body_hips`, `body_upperarms`, `body_forearms`, `body_hands`, `body_thighs`, `body_shins`, `body_feet`. Riided peidavad katvaid tsoone; ilma tükeldamiseta keha toimib ka, aga võib riietest läbi paista.
4. Ekspordi glTF Binary (.glb), +Y üles, meetrites, ainult keha ja luustik. Animatsioone pole vaja: mäng liigutab luid ise.

Mäng leiab luud levinud nimede järgi (MPFB/Unreal, Godoti humanoid, Mixamo, MakeHumani vaikeluustik). Kui mõni luu ei leia vastet, lisa JSON-is kehale `"bones": {"hand_R": "tegelik_nimi"}`. T- või A-asend pööratakse automaatselt käed-all asendiks.

## Riide eksport

1. Modelleeri riie MakeHumani baaskeha peal ja tee sellest MPFB2 riie (MakeClothes). Siis sobib see kõigile neljale kehale.
2. Pane riie igale kehale selga, kontrolli läbivust ja ekspordi iga keha kohta eraldi: ainult riidevõrk koos luustikuga, nahastatult.
3. Tekstuurid tee heledad või hallid: mäng värvib riiet JSON-i `tints` värvidega (looduslikud värvid: värvimata vill, madar, sinerõigas, ristirohi jne).
4. Kihid: aluspesu < särk < püksid < kuub < põll < vöö < keep < peakate. Ülemine kiht peab olema Blenderis kehast veidi kaugemal.

## Mängus kasutamine

```gdscript
const Humans=preload("res://scripts/human_factory.gd")
var person:=Humans.create("woman",era,"farm",seed)  # mees/naine/poiss/tüdruk
person.scale=Vector3.ONE*1.66
Humans.equip_job(person,"farm",era)   # ajastu tööriist kätte
Humans.set_era(person,era)            # igal kaadril; vahetab riided, kui ajastu muutus
```

Ühendatud on detailvaate töölised, ehitajad, õpetaja, kaubakandjad, asunik, asula elanikud (üks neist on laps), maailmal liikuvad asunikud (mees, naine ja laps) ja kaupmehed ning lahingu ja detailvaate sõdurid.

Test: `godot --headless --path . -s tests/human_outfits.gd`

## Proovivarad, tekstuurid ja näidispildid

`assets/people/bodies` sisaldab MPFB2 andmetest tehtud kehasid (mees 1,80 m, naine 1,61 m, poiss 1,30 m, tüdruk 1,21 m) ja `assets/people/clothes` automaatseid proovirõivaid kõigi ajastute riietele. Riiete ja väeliikide nimekiri tehakse skriptiga `tools/outfits.py` (`data/human_outfits.json`), kehad, rõivad ja tekstuurid skriptiga `tools/mpfb_bodies.py` (allikad ja käsud: `assets/people/ALLIKAD.md`). Proovirõivas asendub päris riidega, kui sama nimega fail üle kirjutada.

Tekstuurid on kaustas `assets/people/textures` ja glb-failid viitavad neile (neid ei korrata igas failis):
- `skin_<keha>_albedo/normal/orm.png`: küpsetatud nahk MPFB2 maskidega (huuled, silmalaud, kõrvad, küüned), põsepuna, joonistatud kulmud, mehel habemetüü, poorid normaalkaardis.
- `<kangas>_albedo/normal/orm.png`: korduvad kangad 1024×1024 (varem 512): linane, villane, toimne, kalasaba, ruuduline, triibuline, brokaat, kudum, vilt, tepitud, teksariie, trikoo, nahk, toornahk, õliriie, karusnahk, õled, juuksed, punutud juuksed, metall, rõngasrüü, plaatrüü ja laiguline välivorm. Albedo on hall (välivormil värviline), mäng värvib riided JSON-i `tints` värvidega.
- Riietel on tipuvärvides varjud: voldid, kaenlaalused, jalgevahe ning vanematel ajastutel äärte mustus. `HumanFactory.tint()` lülitab tipuvärvid sisse.
- Importimisel on mipmapid ja VRAM-tihendus (ETC2/ASTC Androidile), normaalkaardid normaalkaardi režiimis.

## Animatsioonid

Liigutused tulevad Quaternius Universal Animation Library 1 ja 2 teegist (CC0, 49 klippi: seismine, kõnd, jooks, hiilimine, kandmine, istumine, kükitamine, rääkimine, puu raiumine, saagi korjamine, külvamine, kastmine, viskamine, söömine, tantsimine, mõõgavõitlus, kilp, tulirelv, tabamus, surm jne). `tools/retarget_ual.py` kannab need iga keha luustikule üle (`assets/people/animations/<keha>.glb`):

- iga luu maailmapöörde muutus allika puhkeasendi suhtes kantakse MPFB2 luule, mille puhkeasend pööratakse enne allika omaga samaks (luu suund ja teine telg, nt peopesa põiki); sõrmed tulevad kaasa;
- puusa nihe skaleeritakse puusa kõrguste suhtega;
- seisuasendites tuuakse jalad lähemale ja pannakse maapinnale (allika „valmis” asend on laiade jalgadega).

Mängus lisab `HumanFactory.create` igale uuele inimesele AnimationPlayeri ja `HumanMotion.apply` valib klipi tegevuse järgi (`scripts/human_clips.gd`), teeb sujuva ülemineku ja liigutab aega mänguaja järgi (paus peatab). Tööriist on rusikas (`HumanRig.grip_frame`): vars läheb väikese sõrme poolt pöidla poole ja kirve pea kaldub löögi suunas.

### Käitumiskiht (töörütmid, üleminekud, pööramine)

Kõik siin on ainult välimus: simulatsiooni olekut, töö tempot, toodangut ega asukohti ei muudeta (ehitajate proovis jäid staatused ja valmis hooned samaks).

- **Töörütmid** (`Clips.ROUTINES`): iga tegevus on lõikude jada, nt ehitaja vasardab, laskub põlvele, sätib, tõstab materjali; raiuja raiub mitu korda ja puhkab hetke; valvur vaatab ringi; jutustaja noogutab ja raputab pead. Inimene alustab jada oma seemnest sõltuvast kohast, korduste arv muutub ±30 %, igaühel on veidi oma töötempo (±7 %) ning korduv klipp algab inimese oma kohast, nii et kõrvuti töötajad ei liigu ühes taktis.
- **Seisjad** vaatavad aeg-ajalt ringi ja muudavad asendit; lapsed vahel hüplevad.
- **Maas istumine ja söömine**: teegi `sit` eeldab tooli, mida külas pole, seega istuvad elanikud nüüd maas (jalad ees või põlved üleval) ja söövad maas istudes (kauss süles, käsi suhu). Istumiselt söömisele minnes ei tõusta vahepeal püsti; maast kohe minema hakates on üleminek pikem. Istuma laskutakse ja püsti tõustakse eraldi üleminekuga (`activity_sit_ground_down/_up`, tehakse luustikule mängu käivitamisel nagu teisedki `activity_*` klipid).
- **Kõnnak kiiruse järgi**: kõnd, sörk või jooks valitakse mõõdetud liikumiskiiruse järgi (piirid `JOG_SPEED` 3,7 ja `SPRINT_SPEED` 5,3 m/s); vahetus toimub alles siis, kui uus kiirus püsib 0,4 s.
- **Sujuv pööramine**: kutsuja annab suuna nagu varem (`rotation.y`), inimene keerab sinna piiratud nurkkiirusega (lühemat teed). Käänakus kaldub keha veidi sissepoole ja pea vaatab pöörde suunda ette (lähemal kui 45 m). Mudelil meta `motion_no_turn` lülitab selle välja.
- **Seltskond ja pilk** (`village_life.gd`): vestlejad pööravad näo ja pilgu lähima vestluskaaslase poole; istujad ja sööjad on näoga seltskonna keskele ning vaatavad paar sekundit korraga eri liikmeid. `HumanMotion.look_point` (maailmapunkt) pöörab pead sujuvalt kuni 0,95 rad, selja taha ei väänata.
- **Kalur** tõstab töörütmi `hold_up` lõigus saagi üles (kala on siis nähtav).
- **Löögiheli**: raiumise, kaevandamise ja vasardamise heli tuleb ainult löögiklipi löögihetkel (mitte puhkehetkel); ehitaja vasar kõlab puiduna, sepp ja müürsepp kivina/metallina.

| Tegevus | Töörütm (klipid) |
|---|---|
| seisab | oma seisuasend, ringivaatamine, käed rinnal |
| kõnnib | walk / jog / sprint kiiruse järgi; kannab: walk_carry; hiilib: sneak |
| raiub | chop (mitu lööki), puhkehetk |
| kaevandab | activity_mine, puhkehetk |
| ehitab | vasardamine, põlvitamine, sättimine, materjali tõstmine |
| sepistab, sulatab | activity_forge, sättimine |
| korjab | harvest, pick_up |
| harib, külvab | plant, harvest, activity_dig |
| püüab kala | activity_fishing, saagi tõstmine, ringivaatamine |
| jahib | kükk, viskamine, ringivaatamine |
| karjatab | activity_herd, kepp ees, ringivaatamine |
| õpib, kaupleb | activity_study / activity_trade, rääkimine, noogutus |
| räägib | talk, noogutus, peaga eitamine, käed rinnal |
| istub | maas istumine (jalad ees / põlved üleval) |
| sööb | maas istudes söömine (activity_sit_eat), vahepeal lihtsalt istub |
| mängib | dance, viskamine, noogutus |
| valvab | kilbiga seis, ringivaatamine |
| harjutab (sõdur) | sword_idle, sword_a/b/c, sword_block, shield_bash, sword_attack |

Sõdurite jalad (sammud, labajalad, seisuasend) tulevad samast teegist, ülakeha ja relvad sõduri enda liigutusest, et relv jääks kätte (test: käsi relvakäest alla 0,22 m). Rünnaku ja tabamuse ajal on jalad võitlusasendis (`sword_idle`). Surma, odaseina (`brace`) ja kilbimüüri (`shield_wall`) ajal järgib kogu keha (ka jalad) sõduri enda liigutust, et keha ja relv kukuksid/laskuksid koos.

Detailkaardil teel liikuv vägi marsib rivisammul (`walk_formal`). Lahingus ja teel järgivad riietatud sõdurite sammud läbitud maad (jalad ei libise). Lahinguvaates (`battle_view.gd`): haavatud sõdur võpatab (`hit`; oma animatsioonita kiviaja sõdalastel arvutatud võpatus), paigal seisev odasein ja kilbimüür kasutavad oma seisuliigutust (animatsioonita sõdalased laskuvad madalasse valmisasendisse) ning langenud sõdur ei kao enam kohe: ta mängib surmaliigutuse (oma animatsioonita sõdur kukub selili), lamab umbes 9 s ja vajub siis maasse. Korraga hoitakse kuni 180 langenut. Põgenenud sõdur kaob nagu varem. Proov: `tests/battle_fallen.gd`.

Ratsanikel jääb senine liigutus. Seelikud on reite küljes pehmemalt, et kükitades ei paisuks.

Pildid ja testid:
- `godot --headless --path . -s tests/human_routines.gd` (töörütmid, istumine, kõnnak, pööramine, paus, löögiheli)
- `godot --path . --resolution 1600x900 -s tests/human_behaviour_showcase.gd -- <kaust>` (töörütmid ajas, `kaitumine.png`)
- `godot --path . --resolution 1600x900 -s tests/human_social_showcase.gd -- <kaust>` (ringis istujad ja vestlejad, `seltskond.png`)
- `godot --path . --resolution 1600x900 -s tests/battle_fallen.gd -- <kaust>` (lahingus langemine, `lahing_langemine.png`)
- `godot --path . --resolution 1600x900 -s tests/battle_live_view.gd -- <kaust>` (päris mängu välilahing: tabamused, surmaliigutus, langenud; `FOH_BATTLE_ZOOM=16` lähivaateks)
- `godot --headless --path . -s tests/human_motion_bench.gd` (150 inimese liigutuste arvutuse aeg kaadris)
- `godot --path . --resolution 1600x900 -s tests/human_showcase.gd -- <kaust>` (üldvaade majaga; lisa `lähivaade` või `nägu`)
- `godot --path . --resolution 1600x900 -s tests/human_detail_workers.gd -- <kaust>` (detailvaate töölised, ajastu vahetus)
- `godot --path . --resolution 1600x900 -s tests/human_animations.gd -- <kaust>` (kõik liigutused)
- `godot --path . --resolution 1600x900 -s tests/human_hair_showcase.gd -- <kaust>` (kõik soengud ja habemed, `soengud.png`)
- `godot --path . --resolution 1600x900 -s tests/human_outfits_showcase.gd -- <kaust>` (iga ajastu 5 mehe ja 5 naise riietust, `riietused_<ajastu>.png`)
- `godot --path . --resolution 1600x900 -s tests/human_soldiers.gd -- <kaust>` (kõik väeliigid, käte asukoha kontroll, `sodurid.png`)

Ilma graafikata (`--headless`) testid kontrollivad sama, kuid pilte ei salvesta.

## Riiete langemine

Rõivad ei kleepu kehale: `tools/mpfb_bodies.py` (`drape`) täidab abivõrgu nõgusad kohad (rinna vahe, selja nõgusus, kõhulihaste vaod, jalgevahe) kuni 2,5 cm ulatuses ja kõik kihid tehakse sellelt samalt pinnalt, nii et kihid (särk, kuub, vöö, põll) ei lõika üksteisest läbi. Riiete servad (kaelus, varrukaotsad, alläär) silutakse piki serva, et need ei oleks sakilised. Püksisääred on lahedamad kui säärised ja sukad, saapasäärte all kitsamad. Heledatel kangastel pole suuri laike. Inimestel on veidi erinev nahatoon (`HumanFactory.tint_skin`).

## Päris riided

Raua-, kesk-, tööstus- ja moodsa ajastu riietes on osaliselt päris MakeHumani CC0 rõivad (`mhc_*`: viikingi kuub, püksid ja saapad; teksasärk ja teksased, jope, ülikond, töötunked, naiste pluus ja seelik; kingad, tossud, poolsaapad, kaabu). Need sobitatakse kehale mhclo-ga, peidavad all olevad kehaosad (`delete_verts` järgi) ja kannavad oma tekstuuri (värvi ei muudeta). Ülejäänud riided on endiselt genereeritud (`tools/mpfb_bodies.py`); neil on nüüd palistused (tumedam kahekordne äär ja hele volditud serv) ning seelikud langevad allapoole laiemaks.

## Soengud, habemed, kulmud ja ripsmed

Soengud on päris juuksekaartidega MakeHumani varad (CC0): MakeHumani süsteemi soengud, kogukonna CC0 soengupakk ja viikingi komplekt (soeng, habe, vuntsid). `tools/mh_hair.py` sobitab need iga keha külge mhclo failiga (nagu silmad), muudab tekstuuri halliks (alfa jääb, et juuksesalgud oleksid läbipaistvad) ja mäng värvib selle juuksevärviga. Habe ja soeng on sama värvi. Kehadel on ka päris kulmud ja ripsmed (eraldi võrgud keha failis); nahale maalitud kulm on nõrk alustoon. Mütsid ja kiivrid peidavad juuksed. Allikad: `assets/people/ALLIKAD.md`.

## Sõdurid

`HumanFactory.dress_soldier(model, kind, team, seed, scale)` paneb lahingu sõdurimudelile uue inimese, kellel on väeliigi riided (`units` JSON-is) ja tiimivärv. Iga kaader kannab `follow_soldier(model)` sõduri luustiku asendi uuele inimesele, nii et relv jääb kätte (test kontrollib, et käsi on relvakäest alla 0,22 m).

- Sõdurimudelid on skriptiga `tools/split_soldiers.py` jagatud kaheks võrguks: `SoldierBody` (vana keha) ja `SoldierGear` (relvad, kilbid, hobune). Lähedal (alla 40 m) on näha uus inimene + `SoldierGear`, kaugemal vana keha (LOD), mis hoiab suure armee kiire.
- Riietatud on 28 väeliiki 37-st. Masinamudelitega väeliigid (sõjavanker, müürilõhkuja, piiramistorn, katapult, väli- ja vintraudne suurtükk, kuulipilduja- ja tankitõrjerühm, motoriseeritud jalavägi) kasutavad veel oma senist meeskonda.

## Ajastute riidekomplektid, soengud ja habemed

Igal ajastul on 5 riietust mehele ja 5 naisele, 5 soengut kummalegi ning habemete valik (tühi kirje tähendab habemeta meest, nii et habe on ainult osal meestest). Valik tehakse inimese seemne järgi püsivalt. Poiss kannab mehe ja tüdruk naise riietust, aga ilma `drop` kohtadeta (ehted, vöö, põll jne).

### Kiviaeg

- **Mees:**
  - Nahkriided: Nahkne niudevöö, Nahkne kuub, Nahksäärised, Nahkkingad (mokassiinid)
  - Talveriided: Nahkne niudevöö, Nahkne kuub, Nahksäärised, Nahkkingad (mokassiinid), Karusnahkne keep
  - Karusnahkne vest: Nahkne niudevöö, Karusnahkne vest, Nahksäärised, Nahkkingad (mokassiinid), Merevaigust ja hambaripatsitega kaelakee
  - Säärsaabastega: Nahkne niudevöö, Nahkne kuub, Nahksäärised, Karusnahksed säärsaapad, Karusnahkne õlakate
  - Suveriided: Nahkne niudevöö, Nahkne põll-seelik, Karusnahkne õlakate, Nahkkingad (mokassiinid)
- **Naine:**
  - Nahkkleit: Pikk nahkkleit, Nahksäärised, Nahkkingad (mokassiinid), Merevaigust ja hambaripatsitega kaelakee
  - Talvekleit: Pikk nahkkleit, Nahksäärised, Nahkkingad (mokassiinid), Karusnahkne keep
  - Seelik ja vest: Pikk nahkseelik, Karusnahkne vest, Nahkkingad (mokassiinid), Merevaigust ja hambaripatsitega kaelakee
  - Karusnahaga: Pikk nahkkleit, Karusnahksed säärsaapad, Karusnahkne õlakate
  - Niinseelik: Niinest seelik, Nahkne pluus, Nahksäärised, Nahkkingad (mokassiinid), Merevaigust ja hambaripatsitega kaelakee
- **Soengud:** mees: Pikk narmendav, Pikad lahtised juuksed, Sasitud, Lühike narmendav, Lühike sasitud; naine: Pikad lahtised juuksed, Pikk narmendav, Pats, Pikad lokid, Prantsuse pats
- **Habemed:** Pikk habe vuntsidega, Pikk lõuahabe (habe on umbes 60% meestest)
- **Ametite lisad:** hunter: Karusnahkne kapuuts, Karusnahkne keep

### Pronksiaeg

- **Mees:**
  - Mähisrõivas: Villane mähisrõivas, Ümar villane keep, Villane vildikübar, Nahkkingad
  - Lühike kuub: Lühike villane kuub, Nahkvöö pronkspandlaga, Nahkkingad
  - Mähis ja kaelavõru: Villane mähisrõivas, Nahkkingad, Pronksist kaelavõru
  - Põlvseelik ja keep: Villane põlvseelik, Ümar villane keep, Nahkvöö pronkspandlaga, Nahkkingad
  - Kuub ja keep: Lühike villane kuub, Ümar villane keep, Villane vildikübar, Nahkkingad
- **Naine:**
  - Nööriseelik: Lühikeste varrukatega villane pluus, Nööriseelik, Pronksist vööketas, Nahkkingad, Pronksist kaelavõru
  - Pikk seelik: Lühikeste varrukatega villane pluus, Pikk villane seelik, Pronksist vööketas, Nahkkingad
  - Õlarätiga: Lühikeste varrukatega villane pluus, Pikk villane seelik, Villane õlarätt, Nahkkingad, Juuksevõrk
  - Villane kleit: Pikk villane kleit, Pronksist vööketas, Ümar villane keep, Nahkkingad
  - Nööriseelik ja keep: Lühikeste varrukatega villane pluus, Nööriseelik, Ümar villane keep, Nahkkingad
- **Soengud:** mees: Pikad lahtised juuksed, Lühike narmendav, Sasitud, Lühike sasitud, Hobusesaba; naine: Pats, Prantsuse pats, Pikad lahtised juuksed, Sasitud nutsu, Patsinutsu
- **Habemed:** Pikk habe vuntsidega, Pikk lõuahabe, Vuntsid (habe on umbes 60% meestest)
- **Ametite lisad:** bronze_foundry: Nahkpõll

### Rauaaeg

- **Mees:**
  - Kuub ja püksid: Linane särk, Villased püksid, Villane kuub, Pastlad ja säärepaelad, Vöö ja nuga
  - Mantliga: Linane särk, Villased püksid, Villane kuub, Pastlad ja säärepaelad, Vöö ja nuga, Mantel hoburaudsõlega
  - Ruuduline kuub: Linane särk, Kalasabakoes püksid, Ruuduline villane kuub, Pastlad ja säärepaelad, Vöö ja nuga
  - Talveriided: Linane särk, Villased püksid, Villane kuub, Pastlad ja säärepaelad, Mantel hoburaudsõlega, Villane müts
  - Pidulik: Linane särk, Kalasabakoes püksid, Villane kuub, Pastlad ja säärepaelad, Vöö ja nuga, Keerdkaelavõru
- **Naine:**
  - Vaipseelik: Pikk linane särk, Villane vaipseelik, Pastlad ja säärepaelad, Kaelavõru ja rinnalehed
  - Sõbaga: Pikk linane särk, Villane vaipseelik, Õlarätt (sõba), Pastlad ja säärepaelad, Kaelavõru ja rinnalehed
  - Peplos: Pikk linane särk, Villane peplos-kleit, Pastlad ja säärepaelad, Kaelavõru ja rinnalehed
  - Triibuline seelik: Pikk linane särk, Triibuline villane seelik, Õlarätt (sõba), Pastlad ja säärepaelad
  - Ruuduline seelik ja põll: Pikk linane särk, Ruuduline vaipseelik, Linane põll, Pastlad ja säärepaelad, Pronksspiraalidega peapael
- **Soengud:** mees: Viikingi pats, Pikad lahtised juuksed, Lühike sasitud, Sasitud, Hobusesaba; naine: Pats, Prantsuse pats, Patsinutsu, Pikad lahtised juuksed, Sasitud nutsu
- **Habemed:** Pikk habe vuntsidega, Vuntsid, Pikk lõuahabe (habe on umbes 60% meestest)
- **Ametite lisad:** smith: Nahkpõll; smelter: Nahkpõll

### Keskaeg

- **Mees:**
  - Põlvini kuub: Linane särk, Villased sukkpüksid, Põlvini villane kuub, Pöördkingad, Vöö ja kukkur
  - Kapuutsiga: Linane särk, Villased sukkpüksid, Põlvini villane kuub, Pöördkingad, Vöö ja kukkur, Kapuuts õlakattega
  - Pealiskuub: Linane särk, Villased sukkpüksid, Põlvini villane kuub, Varrukateta pealiskuub, Pöördkingad
  - Lühike kuub ja saapad: Linane särk, Villased sukkpüksid, Lühike villane kuub, Villane mantel, Nahksaapad, Vöö ja kukkur
  - Pikk rüü: Linane särk, Pikk villane rüü, Vöö ja kukkur, Pöördkingad
- **Naine:**
  - Villane kleit: Linane alussärk, Pikk villane kleit, Pöördkingad
  - Põll ja peakate: Linane alussärk, Pikk villane kleit, Põll, Linane peakate, Pöördkingad
  - Pealiskleit: Linane alussärk, Pikk villane kleit, Varrukateta pealiskleit, Pöördkingad
  - Mantliga: Linane alussärk, Pikk villane kleit, Villane mantel, Linane peakate, Pöördkingad
  - Triibuline kleit: Linane alussärk, Triibuline villane kleit, Põll, Pöördkingad
- **Soengud:** mees: Potisoeng, Lühike sasitud, Lühike, Sasitud, Sissekeeratud polkpea; naine: Pats, Patsinutsu, Sasitud nutsu, Prantsuse pats, Pikad lahtised juuksed
- **Habemed:** Pikk lõuahabe, Pikk habe vuntsidega (habe on umbes 33% meestest)
- **Ametite lisad:** farm: Õlgkübar; smith: Nahkpõll

### Renessanss

- **Mees:**
  - Vamss ja barett: Krae ja kurrutatud kätistega särk, Vamss, Pluuderpüksid, Villased sukad, Nahkkingad, Barett
  - Brokaatvamss: Krae ja kurrutatud kätistega särk, Brokaatvamss, Pluuderpüksid, Villased sukad, Nahkkingad
  - Nahkvest: Krae ja kurrutatud kätistega särk, Vamss, Nahkvest, Pluuderpüksid, Villased sukad, Nahkkingad
  - Pikk kuub: Krae ja kurrutatud kätistega särk, Vamss, Põlvini kuub, Pluuderpüksid, Villased sukad, Nahkkingad, Barett
  - Tööriided: Krae ja kurrutatud kätistega särk, Nahkvest, Laiad püksid, Säärsaapad
- **Naine:**
  - Liibuga kleit ja tanu: Linane särk, Liibuga kleit, Põll, Tanu, Nahkkingad
  - Brokaatkleit: Linane särk, Brokaatkleit, Nahkkingad
  - Triibuline seelik: Linane särk, Liivik, Triibuline seelik, Põll, Nahkkingad
  - Õlarätiga: Linane särk, Liibuga kleit, Õlarätt, Tanu, Nahkkingad
  - Liivik ja seelik: Linane särk, Liivik, Pikk seelik, Õlarätt, Nahkkingad
- **Soengud:** mees: Sissekeeratud polkpea, Potisoeng, Lühike, Väga lühike, Lühike sasitud; naine: Patsinutsu, Sasitud nutsu, Pats, Pikad lahtised juuksed, Sissekeeratud polkpea
- **Habemed:** Pikk lõuahabe, Vuntsid, Pikk habe vuntsidega (habe on umbes 60% meestest)
- **Ametite lisad:** farm: Õlgkübar; smith: Nahkpõll; printer: Nahkpõll

### Tööstusajastu

- **Mees:**
  - Traksidega: Puuvillane särk, Villased püksid traksidega, Säärsaapad, Nokamüts
  - Vest ja pintsak: Puuvillane särk, Vest, Villased püksid traksidega, Villane pintsak, Säärsaapad
  - Kampsun: Puuvillane särk, Kootud kampsun, Villased püksid traksidega, Säärsaapad, Nokamüts
  - Mantel ja kõvakübar: Puuvillane särk, Vest, Pikk mantel, Villased püksid traksidega, Säärsaapad, Kõvakübar
  - Tööpõll: Puuvillane särk, Villased püksid traksidega, Nahkpõll, Säärsaapad
- **Naine:**
  - Pearätt ja põll: Pikkade varrukatega pluus, Pikk seelik, Põll, Pearätt, Säärsaapad
  - Triibuline rahvaseelik: Pikkade varrukatega pluus, Triibuline rahvaseelik, Põll, Pearätt, Säärsaapad
  - Suurrätiga: Pikkade varrukatega pluus, Pikk seelik, Villane suurrätt, Säärsaapad
  - Pikk kleit: Pikk kleit, Põll, Säärsaapad
  - Ruuduline seelik ja jakk: Pikkade varrukatega pluus, Ruuduline seelik, Kootud jakk, Säärsaapad
- **Soengud:** mees: Lühike, Lühike siledaks kammitud, Väga lühike, Sasitud, Lühike sasitud; naine: Sasitud nutsu, Patsinutsu, Hobusesaba, Pats, Prantsuse pats
- **Habemed:** Vuntsid, Pikk habe vuntsidega (habe on umbes 60% meestest)
- **Ametite lisad:** fisher: Õlirõivast vihmamantel; farm: Õlgkübar; steelworks: Nahkpõll

### Moodne ajastu

- **Mees:**
  - T-särk ja teksad: T-särk, Teksapüksid, Spordijalatsid
  - Jopega: T-särk, Teksapüksid, Jope, Spordijalatsid
  - Kampsun: Kootud kampsun, Riidest püksid, Kingad
  - Särk ja püksid: Nööpidega särk, Riidest püksid, Kingad
  - Dressipluus: T-särk, Kapuutsiga dressipluus, Teksapüksid, Spordijalatsid, Nokkmüts
- **Naine:**
  - Pluus ja teksad: Pluus, Teksapüksid, Kingad
  - T-särk ja seelik: T-särk, Põlvepikkune seelik, Spordijalatsid
  - Kampsun: Kootud kampsun, Teksapüksid, Kingad
  - Kleit: Põlvini kleit, Kingad
  - Jopega: T-särk, Teksapüksid, Jope, Spordijalatsid
- **Soengud:** mees: Lühike siledaks kammitud, Väga lühike, Lühike narmendav, Lühike, Sasitud; naine: Polkpea, Sirge polkpea tukaga, Hobusesaba, Poisipea, Pikad juuksed tukaga
- **Habemed:** Vuntsid, Pikk lõuahabe (habe on umbes 33% meestest)
- **Ametite lisad:** builder: Kiiver, Helkurvest; mine: Kiiver; autofactory: Tunked; refinery: Tunked, Kiiver

## Väeliikide riietus ja varustus

`units` seob iga väeliigi ajastu ja esemetega. Tiimivärviga esemed (vöörätt, käeside, kuub, varrukad) värvitakse mängija värviga. Soeng ja habe tulevad selle ajastu valikust. Relvad, kilbid ja hobune jäävad sõduri senisest mudelist (`SoldierGear`).

| Väeliik | Ajastu | Riietus ja varustus |
|---|---|---|
| Avastaja (`scout`) | Kiviaeg | Nahkne niudevöö, Nahkne kuub, Nahksäärised, Nahkkingad (mokassiinid), Karusnahkne kapuuts, Vägede värvi vööpael |
| Linna kaitsjad (`militia`) | Kiviaeg | Nahkne niudevöö, Nahkne kuub, Nahksäärised, Nahkkingad (mokassiinid), Vägede värvi vööpael |
| Tornikaitsja (`stone_guard`) | Kiviaeg | Nahkne niudevöö, Paksust nahast rüü, Nahksäärised, Karusnahksed säärsaapad, Vägede värvi vööpael |
| Kiviviskajad (`slinger`) | Kiviaeg | Nahkne niudevöö, Nahkne kuub, Nahksäärised, Nahkkingad (mokassiinid), Vägede värvi vööpael |
| Puuodamehed (`spearman`) | Kiviaeg | Nahkne niudevöö, Karusnahkne vest, Nahksäärised, Nahkkingad (mokassiinid), Karusnahkne õlakate, Vägede värvi vööpael |
| Kivikirvemehed (`axeman`) | Kiviaeg | Nahkne niudevöö, Paksust nahast rüü, Nahksäärised, Karusnahksed säärsaapad, Vägede värvi vööpael |
| Vibukütid (`archer`) | Kiviaeg | Nahkne niudevöö, Nahkne kuub, Nahksäärised, Nahkkingad (mokassiinid), Vägede värvi vööpael |
| Pronksodamees (`bronze_spearman`) | Pronksiaeg | Vägede värvi kuub, Pronksist rinnaturvis, Villane põlvseelik, Nahkkingad, Pronkskiiver |
| Pronkskirvemees (`bronze_axeman`) | Pronksiaeg | Vägede värvi kuub, Nahkrinnaturvis, Nahkkingad, Pronkskiiver |
| Pronksiaja vibukütt (`bronze_archer`) | Pronksiaeg | Vägede värvi kuub, Nahkkingad, Nahkvöö pronkspandlaga, Villane vildikübar |
| Sõjavanker (`chariot`) | Pronksiaeg | Vägede värvi kuub, Pronksist rinnaturvis, Nahkkingad, Pronkskiiver |
| Varajane ratsavägi (vana üksus) (`bronze_cavalry`) | Rauaaeg | Vägede värvi kuub, Nahkrinnaturvis, Villased püksid, Pastlad ja säärepaelad, Pronkskiiver |
| Raudmõõgamehed (`infantry`) | Rauaaeg | Linane särk, Vägede värvi kuub, Rõngassärk, Villased püksid, Pastlad ja säärepaelad, Negau tüüpi pronkskiiver |
| Ratsavägi (`cavalry`) | Rauaaeg | Linane särk, Vägede värvi kuub, Rõngassärk, Villased püksid, Pastlad ja säärepaelad, Negau tüüpi pronkskiiver, Mantel hoburaudsõlega |
| Rauaaja vibukütt (`iron_archer`) | Rauaaeg | Linane särk, Vägede värvi kuub, Villased püksid, Pastlad ja säärepaelad, Vöö ja nuga, Villane müts |
| Heiteodamees (`javelinman`) | Rauaaeg | Linane särk, Vägede värvi kuub, Villased püksid, Pastlad ja säärepaelad, Nahkrinnaturvis |
| Müürilõhkuja (`battering_ram`) | Rauaaeg | Linane särk, Vägede värvi kuub, Villased püksid, Pastlad ja säärepaelad |
| Piiramistorn (`siege_tower`) | Rauaaeg | Linane särk, Vägede värvi kuub, Villased püksid, Pastlad ja säärepaelad |
| Rüütel (`knight`) | Keskaeg | Linane särk, Pikk rõngasrüü, Vapikuub, Jalasoomus, Nahksaapad, Suurkiiver |
| Raskeratsavägi (`heavy_cavalry`) | Keskaeg | Linane särk, Pikk rõngasrüü, Plaatrinnaturvis, Vapikuub, Jalasoomus, Nahksaapad, Suurkiiver |
| Soomustatud jalaväelane (`man_at_arms`) | Keskaeg | Linane särk, Vatitikkimisega kuub, Rõngassärk, Vapikuub, Villased sukkpüksid, Nahksaapad, Rauast kübarkiiver |
| Hellebardimees (`halberdier`) | Keskaeg | Linane särk, Vatitikkimisega kuub, Vapikuub, Villased sukkpüksid, Nahksaapad, Rauast kübarkiiver |
| Ristvibumees (`crossbowman`) | Keskaeg | Linane särk, Vatitikkimisega kuub, Vapikuub, Villased sukkpüksid, Nahksaapad, Rauast kübarkiiver |
| Katapult (`catapult`) | Keskaeg | Linane särk, Lühike villane kuub, Vägede värvi vööpael, Villased sukkpüksid, Nahksaapad |
| Piigimees (`pikeman`) | Renessanss | Krae ja kurrutatud kätistega särk, Vägede värvi vamss, Plaatrinnaturvis, Pluuderpüksid, Villased sukad, Nahkkingad, Morion-kiiver |
| Musketärid (`musketeer`) | Renessanss | Krae ja kurrutatud kätistega särk, Vägede värvi vamss, Pluuderpüksid, Villased sukad, Säärsaapad, Laia äärega viltkübar, Ristirihmad |
| Arkebuusimees (`arquebusier`) | Renessanss | Krae ja kurrutatud kätistega särk, Vägede värvi vamss, Pluuderpüksid, Villased sukad, Nahkkingad, Morion-kiiver |
| Kürassiir (`cuirassier`) | Renessanss | Krae ja kurrutatud kätistega särk, Vägede värvi vamss, Plaatrinnaturvis, Käesoomus, Pluuderpüksid, Säärsaapad, Morion-kiiver |
| Välisuurtükk (`field_cannon`) | Renessanss | Krae ja kurrutatud kätistega särk, Vägede värvi vamss, Pluuderpüksid, Villased sukad, Nahkkingad, Laia äärega viltkübar |
| Püssimehed (`rifleman`) | Tööstusajastu | Puuvillane särk, Vormikuub, Valged vormipüksid, Sõjaväesaapad, Šako, Ristirihmad |
| Rivijalavägi (`line_infantry`) | Tööstusajastu | Puuvillane särk, Vormikuub, Valged vormipüksid, Sõjaväesaapad, Šako, Ristirihmad |
| Ratsalaskur (`dragoon`) | Tööstusajastu | Puuvillane särk, Vormikuub, Valged vormipüksid, Sõjaväesaapad, Vormimüts |
| Vintraudne suurtükk (`industrial_artillery`) | Tööstusajastu | Puuvillane särk, Vormikuub, Villased püksid traksidega, Sõjaväesaapad, Vormimüts |
| Moodne jalavägi (`modern_infantry`) | Moodne ajastu | T-särk, Laigulise mustriga välivormi jope, Laigulise mustriga välivormi püksid, Sõjaväesaapad, Lahingukiiver, Kuulivest, Vägede värvi käepael |
| Kuulipildujameeskond (`machinegun_team`) | Moodne ajastu | T-särk, Laigulise mustriga välivormi jope, Laigulise mustriga välivormi püksid, Sõjaväesaapad, Lahingukiiver, Kuulivest, Vägede värvi käepael |
| Tankitõrjerühm (`rocket_team`) | Moodne ajastu | T-särk, Laigulise mustriga välivormi jope, Laigulise mustriga välivormi püksid, Sõjaväesaapad, Lahingukiiver, Kuulivest, Vägede värvi käepael |
| Motoriseeritud jalavägi (`motorized`) | Moodne ajastu | T-särk, Laigulise mustriga välivormi jope, Laigulise mustriga välivormi püksid, Sõjaväesaapad, Lahingukiiver, Vägede värvi käepael |
