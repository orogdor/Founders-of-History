# Tehnoloogiapuu

## Mängijale

Puuduta mängukaardil vasakus ülanurgas uurimuse pilti. Otsing leiab teemasid kõigist ajastutest. Harufilter piirab tulemusi valitud haruga. Filtri „Kohe uuritav” all näeb töid, mida saab kohe alustada.

Tehnoloogiapuu kulgeb vasakult paremale. Hiireratas kerib puud külgsuunas, Shift koos hiirerattaga üles ja alla ning Ctrl koos hiirerattaga muudab suurendust. Puuteekraanil lohista kaarti sõrmega. Filtriga „Kõik ajastud” näeb ühte pikka puud ja ajastunupud viivad selle vastava osa juurde.

* Kaardi valimine avab selgituse. Uurimist alustab eraldi nupp. Pidev joon tähistab eeldust, punktiir valikut. Paremal asuvatel nimedel saab liikuda ka teise ajastusse.
* Nupp „Uurimistee” näitab valitud teema eeldusi. Lühemal nupul on kirjas „Tee”. Kui piisab ühest alternatiivist, arvestab mäng selle valiku juures allesjäänud teaduspunktidega. Võrdse kulu korral jääb ette andmefailis esimene valik.
* Uurimisel võib olla üks teema ja ootel neli. Pikema tee puhul täitub korraga ainult vaba osa järjekorrast. Kui tekib vabu kohti, saab samalt kaardilt järgmised sammud lisada. Uurimine ei jätku mängija valitud sammudest kaugemale.
* Ülariba esimene pilt viib käimasoleva uurimuse juurde. Ootel teema puudutamine eemaldab selle koos sammudega, mille eeldused seejärel puuduvad. Teiste sammude järjestus ja kogutud punktid säilivad.
* Hoone infoaknas näitavad pildid sellega seotud teemasid. Neid saab puudutada. Roheline raam märgib uuritud ning kuldne käimasolevat või ootel teemat. Piltide kõrval loendur näitab uuritud teemade arvu.
* Ajastuvahetuse juures näeb riigi makset ja puuduvaid varusid. Materjalide puudumisel jäävad punktid alles. Turukaupade juures näeb seniseid ajastutingimusi ja töötlemise võimalusi. Tootmiseks peavad sobima ka kohalikud olud, tööjõud ja sisendid.

## Andmed ja ühilduvus

`data/research.json` sisaldab 161 teemat. Kampaania kehtiv piir on endiselt `ResearchRules.MAX_AGE = 2`. Kiviajas saab uurida 30, pronksiajas 26 ja rauaajas 22 teemat. Keskaja ja hilisemate ajastute 83 teemat on eelvaates. Kaheksas harus on kokku 21 uut teemat, millest 13 on mängitavad. Kõik senised 140 tunnust ja vanade teemade eeldused säilisid. Vanade salvestuste jaoks ei ole vaja uusi kohustuslikke välju.

| Haru | Uued mängitavad uurimused ja mõju |
| --- | --- |
| Elamud ja linnad | Puittapid kiirendavad elamu ehitust 8%. Hoovide kuivendus annab 8% elamutele, turule ja kaubavahetuspunktile. Ülakorruse sõrestik annab 15% ülakorrusega elamule. Telliseahjud annavad 8% pottseppadele ja kiviraiduritele. |
| Riietus | Nahkade töötlemine annab 15% rätsepa ja parkali nahatööle, kangastelgede raskused 12% kudumisele ning värvivannid 10% värvitaimeaiale ja kangakojale. |
| Toit ja põllud | Aiapeenrad kiirendavad köögivilja ja lina kasvatamist 10%. Pookimine tõstab viljapuuaia töökiirust 12%. |
| Kaubandus ja teed | Laoarvestus ja turuletid lisavad kaupmeeste vahelattu vastavalt 12 ja 16 ühikut ruumi linna kohta. |
| Haridus ja kultuur | Suuline pärimus annab töötava jutuplatsiga linnale 6% ja lavakunst töötava teatriga linnale 8% kohalikku teadust juurde. Ühe liigi boonus läheb arvesse üks kord üle linna ja selle linnaosade. |

Ehituskiiruse lisad liituvad. Kõigi kolme asjakohase uurimusega ülakorrusega elamu ehitustöö kordaja on 1,31. Materjalikulu ja kohalevedu jäävad samaks. Perekonna otsus teine korrus rajada sõltub jätkuvalt piirkondlikest turgudest, rahvaarvust, plaanist, varudest ja säästudest. Elamu on algusest kättesaadav.

## Arendajale

* `scripts/research_catalog.gd` seob majanduse, ehitustingimused ja turu retseptid uurimustega. Uusi kauba avamise piiranguid tehnoloogiapuu ei kehtesta.
* `scripts/research_path.gd` koostab eelduste loendi. Muudatused läbivad sama riikliku uurimisloogika, mida kasutab senine mäng. Puu avamine ja otsing ei tee simulatsioonis tehinguid.
* `scripts/research_effects.gd` indekseerib ehituse, rõivaste, kaupmeeste ja kultuuri lisad. Tavalise tootmise kiirust arvestab `production_bonuses.gd`. Kaardivahetus ja uurimisakna avamine ei mõjuta tootmist.
* Vanad eestikeelsed nimetused on inglise keelde tõlgitud eraldi kontekstis `Research`. Uus tekst on ingliskeelne, eestikeelsed vasted on failis `data/i18n/research.et.po`.
* Ehitiste pisipildid on ühel pildilehel, mille järjestuse määravad sorteeritud hoonetunnused. Hoone lisamisel, eemaldamisel või ümbernimetamisel genereeri leht uuesti graafilises Godotis ja impordi see projekti. Vaja on imporditud mänguvarasid ja sama Godoti versiooni nagu mängul.

```sh
godot --rendering-method gl_compatibility --audio-driver Dummy -s tools/envelope/render_research.gd
godot --headless --import
godot --headless -s tests/research_tree.gd
godot --headless -s tests/research_interaction.gd
```
