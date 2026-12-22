# Relvad ja võitlusliigutused

Kõik on ainult välimus. Väeliikide näitajad (kahju, ulatus, kiirus, hind), lahingureeglid ja salvestused ei muutu. Uued relvad on olemasolevate väeliikide **varustuse variandid**: salga sõdurid kannavad eri relvi, näiteks rauaaja mõõgamehed lühimõõka, pikka mõõka või habemega kirvest. Mängu ei lisandunud uusi väeliike ega uusi lahingureegleid. Kui relv peaks lahingus erinevalt mõjuma (näiteks nui soomuse vastu), on see eraldi tasakaalu otsus.

## Failid

- `scripts/weapon_arsenal.gd` sisaldab relvamudeleid, väeliikide relvavalikut, vanade lihtsate relvade eemaldamist ja relva kinnitamist kätte.
- `scripts/combat_moves.gd` sisaldab võitlusliigutusi: igal relvatüübil on 3 rünnakut ja 2 kaitset.
- `scripts/battle_view.gd` (`animate_arms`) valib lahingus, millist liigutust parajasti mängitakse.
- `tests/weapon_showcase.gd` on kontroll. Pildirežiimis teeb see iga relvatüübi kohta pildi ja ühe pildi kõigi relvade kogust.

## Relvamudelid

Kiviajast keskajani on lähivaates uued relvad ja kilbid (`scripts/heritage_arms.gd`, vt [ATTIRE.md](ATTIRE.md)). Allpool kirjeldatud koodis koostatud mudelid jäävad kaugvaatesse ja hilisematele ajastutele.

Relvad on koostatud koodis ega vaja eraldi mudelifaile.

- **Pinnad.** Igal relval on kaks pinda: puit, nahk ja kivi ühel, metall (pronks, raud, teras, messing) teisel.
- **Detail.** Lähivaates on relval rohkem detaili: lehekujulised terad keskroiega, kirvepead, nöörsidemed, ristpuud, nupud ja lukud. Kaugemal kui 45 m kasutatakse lihtsamat võrku.
- **Kinnitus.** Kaugel on relv nahastatud sõdurimudeli käeluu külge. Liigutamist teeb graafikakaart, protsessorit relvad ei koorma. Sama võrk sobib nii jagatud sõdurimudelile kui ka kiviaja sõdalasele.
- **Lähedal (alla 40 m).** Sõduri asemel on riietatud HumanCreatori inimene ja relv on tema enda käe küljes (`attach_near`, BoneAttachment3D ja `Rig.prop_frame`). Nii on relv täpselt nähtavas käes ka siis, kui inimese ja sõdurimudeli käte pikkus erineb, nagu kiviaja sõdalastel.
- **Vanade relvade eemaldamine.** Vana relv on sõduri varustusvõrgu (`SoldierGear`) sidus osa, mille tipud on peamiselt käeluu küljes ja mis on pikem kui käsi. Selline osa eemaldatakse üks kord mudeli kohta. Kilbid, tupped ja nooletupp jäävad alles. Eraldi relvavõrgud (`bowWeapon`, `swordWeapon`, `sideWeapon`, `mountedGun`) peidetakse. Kiviaja sõdalase (v262) relv on maalitud paljudest väikestest tükkidest, seepärast eemaldatakse seal kõik käe küljes olevad tükid koos randme tükkidega.

| Ajastu | Relvad (* = uus) |
| --- | --- |
| Kiviaeg | kivitipuga oda, tules karastatud oda*, sõlmeline nui*, kivinui*, kivikirves, tulekivinuga*, ling, lihtvibu |
| Pronksiaeg | pronksoda, pronksist poolkuukirves, hopeš*, pronksnui*, pronksist lehtmõõk, liitvibu |
| Rauaaeg | raudoda, heiteoda, lühimõõk, pikk mõõk*, habemega kirves*, seax*, pikkvibu |
| Keskaeg | hellebard, sõjakonks (bill)*, sõjakirves (poleaxe)*, ristiga mõõk, falšion*, ribidega nui*, sõjavasar*, ammukaar, ratsaniku oda |
| Varauusaeg | pikk piik, arkebuus, musket, saabel, rattalukuga püstol* |
| Tööstusaeg | tääkiga vintpüss, karabiin |

Väeliikide relvavalik on tabelis `LOADOUTS`. Iga sõdur saab relva oma võtme järgi, nii et sama sõdur kannab alati sama relva. Vibukütid ja ammukütid võtavad lähivõitluses noa või mõõga, ratsalaskurid ja kürassiirid vahetavad püssi või püstoli saabli vastu. Heiteodamehe vasakus käes on odakimp. Vibukütil on nool vinnas tõmbe algusest vabastuseni ja vibukäe poole suunatud. Lähivaates tõmbub vibunöör noolega kaasa: see joonistatakse igal kaadril vibu otstest noole sabani (`update_string`), kaugel on nöör vibuvõrgu osa. Heiteoda kaob pärast viset käest ja ilmub klipi lõpus uuesti. Kiviaja tornikaitsja viskab kivi heiteoda liigutustega ja võtab lähivõitluses kivinuia.

## Liigutused

Relvatüübid ja nende liigutused:

| Tüüp | Rünnakud | Kaitsed |
| --- | --- | --- |
| oda | alt torge, ülalt pistmine üle kilbi, madal torge | kilbi taha, varrega tõrje ja samm tagasi |
| heiteoda | üleõla vise, lähitorge, külgvise | kilbi taha, põige |
| piik | tõuge rivist, õla kõrguselt torge, madal torge | põlvel piik kaldu (ratsaväe vastu), varre tõste |
| hellebard ja muud varrelised | kahe käega raiumine, tipuga torge, konksuga haaramine | vars risti pea kohal, madal pühkiv tõrje |
| mõõk ja nuga | ülalt raiumine, külglöök, torge | tera risti pea kohal, tõrje kõrvale |
| kirves | raske raiumine, diagonaallöök, tagasilöök | kilbi taha, habemega kõrvale ja külgsamm |
| nui ja vasar | purustav löök ülalt, lai külghoop, tõuge alt üles | küünarvarre või kilbiga katmine, kükitamine löögi alt |
| ling | pea kohal keerutamine ja vise, külgvise, alt vise | kükitamine ja pea katmine, põige |
| vibu | sihitud lask, kiire lask, kõrge kaarega lask | samm tagasi vibuga, kükitamine |
| ammukaar | lask püsti, lask põlvelt, löök tagumikuga | relv põiki ees, kükitamine |
| püss | lask püsti, lask põlvelt, tääktorge | püss põiki ees, tääk kõrvale |
| ratsaniku oda | kaenla alt tabamus, ülalt pistmine, madal pühkiv torge | kilp ja oda üles, eemale kaldumine |

**Kuidas liigutused on kirjeldatud.** Iga liigutus koosneb võtmeasenditest, kus luudele antakse Euleri nurgad. Jalgade jaoks on eelasendid (valmis, väljaaste, sügav väljaaste, samm tagasi, kükk, põlv, külgsamm). Reie nurgad on maailma suhtes, nii et jalad jäävad maha ka siis, kui keha kaldub.

**Kahe käega relvad ja sihtimine.** Need kasutavad lihtsat IK-d:

- `aim` paneb parema käe relva sihti, näiteks musketi palge või mõõga risti pea kohale.
- `reach` viib vibu vinna põseni.
- `twohand` paneb vasaku käe relva varrele.

Liigutused küpsetatakse üks kord iga luustiku ja relvatüübi kohta AnimationPlayeri teeki `arms`. Ratsanikel liiguvad ainult ülakeha ja käed.

**Liigutuse valik lahingus (`animate_arms`).**

- Rünnak algab sõduri `attackTime` ajal. Variant valitakse löögi järgi ja kaugrelvadel kauguse järgi: kaugel lastakse, lähedal (alla 3,4 m) kasutatakse tääki, tagumikku või torget.
- Kui vastane lööb lähemalt kui 4,5 m, teeb sõdur ühe kahest kaitsest. Lähivõitlusrelvadega tõrjel lööb relva või kilbi kohal korraks sädemeid (`battle_effects.clash`). Ka iga kolmanda tabamuse peale tuleb kaitseliigutus, ülejäänud tabamuste peale on endine võpatus.
- Kõndides kantakse pikki relvi (oda, piik, hellebard, püss) püsti või õlal. Jalad ja keha liiguvad mudeli enda kõnnist, käed hoiavad relva (`<tüüp>_carry`). Joostes ja taganedes jääb tavaline jooks.
- Pärast lasku laeb kaugrelva kasutaja uuesti: vibukütt võtab nooletupest uue noole, ammukütt vinnastab ammu jalaga jalusel ja musketär lükkab laadimisvarda suudmesse (`<tüüp>_reload_1`, kui vastane pole lähivõitluses).
- Löökide vahel, kui vastane on lähemal kui 4,5 m ja sõdur seisab, on ta valvel: relvatüübi ootepoos, kerge hingamine ja raskuse nihe (`<tüüp>_ready`, kordub).
- Riietatud lähisõdur järgib relvaliigutust terve kehaga (`soldier_anim` = `combat`).

## Lahinguväli

Need muudatused on ainult välimuses: lahingureeglid, moraal ja rivid töötavad nagu enne.

- **Rivihoiak.** Kilbimüüris ja odamüüris hoiavad sõdurid relva rivihoiakus, kui nad parajasti ei ründa ega kaitse. Klipid: `<tüüp>_hold_wall` (kilbid ees, relv üle kilbi) ja `<tüüp>_hold_brace` (oda, piik ja varrelised relvad toetatud ja suunatud ratsaväe vastu).
- **Võidurõõm.** Kui lahing on läbi, tõstavad võitjad relvad õhku (`<tüüp>_cheer`). Vibu- ja linguväed tõstavad mõlemad käed.
- **Maha kukkunud relvad.** Kaks langenut kolmest pillab relva. Pooled põgenejad viskavad relva ära. Relv kukub maha, jääb lahinguväljale 40 sekundiks ja vajub siis maasse. Korraga on maas kuni 160 relva.
- **Püssirohusuits.** Kui püssi, arkebuusi või püstoli lask tabab, tekib relva suudmes leek ja kolm suitsupahvakut. Suits kasvab, triivib ja hajub umbes 3,4 sekundiga.
- **Parandus.** Varem võis kaitse- või valmisolekuliigutus katkestada pooliku rünnaku. Nüüd on järjekord kindel: rünnak, laadimine, kaitse, haavatu kaitse, võidurõõm, rivihoiak, valmisolek.

`FOH_WAR_POSES=1` lisab relvaproovi piltidele valmisoleku, rivihoiakud ja võidurõõmu:

```sh
FOH_WAR_POSES=1 godot --path . --resolution 1600x900 -s tests/weapon_showcase.gd -- out/soda spear,pike,polearm,sword,bow,gun
```

`battle_live_view` näitab, mitu relva oli korraga maas ja mitu suitsupahvakut oli korraga õhus (`LAHINGUVÄLI`). Kui lahing 90 sekundiga ei lõpe, kuulutab proov võidu, et võidurõõmu saaks kontrollida.

## Sõdurite käitumine

Ka need muudatused on ainult välimuses. Simulatsiooni suund, väsimus ja moraal ei muutu. Vaade ainult näitab neid.

- **Nägu vastase poole.** Lähivõitluses (vastane on lähemal kui 4,5 m) pöörab sõdur end oma vastase poole, isegi kui rüsinas nihutatakse teda külgsuunas. Pööre on sujuv, kuni 7 rad/s. Rivis (odasein, kilbimüür) ja põgenedes kasutatakse simulatsiooni suunda.
- **Valmis enne kokkupõrget.** Kui vastane on kuni 16 m kaugusel, võtab sõdur relva valmis. Lähivõitlejal peab vastane selleks lähenema või hiljuti löönud olema. Kaugrelvaga sõdur võtab relva valmis alati.
- **Ratsarünnaku ootamine.** Kui vaenlase ratsavägi kihutab peale (2–14 m), toetavad oda-, piigi- ja hellebardimehed relva maha (`hold_brace`). Kilbiga sõdurid tõstavad kilbi ette (`hold_wall`).
- **Väsimus ja haavad.** Kui väsimus on üle 45 või elu alla 30%, vajub relv alla, keha ja pea kalduvad ette ning hingamine on raske (`<tüüp>_tired`). Pikad relvad (piik, oda, püss) võetakse püsti, et ots ei läheks maasse.
- **Kõikuv moraal.** Kui moraal langeb alla 40, aga sõdur veel ei põgene (põgenemine algab alla 24), hoiab ta relva keha lähedal ja vaatab üle õla tagasi (`<tüüp>_waver`).
- **Kaotajad.** Lahingu lõpus lasevad kaotanud poole sõdurid relvad alla.
- **Rivi ei liigu ühes taktis.** Korduvad poosid (valmisolek, rivihoiak, võidurõõm, väsimus, kõhklus, relva kandmine) algavad igal sõduril eri kohast ja on veidi erineva tempoga (0,88–1,12).

`FOH_MOOD_POSES=1` näitab relvaproovis valmisolekut, väsimust ja kõhklust:

```sh
FOH_MOOD_POSES=1 godot --path . --resolution 1600x900 -s tests/weapon_showcase.gd -- out/meeleolu spear,pike,sword,bow,gun,axe
```

`battle_live_view` prindib iga 10 lahingusekundi järel väsimuse ja moraali (`VÄSIMUS`). Lõpus näitab ta, mitu sõdurit oli korraga vastase poole pööranud.

## Kontroll

```sh
godot --headless --path . -s tests/weapon_showcase.gd
godot --headless --path . -s tests/battle_live_view.gd
godot --path . --resolution 1600x900 -s tests/weapon_showcase.gd -- out/relvad
```

Video kõigist liigutustest (Godot Movie Maker, 30 kaadrit sekundis, seejärel `ffmpeg` H.264):

```sh
godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie out/relvad.avi -s tests/weapon_video.gd -- all 6.5
```

`battle_live_view` loetleb lahingus mängitud relvaliigutused (`RELVALIIGUTUSED`) ja annab vea, kui ühtegi rünnakut või kaitset ei mängitud. `FOH_BATTLE_KINDS="0:infantry=man_at_arms,1:infantry=halberdier"` vahetab proovilahingus väeliigid, et näha teisi relvi.
