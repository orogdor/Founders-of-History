# Kuningriigid Godotis — vaheversiooni tööjärg

Algallikas: https://github.com/orogdor/Kuningriigid, `main`-haru commit `2d9ff3999235ba8c95afa57d0cc0a245090ffc9d`. Godoti projekt on tehtud uuesti nullist. Three.js ei ole mängu käitusajas kasutusel.

## Hetkeseis 23. novembril

GitHubis on eraldi sirvitav lähtekooduharu `godot-port-lahtekood`. Lisatud on Windowsi ja Androidi ekspordiseaded ning sisuuenduste kontrolli alus. Uuendused rakenduvad alles pärast uuenduskanalisse avaldamist ja mängu taaskäivitamist; esimese täieliku mõlema platvormi ehituse ning uuenduse otsast lõpuni toimimine vajab kontrolli. Androidi APK-versioonide üksteise peale paigaldamiseks tuleb kasutada sama allkirjastusvõtit.

See on mängitav Godoti vaheversioon, mitte veel kinnitatud 1:1 port. Käivita `KAIVITA.bat`. Mäng kasutab eraldi Godoti salvestusi; veebimängu varasema salvestuse saab importida, kui eksport sisaldab täielikke maailmaandmeid ja käimasolevat lahingut ei ole.

Uue mängu menüüs on kõik kolm algset maailmatüüpi. Maailmakaart, detailkaardi naaberruudud, esimese isiku vaade, varajaste majade kujundamine, linnamajandus, uurimine, väed, laevad ja vastaste põhikäitumine on proovimiseks olemas. Uute hoonete kujundaja avaneb ka maailmakaardi ehitusmenüüst. Poolelioleva kaitseringi ja teiste mänguolukordade käsitlemist on laiendatud allpool kirjeldatud ulatuses.

Valmis 1:1 vastavust ei saa veel väita. Eriti vajavad edasist tööd detailmaastiku ja ressursside välimus, eri ajastute ja kasutaja kujundatud hoonete üksikasjad, suurte lahingute ning piiramiste erijuhud, AI hilisemad otsused, salvestuste kõigi variantide ühilduvus ja tegelik jõudlus. Välisringi otsing võib ajutiselt kaadrit pikendada ning selle kandidaatide järjestus erines ühes võrdluses algsest mängust. Käivitati automaatsed kontrollid eraldi proovikeskkonnas; kõiki võimalikke mänguolukordi ega muudatusi Windowsi aknas ei ole läbi mängitud.

Allpool on kronoloogiline tööpäevik: hilisemad lõigud täiendavad ja võivad parandada varasemat seisu.

## Käivitamine ja proovimine

Selles arvutis käivita `KAIVITA.bat` või ava `project.godot` Godot 4.7.2-s ja vajuta F5. Käivitusfail otsib Godotit esmalt asukohast `E:\cargame\Godot_v4.7.2-stable_win64.exe`, seejärel projekti kaustast ja süsteemi otsinguteelt.

Käivitajat kontrolliti eraldi proovikoopiaga; see avas Godoti projektiga. Teistes arvutites peab sobiv Godot olema paigaldatud või asuma projekti kaustas.

Käivitamisel avaneb mängumenüü. Kui Godoti vaheversiooni automaatsalvestus on olemas, taastatakse see enne jätkamist; muidu avaneb uus algmaailm. Vajuta „Jätka praegust mängu“, kui laadimine on lõppenud.

Ava ülariba hammasratta nupust mängumenüü, vali uue mängu all maailma tempo ning loo maailm, seejärel vajuta asuniku „Liigu“ nuppu või M ja vali maailmakaardil sihtkoht; paremklõps annab liikumiskäsu kohe. Ava asuniku detailvaade. Detailkaardil vasakklõps valib kohaliku sihtkoha, kuhu asunik kõnnib. Vali linnakoht ja oota rahvasterände lõppu: linn rajatakse 120 sekundi möödudes. Kui kohta ei valita, rajatakse linn automaatselt ühte soovitatud asukohtadest. Avastaja ilmub pärast rahvasterännet; kolm teist rahvast rajavad samuti algasula. Nende põhimajandus ja tööjõu jaotus liiguvad ning nad valivad algmängu uurimiseelistuste alusel teadusuuringuid. Vastased valivad osa varajasi ehitisi vastavalt vajadustele, maksavad nende eest ja ehitavad oma töölistega; valmis talule otsitakse ka põllukoht. Sobiva rahvaarvu, toidu ja kasarmu korral värbavad vastased nüüd ka sõdureid ning õpetavad neid välja. Vastaste väed saavad samuti kaarti avastada, tingimuste täitumisel sõda alustada ja kaitsmata sihtmärke rünnata ning valmis sadamas saab vastane ehitada transpordi- ja sõjalaevu. Vastased võivad tingimuste täitumisel värvata asuniku, valida teise linnakoha ja sinna tegelikult reisida; meretaguste paikade jaoks kasutatakse olemasolevat transpordilaeva. Täielik ehituse, rajoonide, sõjapidamise ja mereretkede tehisintellekt on veel pooleli. Pärast uuringut „Püsiasustus ja kogukonnakorraldus“ ning piisava rahvaarvu ja varude kogumist saab maailmakaardil nupuga „Värba asunik“ luua uue asuniku. Vali talle väljaspool olemasolevat maa-ala maismaal sihtkoht, ava kohale jõudes asuniku detailkaart ja vali linnakoht; linnakeskuste vahele peab jääma vähemalt 10 ruutu. Nupuga „Ava linn“ saab tagasi valitud linna; teise linna saab valida linnade rippmenüüst või maailmakaardil selle tähisel klõpsates. Teised oma asunikud on samuti maailmakaardil nähtavad ja valitavad. Linnas saab valida uurimuse, lisada järgnevaid uurimusi järjekorda, uurimist peatada ja jätkata ning alustada mõne varajase hoone ehitamist. Valmis õpikoda, kirjutuskoda, raamatukogu, akadeemia ja hilisemad haridushooned suurendavad teadustoodangut. Detailkaardil hoonele klõpsates näeb selle seisundit ja tööjõudu ning saab määrata töötajate ülempiiri; valmis hoone tööd ning pooleliolevat ehitust saab peatada ja jätkata. Nupp „Värbamine“ avab maaüksuste värbamise ja väljaõppe järjekorra ning näitab valitud varustustaseme kulusid ja puuduvaid eeltingimusi; sõdalaste laagri ning vibuküttide harjutusplatsi saab ehitada pärast vastavat uurimist. Väljaõpetatud üksused lisatakse asula väkke. Maailmakaardil saab valida oma väe, anda maismaal sihtkoha ja väe peatada. Kui sõdivad väed kohtuvad vabal maaruudul, avaneb 3 × 3 ruuduga välilahing: saab valida oma salga, muuta rivistust ja juhtimisviisi, anda liikumis- või rünnakukäsu, taganeda ning lahingut salvestada. Kaitsmata linnade ründamisel avaneb piiramine ning langemisel vahetub linna omanik; müüride, tornide ja garnisoniga linnade piiramise põhifunktsioonid on proovimiseks olemas, kuid vajavad veel täiendamist. Nupp „Varud“ avab linna materjalide ja toidu ülevaate; „Korjajad“ võimaldab määrata marja-, puidu- ja kivikorjajate soovitud arvu. Hoone valikul kuvatakse ehitusmaterjalid ning puuduv tehnoloogia, eelnev hoone või materjalid. Ehitusmaterjal tuuakse peamajast; metsamaja hakkab puid tootma. Kivimurru ehitamiseks on vaja kivitööriistu ja maardlat; see tuleb paigutada maardlale. Jahipidamise uurimise järel saab jahimeheonn tuua ulukiliha. Kaev toodab pärast vee uurimist vett; kalapüügi uurimise järel saab rannikul kalameheonni ehitada. Vaba tööjõud kogub marju, puitu ja kivi. Põllutalu jaoks vali ehituskaartidelt Põld ja lohista detailkaardile 8–64 ühiku suurune ala. Juhtpaneelis saab põllu mõõte ka käsitsi määrata ja eraldi ehitusnuppu vajutada. Pronksiajal saab puusepatöökojas toota laudu, käsiveskis jahu ning pagariäris leiba. Materjaliladu ja toidukelder suurendavad vastavate varude mahtu ning vedajad toovad kauba sobivasse lattu. Metsnik istutab raiutud metsa asemele noori puid; nende nähtav kasv ja raieküpsus järgivad eraldi algseid aegu. Viljakal maal asuv köögiviljaaed toodab köögivilju; sobival maal annavad viljapuuaed ja linapõld puuvilju ning lina. Kangakoda toodab linast kangast ja juveliir vääriskividest ning vasest ehteid. Hilisemates ajastutes saab tootmisahelaid jätkata paberi, salpeetri, püssirohu, terase, masinate, nafta, kütuse, elektri ja sõidukitega; nende tootmist ja nafta maardlast kättesaamist kontrolliti. Pottsepatöökojas valmib savist keraamika, kiviraidur tahub ehituskivi ning pronksisulatuse ja vankritöökoja abil saab toota pronksi ja vankreid. Rauaajal saab söepõletaja, rauasulatuse ja relvasepa abil toota sütt, rauda ja relvi. Maardlale klõps näitab selle liiki ja varu; savi-, vase-, tina- ja rauakaevandused vajavad sobivat maardlat. Varajaste töökohtade tööjõu jaotus järgib algset prioriteedireeglit; mitme rajooni, sõjaväe ja hilisemate tootmishoonete tööjõu põhireeglid on lisatud; erijuhtude kontroll jätkub.

Valitud asuniku, väe, laeva või kaubaveo teekond ja sihtkoht on maailmakaardil tähistatud. Ehituskaarte saab otsida ja valida elamute, toidu, tootmise, kaitse, teaduse või taristu rühma järgi. Hilisema aja linnatähised kasutavad algmängu 28 rahva- ja ajastupõhist linnamudelit ning rahvaarv muudab mudeli suurust. Kiviaja linnades ja külades kuvatakse maailmakaardil tegeliku hoonete asetuse järgi algsed madala detailsusega mudelid; hoonete ümbrus hoitakse puudest vabana. Maailma metsas on eraldi suured metsatukad; jõgede ääres jäetakse puudele ja põõsastele vaba ruum. Kaardile on toodud ka algsed kaktuse-, põõsa- ja kivimudelid. Päikese- ja kuuvalgus järgivad mängukella ning külades helgib öösel tuli. Maailmakaarti saab lohistada vasaku või parema hiireklahviga, liigutada WASD või nooleklahvidega ning suumida rullikuga. X peatab valitud üksuse, F keskendab, G vahetab vaadet ja tühik peatab või jätkab mängu. Valitud kaardiruudu nähtavad ressursid kuvatakse teavitusreas. Topeltklõps, Enter või kaarditoimingute menüü avab valitud avastatud ruudu detailvaate; väljaspool oma linna on see praegu vaatamiseks. Detailvaates kuvatakse avastatud naaberruutude maastik ning nende loodus valmistatakse taustal ja lisatakse järk-järgult; naaberruudule klõpsates saab sinna liikuda. Jõed kasutavad maailmakaardiga sama jõevõrku, ühendatud veepinda ja algseid silla- ning koolmemudeleid. Teed järgivad liiklust ja ajastut ning pööravad hoonetest eemale. Maapinnale lisanduvad järk-järgult algsed rohu-, lille-, kivi- ja põõsamudelid; ehitiste ja jõgede ümbrus hoitakse neist vabana. Sügav jõgi takistab kohalikku liikumist ja ehitamist; koolmed ning sillad on läbitavad. Elanike ja asunike liiklusest kujunevad kuluvad rajad, mis säilivad salvestuses. Jõe põhja, kallaste, teekatte ning liikumisreeglite lõplik vastavus on veel pooleli. Vasakus alanurgas oleva ülevaatekaardi klõps viib vaate soovitud kohta ning detailvaatest tulles avab maailmakaardi. Ülevaatekaart valib klõpsatud ruudu ning näitab avastatud maastikku, kalaparvi, jõgede koolmeid ja sildu, piire, teid, oma asunikke, linnu ja nähtud leiukohti; ruudu valimist ja vaate keskendamist kontrolliti mängus. Kogu kaardi kuvamise lüliti kehtib ka seal. Mängumenüü peatab mängu, võimaldab muuta kasutajaliidese suurust, luua maailma ja kasutada salvestust; selle kaudu avatavat juhtpaneeli saab vajaduse korral kerida. Ülariba, avastuste ala, kaardiraam ja alumised käsukaardid kasutavad veebimängu algseid pilte. Avastuste pildile klõps avab uurimisakna, kus saab valida saadaoleva tehnoloogia, käivitada uurimise ja lisada teemasid järjekorda; uurimisakna taust ja tehnoloogiapildid pärinevad veebimängust. Tehnoloogiapuu harud, ühe sammu eelvaated ja noolte paigutuse arvutus on üle toodud; 32 erinevat olukorda võrreldi veebimänguga. Puu on suumitav ja näitab nähtavate ajastute nuppe; järjekorrast saab avastusi eemaldada ning järgmised avastused, mille eeltingimused enam ei täitu, eemaldatakse algse reegli järgi. Akna kõik juhtnupud ja täpne visuaalne paigutus vajavad veel tööd. Linnade, ehituse ja vägede kaardid avavad nüüd alumise valikuriba; ehituskaardiga saab hoone valida ja detailkaardile paigutada, Esc katkestab paigutamise. Avastajale saab anda automaatse avastamise käsu; ta uurib tundmatut maad ja kogub nähtud leiukohtade ühekordseid leide. Kui maa peal pole enam sobivat teed ja lähedal on vaba transpordilaev, saab ta sellega merd uurida ja uuel maismaal maabuda. Avastatud lähedase kaupmeeste küla saab valida kaardilt või kaubanduse menüüst ning vahetada seal lähima oma linna varusid. Küla detailvaade kasutab algse mängu hoonete paigutust; 100 paigutust võrreldi allikaga. Röövlikülad võivad rahuaja järel saata lähedal asuvasse linna salga; kaitse olemasolu määrab, kas salk lüüakse tagasi või röövib varusid. Linnade vahel liiguvad maismaakaupmehed, kes kannavad puuduvatesse linnadesse varusid, maksavad peatustes tasu ja säilitavad poolelioleva teekonna salvestuses. Sadamate ja vajalike uuringute olemasolul kasutavad kaupmehed ka mereteid; raudtee- ja õhukaubaveo põhifunktsioonid on ühendatud. Värbamise, varude ja korjajate aknad kasutavad mängu paneelipilti ning nende suurus kohandub ekraaniga. Ülariba varude rühmad näitavad toitu, ehitusmaterjale ja kaupu eraldi; linnade ja vägede nimekirjas saab otsida. Diplomaatia ja päevik avanevad alumises valikualas. Linna ülevaate kaardilt avaneb elanike, toidu, vee, tööjõu, tootlikkuse ja kaubaveo näidikutega paneel; andmed uuenevad mängu muutudes ning üksikasjade alt näeb kasvu ja ehitusjärjekorda. Sündmuste päeviku kaart avab viimased teated ja linna logi. Diplomaatia kaardilt saab vaadata rahvaid ning valida sõpruse, neutraalsuse või sõja; enne 20-minutilise rahuperioodi lõppu sõda kuulutada ei saa. Kindlustatud linnade piiramine ning raudtee- ja õhukaubaveo põhifunktsioonid on ühendatud. Osa käsukaarte ja veebiversiooni paneele ei ole veel Godotis töökorras. Avastamata ala kuvamiseks ning mängu peatamiseks ja jätkamiseks on eraldi nupud. Vaheversioon salvestab automaatselt iga viie aktiivse mänguminuti järel; menüüs on lisaks kolm eraldi käsitsi salvestuskohta ning Godoti salvestuse faili eksport ja import. Salvestuse asendamisel tehakse varukoopia. Veebimängu salvestusi see versioon veel ei ava.

Detailkaardil saab nupuga „Kõnni“ valida tegelase asukoha ja avada esimese isiku vaate. Liikumine: WASD või nooleklahvid, hiirega vaatamine, Shiftiga jooksmine, tühikuga hüppamine ja Esciga väljumine. Avastatud naaberruutu kõndides laaditakse selle detailkaart. Algse kivi-, pronksi- ja rauaaegse majakujundaja vaikemudelite seinte ja ukseavade kokkupõrked on üle toodud; kohandatud majaplaanide kokkupõrked on lisatud; hilisemate mudelite osa kokkupõrkeid vajab veel tööd.

Majakujundaja esialgne Godoti versioon avaneb detailkaardil valmis hoone infost nupuga „Kujunda“ või ehitusmenüü ehituskaardi pliiatsinupust. Plaanil saab teha ruume, seinu, uksi ja aknaid, lisada ja liigutada osa sisustust, muuta katusekatet ja kõrgust ning vaadata 3D-eelvaadet. Ehituskaardilt salvestatud plaan rakendub järgmistele sama tüüpi hoonetele; valmis hoone kujundus salvestub selle hoone juurde. Nupuga „Taasta algne“ saab kohanduse eemaldada. Kõndimisvaates vabastab Tab hiire, et kasutada paigutamise ja väljumise nuppe.

Kujundaja on veel pooleli: 3D-mudeli katuse-, seina- ja sisustusdetailid ning osa algsetest tööriistadest ja eriehitistest ei vasta veel täielikult veebimängule. Vaikimisi hooned säilitavad algse mudeli; kohandatud hoone kasutab esialgset Godotis koostatud mudelit. Kivi-, pronksi- ja rauaaja jaoks on üle toodud 110 algplaani ja 104 eseme mudelid. Kontrolliti peamaja muutmist, uue elamu kujunduse rakendamist, salvestamist, laadimist ja algse kujunduse taastamist.

Linna enda kõrvalruudu avamisel saab nüüd ehitada ka sinna. Rajoon kasutab linna ühist tööjõudu ja varusid; ehitaja liigub laost naaberruutu materjalidega. Maakonnaruudul kehtivad algse mängu hoonetüüpide ja kolme hoone piirangud. Kontrolliti ehitusmenüüd, päris maastikul ehitamist, rajooni tootmise jõudmist ühisesse varusse ning rajooni ja valmis hoone säilimist pärast laadimist. Rajoonide täielik logistika, tehisintellekt ja kõik erihoonete reeglid vajavad veel tööd.

Majakujundajas saab lisada ja eemaldada teise korruse, kopeerida sinna esimese korruse seinad ning seda 3D-eelvaates näha. Teise korruse trepid, katuse ja seinte detailid ning mitmed algse kujundaja erijuhud pole veel täielikud.

Valmis palissaadi ja puidust väravat saab hoone infost kõrgemaks uuendada; puidust kaitserajatisi saab vastavate avastuste järel uuendada kivist rajatisteks. Materjalid võetakse algse kulu järgi ning ehitaja toob need kohale ja teeb töö. Pooleliolev uuendus säilib salvestuses. Kontrolliti kõrgema palissaadi algset mudelit, müürilõigu pikkust ja suunda, uuendamise hinda, ehitajat ning salvestusest jätkamist; sama töö kasutab rajoonides linna ühist ehitajat.

Ehitusmenüüst saab nüüd valida ka palissaadi, kivi- ja tugevdatud müüri, väravad ja tornid. Müüri ehitamisel lohista lõik detailkaardile; nupuga „Sirge/Kumer“ või klahviga C vahetad kuju ning palissaadil nupu või T-ga kõrgust. Ctrl ja hiireratas pööravad suunda. Ehitamine kasutab lõikude kaupa materjale ja saab ulatuda ka naaberruutu. Kontrolliti lohistamist, maastiku- ja takistuskontrolle, materjalikulu, salvestamist, kahe ruudu ühist müüri ning algse geomeetria vastavust 100 olukorras. Mõned kaitseehitiste, maastiku ja piiramisvõitluse erijuhud on endiselt pooleli.

Kujundaja teise korruse 3D-kujul on nüüd ka esialgne trepp ja vajalikud tugipostid; kogu algne kujundusgeomeetria ei ole veel täielikult üle toodud.

## Mis on üle toodud ja kontrollitud

- Esimese isiku vaadet kontrolliti eraldi proovimaailmas: paigutamine, kõndimine, hüppamine, väljumine, uuesti avamine, detailvaate sulgemine ja naaberruutu liikumine. See ei tähenda veel kogu mängu 1:1 valmimist.

- Linna üldvaade avaneb nüüd veebimänguga sarnaselt alumises mängupaneelis: seal on linna nimi, maavarad, avastus ja kuus uuenevat näidikut. Kerides pääseb linna üksikasjade, ehituse, varude, töötajate, värbamise ja kaubanduse seadete juurde. Kontrolliti näitude uuenemist, kaubandusseadete muutmist ning ehitusmenüüsse liikumist.
- Ehitusmenüü näitab toetatud hoonetest ainult neid, mis vastavad ajastule ja uuringutele ning mida uuem hoone ei asenda. Järjekorda ja nähtavust võrreldi 140 algmängu olukorras. Ehituskaardid paiknevad nagu veebimängus kahes reas; otsing ja kategooriad on eraldi kaardil. Puuduvate ehitusmaterjalide tellimus jõuab kaupmeeste nõudlusse ning üle serva ulatuvaid ehituskaarte saab sirvida. Lisatud 11 hilisemat toidu- ja tarbekaubahoone tüüpi: nende tööjõu määramist, algsete mudelite olemasolu, tooraine tarbimist ja toodangu teket kontrolliti koos; kaupade täielikku mängusisest kasutust ja kõiki salvestuse erijuhte tuleb veel kontrollida.
- Hoonete paigutamisel näitab roheline või punane 3D-eelvaade sobivat kohta või takistust; eelvaade ja paigutamine kasutavad samu kohakontrolle. Pööratud ehitise kohta kontrollitakse ka kuiva ja tasast maad, ruumi teiste hoonete juures ning olemasolevate uste ja vedude ligipääsu. Ctrl ja hiirerull pööravad eelvaadet; valitud valmis või ehitatavat hoonet saab 90 kraadi pöörata või kinnituse järel kustutada. Kontrolliti ligipääsu säilimist läbikäigus, paigutuse pöördenurga salvestamist, hooneinfo avanemist, töö peatamist ja jätkamist, pööramist ning kustutamist. Mõned maastikuga seotud ehitamise erijuhud vajavad veel tööd.
- Valmis elamut saab renessansist alates täiustada, varasemal ajal lubab sama toiming elamu olemasoleva vana müüriplaani sees. Täiustamine võtab algse materjalikulu, muudab maja mudeli suuremaks ja kahekordistab selle elamumahu. Kontrolliti tingimusi, kulu, mahutavust ja salvestusest taastamist; müüride terviklik ehitamine on veel pooleli.
- Detailvaates saab hoone valida ka selle 3D-mudelil klõpsates; katuse tabamust ja hooneinfo avanemist kontrolliti. Linna nimi ja elanike arv on detailkaardil peamaja kohal kuvatud.
- Detailkaardi algset vaatekaugust kohandati sama seemnega veebimängu võrdluse järgi. Merel on liikuv veepind ja madaliku üleminek, kaldal liiv ning jõgedel heledamad hajuvad servad; vee ja maastiku kuju ei ole veel täielikult samaväärne. Ühes 177 kaadri mõõtmises oli detailvaate mediaan 12,3 ms, 95. protsentiil 24,6 ms ja pikim kaader 37,1 ms.
- Maailmakaardi puude, tähiste ja teede kõrgus järgib nähtava maastikuvõrgu kolmnurki ning hiirega ruudu valimine kasutab sama pinda. Kaardil kontrolliti 25 ekraanilt valitud ruutu.
- Detailkaamera arvestab kaamera ja vaatepunkti all olevat maapinda, et mägisel alal maastiku sisse mitte sattuda. Kõrge maapinna ning ekraanilt maapinnale ja hoone katusele valimise kontrollid läbisid.
- Detailmaastiku nähtav võrk on tihedam ja silutud; hiirevalik järgib samu kolmnurki ning mängureeglite kõrgusarvutus säilib. Kontrolliti võrgu 1089 tipu kõrgusi ja kaamera tabamusi.
- Töötajate vaade avaneb alumises paneelis ning näitab kuut töötajate, toodangu ja teaduse näitu; seal saab veerandtöötaja täpsusega muuta ehitajate, toetatud tööhoonete, väljaõppe ja vabade korjajate piire. Mitut ehitajat, eri ehitustöid, tegelaste kuvamist ja salvestusest jätkamist kontrolliti mängus. Ehitajad valivad samal ruudul ligipääsetava peamaja või lao; lähima lao ja ligipääsmatu lao vältimist kontrolliti. Maakondadevaheline liikumine on veel pooleli.
- Hoone infopaneeli servad, reavahed, eraldusjooned, nupud ja sisust sõltuv kõrgus on võrreldud veebiversiooniga; hoone pööramine, töö peatamine, jätkamine ja kustutamise kinnitus kontrolliti mängus. Töötajate ülempiiri väli on vaheversioonis lisaks otse hoone paneelil.
- Kalameheonni ja sadama saab rannikuruudul paigutada jõekaldale, kui sissepääs on linnaga ühendatud; kitsale jõele sadamat ei lubata. Geomeetriat kontrolliti mõlemal kaldal, liiga kauge ja märja koha korral; ühes rannikulinnas kontrolliti ka ehitamist ja salvestusest taastamist. Jõepõhja kõrgus on praegu lähendus. Veebimängu ehitusreegli järgi ei saa neid hooneid sisemaale rajada.
- Detailkaardi jõesuu vesi ja kaldaäär hajuvad mere poole järk-järgult; kontrolliti hajumise väärtusi ning jõega seotud liikumisreegleid. Jõe kuju ja kaldad vajavad veel algmänguga täpsemat visuaalset võrdlust.
- Mängumenüü kasutab veebiversiooni avalehe pilti, paneeli ja kaheveerulist paigutust ning väiksemal ekraanil ühte veergu. Käivitamisel avaneb menüü ja olemasolev Godoti automaatsalvestus taastatakse; kontrolliti laadimise lõppu ja mängu jätkamist. Veebimängu salvestuste ühilduvus puudub endiselt.
- Uurimisaken kasutab algset paneelipilti ja sellele lähemalt vastavat tehnoloogiapuu, valitud avastuse ning viie järjekorrakoha paigutust. Algne teaduse ajastutempo rakendub uutele mängudele ja ka varasematele Godoti salvestustele, kus see säte puudus. Uurimise alustamist ja järjekorra muutmist kontrolliti koos. Kogu kaart on nagu veebiversioonis vaikimisi nähtav; seadet saab muuta ja see salvestub.
- Detailvaate puude, loomade, põõsaste ja maatekstuuride laadimine toimub järk-järgult. Lisatud on algse mängu ressursipuudega seotud vahemets: puu raiumisel kaob tema ümbruse võra ning hoonete ja põldude kohale ei jäeta lisapuid. Kuues olukorras võrreldi 1383 lisapuu paigutust algse arvutusega; mänguvaates kontrolliti raiet, taastumist ja hooneala. Pärast tihedama metsa lisamist oli ühes 177 kaadri mõõtmises mediaan 11,7 ms, 95. protsentiil 27,8 ms ja pikim kaader 49,1 ms. Tulemused sõltuvad olukorrast ja arvutist.
- Maailmakaardi bioomide värvipiiride seemnepõhist hajutamist ja värvisegu võrreldi algmänguga 249 maismaapunktis; suurim värvikanali erinevus jäi alla 0,000007. Ranniku lisavärv ja vee valgus on siiski veel visuaalsed lähendused. Pärast selle arvutuse lisamist kulus ühes mõõtmises maastikuvõrgu loomisele umbes 4,6 sekundit.
- Maailmakaardi rannajoone juures on tihedam, sujuvalt ühendatud maastikuvõrk. Maapinna valimine, jõed, meri ja objektide kõrgus kasutavad sama nähtavat pinda. Kontrolliti 5006 rannavõrgu kolmnurka ning 25 ekraanilt kaardile valikut; ühes 180 kaadri mõõtmises oli mediaan 9,3 ms ja 95. protsentiil 11,7 ms. Ühes sama kaardi võrdluses kulus maastikuvõrgu valmistamiseks 3,5 sekundit varasema 1,2 sekundi asemel; laadimisaeg sõltub arvutist. Täielik vastavus veebimängu kaldakujule on veel pooleli.
- Uurimisakna raam, kaardi äär ja teabetekstid on veebiversioonile lähemal: valitud avastuse juures näeb nähtavaid eeltingimusi, järglasi ja ajastumaterjale; kaardid näitavad uurimisaja hinnangut. Diplomaatia ja kaubanduse valikuala kasutab tumedat ühisraami ja eraldi tagasinuppu.
- Maailmakaardi jõelõigud ühenduvad ühtlasemalt ja järgivad nähtava maastikuvõrgu kõrgust; 22 ühenduskohta ja jõepinna kõrgust kontrolliti eraldi. Jõgedele lisati algse värvipaleti järgi vesi ning läbipaistvaks hajuvad muda- ja kruusakaldad. Kaldad on praegu algse ühendatud jõevõrgu lähendus ning jõesuudmed ja harude liitumised vajavad veel visuaalset tööd. Detailmaastiku kaugema pinna värv ja mullalaigud on algse mängu maapinnareeglite põhjal täiendatud, kuid täielik visuaalne vastavus on veel pooleli.
- Maailma- ja detailkaart kasutavad algmängu 43-kraadist perspektiivkaamerat. Maailma maardlamärgid muutuvad kauguse järgi ning ülevaatekaart näitab veebimängu moodi ristkülikuna vaate ligikaudset ulatust. Detailkaardi hiirevalik arvestab nähtava maapinna kõrgust; nelja asukoha ekraanilt tagasivalimist kontrolliti koos hoone paigutamise ja salvestamisega. Kõigi järskude nõlvade ja veepiiri erijuhte tuleb veel kontrollida.
- Sama seemnega võrdluses kohandati maailmakaamera algset kaugust ja keskpunkti, ranna ning metsase maa värve ja puude tihedust veebiversiooni kõrge graafikaseade järgi. Ühes 180 kaadri mõõtmises pärast puude laadimist oli maailmavaate mediaan 9,2 ms, 95. protsentiil 10,6 ms ja pikim kaader 14,1 ms. Tulemus sõltub olukorrast ja arvutist; rannajoone ning valguse täielik visuaalne vastavus vajab veel tööd.
- Maailma metsatükkide valmistamine on jagatud väiksemateks osadeks. Ühes 177 kaadri mõõtmises laadimise ajal langes 95. protsentiil 65,7 ms-lt 21,0 ms-le ja pikim kaader 192,6 ms-lt 62,5 ms-le; mõõtmised on üksikud ning tulemus sõltub olukorrast. Kontrolliti kaamera liigutamist ja poolelioleva laadimise lähtestamist.
- Tektooniline maailmageneraator, rannikualgused, kõrguste tasandamine, jõgede äravool ja järvede väljavoolud. Nelja seemne kõrgusi ja kliimat ning kolme seemne ranniku- ja jõevälju võrreldi algse mänguga; kõrguste ja kliima suurim kõrvalekalle jäi alla 10⁻⁶. Läbipääsu erijuhud vajavad lisakontrolli.
- Maailmakaardi koordinaadid, maismaateeleidmine, baasliikumine ja nelja fraktsiooni algseisund. Maailmakaardi maastikul on sujuvam rannajoon, nähtavad maardlamärgid ja kaamera lähedale laaditavad puud. Maardlamärgid ilmuvad asuniku lähedal automaatselt ja neid saab ka kaardinupust sisse lülitada. Metsakandidaatide ja tihenduse arvutust võrreldi 300 ning jõgede kõveraid ja suubumisi 80 olukorras algse mänguga. Maailmakaardil kasutatakse kuut algset puuliiki, igaühel viis algset mudelikuju; liigivalik kattus algmänguga 560 olukorras. Maailmakaardi puud vahetuvad kauguse järgi algsete kaug-, keskmise ja lähimudelite vahel; lähimudelid laaditakse vajadusel taustal. Kõiki kolme astet ja tagasisuumimist kontrolliti. Osa veeäärse paigutuse erijuhte on veel pooleli. Avastamata ala kasutab maapinda järgivat pärgamendikihti, sujuvamaid servi ja kaardimärke. Meri kasutab sügavuse järgi muutuvat liikuvat veepinda. Maailmakaardi maapinna värvivariatsioon, mäekivimi, lume ja pilvevarjude põhivalemid pärinevad veebimängu maastikumaterjalist. Ranniku, puude kaugusastmete täpse ülemineku, jõesuudmete, veepinna ja maastiku visuaalne täpsus ei ole veel täielik. Sadama ja kalurimaja mererannale asetamine kontrollib maa- ja veepoolt, pöörab hoone ning jätab maismaapoolse ligipääsu; 250 geomeetriajuhtu võrreldi algse reegliga. Pinna kõrgus on Godoti maastiku lähendus. Rannikuruudul saab hoone paigutada ka jõekaldale, kui maapoolne sissepääs on linnaga ühendatud; kitsas jõgi sadamale ei sobi. Asunikud, väed ja linnad kasutavad osaliselt algseid 3D-mudeleid. Detailkaardil on algse kõrgusvälja alus, osa maastikutekstuure, kohalik teeleidmine, ressursside asukohad ja maardlate koondamine. Maastiku ja navigeerimise kõik erijuhud ei ole valmis.
- Linna kasv ning maa-ala ja maakonna kuju on üle toodud; kuju võrreldi 100 ning linnadevahelist jaotust 60 olukorras. Oma ala avastamine ja värvikiht maailmakaardil, kasvu säilimine pärast rahvastiku kahanemist ja laadimist ning väe ümbruse nähtavus on kontrollitud. Alade täide ja katkendlikud riigipiirid järgivad maastikku ning nende kuju on sujuvam; lõplik visuaalne vastavus vajab veel tööd. Kahe asula sõltumatut tootmist kontrolliti eraldi; uue asuniku värbamise kulud ja kaasavõetavad varud kattusid 160 võrdlusjuhus. Koondkontrollis värvati asunik, liiguti uude kohta, salvestati teekond, rajati teine linn ja taastati valitud linn pärast laadimist. Maakonna rajoonide ehitamine ei ole veel mänguga ühendatud.
- Maaüksuste värbamise eeltingimused, varustustasemed, kulud ja järjekorda lisamine on üle toodud ning neid võrreldi 220 olukorras algse mänguga. Väljaõppe edenemist ja valmis üksuse väkke määramist võrreldi 120 olukorras; sõdalaste laagri ehitust ja poolelioleva väljaõppe jätkumist pärast laadimist kontrolliti eraldi. Väe kogemustaset, tervist, moraali ja liikumiskiirust võrreldi 180 olukorras; vägede jagamist ja ühendamist võrreldi 160 olukorras ning koondamist koos liikumise ja salvestamisega kontrolliti mängus; väe maismaaliikumist võrreldi 160 olukorras ning kontrolliti sihtkoha valikut, laadimisjärgset liikumist ja skaudi nähtavust. Maailmateede kulumist, hääbumist ja kiirusboonust võrreldi 400 olukorras; nähtavust ja salvestamist kontrolliti eraldi ning lahingujärgset kogemusarvestust 140 olukorras. Lahingusse paigutamise ja lähivõitluse kokkupuute põhireegleid võrreldi 400 olukorras. Lahingu algseisu ja sõdurite paigutust võrreldi 72, laskemoona ja moraali 180, rivistuse valikut ja geomeetriat 400, rivistuste muutumist 180 ning lööke ja tabamust 400, üksuste kokkupõrget 400 ning taandumist 180 olukorras; kaitsemüüride mõju, katapuldi täpsust, tabamusi ja plahvatusi võrreldi veel 1320 olukorras; osa neist reeglitest on ühendatud esialgse mängitava välilahinguga; piiramine ja lahingu kõik erijuhud on veel pooleli. Mitme rajooni väljaõpe, linnade piiramine ja kogu lahingujuhtimine ei ole veel mänguga ühendatud. Välilahingu esialgset käivitamist, salga juhtimist, poolelioleva lahingu salvestamist, kaotuste rakendamist ja kaardile naasmist kontrolliti; maastiku, üksuste varustuse ja kasutajaliidese täpne visuaalne vastavus vajab veel tööd. Maismaaliikumisel puuduvad veel piiride, maamärkide ja osa teevõrgu erijuhte.
- Meresõidu alusena on üle toodud ranniku kauguse, ajastu ja uuringute järgi lubatud merealade, meretee ning sadama väljapääsu reeglid. Sünteetilise kaardi kõiki kaugusi ja 64 teekonda võrreldi algse mänguga. Asuniku peale- ja mahamineku reegleid võrreldi 80 ning laeva liikumist 120 olukorras. Ehitusmenüüst saab rannikule valida sadama, milles saab ehitada veo- ja sõjalaevu, neid maailmakaardil juhtida ning asunikke ja vägesid üle mere vedada. Laevade ehitamist võrreldi 120, laevastiku liikumist ja merelahinguid 140 ning vägede peale- ja mahaminekut 100 olukorras. Mängus kontrolliti laeva ehitamist, reisija pealelaadimist, salvestamist ja maabumist; vastase transpordilaeva ehitamine ja vette laskmine on samuti kontrollitud. Mere avastamise teekonda võrreldi 180 olukorras ning avastaja ja asuniku laevaga uuele maismaale viimist kontrolliti eraldi.
- Linnakohtade soovitusi võrreldi 40 kaardil, leiukohtade paigutust ja avastamise reegleid 16 maailmas ning külade vahetuspakkumisi ja varude muutusi 180 olukorras algmänguga. Koondkontroll hõlmas automaatset asutamist, avastamist, leiu ühekordset kogumist, külaga kauplemist ja salvestusest taastamist.
- Linnakoha valimine, linna rajamine, osa majanduse ja ehituse reegleid, mitu samal ruudul töötavat ehitajat koos ligipääsetavast peamajast või laost lähtuva materjaliveoga ning metsamaja, jahimeheonni, kalameheonni, kaevu ja kivimurru tootmine ja veod. Varajaste töökohtade jaotust võrreldi 160 juhus ning kahe kaevu samaaegset tööd kontrolliti eraldi. Kontrollis rajati linn, ehitati metsamaja ja kivimurd ning puit ja kivi jõudsid lattu; eraldi kontrollides jõudsid lattu jahiliha, kala, kaevuvesi ning vabade korjajate marjad, puit ja kivi; õpikoda, kirjutuskoda, raamatukogu ja akadeemia suurendasid igaüks teadustoodangut 1,5 korda ning põllutalu ja valmis põld andsid vilja. Köögiviljaaia, viljapuuaia, linapõllu, kangakoja ja juveliiri toodang jõudis lattu; ehtetootmine jätkus pärast laadimist. Kontrollis olid neile vajalikud maardlad ja toorained olemas. Õppehoonete mõju säilis pärast laadimist ja kalapüük peatus täis toidulao korral. Põllu lohistamine, 240 geomeetria- ja töövahendijuhtumit ning põllumajanduse jätkumine pärast laadimist on kontrollitud. Ühel sünteetilisel kaardil võrreldi kõigi seitsme ajastu kalavarude ruute ja püügikohtade järjekorda ning kolme ajastu 1200 püügisammu algse mänguga; need kattusid. Puusepatöökoja lauatootmist, veski–pagariäri toiduahelat, laohoonete ehitust, kauba vedu ühendusahela ja sobiva lao kaudu ning metsniku istutamist ning savi-, vase- ja tinamaagi tootmist kontrolliti eraldi; pottsepatöökoja, kiviraiduri, pronksisulatuse ja vankritöökoja toodang jõudis kontrollis lattu. Söe, raua ja relvade tootmisahelat ning selle jätkumist pärast laadimist kontrolliti samuti. Hoone valimist, tootmise peatamist, peatatud seisu salvestamist ja tootmise jätkamist kontrolliti relvasepa abil; eraldi kontrollis peatus ning jätkus ka pooleliolev ehitus, töötajate ülempiir ja vabade korjajate seaded säilisid pärast laadimist. Varude akna sisu uuenemist kontrolliti relvavaru muutmisel. Laiendatud töökohtade jaotust võrreldi 160 täiendavas olukorras algse mänguga. Loomulikku metsa taastumist võrreldi algse mänguga 160 juhtumis; veel on vaja üle tuua teised tootmisahelad ja nende täielik kasutajaliides.
- Maismaakaupmeeste kaubavalikut, tasusid ja saatmist võrreldi 100 ning liikumist ja kohaletoimetamist 94 olukorras algmänguga. Mängus kontrolliti saatmist, kaarditähist, poolelioleva veo laadimist ja kauba saabumist. Mereteede ja sadamate kaudu veo valikut võrreldi 24 ning laevakauba liikumist ja kohaletoimetamist 15 olukorras. Raudtee- ja lennukaubaveo põhifunktsioonid on nüüd lisatud; täiendav kogu mängu hõlmav kontroll on veel vajalik.
- Vastaste uue asula ajastuse ja ressursside nõudeid võrreldi 400 olukorras. Kontrollis värvati asunik, säilitati tema teekond laadimisel ja rajati teine asula; linnakoha detailset sobivust kontrollitakse praegu pärast kohalejõudmist, mitte kõigi teekonna kandidaatide jaoks ette.
- Vastaste sõduriliikide eelistusi ja väekoosseisu arvutust võrreldi 240 olukorras algmänguga; mängus kontrolliti sõduri rahastamist, väljaõpet ja salvestamist. Olemasolevaid üksusi saab linnas tasu eest ümber õpetada; tervise suhe ja kogemus säilivad ning uusi elanikke ei kulu. Ümberõppe eeltingimusi võrreldi 160 olukorras ja pooleliolevat väljaõpet kontrolliti laadimisega. Vägede täielik juhtimine vajab veel tööd.
- Vastaste esmavajaduste, ehitusvarude ja ressursipuuduse arvutusi võrreldi 240 ning varajast ehitusvalikut 200 olukorras algmänguga. Mängus kontrolliti ehituse rahastamist, valmimist ning põllukoha ja -kulude kasutamist. Praegune ehituskohtade otsing hõlmab üksnes asula keskruutu; ajalooline tänavavõrk, kaitseehitised ja rajoonid on vastastel pooleli. Vastased saavad rannal otsida kohta ka sadamale ja kalurimajale.
- Röövsalkade saatmist, kaitse mõju, saaki ja liikumist võrreldi 200 olukorras algmänguga; mängus kontrolliti rünnaku salvestamist ja lõpplahendust. Vastaste külakaubandust ja uuringute kiirendamist võrreldi 180 olukorras.
- Diplomaatiliste suhete, rahuperioodi, kaupmeestele ligipääsu ja pingete muutumise reegleid võrreldi 240 olukorras algmänguga; suhte muutmist ja laadimist kontrolliti mängus.
- 140 tehnoloogia andmed ning uurimise eeltingimuste, maksumuse ja mitme teadustootluse arvutuse osad. Vastaste eesmärkide järjekorda, iseloomu ja eeltingimusi võrreldi 240 olukorras ning üksnes eeltingimuste leidmist lisaks 500 olukorras; mängus käivitunud uuringud säilisid laadimisel. Võrdlused hõlmasid 560 eeltingimust, 840 hinda, 27 teadustootlust ja 24 uurimistsüklit. Hoonete ning üksuste vananemise ja asendamise reegleid võrreldi 240 olukorras; hoonete asendus töötab ehitusnõuetes ning üksuste asendus värbamisel. Elanike baasvajaduste ja kasvu arvutused on osaliselt ühendatud; tarbekaupade kulumist võrreldi 200 juhul algse mänguga; turu toiduvaliku ja jõuka asula kasvuboonust võrreldi algse mänguga 240 juhul. Turu saab ehitada: selle töötamisel käivad elanikud toitu ja vett koju toomas. Ostlemise ja koduste varude muutust võrreldi 180 olukorras ning kojutoomist ja salvestamist kontrolliti mängus. Hilisemad asulasüsteemid ei ole veel valmis. Tehnoloogiate ja maastiku tootmisboonuseid võrreldi vastavalt 100 ja 64 juhtumil algse mänguga; ehitaja ajastu- ja tööriistaboonus on ühendatud. Tehnoloogiline hoone vastupidavuse uuendus rakendub üks kord iga taseme kohta, säilitades eelneva kahjustuse.
- Algse majaehitaja 107 vaikemudelit teisendati Godotile sobivateks GLB-failideks. Peamaja geomeetriat võrreldi ning selle importi kontrolliti visuaalselt. Kasutusel on algsed inimese ning osa looduse mudelitest ja tekstuuridest; detailkaardil valitakse algse reegli järgi kuue puuliigi ja viie kuju vahel ning metsa lisapuud kaovad koos raiejärgse puuga; kõnni ning mõne töötegevuse animatsioonid on osaliselt üle toodud; kümne tegevuse 800 kontrollsammu võrreldi algse mänguga. Hoonete tipuvärvid on nüüd Godoti materjalides sisse lülitatud. Maardlate eristuvad mudelid on samuti toodud algsest mängust. Marjapõõsad ja ulukid kasutavad algseid lähi- ja kaugmudeleid ning taastuvad varu taastudes; ulukid liiguvad, põgenevad ja reageerivad jahile. Nende käitumise põhiolukordi kontrolliti. Kiviaja töölistel on algsed ametile vastavad tööriistad ja kandamid; kalur kannab kala. Külade ja linnade elanikud liiguvad päevakava järgi, magavad öösel ning kasutavad vastavaid poose; 288 päevakava- ja sihtkohajuhtu ning kuue poosi 480 sammu võrreldi algse mänguga. Linna ukse juures süttivad õhtul ajastule vastavad valgusallikad; ajastuvalikut ja põhipaigutust võrreldi 60 algmängu juhuga. Väravate ja eri nurga all müüride kohalikku liikumisvõrku võrreldi 70 algmängu olukorraga. Detailkaardi puud valivad ekraanil nähtava suuruse järgi algse kaug-, kesk- või lähimudeli; üleminek kasutab kõikumise vältimiseks eraldi piire. Põõsaste ja ulukite lähi- ning kaugmudelid vahetuvad kaamera kauguse järgi. Puidu raie, taastumine ja hoonete ümbruse puhtus ning mudelite vahetus kontrolliti; elanike marsruudid vajavad veel tööd. Mudelid sobitatakse algse majaehitaja krundireeglite järgi ning ehitise nõutava ajastu ja riigi tööriistauuringute põhjal valitakse võimalusel kiviaja, pronksiaja või rauaaja mudel. Üheksa algse mudeli geomeetriapiirid võrreldi lähtega; põlluvaadet ja mõõduvälju kontrolliti visuaalselt. Lisaks teisendati 249 veebimängu hilisemate ajastute protseduurset hoonemudelit, sealhulgas üheksa muu algallikaga hoone eri ajastumudelid; need valitakse vastava ajastu järgi. Kõigi 249 mudeli geomeetriapiirid võrreldi lähtega ning kooli ja ülikooli vaadati ka mängus. Algsete veskite tiivikud pöörlevad töötamise ajal. Maailmakaardi ja lahingu avastajal on algse mängu koer koos keha, jalgade, pea ja saba liikumisega. Lahingus kasutatakse kolme algset luustikuga kiviaja sõdalast ning 28 algset animeeritud sõdurimudelit; lisaks teisendati 40 algset sõjavankri, suurtüki ja teiste sõjamasinate riigivärvidega varianti. Sõjamasinate eraldi osade animatsioonid vajavad veel tööd. Hilisemate hoonete algsete materjalitüüpide põhimustrid on Godoti materjali üle toodud. Peenemad materjaliefektid, teiste hooneosade animatsioonid, LOD-id ja kasutaja muudetud majad vajavad veel tööd.
- Eraldi testprojektis kontrolliti salvestamist poolelioleva ehituse ajal, vigase või puuduva põhifaili korral varukoopia kasutamist ja tootmise jätkumist pärast laadimist; ka kalavaru, metsniku pooleliolevat istutust ja ehitaja käes olevat materjalikoormat kontrolliti laadimise järel. Kaarti, linnavaadet ja uurimise käivitamist kontrolliti ka visuaalselt.

- Kaitsmata linnade piiramise 24 lahingusammu olukorda võrreldi algmänguga. Mängus kontrolliti linna vallutamist ja kaotamist ning mõlema salvestusest taastamist; müüride, tornide ja garnisoniga linnad on praegu piiramise alt välja jäetud. Vastaste sõjakuulutuse, rünnakukäsu ja asuniku tabamise põhiolukorrad on kontrollitud; pärast viimase linna kaotust saab allesjäänud asunikuga jätkata. Linnas taastuvad haavatud üksused toidu arvelt.

- Maailmakaardi kõrgus kasutab nüüd sama mõõtkava kui maapinna laius; rannajoont on tihedama võrguga silutud ja mäestik kasutab algse mängu reljeefiarvutust. Ressursitähiste värvid on lähteversioonile lähemad ning piirjooned järgivad nähtavat maapinda. Bioomide värve võrreldi 249 maismaapunktis, mäestiku kõrgust väljaspool jõgesid 450 punktis ja kaardile osutamist 48 asukohas; rannikut ning mäestikku võrreldi ka visuaalselt. Maailmavõrgustiku loomine võttis selles arvutis mõõtmisel ligikaudu 15 sekundit. Detailkaardi pinnavorm, rannajoon, jõgede ja suudmete kõrgus ning mägede kõrgendamine kasutavad algse maastiku arvutusi; puud, ehitised, inimesed ja teed järgivad nähtavat pinda. Liikumisel ja ehitamisel kontrollitakse ka nähtava kalda kuivust. Alusmaastiku kõrgust võrreldi 575, jõelähedast kõrgust 460, suudmeid 700 ja mägede kõrgendust 800 punktis; suudmete naaberruutude kõrgused kattusid 408 kontrollpunktis. Detailkaart kasutab algsest hõredamat võrku ja selle maastiku, jõgede ning liikumise kõik erijuhud ei ole veel valmis.

## Olulised puudused

See on testitav vaheversioon, mitte mängu valmis 1:1 port. Puuduvad või on osalised täielik detailmaastik ja jõed, kõik tootmisahelad ja täielik tööjõu jaotus, toidumajandus, tehisintellekti suurem osa, vägede täielik juhtimine, kindlustatud linnade piiramise ning lahingute erijuhud, diplomaatia tagajärjed, veebiversiooni kasutajaliidese täielik ülesehitus ja toimingud, hoonete kohandamine ja algse mängu salvestuste ühilduvus. Osa loodusvarade esialgsetest asukohtadest kasutab veel varasemat kõrgusvälja ja vajab nähtava maastikuga kooskõlla viimist. Lahinguvaates on sama nähtav maastik ja veepind nagu detailkaardil ning liikumine kontrollib kuiva maad; rannikul kontrolliti 1802 käidavat punkti. Mäng ei ole veel tervikuna läbitav. Vanu teste ja demosid ei ole projekti üle toodud.

Puud, marjapõõsad ja loomad peidetakse nähtaval jõel, vee all ja mäestikus; metsa raie, taastumine ja ehitiste ümbruse vabastamine kontrolliti koos.

Detailkaarti lohistades või klahvidega liigutades avaneb kaamera üle ruudupiiri liikumisel automaatselt avastatud naaberruut; suum ja kaamera asukoht säilivad. Avastamata ruudu piiril peatub vaade. Kontrolliti edasi-tagasi ja diagonaalis liikumist, linna naasmist, hoonete säilimist ja salvestamist. Juba nähtud maastikuvõrgud, veepind ja jõed säilivad piiratud vahemälus; korduv üleminek võttis selles arvutis kontrollis ligikaudu 160 ms, mistõttu väike seisatus võib veel esineda.









Algusmenüüs kontrolliti uue mängu loomist ning seemne, raskusastme ja tempo salvestamist ja taastamist. Laaditud mängu seemnetekst ja tempo kuvatakse nüüd menüüs õigesti; vanal salvestusel, milles seemneteksti ei olnud, jääb väli tühjaks.

Keskaegse majanduse algsetest reeglitest on lisatud töötava gildimaja 13% tootmisboonus, meistritöökoja laudade ja soomustöökoja relvade tootmine ning kõrtsi mõju rahvaarvu kasvule. Ravitsejamaja ravib töötajate, leiva ja kohal viibiva väe olemasolul sõdureid algse lisareegli järgi. Kontrolliti tootmise tegelikku käivitumist, gildimaja ja kõrtsi tööjõuläve ning ravimise, toidukulu, lahingu ja laeval viibimise piiranguid. Rajoonide kaudu jagatud mõju ja keskaegsete süsteemide ülejäänud osad on veel pooleli.

Algse mängu järgi ehitatakse valmis raudteejaamade vahele kuni 45 ruudu pikkusi ühendusi, kulutades terast ja masinaid. Kaubalennud vajavad uuritud lennundust, lennuvälju ja kütust. Kauba valikut ning rongi- ja lennuveo väljasaatmist võrreldi 160 algmängu olukorras; kontrolliti mõlema kohalejõudmist ja poolelioleva lennu taastamist salvestusest. Raudtee on nähtav maailma- ja ülevaatekaardil ning veoseid näitavad rongi ja lennuki tähised. Täielik vastavus kõikides transpordi, poliitika ja rajoonide erijuhtudes on veel kontrollimata.

Gildimaja, meistritöökoda, soomustöökoda, ravitsejamaja, kõrts, raudteejaam ja lennuväli on nüüd ka mängija ehitusvalikus; ajastu, uuringute ja eelnevate hoonete nõuded jäävad kehtima. Kontrolliti ehituskaartide ilmumist õigel ajastul, kõigi seitsme algse mudeli laadimist ning kõrtsi ja raudteejaama paigutamist.

Algsete sõjaväehoonete valikusse lisati tall, ristvibude harjutusplats ja piiramistöökoda. Kontrolliti nende ehitusvalikut ja paigutamist ning ratsaväe, ristvibumeeste ja katapuldi väljaõppejärjekorda lisamist; piiramismasinate ja kindlustatud linnade kogu lahingukäitumine vajab veel ülekandmist.

Detailkaardi kõrval avatud nähtavate linnade töötajate ja ehitajate asukohad ning hoonete lisandumine ja valmimine uuenevad nüüd mängu käigus. Kontrolliti naaberlinna töötaja liikumist ja ehitusjärgu kuvamist. Piirkondadeülene ehitamine ja töötajate liikumine ei ole veel täielikult üle toodud.

Silla saab pärast vastavat uurimist jõeruudu linnas ehitusvalikust tellida. Hind võetakse algse reegli järgi, ehitaja kasutab ligipääsetavat jõekallast ning valmimisel avatakse maailma ja detailkaardi läbipääs, uuendatakse jõevõrk ja näidatakse sillamudelit. Kontrolliti hinna ja nurga piiranguid, kaldale ligipääsu, ehituse valmimist ning silla säilimist salvestusest laadimisel. Ehituse ajal võib jõgede ja detailvaate värskendamisel esineda paus; sillaga seotud kõiki rajoonide ja lahingu erijuhte pole veel üle toodud.

Vastaste ehitusvalik kasutab nüüd ka juba olemasolevaid hilisema ajastu toidu- ja tarbekaupade tootmishooneid ning vääriskivikaevandust, kui algse mitmekesisusreegli tingimused ja asukoha nõuded on täidetud. Kontrolliti 12 tootmisliigi valikureeglit; vastaste rajoonide ja kogu majanduse planeerimine on endiselt osaline.

Mere detailruutude avamine säilitab nüüd kalastusinfo ning kalaparvede algsed asukohad ja mudelid ilmuvad ka avastatud naaberruutudel. Varasemasse Godoti salvestusse lisatakse puuduvad merekalad üks kord ilma olemasolevaid kalu dubleerimata. Asukohti võrreldi algse genereerimisreegliga ning mere- ja naaberruudu laadimist kontrolliti mängus.

Ühise laomahu korral võetakse samal ajal saabuvad kaupmeeste, rongi ja lennuki saadetised vastu algses saadetiste järjekorras; kontrolliti ka olukorda, kus laos on ruumi ainult ühele veosele.

Mitmest detailruudust koosneva linna vallutamisel vahetavad omanikku ka linnaosad, nende hooned ja veosed ning ühine majandus säilib. Kontrolliti ka garnisoni eemaldamist. Kindlustatud linna lahingu jaoks on lisatud müüride ja tornide kaitsjate, müürikahjustuste ning purunenud lõigu läbipääsu aluskood. Need osad on nüüd ühendatud allpool kirjeldatud piiramislahinguga.

Valmis müüri teabepaneelilt saab algse mängu reeglite järgi kohal seisvast armeest sõdureid garnisoni määrata ja neid sealt tagasi kutsuda; valik säilib salvestamisel. Linnuse ja peatorni ehitise valik lisati ehitusmenüüsse. Müüril olevate sõdurite rahuaegne kujutamine vajab veel tööd.

Kindlustatud linna lahing on avatud proovimiseks. Müüridel on algse mängu vastupidavus ja garnisonid, tornides püsivad kaitsjad ning sobiva uurimuse korral ballistad. Piiramisel saab ehitada redelit, liikuvat torni, müürilõhkujat, õõnestust ja varustuslaagrit; sõdurid saavad müürile ronida, müüri purunemine avab läbipääsu ja laager täiendab laskemoona. Vastase automaatne piiramise planeerimine on ühendatud. Kontrolliti lahingu avamist, redeli tellimist ja mudelit, ronimist, müüri purunemist, varustust, ballistalasku ning lahingu salvestamisest taastamist ja vallutamise rakendumist. Kogu piiramise kõigi olukordade, kaitsjate käitumise ja visuaalide 1:1 vastavus on veel kontrollimata.

Majakujundaja 3D-vaade näitab nüüd kujundatud aedu, palissaade, väravaid, kivimüüre ja muldvalle; nendele on lisatud ka esimese isiku vaate kokkupõrked. Värava ava lõikab aiast läbipääsu ja väravalehed kasutavad algse mängu mõõte ning avanemissuunda; neid võrreldi 120 juhuga. Mängus kontrolliti aia ja värava lisamist, hoone mudelit ning salvestamist ja laadimist. Kivimüüri, muldvalli ja kivivärava peen geomeetria on esialgne ning vajab algse mänguga täiendavat ühtlustamist.

Majakujundajasse lisati katusekuju valik: viil- ja kelpkatuse kõrval saab vastaval ajastul valida ka lamekatuse või frontooniga katuse. Muudetud majadele tekib nende katuste põhikuju ning 3D-vaate katuse peitmine ja taastamine käsitleb kõiki katuseosi. Kontrolliti valikut ja kolme katusekuju eelvaadet. Frontooni, katusekatte ja ajastupõhiste kaunistuste täielik algse mänguga vastavus vajab veel tööd.

Muudetud hoonete ukse- ja aknaavadele lisati 3D-raamid, avatud ukselehed, kokkurullitud nahkuks, luugid ning võred vastavalt valitud stiilile. Kontrolliti üheksat ukse- ja aknastiili koos katuse, aiaplaani ja algsete seinaplaanide kontrollidega. Ajastupõhised ehisdetailid ja erikujuliste avade täielik geomeetria vajavad veel täiendamist.

Esimese isiku vaates kasutavad puitväravad ja varasemate ajastute väravahooned nüüd oma algse mudeli postide ning läbipääsu kokkupõrkeid. Majakujundaja aiad arvestatakse ka siis, kui need ulatuvad hoone tavalisest piirdest kaugemale. Kontrolliti väravapostide tõkestamist, läbikäigu avatust, pika aia ulatust, kõndimist ja naaberruutu üleminekut. Hilisemate ajastute väravate kokkupõrked vajavad veel eraldi algmudelite ülekandmist.

Majakujundaja kõigile kivi-, pronksi- ja rauaaja seinamaterjalide valikutele ühendati algse mängu tekstuurid, sealhulgas paekivi, marmori, fresko ja Rooma müüride materjalid. Kontrolliti, et iga valitav materjal laeb; materjalide peened reljeefid ja toonid vajavad veel võrdlust.

Rannahoone kujundajas saab lisada, muuta ja eemaldada muuli. Selle kaldalt merre ulatumise tingimusi võrreldi 147 algse mängu juhuga ning kontrolliti tööriista nähtavust ja muuli 3D-laudist. Esimese isiku vaates on võimalik kõndida algsel ja muudetud muulil vee kohal; sadama keerukamad kaidetailid on osalised.

Esimese isiku vaates arvestatakse muuli kõrgust ja pööratud kuju nii algse kui ka muudetud varajase rannahoone korral. Kontrolliti kõndimispinda vee kohal ja vee tõket muulist väljaspool; hilisemate ajastute muulid vajavad veel algsete mudelitega sidumist.

Majakujundajas saab valida seintega hoone või avatud halli. Avatud hallil asendavad välisseinu tugipostid ja katus jääb alles. Kontrolliti ehitise tüübi valikut ning postide ja katuse tekkimist; eri ajastute sammaste täpsed kujud vajavad veel ülekandmist.

Pronksiaegsele madalale räästakatusele lisati kujundajas algse katuse põhikuju ja valik; katusekatete hulka lisati savikate. Kontrolliti katuse valimist, ehitamist ja eelvaates peitmist. Räästa kivide ja teiste kaunistuste täielik kuju on veel osaline.

Majakujundajasse lisati algsed sokli, astmete, varikatuse ja sambatüübi valikud. Lame- ja frontoonkatusega hoonetele tekivad valikute järgi sokkel või astmed, avatud sammaskäik ning sammaste põhikujud. Kontrolliti valikute salvestamist kujundusse ja vastava 3D-geomeetria tekkimist; sammaste peen vormistus ja ajastupõhised kaunistused vajavad veel täpsustamist.

Ajastu muutumisel valib esimese isiku vaate kokkupõrge nüüd sama maja variandi nagu nähtav 3D-mudel; vana ajastu kujundus ei jää uue mudeli sees nähtamatult takistama. Kontrolliti erinevate asukohtade ning maja- ja muulikokkupõrgete toimimist koos.

Kujundatud puidust vaatetorn kasutab nüüd algsest mängust teisendatud 3D-mudelit ning müüri külge ühendatud torni jaoks eraldi algset varianti. Müür lõigatakse torni kohalt lahti, torn pöördub müüri järgi ja esimese isiku vaates on tornipostidel või ühendatud seintel kokkupõrked. Torni asendit ja müüriga liitumist võrreldi 160 algse mängu juhuga.

Tööjõu jaotuses osalevad nüüd ka valmis vaatetornid, kivitornid, linnus, väravahoone, kaubahoov ja sadam. Torn saab piisava tööjõu ning vastava uurimuse korral kasutada ballistat. Linna kaitseks mobiliseeritud elanikud vähendavad lahingu ajaks saadaolevat tööjõudu. Kontrolliti kuut ehitise tüüpi, torniballistat ja mobiliseerimist ning võrreldi 160 varasemat tööjõu jaotuse olukorda.

Vastaste tööjõu jaotusse lisati algse mängu ajasturessursside puuduse prioriteedid ja esmavajaduste eelistused. Näiteks masinate puudumisel suunatakse tööjõud vastavalt varudele puidu, laudade, raua ja terase tootmisahelasse ning sisendita tehas ei võta töötajaid. Prioriteete võrreldi 800 algse mängu olukorraga; kontrolliti ka tegelikku ümberjaotust, varase mängu 160 olukorda ja tornide tööjõudu. Kogu vastaste majandus ei ole veel täielikult üle toodud.

Ehitusmenüüsse lisati varem puudunud teemeistrite töökoda ja kaubahoov. Linnades ja nende rajoonides moodustavad valmis hooned nüüd algse mängu järgi omavaheliste käikude võrgu; läbitud marsruutidest kujunevad olemasolevale rajakihile järk-järgult tänavad, mis järgivad ligipääsetavat maastikku. Ühendusi võrreldi 240 algse mängu asulaplaaniga ning mängus kontrolliti mõlema ehitise valikut ja mudelit, liiklusjälgede teket ja salvestamist. Marsruute hoitakse vahemälus kuni takistuste muutumiseni, et vältida korduvat teeleidmist.

Ka vastased saavad nüüd algse arenguprioriteedi järgi kavandada teemeistrite töökoja ja kaubahoovi ning kaaluvad kõrtsi õigel arengutasemel. Kontrolliti mõlema uue ehitise valikut ning 200 varasema tehisintellekti ehitusvaliku ja 800 tööjõu prioriteedi olukorda.

- Naaberruudu ehitus kasutab linna ühiseid eeldusi ja ehitusjärjekorda, kuid kontrollib ehituskoha kattumist oma ruudu koordinaatides. Läbitud on eraldi ruuduehituse, tootmise, ehitajate ja salvestuse ühiskontroll.

Vastased saavad ehitada ka linna omandis olevatesse linnaruudustiku naaberrajoonidesse ning kasutavad seal linna ühiseid ressursse ja ehituseeldusi. Elamute asukoha esmavalikul arvestatakse algse mängu keskuse ja naaberrajoonide täitmise põhimõtet. Kontrolliti ehitamist nii keskuses kui naaberruudul ja vastase ehitusotsust; algse mängu kõik hilisemad linnakasvu, kindlustuste ja ehituskohtade valiku erijuhud pole veel üle toodud.

Linnaelanikud saavad nüüd käia sama linna turul ka teisest rajoonist: nad liiguvad üle ruutude, ostavad saadaolevat toitu ja vett ning toovad varud oma elamusse. Kontrolliti päris naaberruudu edasi-tagasi käiku, 180 varasemat turuolukorda ning turu ja koduvarude salvestusest taastamist.

Värbamisel arvestatakse ka linna teises rajoonis asuva kasarmu ja muude eeldusehitistega. Treener liigub vajadusel sinna üle ruudupiiri ning nähtav tegelane ilmub õigel detailkaardil. Ka laevaehituse saab tellida teisest rajoonist leitud sadamas ja vastane arvestab sellise sadamaga. Kontrolliti üksuse väljaõpet kõrvalruudul, laeva järjekorda ja väljalaskmist, 120 varasemat laevaehituse olukorda ning värbamise jätkamist pärast salvestuse laadimist.

Ravitsejamaja ravib nüüd ka selle rajooni ruudul paiknevat väge, tarbides algse reegli järgi leiba; eraldi kontrolliti, et teisel ruudul asuv vägi sellest ravist osa ei saa. Ühes kontrollis olid ka tavaline paranemine ja lahinguaegne piirang.

Algse kahekorruselise maja kujundusel kuvatakse nüüd ka teise korruse galeriide põrandad. Kontrolliti algse rauaaegse elamu kahte galeriid koos varem kontrollitud katuste ja seinaplaanidega; teise korruse esimese isiku liikumine ei ole veel täielikult üle toodud.

Merekaubandus tuvastab nüüd ka kõrvalrajoonis asuva sadama. Rajooni hoone tööliste piiri ja töö peatamise muutmine jaotab tööjõu kohe kogu linna peale ning valitud rajoonihoone keskendamisnupp liigub õigesse kohta. Kontrolliti neid toiminguid koos sadama sisse- ja väljalülitamise ning 39 varasema merekaubanduse olukorraga.

Lahinguvälja kõrvalruutudel näidatakse nüüd ka linna rajoonide hooneid ning vägede teeleidmine arvestab neid takistustena. Kontrolliti rajoonihoone nähtavust ja takistust, olematu virtuaalse peamaja varjamist ning varasemat kindlustuse ja müürimurde liikumist. Naaberrajooni kaitserajatiste täielik piiramisloogika vajab veel ülekandmist.

Menüü valikutest saab muuta ka kuvarežiimi, FPS-i piirangut, varjude kasutamist, päevaaega ja üldvalguse heledust; valikud salvestuvad mängu seadete faili. Kontrolliti valikute rakendamist, säilimist ning uue maailma ja salvestuskoha laadimist. Kuvarežiimide tegelik Windowsi aknakäitumine vajab veel visuaalset kontrolli; teised veebiversiooni graafikaseaded pole veel kõik üle toodud.

Majakujundaja 3D-eelvaates saab kõndimisnupuga avada esimese isiku vaate. WASD või nooled liigutavad, hiirega lohistamine pöörab vaadet ja Esc lõpetab kõndimise; seina-, ukse- ja aiaplaanid määravad kokkupõrked. Kontrolliti sisenemist, liikumist, seina, väljumist, kujunduse salvestamist ning muulide varasemaid paigutusreegleid. Teise korruse ja kaitsemüüri kõrgendatud kõnniteede täielik kõndimisloogika vajab veel ülekandmist.

Majakujundaja kõndimisvaade töötab nüüd ka teisel korrusel: vali teine korrus ja seejärel kõndimine. Liikumine jääb ülemise korruse põrandate ja galeriide piiresse ning arvestab selle korruse seinu. Kontrolliti korrusele paigutamist, seina ja põranda piire koos varasemate plaani- ja katusekontrollidega. Kaitsemüüride kõrgendatud käigud vajavad veel tööd.

Maailmakaardile ilmub nüüd hoonestatud rajooni ruudule selle esimese hoone mudel. Tühja rajooni tähist ei looda ja viimase hoone eemaldamisel kaob see; kontrolliti ka tähise asukohta ning algse linna ja rajooni eristamist.

Detailkaardil kuvatakse nüüd lähedal olevate vägede sõdurid, liikuvad asunikud ning maismaa- ja merekaubavedajad. Nende asukoht järgib maailmakaardi ruutu ja poolelioleva liikumise edenemist; nähtamatud ja eemaldatud üksused kaovad vaatest. Kontrolliti teekonna vaheasukohta, kohalikku avastajat, kolme sõduriga salka, kaupmeest ja nende eemaldamist. Detailkaardil üksuste valimine ja kohalike käskude täielik algne käitumine vajavad veel tööd.

Oma väe üksust saab detailkaardil valida ja nupu, M-klahvi või paremklõpsuga liikuma saata; X peatab üksuse. Liikumine kasutab maastiku ja hoonete teeleidmist ning jätkub ka maailmakaardil ja pärast poolelioleva käsu salvestusest taastamist. Avastaja detailasukoht kandub maailmakaardile. Kontrolliti valimist, liikumist, kaupmehe ja sõdurite kuvamist ning salvestusest jätkamist. Formatsioonide ja mitme salga samaaegse liikluse kõik algsed erijuhud on veel osalised.

Detailkaardi avastajal on nähtav leidmist hõlbustav tähis ja nimi. Nimesid saab mängu seadetest ning esimese isiku vaates eraldi nupuga sisse ja välja lülitada; valik säilib. Esimese isiku vaates ei varja lähedane nimesilt kaamerat. Kontrolliti lülitit, avastaja käsku ja salvestust ning kõndimise, hüppe ja väljumise varasemaid toiminguid.

Müürile määratud garnisoniüksus on rahuajal nähtav oma kaitserajatise asukohal ja kõrgusel ning eemaldub sealt pärast vabastamist. Kontrolliti ka sõdurite valimist, liikumist, salvestust, kaitseehitiste tööjõudu ja piiramise varasemaid põhitoiminguid.

Graafikavalikutes saab muuta 3D resolutsiooniskaalat ja valida servade silumiseks MSAA. Kontrolliti seadete rakendamist ja salvestamist ning koos sellega esimese isiku vaate üleminekut kõrvalruudule; tegelik pildikvaliteet ja jõudluse muutus sõltuvad riistvarast ja vajavad veel visuaalset kontrolli.

Kiviaja vastane võib nüüd ohu, sobiva rahvaarvu, elamute, varude ja kindlustusuuringu korral kavandada ning tasu eest ehitusjärjekorda panna väravaid, torne ja palissaadilõike. Samuti suurendab vastane algse reegli järgi vajadusel ehitajate arvu. Ristkülikukujulist algset varuplaani ja tingimusi võrreldi 200 olukorras, lisaks kontrolliti tegelikku vastase värava tellimist. Algse mängu maastikku järgiv täiustatud kontuur, hilisemad kaitseringid ja kõik ehituskohtade erijuhud on veel üle toomata.

Vastane saab olemasolevaid puidust palissaade, väravaid ja vaatetorne sobivate uuringute, eeldusehitiste ja varude korral kiviks uuendada. Uuendused maksavad materjali ja kasutavad ehitajaid; üheaegsust piirab ehitajate arv. Kontrolliti kahe samaaegse väravauuenduse tellimist, tegelikku hinda ning varem üle toodud ehitajate ja müüri valmimise loogikat.

Vastane määrab nüüd olemasoleva sõjaväelase valmis müürile, kui tal on vähemalt neli liikuvat lahinguüksust ja samas linnas seisab sobiv vägi. Kontrolliti sõduri tegelikku määramist, topeltmääramise vältimist, vägede arvu ja liikuva armee piirangut ning kaitseehitiste tööjõudu.

Kui vastasel on algse reegli järgi juba rahastatud kaitsering pooleli, võib ta enne pronksiaega valmimist oodata ja jätkata teisi kiviaja uuringuid. Ootamine lõpeb ringi valmimisel, kõigi kiviaja uuringute läbimisel või algses ajapiiris. Võrdlesin ootetingimust 200 olukorras ning kontrollisin uurimise jätkamist ja varasemaid uurimiseeldusi.


Vastase naaberrajooni valmis talu saab nüüd põllu, kasutades linna ühist varu ja ehitusjärjekorda. Kiviaja uued ehitised ja põllud väldivad kavandatud kaitseringi koridori; põllu paigutuse ja kaitserajatiste geomeetriat võrreldi 300 algse mängu olukorraga. Keerukas maastikku järgiv kaitsering ei ole veel täielikult üle toodud.


Vastane võib kasutatava tee ja müüri ristumiskohas tellida tasulise värava, säilitades kaitseplaani ning asendamata mehitatud müüri. Ristumisarvestust võrreldi 350 algse mängu juhtumiga ning kontrolliti mängutsüklis.


Majakujundaja kõrgele kivimüürile lisati algse asukohavalikuga trepp ja müüripealne kõndimine. Trepi paigutust võrreldi 200 algse mängu olukorras; kontrolliti ka trepist tõusmist, müürile jõudmist, seal liikumist ning varasemat maja-, aia- ja tornikokkupõrget. Müüri ja trepi geomeetria peendetailid ning torniredelid vajavad veel ülekandmist.


Majakujundaja kõndimisvaates saab ka puidust vaatetorni redelist üles ning torni platvormil liikuda. Kontrolliti redelist tõusu ja platvormi koos müüritrepi, aia ning maja kõndimisvaate kontrollidega.


Algse mängu automaatne teele värava tellimine kehtib ka mängija linnas; see kasutab samu ehitusreegleid, materjalikulu ja olemasoleva garnisoni kaitset. Kontrolliti tegelikus mängutsüklis.


Pronksiaega jõudnud vastane võib esimese kaitseringi puuduva lõigu kiviga taastada, kasutades ehitusjärjekorda ja algset materjalivaru nõuet. Puudunud värava asemel lubatakse müür üksnes siis, kui teine valmis värav jääb alles. Kontrolliti materjalikulu, läbipääsu säilitamist ja paranduse tellimist mängutsüklis; kõik hilisemate kaitseringide erijuhud on veel pooleli.


Vastane võib nüüd sõja ajal transportlaevale väe võtta, valida meritsi ligipääsetava maabumispaiga ja saata maabunud väe avastatud vaenlase linna või asuniku poole. Liiga suur vägi jagatakse ning sadam võib asuda ka kõrvalrajoonis. Maabumisteid võrreldi 24 algse mängu olukorraga; kontrolliti pardale mineku, meretee, maabumise ja rünnakukäsu ahelat. Kõik merelahingu ja sõjakäikude erijuhud vajavad veel tööd.


Vastane kasutab võimaluse korral nüüd algse mängu maastikku järgivat ebakorrapärast kaitseringi koos väravate, tornide ja suunatud müürilõikudega. Kontuuri võrreldi 20 algse mängu olukorraga, sealhulgas vee, jõe ja mäe lähistel; kontrolliti päris vastase ehitusotsust ja materjalikulu. Praegu otsitakse kontuuri keskruudu piires ning sobiva plaani puudumisel kasutatakse varasemat ristkülikukujulist plaani; mitme ruudu maastik ja kõigi ühenduskohtade täielik vastavus vajavad veel tööd.


Maastikku järgiva kaitseringi uuring ja ehitus arvestavad nüüd ka linna omandis olevaid naaberruute. Kaitselõik ehitatakse õigesse rajooni kohalike koordinaatidega ja ühise laovaru eest. Kontrolliti kõrvalrajooni värava tellimist ning keskruudu ja varasemate kaitseplaanide toimimist; piirialade kogu maastikugeomeetria ja ühenduskohtade 1:1 vastavus vajab veel võrdlust.


Üle ruudipiiri ulatuva vastase müürilõigu kontroll vaatab nüüd ka kõrvalruudu maastikku ja maa omanikku, selle asemel et käsitada detailruudu serva alati takistusena. Kontrolliti nii lubatud jätku kui võõra või läbimatu maa tõkestamist koos kaitseringi ja rajooniehitusega.


Lahingu 3 × 3 aktiivse ala ümber laaditakse nüüd ka algse mängu taganemisruutude rõngas: välised maastiku-, vee-, jõe- ja olemasolevad loodus- ning hooneandmed lisanduvad järk-järgult. Kontrolliti ühe välisruudu laadimist ja kõrgust ning naaberrajooni hoone kuvamist ja teetõket. Kogu 25 ruudu visuaalne ja jõudluse võrdlus vajab veel kontrolli.


Vastase uute elamute, ühiskondlike ja tööstushoonete kohavalik arvestab nüüd olemasolevaid kasutusest kulunud radu ning väldib nende peale ehitamist. Rajakulumise ja hoone jalajälje reeglit võrreldi 180 algse mängu olukorraga; päris mängus kontrolliti uue elamu valikut raja kõrval.


Vastase linnakruntide valik kasutab nüüd algseid seemnepõhiseid tänavasuundi, astmelisi ridu, kiviaja tihendatud külatuumikut, tänavaäärset ja õuekoha eelistust ning kaitseringi arvestust. Järjestust võrreldi 40 algse mängu krundipartiiga ja tegelikku ehitamist keskuses ning naaberrajoonis; hilisema eeslinna ja mäekülgede erieelistused vajavad veel ülekandmist.


Vastane täiustab elamuruumi nappides algse reegli järgi sobiva keskruudu elamu, maksab materjalid ja saab kahekordse elamumahu. Täpsustati ka mängija täiustamispiirangut: elamu peab asuma peamaja ruudul. Asukohareeglit võrreldi 200 algse mängu juhuga ning kontrolliti vastase mängutsüklit ja mängija salvestuse taastamist.


Vastase linnakasvu krundivalik arvestab nüüd ka vana linnamüüri ümber kasvavat eeslinna, olemasoleva asustuse tihedat gruppi ning mägedest varjatud alasid. Eeslinna ja mägede krundijärjestust võrreldi 18 algse mängu partiiga ning kasvufaase ja rajoonieelistusi 120 olukorras; kontrolliti ka rajooni ja teede kõrval ehitamist.


Vastane saab ressursside puuduse või ammendunud tootmiskoha korral otsida vajaliku tootmishoone jaoks oma maakonna ligipääsetavaid ruute. Keskuses sobiva koha olemasolul eelistab ta seda, kontrollib ühist ehitusjärjekorda ja tasub tavapärase hinna. Vajadusreeglit võrreldi 120 algse mängu olukorraga; päris mängus kontrolliti ammendunud keskuse asendamist kõrvalruudu kivimurruga ning rajooni põldude toimimist. Kõigi ressursside maastiku- ja marsruudierijuhud vajavad veel kontrolli.


Vastase uurimisplaan arvestab ranniku leidmisel kogu linna maakonda, mitte ainult linnakeskuse ruutu. Kontrolliti, et oma rannikuruut loeb ning võõras või omandamata rannik ei muuda sama linna uurimisotsust.


Vastase elamukvartal võib nüüd piisava asustuse ja teenuste korral laieneda oma maakonnaruudule, kui kõrval on algse reegli järgi piisavalt tihe ühendatud linnajagu. Laienenud ruutu käsitletakse edaspidi linnapiirkonnana. Kontrolliti vajaliku tiheduse, ühenduse ja rajooni märgise toimimist; hilisemate kindlustatud eeslinnade kõik erijuhud on veel pooleli.


Uus vastase kiviajalinn reserveerib asutamisel algse mängu järgi tulevase kaitseringi koridori; see ei ehita müüre ega kuluta materjale. Hiljem kasutatakse vaba kavandit tasulise ehituse alusena või otsitakse uus, kui ala on vahepeal blokeeritud. Ristkülikukujulist varuplaani võrreldi 25 algse mängu olukorraga ning kontrolliti kolme vastase asutamist ja kavandi kasutamist. Ühes lokaalses mõõtmises võttis kolme linna asutamisega seotud mängukaader umbes 2,1 sekundit; jõudlus vajab veel parandamist.


Kolme algse vastaslinna kaitseplaanide arvutus on jaotatud eri kaadritele; linn ei alusta ehitamist enne oma koridori uurimist. Ühes võrreldavas lokaalses katses oli pikim kaader umbes 1,75 sekundit varasema 2,1 sekundi asemel, seega võib asutamisel endiselt esineda tuntav paus. Tulemus sõltub arvutist ja vajab edasist parandamist.


Graafikaseadetesse lisati lülitatav ja salvestuv jõudlusnäidik, mis näitab FPS-i, joonistuskutseid ja kolmnurki. Kontrolliti näidiku sisse- ja väljalülitamist koos teiste graafikaseadete säilimisega; näidiku tegelik paigutus Windowsi mänguaknas vajab veel visuaalset kontrolli.


Salvestuste menüüsse lisati veebimängu eksporditud salvestuse import, kui JSON sisaldab täielikke salvestatud maailmaandmeid. Säilivad algne maailma maastik, linnad ja rajoonid, ressursid ning olemasolevate radade koordinaadid; imporditud mängu saab Godotis uuesti salvestada ja laadida. Kontrolliti kaht olemasolevat veebisalvestust, ühe avamist, detailkaarti, majakujundaja avamist ning majanduse ja vastaste ajakäiku. Käimasoleva lahinguga või ilma täielike maailmaandmeteta veebisalvestusi veel ei impordita; kõigi vanade salvestuste ja mängusüsteemide ühilduvus ei ole veel tõestatud.


Kui vastase linnas on olemas algse mängu valminud välimine kaitsering, valib vastane uute elamute jaoks kõigepealt vana müüriga piiratud krundid ja seejärel välisringiga kaitstud eeslinna; kogu hoone jalajälg peab mahtuma vastavasse piirkonda. Reeglit võrreldi 240 algse mängu olukorras ja kontrolliti tegeliku ehitusega. Välisringi enda uue planeerimise ja ehitamise täielik ülekandmine on veel pooleli.


Olemasoleva poolelioleva välise kaitseringi plaaniga vastane võib selle ehitamist jätkata: enne kontrollitakse vana müüri, ehitusjärjekorda ja varusid, seejärel tasutakse järgmise lõigu eest ja oodatakse ehitajate tööd. Kontrolliti vana müüri nõuet, varude kogumist, vigase sisemüüri tagasilükkamist, tasulist ehitust ja valmimist. Kõik müüride liitumiskohad ning uue välisringi täielik maastiku-uuring ja planeerimine ei ole veel üle toodud.


Välisringi jätkamisel on lisatud algse mängu ristuva või otsaga vana müüri külge ühendamise reegel ning kontroll, et uus lõik ei sulgeks värava ava. Liitumistingimusi võrreldi 400 algse mängu olukorras ning kontrolliti tasulise ühendatud lõigu tellimist.


Majakujundaja plaani saab algse mängu viisil hiirerulliga suumida, tühikut all hoides või keskmise hiireklahviga lohistada ning paremklõpsuga elementi kustutada või pooleliolevat toimingut katkestada. Kontrolliti suumi keskpunkti, piire ja lohistamist koos maja plaanide, avade ja esemete varasemate toimingutega.

Majakujundaja suumi saab juhtida ka nuppude ja klahvidega +, − ja 0; need töötavad plaanis ja 3D-vaates.


Majakujundaja seinamaterjali tööriistal saab nüüd valida eraldi pintsli või taastada üksiku seina vaikematerjali; valik mõjutab vastavat seinajuppi, mitte kogu hoonet. Kontrolliti valikuid, värvimist, vaikematerjali taastamist ja varasemat plaani redigeerimist.


Vastane võib pärast vana müüri valmimist ja piisavalt suure eeslinna tekkimist nüüd uurida uue välisringi asukohta. Otsing arvestab elamukvartalit, vanu müüre ja väravaid, võimalikku rannikut või mäeserva ning päriselt ehitatavaid lõike. Planeerimine jaotatakse kaadritele; valitud plaani ehitatakse järk-järgult linna varude eest, ka kõrvalrajoonides. Kontrollolukorras valis mäng 49 lõiguga plaani ja tellis kõik lõigud järjest, kusjuures kontrollis märgiti iga eelmine lõik valminuks; päris ehitajatega kogu ringi valmimist ei ole veel läbi mängitud. Looduspiiri ja eeslinnavajadust võrreldi 100 ja 80 ning müüri geomeetriat 200 lähteolukorraga. Arvutustäpsuse tõttu erines mõne kandidaadi punktiarvestus ja ühes võrdluses valiti lähteversioonist veidi erinev piirjoon. Ühes lokaalses katses võttis pikim üksik planeerimissamm umbes 122 ms; sujuvus ja keerukad ranniku-, mäe- ja väravaliitumised vajavad veel tööd.


Linna kavandatud, veel ehitamata välismüüri koridori ei panda enam uut maja, tootmishoonet ega põldu. See kehtib nii mängija paigutuse eelvaates kui vastase ehituskoha valikul ning arvestab rajooni koordinaate; ehitatud müürilõigud vabastatakse eraldi reservatsioonist. Reeglit võrreldi 300 algse mängu olukorraga ja kontrolliti koos 49 lõiguga ringi ehitusjärjekorraga.


Detailkaardi esimese isiku vaade toetab nüüd ka puutejuhtimist: vasakul lohistades liigub tegelane ja paremal lohistades pöördub vaade; suure liigutusega saab joosta. Kontrolliti puutesündmuste põhjal liikumis- ja vaatamissisendit koos olemasoleva kõndimise, hüppe, väljumise ja naaberruudule üleminekuga. Füüsilisel puutetundlikul ekraanil ei ole seda veel proovitud.


Sõduritega mehitatud müüri ei saa enne sõdurite tagasikutsumist enam pöörata ega kustutada, nagu algses mängus. Rajoonihoone kustutamisel vabastatakse ka pealinna ehitajate pooleliolevad tööülesanded, et nad ei jätkaks vale hoonega. Kontrolliti mõlemat piirangut ja rajooni ehitajate tööjärje puhastamist.


Uute hoonete kujundaja on nüüd avatav ka maailmakaardi ehitusmenüüst, ilma et peaks enne detailkaardi avama. Kujundus salvestatakse hoonetüübi mallina; hoone paigutamiseks tuleb seejärel avada detailkaart. Kontrolliti maailmakaardilt avamist, malli salvestamist ja detailkaardile üleminekut.


Parandati kõrvalrajooni silla valmimine: valmis sild muudab nüüd kohe õige maailmakaardi ruudu ületatavaks ning uuendab jõgede ja teekondade andmed. Laadimisel ei taastata enam hävinud silda töökorras sillana. Kontrolliti rajooni ehitaja tehtud silla valmimist, ühekordset ületuskoha aktiveerimist ja hävinud silla taastamist.


Majakujundajale lisati algse mängu kiirklahvid võrgule, eseme liigutamisele, kustutamisele, 3D-vaate pööramisele ja katusele ning kõndimisvaatele; Esc katkestab esmalt poolelioleva plaanitoimingu. Kontrolliti koos plaani ja suumi toimingutega.


Uue mängu menüüs saab nüüd valida ka veebiversiooni suure mandri rannikutega. Ühe seemne kogu 36 300-ruudulises võrdluses kattusid alguskohad, maismaa ja mäed, jõed ning koolmed; kõrguste suurim arvuline erinevus oli alla 0,000002. Kontrolliti ka menüüst loomist ning sama maailma salvestamist ja uuesti laadimist. Kogu detailmaastiku ja visuaalse esituse 1:1 vastavust pole veel tõestatud. Mitme mandri valik on veel üle toomata.


Uue mängu menüüsse lisati ka veebiversiooni juhuslike 2–4 mandriga maailm. Kolme seemne mandrijooni, saari ja alguspaiku ning 3000 kõrgusnäitu võrreldi lähteversiooniga; ühe täismaailma kõigi 36 300 ruudu maismaa, mäed, jõed ja koolmed kattusid ning kõrguste suurim erinevus oli alla 0,000004. Kontrolliti menüüvalikut, maailma loomist, salvestamist ja sama maailma laadimist. Detailkaardi loodus ja lõplik visuaalne vastavus vajavad veel võrdlust.


Vaikimisi on uues seadistuses avastamata ala nüüd peidetud nagu veebimängus. Varem salvestatud kogu kaardi näitamise valik jääb kasutusse ning seda saab menüüst muuta.


Majakujundajasse ja ehitiste mudelitesse toodi lähteversioonist seitse varem puudu olnud eset: viis töövarjualuse varianti, punutud korv ja maalitud savinõu. Pronksi- ja rauaaja väravahoone väravaesemed teisendatakse nüüd algse plaani järgi tegelikeks väravateks koos läbipääsu ja kokkupõrgetega. Kontrolliti kõigi seitsme mudeli laadimist ning mõlema väravahoone kuju ja kokkupõrgete teket; mudelite kogu visuaalset vastavust ei ole veel põhjalikult võrreldud.

Töövarjualuste neljale tugipostile lisati algse kujundaja asukohaga kõndimistõkked. Kontrolliti viie varjualuse tõkete teket koos varasemate maja- ja aiakokkupõrgetega.


Ühte olemasolevat veebist eksporditud mängu prooviti eraldi keskkonnas pikemalt: pärast importi avati majakujundaja ning lasti majandusel ja vastastel kulgeda 60 mängusekundit; selles kontrollis uusi käitusvigu ei ilmnenud. See ei tõesta kõigi salvestuste täielikku ühilduvust.


Suure mandri ja mandritega maailma detailkaartide puud ja kivid kasutavad nüüd nende algset, hilisemast laamamaailmast erinevat loendus- ja paigutusreeglit. Nelja maastikutüübi 260 loodusvara asukohta võrreldi lähtega ning kontrolliti detailkaardi avamist uues mängus ja maailma taastamist salvestusest. Imporditud veebimaailmad kasutavad jätkuvalt salvestuses olnud loodusvaraandmeid.

Teine olemasolev veebisalvestus avati samuti proovikeskkonnas; selles avanes majakujundaja ning majandus ja vastased töötasid kontrollis 30 mängusekundit.

Ehitusmenüü avaneb nüüd maailmakaardil ilma detailvaatesse sundimata; pliiatsinupp avab seal kujundaja ning tavalise ehituskaardi valimine viib detailkaardile paigutama. Kontrolliti tegelikku menüü avamist, pliiatsinuppu, malli salvestamist ja ehitamise alustamist.

Inimestele lisati riietatav süsteem (`scripts/human_factory.gd`, `scripts/human_rig.gd`, `data/human_outfits.json`): mees, naine, poiss ja tüdruk MPFB2 CC0 kehadega, iga seitsme ajastu riidekomplekt mehele ja naisele eraldi, ametite lisad ning ajastu tööriista kinnitamine kätte. Senine protseduurne `HumanMotion` kannab kõik 20 mängus kasutatavat liigutust luustiku sobituse kaudu uutele kehadele; luude suunad ühtivad vana mudeliga. Ühendatud on detailvaate töölised, ehitajad, õpetaja, kaubakandjad, asunik, asula elanikud (üks laps) ning maailmal liikuvad asunikud ja kaupmehed; sõdurid kasutavad veel senist mudelit. Ajastu riided on praegu automaatsed proovirõivad MakeHumani abivõrkudest ja need tuleb asendada päris MPFB2 riietega (`INIMESED.md`). Kontrolliti testidega `human_outfits`, `human_detail_workers` ja `human_animations` ning renderdatud piltidega Godot 4.7.2-s; Androidi seadmes ja suure inimhulga jõudlust ei ole veel mõõdetud.

Inimeste soengud, riided ja sõdurid: igal ajastul on nüüd 5 riietust mehele ja 5 naisele, 5 soengut kummalegi ning habemed osale meestest (kokku 183 eset `data/human_outfits.json`-is). Soengud ja habemed tehakse pea kuju järgi (`tools/hair.py`); kangaste tekstuurid on 1024×1024 (varem 512) ja kangaliike on 23. Lahingu ja detailvaate sõdurid saavad lähedal uue inimese oma väeliigi riiete, kiivri ja tiimivärviga; relvad, kilbid ja hobune tulevad senisest mudelist, mis on jagatud kehaks ja varustuseks (`assets/soldiers/split`). 40 m kaugemal näidatakse senist keha. Riietatud on 28 väeliiki 37-st; masinamudelitega väeliigid kasutavad veel senist meeskonda. Kontrolliti testidega `human_outfits`, `human_detail_workers`, `human_animations`, `human_soldiers` (käsi relvakäest alla 0,22 m), `first_settlement`, `house_yard_terrain` ja `house_field` ning renderdatud piltidega Godot 4.7.2-s. Androidi seadmes ja suure armee jõudlust ei ole mõõdetud.

Inimeste välimust parandati: rõivad langevad keha nõgusate kohtade kohal (ei ole enam nahale värvitud), servad on siledad ja kõik kihid tehakse samalt pinnalt; püksid on lahedamad; heledatel kangastel pole laike. Pikkadel juustel on paksus ja salkudena läbipaistvad otsad, patsid on kolmest keerduvast salgust, habemeservad on siledad. Pronksiaja vööketas on nüüd päris ketas, musketäridel ja püssimeestel on ristirihmad, karusnahkse õlakatte ja õlarättide all ei ole enam auku ning inimestel on veidi erinev nahatoon. Kontrolliti testidega `human_outfits`, `human_detail_workers`, `human_animations`, `human_soldiers`, `first_settlement`, `house_yard_terrain`, `house_field` ning lähivaadete, ajastute ja liigutuste piltidega.

Inimeste liigutused tehti uuesti: senise protseduurse liigutuse asemel mängivad uued inimesed Quaternius Universal Animation Library 1 ja 2 (CC0) liigutusi, mis on iga keha luustikule üle kantud koos sõrmedega (`tools/retarget_ual.py`, `scripts/human_clips.gd`). Iga mängu tegevus (seismine, kõnd, kandmine, raiumine, kaevandamine, ehitamine, korjamine, harimine, kalapüük, jaht, hiilimine, vee kandmine, õppimine, karjatamine, istumine, söömine, mängimine, valvamine, rääkimine, kaevamine) saab oma klipi; tööriist on rusikas. Sõdurite jalad tulevad samast teegist, ülakeha ja relvad senisest liigutusest. Kontrolliti testidega `human_animations`, `human_detail_workers`, `human_soldiers` (käsi relvast alla 0,16 m), `human_outfits`, `first_settlement`, `house_yard_terrain`, `house_field` ja piltidega. Vana mudel ja ratsanikud kasutavad endiselt senist liigutust.

Soengud tehti uuesti: enda tehtud parameetrilised soengud ja habemed asendati päris MakeHumani CC0 juuksekaartidega (21 soengut: MakeHumani süsteemi soengud, kogukonna CC0 pakk ja viikingi soeng; habemed: pikk habe vuntsidega, pikk lõuahabe ja vuntsid), mis on igale kehale mhclo-ga sobitatud ja juuksevärviga värvitud (`tools/mh_hair.py`). Kehadel on päris kulmud ja ripsmed. Igal ajastul on endiselt 5 soengut mehele ja naisele. Säärsaapad ei peida enam sääri (polnud auku saapa ja seeliku vahel), seelikud on veidi lahedamad.

Riided: lisati 16 päris MakeHumani CC0 rõivast (viikingi kuub/püksid/saapad, moodsad särgid-teksased, jope, ülikond, töötunked, naiste pluus ja seelik, kuus paari jalanõusid, kaabu), mida kasutavad raua-, kesk-, tööstus- ja moodsa ajastu riietused ning rauaaja jalavägi. Genereeritud riietel on palistused ja seelikud langevad laiemalt.

Inimeste liigutused ja tegevused said käitumiskihi (`scripts/human_motion.gd`, `scripts/human_clips.gd`): iga töö on vahelduv töörütm (ehitaja vasardab, põlvitab, sätib ja tõstab materjali; raiuja teeb puhkehetki; vestleja noogutab ja vaatab ringi), kõrvuti töötajad ei liigu ühes taktis, elanikud istuvad ja söövad maas koos istuma laskumise ja püsti tõusmisega, kõnnak vahetub kiiruse järgi sörgiks või jooksuks ning pöörded on sujuvad koos keha kaldumise ja pea ette vaatamisega. Küla elanikud pööravad vestluskaaslase või seltskonna poole ja vaatavad vaheldumisi seltskonna liikmeid; kalur tõstab vahel saagi üles. Mängija linna testmängus (seeme 11, pronksiaeg, 5 min) leitud „kandja seisab maja sees“ esines samamoodi ka ilma nende muudatusteta. Ehitaja vasaralöögil on heli. Teel liikuv vägi marsib rivisammul. Lahingus võpatab haavatud sõdur, paigal seisev odasein ja kilbimüür kasutavad oma seisuliigutust ning langenud sõdur mängib surmaliigutuse (või kukub), lamab hetke ja vajub maasse, mitte ei kao kohe. Muudatused on ainult välimuses: ehitajate proovis jäid simulatsiooni staatused ja valmis hooned muutmata. Kontrolliti uute proovidega `tests/human_routines.gd` ja `tests/battle_fallen.gd`, laiendatud `tests/hc_soldier_motion.gd` ning varasemate inimeste proovidega; pildid tehti tarkvaralise Vulkaniga. Ühes 150 inimese mõõtmises (2-tuumaline proovimasin) kasvas liigutuste arvutus umbes 3 ms-lt 4 ms-le kaadris; päris arvutis ja Androidis ei ole mõõdetud. Windowsi aknas ega Androidis ei ole läbi mängitud.

Orkide, goblinite ja trollide külaelu sai juurde tegevusi ja igale tegevusele oma liigutuse (`scripts/mythic_creature_motion.gd`, `docs/MYTHIC_VILLAGES.md`). Uued tööd: orkid hoolitsevad pühas salus ja harjutavad puunuku vastu, goblinid seavad laagri servale püüniseid, trollid veeretavad kivirahne. Sama tööga vahelduvad vormid: orkid söövad kausist, küpsetavad vardas, närivad kondit, joovad sarvest, trummeldavad, teritavad tera ja naeravad; goblinid sorivad ja loevad saaki, nokitsevad vidinaga ja tantsivad; trollid lõhuvad nuiaga kive, kannavad kivirahnu õlal, sirutavad ja kratsivad. Käes on tegevuse tööriist. Liigutused tehakse mudeli enda luustikule põhiklippidest; kõik on välimus, ressursid ja röövretked ei muutu (goblini röövretke liikmete loetelus on ka „trap“). Proovid: `tests/mythic_activity_schedule.gd`, `tests/mythic_activity_showcase.gd`, `tests/mythic_villages.gd` (veekandja kontroll uuendatud), `tests/mythic_world.gd`, `tests/mythic_campaign.gd`, `tests/mythic_assets.gd`. Pildid tehti tarkvaralise Vulkaniga; Windowsis ja Androidis pole läbi mängitud.

Mängu välimust parandati kümnes kohas (`docs/VISUAL_POLISH.md`), kõik ainult välimuses. Lisandusid vihm ja lumi: neid juhib sama ilmakell, mis pilvisust; kõrbes ei saja ja külmas kliimas tuleb lund. Vihmaga on valgus hallim, tuul tugevam, maa ja teed märjad ja läikivad, tekivad lombid ning vee- ja lombipinnal vihmaringid. Lisandusid ka kuldse tunni soe valgus, ajastu värvitoon, pehme kuma ja serva tumendus. Rohust käivad üle tuulepuhangu lained. Orkide, goblinite ja trollide laagrilõkked valgustavad öösel ümbrust; olendite käed ripuvad seistes ja kõndides keha kõrval ning nende tööriistad on kujuga. Varajastest valmis majadest tõuseb kolde suits. Lahingus tõstavad sõdurid tolmu, nooled jäävad maasse ja tabatud sõdur nihkub löögist eemale. Kaugelt nähtav metsaalune on laigulisem ja kaugeid inimesi uuendatakse harvem. Ilma mõju mängureeglitele pole otsustatud ega lisatud. Kontrolliti uue prooviga `tests/beauty_details.gd` ja varasemate proovidega `landscape_lighting`, `woodland_ground_pigment`, `scenic_landscape`, `landscape_sky_modes`, `mythic_villages`, `mythic_village_view`, `mythic_activity_schedule`, `human_routines`, `human_animations`, `hc_soldier_motion`, `battle_fallen` ja `battle_live_view`. Enne ja pärast pildid tehti samast salvestusest prooviga `tests/beauty_capture.gd`, tarkvaralise renderdajaga. Graafikakaardi kulu Androidis ja Windowsis ei ole mõõdetud.

Detailvaade sai juurde elumärke (`scripts/ambient_life.gd`, `docs/MAP_LIFE.md`). Kõik on ainult välimuses: simulatsiooni ega salvestust see ei mõjuta ning midagi ei saa jahtida.

- Päeval lendavad kevadel ja suvel kuival maal liblikad.
- Suveöödel helendavad jaaniussid.
- Päeval keerleb maastiku kohal linnuparv.
- Sügavamas vees hüppavad kalad ja vette jäävad laiuvad ringid.

Vihmaga, külmas kliimas, kõrbes ja merel putukaid ei ole. Külma kliima talvel kalad ei hüppa. Kontrolliti testiga `ambient_life`: päris maailmas avati jõeruut ning kontrolliti suvepäeva, suveööd, talve, liblikate kuival maal paiknemist ja kalade hüppeid vees. Lisaks tehti pildid. Androidis ei ole jõudlust mõõdetud.

Metsikud koletised elavad nüüd oma pesa ümber loomulikumalt (`scripts/mythic_beast_life.gd`, `docs/MYTHIC_BEASTS.md`). Kõik muudatused on ainult välimuses: simulatsiooni rünnakud, häired ja ulukivarud jäävad samaks. Saagiks on jänes, kes on olemas ainult vaates.

- Hundikari puhkab päeval koopa ees pikali. Üks hunt valvab ja noored mängivad.
- Öösel läheb hundikari jahile: hiilib, ajab jänest taga, saab saagi või jääb ilma, sööb, tuleb tagasi ja ulub.
- Grifoon ja harpia tiirutavad ja sukelduvad jänesele. Saagi viivad nad pessa ja söövad seal. Vahel jänes pääseb.
- Ükssarvik ja metsavaim rändavad aeglaselt paigast paika ning söövad või hoolitsevad taimede eest. Ükssarvik puhkab öösel pikali.
- Sookoll varitseb ja sööstab joogile tulnud jänese peale.
- Draakon magab aarde peal ja ärkab. Siis möirgab ta leegiga ja lendab vabalt oma maa-ala kohal. Lennu ajal jahib ta kitsekarja: sukeldub ja haarab kitse küünistesse või jääb ilma. Saagi viib ta aarde juurde ja sööb seal.
- Kivigargui magab ja ärkab vahel.

Kontrolliti testidega `mythic_beast_life` (kahe mängupäeva plaanid on pidevad, klipid on olemas, jaht vahel õnnestub ja vahel mitte, hunt ei lähe vette) ja `mythic_beast_view`. Viimases loodi päris maailm ning avati hundi, grifooni, harpia, draakoni, ükssarviku ja sookolli pesa. Läbisid ka `mythic_world`, `mythic_activity_showcase` ja `mythic_assets`. Kas koletised peaksid mängu ulukeid päriselt vähendama, on veel lahtine otsus.

Orkide, goblinite ja trollide liikumine külas on loomulikum (`scripts/mythic_villager_motion.gd`, `docs/MYTHIC_VILLAGES.md`). Muudatus on ainult välimuses ja päevakava jäi samaks.

- Igaühel on oma tempo. Paigalt kiirendatakse ja sihtkoha ees pidurdatakse, ning kõnniklipp järgib tegelikku kiirust.
- Kõndijad hoiavad üksteisest vahet.
- Kohale jõudes seisatatakse hetk ja istumast tõustakse enne minekut.
- Lõkke ääres vaatavad kuulajad rääkijat ja rääkija vaatab kuulajaid. Kõndija heidab pilgu möödujale.

Inimesed vaatavad seistes, istudes, süües ja valvates aeg-ajalt kõrvale. Kõndijad vaatavad harvem ja töö ajal ei vaadata kõrvale (`scripts/human_motion.gd`, `glance`). Kontrolliti testidega `mythic_villager_motion`, `mythic_village_behaviour` (päris maailm, orkide ja goblinite küla), `mythic_village_view`, `mythic_village_identity_view`, `mythic_activity_schedule`, `mythic_world`, `human_animations`, `human_routines`, `hc_soldier_motion` ja `settlement_residents`. Pilgu tõttu kasvas `human_motion_bench` 150 lähedal oleva inimese kohta 3,9 ms-lt 4,8 ms-le kaadris. Androidis ei ole mõõdetud.

Relvad said uued mudelid ja võitlusliigutused (`docs/WEAPONS.md`, `scripts/weapon_arsenal.gd`, `scripts/combat_moves.gd`). Kõik muudatused on ainult välimuses. Igale väeliigile on ajastu järgi koostatud relvad, kokku 37. Neist 17 on uued varustuse variandid, näiteks tules karastatud oda, nui, hopeš, pikk mõõk, habemega kirves, seax, sõjakonks, sõjakirves, falšion, ribidega nui, sõjavasar ja rattalukuga püstol. Salgas kannavad sõdurid eri relvi. Väeliikide näitajad ja lahingureeglid ei muutunud. Igal relvatüübil on 3 rünnakut ja 2 kaitset; tüüpe on 12 (oda, heiteoda, piik, varrelised, mõõk, kirves, nui, ling, vibu, ammukaar, püss, ratsaniku oda). Rünnaku variant sõltub löögist ja kaugusest. Kaitset tehakse siis, kui vastane lööb lähedalt. Kahe käega relvade puhul hoiab vasak käsi relva varrest ja püssimees sihib, seda teeb lihtne IK. Lähedal on relv riietatud inimese enda käe küljes. Kontrolliti proovidega `tests/weapon_showcase.gd` (pildid iga relvatüübi ja relvakogu kohta), `battle_live_view` (lahingus mängiti 13 eri rünnakut ja kaitset), `battle_fallen` ja `hc_soldier_motion`. Kuidas relvad lahingus mõjuma peaksid (näiteks nui soomuse vastu), on tasakaalu küsimus ja seda ei muudetud.

Lahinguväli sai juurde välimuse muudatusi (`docs/WEAPONS.md`, osa „Lahinguväli“). Lahingureegleid need ei muuda.

- Kilbimüüris ja odamüüris hoiavad sõdurid rivihoiakut.
- Pärast võitu tõstavad võitjad relvad õhku.
- Langenud ja põgenejad pillavad relvi, mis jäävad lahinguväljale.
- Püssilasu järel jääb õhku suits.
- Parandatud viga: kaitseliigutus ei katkesta enam rünnakut.

Kontrolliti testidega `battle_live_view` (keskajal ja püssirohuajastul: 13–14 maha kukkunud relva ja kuni 96 suitsupahvakut), `weapon_showcase` ning rivihoiakute ja võidurõõmu piltidega. Androidis ega suure armeega ei ole jõudlust mõõdetud.

Sõdurid käituvad lahinguväljal loomulikumalt (`docs/WEAPONS.md`, osa „Sõdurite käitumine“). Kõik muutused on ainult välimuses: simulatsiooni suund, väsimus ja moraal ei muutu.

- Lähivõitluses pööravad sõdurid end vastase poole.
- Lähenevat vastast oodatakse relv valmis.
- Ratsarünnaku vastu toetatakse odad maha.
- Väsinud ja haavatud sõdurid lasevad relva alla. Kõikuva moraaliga sõdurid vaatavad üle õla tagasi. Kaotajad langetavad relvad.
- Rivi korduvad poosid ei liigu enam ühes taktis.

Kontrolliti testidega `battle_live_view` (tavaline lahing ning odamehed ratsaväe vastu: vastase poole oli korraga pööranud kuni 33 sõdurit, mängiti `spear_hold_brace`, `*_tired` ja `*_ready`), `weapon_showcase` ja `hc_soldier_motion`, lisaks piltidega. Kõikuvat moraali ei jõudnud proovilahingus ükski sõdur. See poos on kontrollitud ainult piltidel.

Inimeste linnas on nüüd koduloomad (`scripts/town_animals.gd`, `docs/TOWN_ANIMALS.md`). Need on ainult välimuses: toitu ega majandust ei mõjuta ja salvestusse ei lähe.

- Pronksiajast alates nokivad majade hoovides kanad. Kui inimene tuleb lähedale, pagevad nad tiibu lehvitades. Öösel on kanad kanalas.
- Umbes igal kolmandal majal lebab ukse ees koer. Ta tõuseb möödujat vaatama ja käib vahel hoovis ringi.

Kontrolliti testiga `town_animals` (rauaaja salvestusest avati mängija linn) ja pildiga. Uus mõõteproov `street_usage` näitab, kui suur osa kõndimisest toimub tallatud tänaval ja kui kaugel on hoonete uksed lähimast tänavast.

## 15. detsember: build 151 läbimängu parandused

Build 151 mängiti automaatikaga kiviajast raua ajani (seeme 4242, sisemaa, Normal; `tests/natural_iron_playtest.gd`). Leitud vead parandati:

- **Rentniku-pere ummik.** Mängija paigutatud töökoda antakse perele rendile. Tühja rahakotiga pere ei saanud kunagi esimest toorainet osta, kuigi linna laos oli seda küllalt (saeveski seisis „Ootab toorainet või osturaha“, raua aeg jäi lauapuudusel ootama). Nüüd laenab linn rentnikule toorainet kuni 30 kulla väärtuses; võlg makstakse tagasi esimesest tulust (`LandMarket.supply`, `settle_credit`).
- **Ajastu ootab materjali vaikselt.** Kui ajastu uurimus on valmis, aga linnal puudub ajastu makse, ilmub teadetetahvlile üks teade puuduvate kaupade ja nende tootjahoonega.
- **Mängijal oli vaikimisi 1 ehitaja, AI linnadel kuni 10.** Mängija ehitajate arv järgib nüüd elanikke ja avatud ehitusplatse (1 + elanikud/10, kuni platside arv, max 6), kuni mängija määrab arvu tööjõu paneelis ise (siis „auto“ kaob).
- **Ehitaja jäi ruutude piirile kinni ja kõik ehitajad läksid kaugele.** Kodulinna jaoks ühe ehitajarühma hoidmise reegel kehtib nüüd ka mängijale ja kõigi rühmade arvu korral. Kui kohalik ruudustik ei pääse valitud piiriväljapääsuni, ületab ehitaja piiri 8 sekundi seisaku järel.
- **Uurimine jäi pärast avastust seisma.** Tühja järjekorra korral jätkab mängija uurimine soovitatud teemaga; uurimisaknas on lüliti „Auto: on/off“.
- **Riidematerjalide puudumine.** Leibkondade vajaduste paneel näitab puudujääki („Needs N more … for high satisfaction.“) ja vihjet kodukäsitöö tellimise lülitile, kui linnas on lina, villa või nahka.
- **Segakeelne liides.** Mängija tekst on disainidokumendi järgi inglise keeles: umbes 2200 eestikeelset kooditeksti tõlgiti inglise keelde ja mäng käivitub alati `en` lokaadiga (`bootstrap.gd`). Olekuteksti alamstringide võrdlused viidi uutele tekstidele.
- **Ajastule sobimatud pildid.** Alumised käsukaardid on nüüd ajastupõhised (kivi-, pronksi- ja rauaaeg, `ui-art-v320_card_*`), tehtud mängu olemasolevatest tehnoloogiapiltidest; laiade kaartide nimi on tõlgitav tekst. Linna portree järgib ajastut. Avastaja kannab oma rahva ajastu riideid ja tema silt on fikseeritud ekraanisuurusega.
- **Jõudlus.** AI kordas võimatut tuumikehitise (nt kirjutuskoja) paigutust iga kaadri järel uutel naaberruutudel ja ehitas iga kord terve navigatsioonivõrgu. Linnatuumikust eemal olevad ruudud jäetakse nüüd vahele ja ebaõnnestunud otsing ootab eksponentsiaalselt (36 s → 10 min). Rauaaja salvestuses langes 120 mängusekundi simuleerimise aeg 85 s-lt 45 s-le.
- **Testid.** Mitu proovi ootasid, et linn rajatakse rände lõpus ise. Nüüd valivad nad soovitatud koha nagu mängija (`found_suggested_migration_city`).

**Kontroll.** Sama seemnega läbimäng ilma käsitsi sekkumiseta: pronksiaeg 65,0 min (enne 68,5), raua aeg 217,7 min (enne 289,5 ja ainult kolme käsitsi sekkumisega). Mängija linnas oli pronksiaja alguses 27 hoonet ja 37 elanikku (enne 21 ja 31), uurimine ei seisnud kordagi. Lisatud testid `tenant_credit`, `era_wait_notice`, `auto_builders`, `player_local_crew`, `research_auto_continue`; CI loend ja ligi 100 muud proovi läbisid. Juba enne neid muudatusi ebaõnnestusid samamoodi `battle_fallen`, `civic_growth_campaign` (alguskoht), `historical_periods`, `mythic_beast_view`, `mythic_village_identity_view`, `migration_comparison`, `migration_multiple_seeds` ja `build_preview_in_game` piiriülese ehituse kontroll (kontrollitud muutmata koodiga). Automaatika ei ehita mängija linnale lina ega turgu, seega jäi mängija linnas riidematerjale 0; seda peab mängija ise vajaduste paneeli järgi tegema.

Muutmata jäeti ajastu laiusnõue (46/52 pronksiaja teemat): `research_pacing` kodeerib selle tempo eesmärgiks ning muutmine vajab disainiotsust.

## 16. detsember: FPS ja sujuvus

Mõõdetud raua aja salvestusega (T≈218 min, 7 linna) 2-tuumalises pilvemasinas ilma graafikakaardita, `tests/perf_frame_budget.gd` (simulatsiooni kaadriaeg) ja `tests/perf_render_budget.gd` (joonistuskutsed).

- **Elanike liikumine jaotub kaadrite vahel** (`settlement_residents.gd`, eelarve 2,5 ms kaadris). Iga inimene jätkab oma kellaga, nii et tulemus on sama, ainult hiljem järele jõudes.
- **Vaadatava linna majandus käib 10 korda sekundis** nagu teistelgi linnadel (`FOCUSED_ECONOMY_STEP`). Töölised ja ehitajad liiguvad igas kaadris kahe simulatsioonisammu vahel (`detail_view.smooth_point`).
- **Teekonnad Godot sisseehitatud A\*-ga** (`LocalNavigation.route_grid`). Sama hinnaga teekond kui vanal GDScripti otsingul (`route_scan`, test `route_native_equivalence`), umbes 24 korda kiiremini. Lahingute marsruudimälu leiab sõduri id järgi, mitte kogu armeed läbi käies.
- **Pikad perioodilised tööd võtavad järjekorda**: AI krundiuuring, kinnistute ja maapakkumiste ülevaatus ning rivaalide 12 s plaan (üks riik kaadris). Krundiuuringu tänavaplaanid jäävad vahemällu. Uurimise edenemist arvutatakse 4 korda sekundis.
- **Automaatne salvestus kirjutab taustalõimes**: põhilõim teeb ainult koopia.
- **Varjud: High / Medium / Off.** Medium (vaikimisi) kasutab kahte kaskaadi ning väikesed esemed ja üle 45 m kaugusel olevad inimesed varju ei heida. Ekraanilt väljas olevate inimeste animatsiooni uuendatakse iga 8. kaadri järel.
- **Vulkan on vaikimisi renderdaja**, alates 25.12.2026 režiimis Forward+ (vt `docs/INTERFACE_AND_LIGHT.md`). Ebaõnnestunud käivituse korral proovib mäng lihtsamat Vulkani režiimi ja jääb siis püsivalt OpenGL-i peale. Jõudlusnäidik näitab ka kaadri halvimat aega.

| Mõõdik | Enne | Pärast |
|---|---|---|
| Linnavaade: keskmine / mediaan | 21,6 / 15,7 ms | 15,2 / 9,3 ms |
| Linnavaade: kaadrid üle 100 ms (30 s) | 33 | 16 |
| Maailmakaart: keskmine / p99 | 10,7 / 112 ms | 9,0 / 84 ms |
| Maailmakaart: kaadrid üle 100 ms (30 s) | 30 | 11 |
| Automaatse salvestuse peatus | 1063–1168 ms | 160–170 ms |
| Joonistuskutsed päeval, linnavaade zoom 60 / 30 (High → Medium) | 2748 / 2409 | 1959 / 1210 |

**Tegemata jäi** (vajab otsust või päris graafikakaarti): taustalinnade koondsimulatsioon (disainidokument nõuab, et eri vaated annaksid sama tulemuse), liikumisväljad ja compute shaderid (Vulkanita masinas ei saa testida), inimeste VAT/MultiMesh rahvahulk, hoonete meshide liitmine (enamikul osadel on metaandmeid, mida kood hiljem kasutab), maastiku tükeldamine ja C++ laiendus (Windowsi binaari ei saa siin ehitada). Alles on üksikud 100–300 ms hüpped: territooriumi ümberarvutus, kinnistute ülevaatus ja esimene krundiuuring uuel ruudul.

## 16. detsember (õhtu): simulatsiooni tööplaani esimesed etapid

Tööplaan: „Founders of History – simulatsiooni tööplaan 100 linna ja 300 küla jaoks“ (Claude Doc).

- **Turg:** iga maja leibkonna ja maja indeksi otsing käis varem kogu nimekirja läbi (ruuttöö). Nüüd leitakse need ühe kursoriga. Hilise mängu salvestusel (T≈458 min, 17 linna) läks simulatsioon 854 → 767 ms mängusekundi kohta. 30 mängusekundi tulemus (rahvaarv, laod, hooned) on vana koodiga identne.
- **Liikumiskiht (`scripts/movement_layer.gd`):** paljude tegelaste liikumine teekondadel, rahvamassi aeglustus ja elanike-koletiste kohtumised, ainult täisarvudega. Kaks rakendust: protsessor (tihedad massiivid) ja Vulkani compute shader, mis käivitamisel kontrollib end protsessori vastu ja lülitub erinevuse korral protsessorile. Test `tests/movement_layer.gd` on CI-s.
  - Toonu arvutis (Ryzen 5 5500, RTX 2080 Super) andis videokaart kõigis kolmes suuruses täpselt sama tulemuse.
  - Sammu aeg 12 000 tegelasega: protsessoril 27 ms, videokaardil 0,09 ms. 120 000 tegelasega: protsessoril 272 ms, videokaardil 0,22 ms.
  - Põhimängu elanike teekonnad on nüüd ühendatud sama arvutuskihiga. Ülaltoodud ajad käivad ainult varasema eraldiseisva koormustesti kohta.
- **Kiirendatud läbimängu tööriist** `tests/territory_coverage_run.gd`: jooksutab mängu salvestusest edasi, kuni riigipiirid katavad etteantud osa maismaast. Raporteerib linnad, külad, elanikud ja aja jaotuse.
- Hilise mängu suurimad kulud (T≈458): kaubakärude liikumine `LocalNavigation.move` (umbes pool tootmise ajast), ehitajad, AI ehitusotsused, tööjõu jaotus. Need on järgmised sihtmärgid.
- **Sammu suurusest sõltumatus (etapp 2):** test `tests/step_size_independence.gd` jooksutab salvestust taustalinnade sammuga 0,25 s, 0,5 s ja 1 s ning võrdleb tulemusi linnade kaupa.
  - Test leidis vea: pikkade AI tööde järjekord lubas kaadris ühe töö, nii et AI tempo sõltus kaadrisagedusest ja sammust. Väikestes linnades erines rahvaarv kuni 30% ja territoorium 5%.
  - Nüüd täitub eelarve mänguaja järgi (24 tööd mängusekundis). 5 mänguminuti järel erinevad kogusummad ≤ 0,08%, halvim linn ≤ 3,2% ja territoorium on sama.
- **LocalNavigation:** liikluse salvestus kirjutab iga ruudu ühe korra ja joone kontroll loeb maski otse. Tulemus on identne, simulatsiooniaeg umbes 3% väiksem.

## 17. detsember: kaadripiigid ja mõõdetav ajajaotus

Jõudlusnäidiku teine rida näitab kaadri aega, mängu loogikat (keskmine ja sekundi aeglaseim), vaadatava linna elanikke, renderdamist protsessoril ja videokaardi aega. Varasem „all scripts and animation“ näitas ka pausil 9 ms ja eemaldati.

Kaadripiikide mõõtmisel (raua aja salvestus, 7 linna, detailvaade) olid suurimad allikad linnade tänavaplaani teede arvutus uute ruutude jaoks, elanike linnaülesed teekonnad, vana linnamüüri ülevaatus, linna tänavaliikluse arvestus ja ühe kaadri sees kaks linnasammu. Muudatused:

- Tänavaplaani teed jagatakse sama linna kõigi ruutude vahel. Võti sisaldab maastiku, ülesõitude ja territooriumi versiooni. Tulemus on sama mis ilma vahemäluta (võrdlus sama räsiga).
- Detailmaastiku pinnanäidiste vahemälu on 100 asemel 400 ruutu.
- Vana müüri ülevaatus hoiab maastikunäidised töö lõpuni alles. Tulemus on sama.
- Tänavaliikluse arvestus läbib linna ruudud järjest eri linnasammudel, mitte kõik korraga.
- Kaader, mis teeb vaadatava linna sammu, jätab üksiku taustalinna järgmisse kaadrisse.
- Elanike liikumise ja välisringi otsingu kaadrieelarve loeb nüüd tööühikuid (samme ja teeotsinguid), mitte kella. Sama salvestus annab igas arvutis sama tulemuse; kahe järjestikuse käivituse räsi on sama.
- Elanike kõnniruudustik ehitatakse uuesti ainult siis, kui läbitavad lahtrid muutusid. Takistuste read loetakse mootori otsinguga.

Pilvekeskkonna võrdlus (1500 kaadrit pärast 900 kaadri soojendust): keskmine 24,4 → 19,8 ms, p90 48,8 → 40,6 ms, p99 128 → 104 ms, suurim 335 → 233 ms, üle 30 ms kaadreid 352 → 248. Keskkond on mürane (sama versiooni kordused erinevad kuni 15%).

Alles jäänud piigid: ühe linnasammu enda töö (tootmine, linnaosade ehitajad, turg), pikad elanike teekonnad mitme ruudu vahel (mootori A* otsing), tänavaplaani esmane maastikunäidis uuel ruudul, AI planeerimine ja harva territooriumi ümberarvutus. Lõimedesse jagamist (plaani 3.–4. etapp) ei alustatud.

Sammu suuruse test (3 min): summad kuni 1,1%, halvim üksik linn kuni 14% (väikeses linnas üks elanik).

## 17. detsember (pärastlõuna): linna sammu ja inimeste kuvamise väiksemad kulud

Keskmise kaadri profiil (pilv, detailvaade, 7 linna): vaadatava linna inimeste kuvamine on umbes 4,5 ms kaadris (töölised ja kandjad umbes 3 ms, valvurid 0,5 ms, loomad 0,8 ms), tootmine 3,3 ms, linnaosade tootmine 1,7 ms, elanikud umbes 3 ms ja vastaste ehitusplaanid 1,7 ms. Ühtegi üksikut suurt kohta enam ei ole; kulu jaguneb paljude inimeste ja hoonete vahel.

- `LocalNavigation.nearest` ja `nearest_reachable` vaatavad igal raadiusel ainult rõngast, samas järjekorras kui varem. Tulemus on sama (457 ukse kontroll, sama räsi). Suletud ukse lähim punkt on umbes 22% kiirem, kaugel otsingul rohkem.
- Kuvatavate tööliste liigid on sõnastik, mitte igal kaadril läbitav loend.
- Kandja ja tööliste võtme leidmine ei otsi enam massiivist, kui id on olemas.

Lõimed ja tootmise sisemuse ümberkirjutus on endiselt tegemata.

## 17. detsember (õhtu): goblini vankrivargus, ulukite populatsioonid, maja hind

Disainidokumendi peatüki 10 „järgmine mängitav proov“:

- Üksik goblin võib öösel varitseda kaubarajal kuni 5 ruudu kaugusel oma peidikust. Ta valib tavalise maismaavankri (pere materjalitellimus või linna ost; vabakaupmehi ja vahetusvankreid ei puudutata), läheb teele ette ja ootab kuni 3 minutit. Kui vanker jõuab kohale, võtab ta osa tegelikust koormast (kuni 6 ühikut ja kuni 40% ühest kaubast) ning viib selle peidikusse. Iga neljas katse nurjub ja goblin põgeneb tühjade kätega. Kui kaitsjad varga peatavad, läheb kaup tagasi vankrile või omanikule.
- Vargus jääb eraasjaks: teadet ega linnakassa kulu ei ole. Kaupmees pöördub kuni 6 ruudu kaugusel oleva vaba kangelase poole. Kangelane otsustab ise: püüab varga teel kinni, kui satub tema teele, või läheb peidikusse ja hiilib sisse alles siis, kui goblinid magavad (ärkvel võib olla 1 + kangelase tase/3). Tagasi tuleb ainult see, mis päriselt kätte saadi, ja see läheb vankrile, pere eravarusse või ostnud linnale. Kui keegi 15 minuti jooksul ei sekku, jääb kaup peidikusse. Tehtud teost saab lugu kangelaste päevikusse. Kõik kirjed salvestuvad (`cartTheftsV1`).
- Test `cart_theft_chain.gd` kontrollib kolme käiku (kinnipüüdmine teel, hilisem peidikust toomine, sekkumata jäämine) ja kauba hulka igal sammul.

Ulukid:

- Hirve- ja jänesekarjad paljunevad (jänesed kiiremini), naabruses elavad hundikarjad võtavad osa saagist. Küttimisest tühjaks jäänud koht täitub väikese karjaga ainult siis, kui sama liiki on ruudul alles vähemalt 15% ruumist. Üleköetud liik kaob ruudult umbes 30 minutiks ja tuleb siis väikese karjana tagasi. Varem ilmus iga küttimisest tühjaks jäänud kari 90 sekundi pärast täies suuruses tagasi. Test `game_population.gd`.

Maja hind (sinu otsusel minu koostatud):

- Pere hindab üüritud maja uue ehituse maksumuse järgi ajastu materjalide perekaubanduse hinnaga. Väärtust vähendab kahjustus (kuni 40%-ni) ja müüri sees on maja veerandi võrra väärtuslikum. Kuna omamine lõpetab üüri, maksab pere kuni kolmandiku üle väärtuse ja jätab toiduks 3 kulda alles. Liiga kõrget hinda pere ei võta. Hooneinfo näitab väärtust, suurimat hinda ja pakkumise seisu („liiga kõrge“ või „kogub raha“). Eraomanike laienduste ning üüri ja maksude reeglid jäid samaks.

Disainidokumenti ei muudetud. Orkide kaubanduse ja looduse hoidmise kaudu suhete parandamine on endiselt lahtine.

## 17. detsember (hilisõhtu): kangelaste elu

- **Nähtavus:** maailmakaardil on varas suurem ja nimega („Goblin thief“ / „… with stolen goods“). Eraretkel kangelase nimesildi all on tegevus (jälitab, ootab goblinite und, toob kaupa tagasi, tuleb appi, otsib toitu) ja punktiirjoon näitab sihti. Linna kultuuripaneelis on „Tavern tales“: päriselt toimunud teod ja kuni 8 ruudu kauguselt kuuldud rändurijutud (6 viimast).
- **Ahel laieneb peredele:** goblini laorüüse ajal võib iga teine röövel võtta hoopis pere enda ehitusmaterjali. See jääb pere eraasjaks, kangelane toob kauba perele tagasi. Kui peidikusse koguneb vähemalt 24 ühikut varastatud era- ja kaubakaupa, saab lähim linn tavalise ohuteate (üks kord).
- **Iseloom** (püsiv, nimest): julge (üks ärkvel goblin rohkem, 4 ruutu pikem tee, võib pärast minutist ootamist riskida ja saada haavata), ettevaatlik (2 ruutu lühem tee), ahne (eelistab tasustatud tööd), auväärne (abipalved jõuavad 2 ruutu kaugemalt). Kuulsus kasvab tegudega ja pikendab abipalve ulatust kuni 4 ruutu.
- **Toit, varustus, haavad:** üks leib kestab 600 s teekonda. Näljane kangelane tööd ei võta, vaid läheb lähimasse linna, ostab leiba oma tasust (kuld läheb linnale) või saab sõbralinnalt tasuta. 300 s pärast leiab ta midagi maalt. Kolm rasket tegu kulutab varustuse: siis on üks ärkvel goblin vähem lubatud, kuni linn selle 3 kulla ja ajastu metalli eest parandab. Haavatud kangelase ravi linnas poolitab puhkeaja (sõbralinnas tasuta, mujal 2 kulda).
- **Karjäär:** 14 400 s pärast asub kangelane elama sõbralikemasse linna. Tema asemel alustab uus nime ja id-ga kangelane, kellele linn kannab üle mentori usalduse. Pensionärid jäävad nimekirja.
- **Koostöö:** kui peidikus on ühe kangelase jaoks liiga palju ärkvel goblineid, kutsub ta 30 s pärast lähedal oleva vaba kangelase appi. Koos nende piirid liituvad, mõlemad saavad kuulsust ja appitulija ka kogemust.
- Testid `hero_life.gd` (24 kontrolli) ja `cart_theft_chain.gd`. Disainidokumenti ei muudetud; eratasude majandus ja ohtude tekkesagedus on endiselt lahtised.

## 17. detsember (öö): meistrikaup ja kangelaste varustus
- Uus moodul `scripts/fine_goods.gd`: töökojad teevad kord minutis tavakaubast kallimat meistrikaupa, alati jääb laosse 4 ühikut sisendit tavatööks. Retsept sõltub ajastust. Iga rida saab kaubapaneeli töötlusloendis välja lülitada (`pausedLines`).
  - **Meistrirelv** (Masterwork weapon): pronksiajal 3 pronksi valukojas/sepal, rauaajast 2 relva sepal/soomustöökojas. Kuni 3 tk. Kangelane maksab 16 kulda, +2 rünnak.
  - **Meistrisoomus** (Masterwork armour): pronksiajal 3 pargitud nahka + 1 pronks, rauaajast 3 rauda + 1 pargitud nahk. Kuni 3 tk. 22 kulda, +2 kaitse.
  - **Peen rännumantel** (Fine travelling cloak): rätsep, 2 villast kangast. 8 kulda, tee 2 ruutu pikem ja haava puhkus veerandi võrra lühem.
  - Majapidamise luksus, turul `EXTRAS` hulgas (kuni 12 tk): **maalitud keraamika** (pottsepp, 2 keraamikat, pronksiaeg), **tikitud rõivad** (rätsep, 2 linast kangast või rauaajast linane + villane), **vürtsivein** (kõrts/taberna, 2 veini + 1 vürts, keskaeg).
- Kangelane ostab puuduva tüki oma teenitud kullast (kuld läheb linnale), ainult ühe igat liiki. Kui lähimas linnas on tal puuduvat tükki ja raha jagub, läheb ta sinna ostma. Ost on kõrtsijutt, pealdis „going to buy master-made gear“, kangelaste nimekirjas „Master-made gear“.
- Ikoonid `market_art.gd`, väärtused `world_merchants.UNIT_VALUE`, nimed `economy.json`/`city_needs.json`, eesti tõlked `trade.et.po`. Test `fine_goods.gd` (78 kontrolli) on CI-s.
- Hinnad, retseptid ja mahud on katseväärtused (disainidokumendi järgi on töötlusread kandidaadid). Ostmine ei muuda lojaalsust, sest tegemist on müügiga, mitte abiga. Eratasude majandus jääb lahtiseks.
- Ostetud varustus on kangelase kujul näha: meistrirelv on kaardil käes (ajastu relv: pronksiajal oda, rauaajal mõõk, keskajal nui või mõõk), meistrisoomus on poleeritud ja kuldsete servadega (elite grade), mantel on ajastu lõikega roheline mantel. Kuju ehitatakse ostu järel uuesti.

## 17. detsember (öö, hiljem): kangelaste klassid, 10 relva- ja 10 rüütaset
- Uus `scripts/hero_arms.gd`. Viis klassi relvatüübi järgi: mõõgameister (mõõgad), kirvesõdur (kirved), odavaht (odad, hellebardid, piigid), nuiakaitsja (nuiad, sõjavasarad), laskur (vibud, ammud, püssid). Klass tuleb kangelase nimest ja id-st ning salvestub (`classV1`). Klass valib ka ajastu sõduri, kellena kangelane riietub ja lahingus võitleb (näiteks laskur rauaajal on rauaaja vibukütt, odavaht keskajal hellebardimees). Renessansist hilisemal ajal on kõik ajastu rivisõdurid.
- Igal klassil on 10 relvataset ja 10 rüütaset (`armsV1`). Tase 1 on ajastu tavasõduri relv ja kaunistamata ajastu kiiver ning rüü. Iga järgmine tase:
  - nõuab kangelase taset vähemalt sama palju, kulda (relv 8·s+2·s², rüü ×1,25, s = tase−1) ja linnalt ühte meistrirelva või meistrisoomust;
  - annab rünnakut või kaitset klassi järgi: kirves +2 rünnakut taseme kohta, nui +1,5 kaitset jne. Tase 1 ei anna lisa, seega uute kangelaste tasakaal on endine;
  - näeb uhkem välja. Relv: 5. tasemest ajastu uhkeim kuju (näiteks lühimõõk → pikk mõõk), 2.–7. tase hõbe- kuni kuldläige, 8. sinine, 9. lilla, 10. kuldne kuma. Rüü: 2. vapimärk ja ääris, 3. isiklik kiiver, 4. isiklik rüükuju, 5. ajastu parim rüü ja kiiver, 6. poleeritud, 7. kuldsed servad ja eliidi viimistlus, 8.–10. kõrgem poleering, müütiline kaunistus ja müütiline regaalia.
- Relvad on alati hero ajastust või varasemad. Lahingus kannab kangelane oma klassi ja taseme relva. Kangelase rünnakukordaja lagi tõusis 2,4 pealt 3,6 peale, et tasemed lõpuni mõjuksid.
- Stiili vahetus kangelaste nimekirjas säilitab rüütaseme (`Campaign.restyle`).
- Test `hero_arms.gd` (884 kontrolli) on CI-s. `hero_progression.gd` ja `hero_campaign_battle.gd` testides on klass kindlaks pandud seal, kus test mõõdab pronksi odamehe ja rauaaja jalaväe vahelist sammu.
- Hinnad, tasemete tugevused ja hõõgumine 8.–10. tasemel on katseväärtused. Hõõgumine on fantaasiaelement, mis toetub mängu müütilistele stiilidele.

## 17. detsember (õhtu): rüütasemed kõigile ajastutele, kerge ja raske rüü
- Kangelasel on kerge või raske rüü (`armourWeightV1`). Vaikimisi tuleb see klassist: laskur ja kirvesõdur kannavad kerget, teised rasket. Valikut saab kangelaste nimekirjas linnas vahetada, linn annab vajadusel puuduvad tükid (`Campaign.reweigh`).
  - Kerge: kaitse ×0,8 rüütaseme kohta, +0,5 rünnakut rüütaseme kohta, teekond +1 ruut.
  - Raske: kaitse ×1,3 rüütaseme kohta, teekond −1 ruut (vähemalt 4).
- Igal ajastul (kiviajast moodsa ajani) on kerge ja raske tavavarustus ehk kiiver, rüü ja jalakatted. Näiteks keskajal pajakiiver ja vammus või suur kiiver ja plaatrinnatis, tööstusajastul kepi või šako, moodsal ajal müts või kiiver koos kaitsevestiga.
- Tasemed on uhkemad kõigil ajastutel:
  - 3. tase: isiklik kiivriehe;
  - 4. tase: ajastu parim kinnis (pross, nööbid, tõmblukk);
  - 5. tase (tööstus- ja moodsal ajastul): paraadvorm; tööstusajastu raske rüüga ka sinel;
  - 6. tase: ajastu parim viimistlus ja vooder (karusnahk, vill, siid);
  - 8. tase: kuldpaelad ja paraadvorm kõigil ajastutel.
- Pärast renessanssi võitleb odavaht tääkpüssiga. Laskur on tööstusajastul püssimees.
- `hero_arms.gd` kontrollib nüüd 7 ajastut × kerge ja raske rüüd (984 kontrolli).

## 17. detsember (hilisõhtu): kiivrid ja rõivaste graafika
- Kiivrid ja mütsid peidavad juuksed, nii et nad tõmmatakse nüüd palja pea ümber kitsamaks (`scripts/head_fit.gd`, rakendub `tailor_outfits.gd` peakatetele, millel on `hides_hair`). Laius ja sügavus vähenevad umbes 13–18%. Kõrgus, serv ja otsmikujoon jäävad paigale, nii et vapikaunistused, ninakaitsed ja harjad püsivad õigel kohal. Suur kiiver (`mil_great_helm`) jääb muutmata, sest see katab näo. Kahandatud võrgud on puhvris tüki ja soo kaupa; luukaalud, UV-d ja LOD-id säilivad. Test `head_fit.gd` kontrollib, et kiiver ei lähe kõrvade ja pealae vahel peanaha sisse ning kõrgus ei muutu.
- Kangelase mantel: korraga on ainult üks pealisrõivas (varem jäi sinel vormikuue peale ja kaks kihti virvendasid läbisegi). Sineli all ei ole vöövööd ning särk tõmmatakse kitsamaks. Sineli all on püksid tumedad, et sammu ajal läbi tulev põlv ei paistaks.
- Üle rõngasrüü, plaadi või sepistatud rüü mantlit ei joonistata, sest selle ääred lõikasid rüüst läbi. Sama reegel kehtib ka ratsaväe kohta. Mantli kasu teekonnal ja puhkusel jääb alles.

## 17. detsember (öö): kiviaja varustus
- Kiviaja rõivad (`period_wardrobe.gd`, `stone_age_finish` ja `stone_age_ornaments`):
  - soe seemisnahk ja tumedam suitsunahk, nahkpaelaga õmblused, karusnahkne ääris;
  - rinnal ookriga maalitud siksakmuster, säärtel ristseotud mähised;
  - nahksoomus on paeltega kokku seotud plaatidest, vöö ja niudevöö siksakääristega.
- Lisatud ajastu enda ehted ja lisad: luuhelmed kõigil, peapael ja randmekaitsmed lingumeestel ja vibukütidel, õlakeep linnakaitsjatel. Valitud vägedel (elite) on ookrine siksakääris.
- Kiviaja relvad tehtud uueks (`weapon_arsenal.gd`):
  - tulekivist lehekujuline odaots kõõlusesidemete ja karvatutiga;
  - tules karastatud oda nahkkäepidemega;
  - lihvitud rohekivist kirvepea jämendatud varrel;
  - ketaskujuline augustatud kivinui;
  - sarvkäepidemega tulekivinuga.
- `equipment_fitting.gd` lubab nüüd ka küla rõivaste tükke. Test `stone_age_kit.gd` (80 kontrolli) on CI-s.
- 18. detsember, kiviaeg uuesti (kasutaja tagasiside: kuub oli endiselt kleidi moodi, mustrid ja värvid ei sobinud):
  - Uued rõivatükid lõigatakse otse mehe keha pinnast (`tools/make_stone_garments.gd`). Igal tükil on keha enda luukaalud, nii et rõivas painutub täpselt koos nahaga. Need on:
    - narmastega nahkjakk (lühikesed õlad, kaelakaar, narmad alläärel);
    - nahkpüksid;
    - karusnahkne õlamantel sakilise alläärega;
    - nahkvöö võistkonna värvis.
  - Tükid on salvestatud kujul `fitted/*_male.scn` ja registreeritud `fitted/male.json` ja `wardrobe_patterns.json` kaudu, koos keha peitmise maskidega.
  - Kiviaja väeliigid ei kanna enam pikka kuube, niudevööd ega laia vööd: neil on nahkjakk või nahksoomus ja püksid.
  - Värvid on vaiksed looduslikud toonid. Triibulised mähised ja maalitud rinnamuster on eemaldatud.
  - Kivikirvemeestel on endiselt laagrikuub, mille vöö on võistkonna värvi.
  - Testid `stone_age_kit`, `hero_wardrobe` ja `equipment_designs` on uuele komplektile kohandatud.


## Elanike liikumine mängus (Vulkan Compute)

- Linnade ja külade ühine simulatsioon kasutab faili `scripts/resident_movement.gd`. Iga elanik liigub mööda oma teed, peatub oma sihtkohas ja jätkab salvestusest sama marsruuti. Arvutus kasutab 1/256 meetri samme. Ühes rühmas on kuni 128 inimest ja korraga kuni kaheksa teelõiku inimese kohta.
- Teeotsing, päevakava, ohukontaktid, põgenemine ja detailvaates eraldi juhitud tegelased jäävad protsessorile. Pikkade teelõikude ja pooleli jääva teekirjelduse puhul arvutab algne liikumisfunktsioon kogu sammu uuesti. Testiradade kordumist ja katselist rahvamassi aeglustust kampaanias ei kasutata.
- Vulkani graafikarežiimis saab valikust `Resident movement` valida `Automatic`, `Vulkan` või `CPU`. Vaikimisi on valitud `Vulkan`. Varem salvestatud valik säilib. Automaatrežiim kasutab alla kaheksa liikuja puhul protsessorit. Suuremate rühmade korral võrdleb see eri suurustega rühmade kaupa arvutusaega koos andmeedastusega. Esimene Vulkani tulemus ja mõõtmiste tulemused peavad protsessori omaga täpselt kattuma. Vea korral jätkab protsessor. Valik salvestub seadetes, arvutusvahendid ei kuulu salvestusse.
- `Performance overlay` näitab praeguse simulatsiooni jooksul Vulkanile ja protsessorile antud teekonnasammude koguarve. Loendurid algavad mängu laadimisel uuesti.
- Kontrollid on failides `tests/resident_movement.gd`, `tests/settlement_residents.gd` ja `tests/movement_layer.gd`. Vulkani kontrolliks käivita `godot --rendering-method mobile --rendering-driver vulkan --script res://tests/resident_movement.gd`. Kahe arvutusviisi võrdlus seitsme linnaga salvestusel andis sama oleku. Pilvekeskkonna tarkvaraline Vulkan ei mõõda füüsilise videokaardi jõudlust.

## Majanduse paralleelarvutused

Vulkani režiimis on menüüs „Economy calculations“ vaikimisi Vulkan. Valik on elanike liikumise seadest sõltumatu. „Performance overlay“ loendab lõpetatud majandusarvutuste gruppe. Seadistus salvestub kohalikku häälestusse. Salvestatud maailmas ei ole videokaardi andmepuhvreid.

- Ühe mängusammu linnade ja linnaosade töövahetused ning saagikuse tegurid lähevad ühte arvutusse. Ühe linna töötajate ajakava kasutatakse kõigis tema linnaosades, ilm jääb iga ruudu jaoks kohalikuks. Saagikust arvutatakse miljondiku täpsusega.
- Majapidamiste toidu- ja veenormid ning elanike maksustatav summa arvutatakse koos linna koguvajadusega. Murdarvulise elanike arvu või tavapärasest täpsema maksumäära korral kasutatakse senist arvutust.
- Metsa taastumisel leitakse täiskasvanud naaberpuud. Elamukruntide võrdluses hinnatakse naaberhoovide kaugusi. Piiripealsed kaugused kontrollitakse algse geomeetriaga. Kaubateedel arvutatakse peatuste vahelised maa- ja merekaugused ning vahepeatuste puhke- ja tariifikulu.
- CPU otsustab jätkuvalt, milline tee on läbitav, milline krunt ehituskõlblik ja millal kaup tegelikult liigub. Kauba üleandmine, laojärjekord, metsauuenduse lõppvalik, loomade sigimine ja ressursitaimerid jäävad CPU-le.
- Iga arvutuse esimesest grupist võrreldakse kuni 64 rida CPU tulemustega. Vea, sobimatu seadme või liiga suure grupi korral jätkatakse protsessoril.

Kontrollimine toimub käsuga `godot --rendering-method mobile --rendering-driver vulkan --script res://tests/economy_compute.gd`. Koormuskatseks kasuta sama käsuga faili `tests/economy_scale.gd`. See võrdleb seitsme mõõtmise mediaane 50 linna ja 10 000 vahetuse ning 1000 krundi ja 350 naabermaja näitel. Mõõdetakse ainult neid arvutusi.
