# Orkide hoonestiil

Orkide pesad kasutavad kõigil ajastutel oma ehitisi. Inimeste elamumudeleid ei laadita ei detail- ega maailmakaardil.

- Rändlaager: nahkkattega koonustelgid, ristuvad puitlatid, päris suitsuava, suitsuklapid, lahtine sissepääs ning vaiadega kinnitusköied.
- Esimene paikne küla: madalad ümarad viltelamud, kooniline katus, katuserõngas, kaks köisvööd ja varikatusega sissepääs.
- Orkide pronksiaeg: laiem ovaalne klannihoone, puitpostid, nahkade kuivatusraamid ja klannilipp.
- Orkide rauaaeg ja hilisemad ajastud: tugevdatud postid ja metallvööd, säilitades ümara vilt- ja puitarhitektuuri. Ajastuvahetus ei muuda neid inimeste kivi- või tellismajadeks.

Mängija ja orkide ajastute vahe, rändamise ning paikseks jäämise reeglid ei muutu. Elamute uksed vaatavad ühise lõkke poole. Paiksete elamute sissepääsude jaoks on patrullide vältimisraadius suurendatud.

Uued mudelid (26.12.2026) tehakse skriptiga `tools/mythic_assets/camps_orc.py` ja paigutab `scripts/folk_camp.gd`. Rändlaagril ja paiksel külal on kolm erinevat elamut ja oma hõimuhall, rauaajast alates tugevdatud variant. Materjalipalett on ühine: soe hele viltkate ja toornahk, tumedam nahk, summutatud punakaspruun, puit, köis ja luu. Kolmest kaldkriipsust koosnev klannimärk on mängu väljamõeldud motiiv. Igal mudelil on lähivaate võrk ja kerge kauge kuju; maailmakaart liidab kauged kujud üheks võrguks.

Ümber elamute seisavad totem, sõjatrumm, nahkade raamid, kuivatusnöör, käsikivi, pesuküna, lipud, vahitorn, kihvvärav ja palissaad (viimased kolm ainult paiksel klannil). Neid ei panda teedele ega uste ette ja keegi ei kõnni neist läbi.

## Konstruktsiooni inspiratsioon

Need on fantaasiamängu hooned, mitte ajalooliste elamute täpsed rekonstruktsioonid. Inspiratsioon on ehitusviisis ja siluetis:

- [UNESCO: Traditional craftsmanship of the Mongol Ger](https://ich.unesco.org/en/RL/traditional-craftsmanship-of-the-mongol-ger-and-its-associated-customs-00872): puitkarkass, viltkate ja teisaldatav ümar elamu.
- [Smithsonian NMAI: Northern Plains tipis](https://americanindian.si.edu/nk360/plains-belonging/pdf/Plains_Question1_OcetiSakowin_TipisFtLaramie_Image.pdf): lattidest karkass ja nahk- või kangaskattega teisaldatav koonustelk.

Ühtegi nende allikate pilti, mustrit ega vara ei ole mängu kopeeritud. Geomeetria luuakse projekti skriptidega; pinnad on samad ajaloolised materjalid, mida kasutavad mängu majad, lisaks oma toornahk (`assets/heritage/rawhide`).
