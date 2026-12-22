# Windowsi mängufailid

GitHub võtab väljalaskesse vastu alla 2 GiB suuruseid faile. Seepärast on Windowsi mängu andmed neljas failis:

| Fail | Sisu |
|---|---|
| `Founders-of-History.pck` | skriptid, reeglid, kasutajaliides, helid ja kõik muu |
| `Founders-of-History-buildings.pck` | hooned, õued, sisustus |
| `Founders-of-History-people.pck` | inimesed, rõivad, relvad, sõdurid |
| `Founders-of-History-world.pck` | maapind, loodus, loomad, olendid, maalitud kaardipildid |

- **Jaotus** on failis `tools/windows-updater/packs.json` (kaust → osa, pikim sobiv kaust võidab). Nimetamata kaustad jäävad põhifaili. Uus osa lisandub sama faili uue reaga; ehituse kontroll ootab praegu kolme lisaosa (`packs=3` failis `godot-build.yml`).
- **Ehitus:** Godot ekspordib nagu varem ühe faili, `windows-updater split` jagab selle ja kontrollib, et iga fail on täpselt ühes osas ja muutmata. Üle 1600 MiB osa kohta annab ehitus hoiatuse.
- **Käivitus:** `scripts/content_packs.gd` laeb osad enne menüüd `content_packs.json` järgi (nimi, suurus, tunnus). Redaktoris, Androidis ja HD-väljalaskes seda loendit ei ole ja kõik on ühes failis.
- **Puuduv või vale fail:** mäng ütleb, milline fail puudub. Kui mängu paigaldas uuendaja, mis osi veel ei tunne, paneb mäng tema asemele kaasa pakitud uue uuendaja ja käivitab selle; see toob puuduvad osad. Seda tehakse ainult siis, kui uuendaja erineb kaasa pakitust, et ei tekiks ringi.
- **Uuendaja** võrdleb kõiki paigaldatud faile ja laeb alla ainult muutunud tükid. Kadunud fail tuuakse üksinda tagasi.
- **Kontroll:** `mäng -- --verify-content` laeb skriptid ja põhistseeni ning lõpetab koodiga 0 (`CONTENT_OK`) või 3 (`CONTENT_MISSING`). `windows-install-check.yml` proovib päris Windowsis vanalt ühe failiga paigalduselt üleminekut, puhast paigaldust ja kadunud faili.
