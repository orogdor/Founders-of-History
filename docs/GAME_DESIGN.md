# Founders of History — disainidokument

Ühine AI arendusjuhend • vaheversioon 0.1 • 7. detsember 2026

Eesmärk: kirjeldada soovitud lõppmängu, mitte väita, et kõik funktsioonid on juba teostatud. Kinnitatud põhimõtted on nõuded; lahtised süsteemid vajavad enne rakendamist täpsustamist.


## 1. Mängu põhivisioon

- Üks pidevalt reaalajas toimiv fantaasiamaailma simulatsioon. Civilizationi/Humankindi laadne strateegiline maailmakaart, Settlersi/Manor Lordsi/Anno laadne linnade detailkaart ja Total Wari laadne taktikaline lahingusüsteem.
- Maailmakaart ja detailkaart on sama maailma eri vaated. Armeed liiguvad detailkaardi tegeliku kiirusega; linnad, majandus, elanikud ja lahingud toimivad edasi ka kaamerast eemal. Lahingud toimuvad samal maastikul, sh linnades ja müüridel.
- Mängijale nähtav keel on inglise keel. Tekstid tuleb hoida lokaliseeritavatena.
- Sihtplatvorm on arvuti. Mobiiliversiooni enam ei kavandata (kinnitatud 22.12.2026): geomeetriat, tekstuure, mälukasutust, varjutajaid ega kasutajaliidest ei piirata telefoni pärast ja uusi mobiilierandeid ei lisata.

## 2. Aeg ja areng

- Time Cycle = üks minut aktiivset mänguaega. Süsteemid toimivad pidevalt, mitte minutiste käikudena.
- Esialgu ainult Normal Speed (1×) ja Pause; kiirendust ei lisata. Paus peatab simulatsiooni ja Time Cycle'i arvestuse.
- Areng algab kiviajast, liigub läbi ajalooliste ajastute tänapäeva ja lõpuks tulevikku. Fantaasiamaailm areneb koos tsivilisatsioonidega.

## 3. Fantaasiarahvad

- Orkid, goblinid ja trollid on oma reeglitega iseseisvad kogukonnad, mitte tavalised mängijariigid. Nende asulad, suhted ja jõud arenevad ressursside ja sündmuste mõjul ka ilma mängija kohaloluta.
- Orkihõimud võivad omavahel sõdida, vallutada, liituda, kaubelda ja koostööd teha. Inimriikidega liidud ja kaubandus on võimalikud, kuid haruldased ja keerulised; täpne mehhanism on lahtine.
- Goblinid on pigem väiksemad kogukonnad, kes varastavad ja kohandavad inimeste ja orkide tehnoloogiat. Trollid on iseseisvamad, suured ja tugevad.
- Orkid väärtustavad loodust. Liigne küttimine ja metsade hävitamine võib suhteid halvendada ja konflikti tekitada. Hõimude suhtumine loodusesse on erineva rangusega. Suhete parandamise täpne süsteem on lahtine.
- Välimus ja käitumine (kasutaja soov 25.–26.12.2026, vt `docs/MYTHIC_VILLAGES.md`):
  - Igal rahval on oma kehad, rõivad, relvad, tööriistad, hooned ja liigutused, mitte inimeste omad. Riietus ja varustus sõltuvad auastmest (pealik, šamaan, sõdalane, kütt, tööline) ja ajastust.
  - Laagris elavad ka naised, vanurid ja lapsed. Pered on ainult välimus: nad ei anna jõudu, varusid ega röövkäike ja neid ei salvestata. Häire ajal jooksevad nad tuppa.
  - Käitumine järgib rahva loomust: orkid on korras ja uhked (rivi, sarv, trumm, pealiku jutt), goblinid hiilivad, varastavad ja peidavad end, troll on üksildane ja jõuline.
  - Välimus ei muuda ressursse, liikumise reegleid ega salvestusi. Uus ese vajab lähivaate mudelit ja kerget kauget kuju.

## 4. Planeet ja maailma genereerimine

- Iga uus mäng genereerib vaikimisi uue, kindla suurusega planeedi. Maailm on kerakujuline ja läbitav kõigis suundades, ka üle pooluste. Poolustel on jääalad.
- Maailma alguses on vähe asustust ja ehitisi; tsivilisatsioonid alustavad peaaegu nullist. Maailm avastatakse järk-järgult.
- Mängija saab valida suurust, maa/vee osakaalu, mägede hulka, kliimat, kliimavööndeid, mandrite jaotust ja reljeefi; olemas on Random.
- Save World salvestab sama algse geograafia uue mängu jaoks; Save Game salvestab poolelioleva simulatsiooni. World Seed on soovitatav tehniline lahendus.

## 5. Loodus, kliima ja loomad

- Maastik muutub aeglaselt ja mõõdukalt. Kasutuseta raiutud aladel kasvab mets aja jooksul tagasi; põldude, teede ja hoonete peal mitte.
- Kliimavööndile vastavad aastaajad mõjutavad saagikust, liikumist, vajadusi ja ressursse. Kõik kliimavööndid peavad jääma üldjoontes tasakaalus mängitavaks, kuid erinevate eeliste ja raskustega.
- Loomadel on populatsioonid, paljunemine, kiskja-saak suhted ja taastumine. Üleküttimine võib liike piirkonnast ajutiselt välja tõrjuda.

### Maastiku ja teede välimus detailkaardil (22.12.2026)

- Maapind, teed ja taimed on sama detailsed kui majad: 2048 × 2048 pikslit umbes 2,6 meetri kohta koos kõrguse, normaali, kareduse ja varjuga. Lähedalt paistavad rohukõrred, lehed, oksad ja kivikesed.
- Tee pind näitab ajastut: kiviajal tallatud muld, pronksiajal kruus, rauaajal hulknurksed kiviplaadid, keskajast munakivid. Sillutis lõpeb tervete kividega. Vähem käidud vuukides kasvab rohi.
- Kaamera ümber kasvab päris rohi. Sillutisel, hoone all, tallatud hoovis ja vees seda ei ole, jalgrajal on see hõre ja madal. Muul krundi maal kasvab rohi edasi (24.12.2026).
- Linna kohal kõrgemal kaameraga jäävad nähtavaks laiemad rohututid ja õied, et maa ei paistaks tühja pinnana (24.12.2026).
- Enne kivisillutist on tänav ja selle kõrvalrada sama tallatud pind: looklev, muru söödud servaga ja nurkadeta. Kivi laotakse alles hiljem ja ainult käidavamatele tänavatele (24.12.2026).
- Ilma käes puit on hallinenud. Maavarad on looduslikku tooni ja savi on ebakorrapärane kaevatud auk. Müügis olev maa on tähistatud nööriga, mitte värvitud pinnaga (24.12.2026).
- Puuliigid tuntakse ära lehtede, koore ja kuju järgi: tamm, pärn, kask, vaher, paju, kuusk, mänd, küpress, oliivipuu, viigipuu ja palm. Kaugelt jääb võra kuju samaks. Liigid järgivad kliimat: jahedas okaspuud ja kask, parasvöötmes tamm, pärn, vaher ja kask, soojas ja kuivas mänd, oliivipuu ja küpress, jõe ääres paju, džunglis viigipuu ja palm. Maailmakaardil ja detailkaardil on sama liik (25.12.2026).
- Põõsad, sõnajalad, lilled, seened ja langenud lehed on loomulikus suuruses ja kasvavad seal, kuhu nad kuuluvad: metsas sarapuu, viirpuu, mustikas ja sõnajalg, niidul karikakar, moon ja rukkilill, nõmmel kanarbik ja kadakas, kuivas salvei ja soolapõõsas, džunglis laialehised taimed. Lilled kasvavad kogumikena (25.12.2026).
- Lehtpuud lähevad sügisel värviliseks ja on lume ajal enamasti raagus, okaspuud ja lõunamaa puud jäävad haljaks. Maailmakaardilt metsad talvel ei kao (25.12.2026).
- Istandustes ja saludes kasvavad äratuntavad taimed oma viljadega: viinamarjad traatidel, õunapuud, oliivipuud, banaanid, tee- ja kohvipõõsad. Marjapõõsas on kaugelt punaste marjade järgi näha (25.12.2026).
- Kõndija läheb seisvast puust mööda, mitte läbi (25.12.2026).
- Detailkaardi ruudu piir ei paista: rohi, puud, tänavad, majade pinnad, inimesed ja ilm jäävad piiri ületamisel samaks ning loomad liiguvad edasi ka ruudul, millelt kaamera lahkus. Vihm, lumi ja sügisvärv lähevad naaberruudu ilmaks üle järk-järgult. Naaberruut on valmis enne, kui mängija sinna jõuab. Mäng ei seisku piiri ületamisel ega siis, kui linnas valmib maja (25.12.2026).
- Taimed ja kivid on ainult välimus. Ressursid, liikumine ja salvestused nendest ei muutu.

## 6. Linnad, krundid ja hooned

- Hooned ei ole fikseeritud ühe ruudu suuruse ega kandilise mudeliga. Mängija saab määrata erineva suuruse ja vabakujulise krundi; hoone ning hoov kohanduvad krundi, teede, müüride ja naabritega.
- Hoone kuju peab olema arhitektuuriliselt usutav, mitte lihtsalt venitatud mudel. Hoone võib kasvada hoovi arvelt ja ruumipuudusel kõrgusesse, kuid ainult ajastu tehnoloogia piires.
- Krunt, hoone jalajälg ja hoov on eraldi. Ligipääs ja naaberkrundi piirid peavad säilima.
- Eristatakse mängijale kuuluvaid ja eraomandis elamuid. Eraomanikud võivad oma võimaluste järgi ise ehitada ja laiendada. Mängija saab määrata ehituspiiranguid.
- Mängija ehitatud ja elanike kasutuses olev elumaja on praeguse mänguloogika järgi välja üüritud. Mängija võib pakkuda elanikele võimalust maja välja osta; pärast müüki on omanik pere.

### Hoonete välimus ja detailsus (kinnitatud 22.12.2026)

- Majad peavad olema ilusad, ajastukohased ja ajalooliselt usutavad nii esimese isiku vaates kui detailkaardil. Otstarve peab olema näha siluetist, mõõtudest ja ameti tunnustest, mitte ainult sildilt. Ühesuguseid kuupe vältida; maja suurus lähtub ajaloolisest hoonetüübist.
- Mängija joonistab maja ja hoovi ise. Valmis sisustust taaskasutatakse; kest (seinad, korrused, katus, ametitunnused) tekib joonistatud plaanist.
- Maja ei ole peenike ega torni moodi (kasutaja soov 25.12.2026). Seinad ei ole kõrgemad, kui kitsam külg kannab: kitsal majal on üks korrus või laugem katus. Kui viil oleks majast palju laiem, jookseb hari mööda pikemat külge. Madal eesmine ruum ja selle taga olev laiem ruum on ühe katuse all. Uue linnamaja toad on vähemalt 2,6 m sügavad ja kahekorruseline maja vähemalt 3,9 m lai, kui krunt seda lubab; hind sellest ei muutu.
- Hoonete ja nende tekstuuride detailsus on taotluslikult kõrge. Uute hoonepindade alus on 2048 × 2048 pikslit kahe meetri kohta koos normaali-, kõrguse-, kareduse- ja varjukaardiga. Lähedalt peavad paistma päris kivid, õlekõrred, kivide vuugid, puidu tapid, naelad ja sepised.
- Maja kasvab ümbrusega kokku: seina alumine osa on mullast ja vihmast määrdunud, räästa all on paljas maa, ukse ees tallatud koht ning seina ääres kasvavad kõrgem rohi, nõgesed, sõnajalad ja lilled. Servad ja pinnad on käsitsi tehtud, mitte täiesti sirged (24.12.2026).
- Kaks materjali ei kohtu kunagi joonlauaga tõmmatud piiril (kasutaja soov 25.12.2026). Maapind tõuseb vundamendi vastu ebaühtlase mullavallina ja muld täidab kivide vahed. Vundamendi kivid on lähedalt päris kumerad kivid, ülemised on terved ja ulatuvad krohvi sisse; krohv jookseb kividele ebaühtlaselt ja pudeneb servast. Puitraami ja telliste all on mördi- või saviriba. Kallakul jätkub sama kivi maani. See kehtib kõigi ajastute majade kohta: ka hilisemad laud-, telliskivi- ja betoonmajad seisavad päris kividest soklil, mille peal on kaldu mördiriba. Sama kehtib vitspunutise ja savikrohvi, aiamüüride, linnamüüride ja tornide jala, põlluservade, sillutatud hoovi serva (muru kasvab vuukidesse) ning toas savipõranda ja seina kohta. Sirgeks jäävad ainult kohad, mis olid ka päriselt sirged: tahutud sokkel, maalitud seinavööt ja puittala.
- Inimeste rõivad, rüüd, relvad, kilbid ja soengud on sama kõrge detailsusega: päris voldid, needid, sidemed ja juuksesalgud lähedalt, 2048 × 2048 pikslit pinnad, ajastukohased lõiked. Mängija saab üksuse iga osa ise kujundada; välimus ei muuda lahinguväärtusi. Kiviajast keskajani vaata docs/ATTIRE.md.
- Peendetail on päris geomeetria, mis ilmub kaamera lähenedes. Kaugelt jäävad alles siluett, avad ja materjal. Detaili ei vähendata selleks, et mäng töötaks telefonis; jõudlust hoitakse kauguse järgi.
- Katustel ja seintel on näha ilm ja aeg: lumi, märg pind, sammal, määrdunud sokkel.

### Kaevandused, karjäärid ja saviaugud (24.12.2026)

- Kivihunnikud ja kaevandused on kolmes suuruses: väike, keskmine ja suur (kasutaja soov 24.12.2026). Suurus näitab varu. **Uute maardlate varud (5600, 8400 ja 12 600) on esialgsed**; keskmine jääb samaks kui varem. Vanas mängus varu ei muutu.
- Kivihunnik koosneb üksikutest murdunud kividest, mis on päriselt kuhja kukkunud. Suurematel ulatub maa seest välja kalju. Siledat künka kuju kivitekstuuriga ei kasutata.
- Maavara maa on madal kaljunukk, mitte mägi: kõige suurem on umbes 45 m lai ja 10 m kõrge. Muru jätkub nõlval katkematult. Maailmakaardil on samad kaljud suurendatult.
- Kaevandus on kaljudega ümbritsetud õu künka sees. Väikesel on šaht, keskmisel ja suurel viib toestatud käik kalju alla. Õues on aheraine- ja maagikuhjad, sorteerimisvarjualune ja tööriistad. Karjääris on murtud plokkide astmed ja kiviraiduri varjualune, saviaugus tellisekuivatus ja ahi.
- Kaevandusele saab lisada neli varustuse osa: toestus (karjääris tellingud), šaht ja vints (karjääris kraana), vagunitee ning kuivendus. Iga osa kiirendab ainult selle ühe kaevanduse tööd ja on jalamil näha. **Praegune kiirendus (12–15% osa kohta) ja hinnad on esialgsed ja vajavad mängus tasakaalustamist.** Arvutilinnad varustavad oma kaevandusi samade reeglite ja hindadega.

### Müürid, tornid, väravad ja õueaiad (24.12.2026)

- Vallil ja müüril on näha, et neid kasutatakse: palkvalli ees on rohtunud muldvall ja teritatud vaiad, käigul kivihunnikud, värava juures odahoidjad, tornil omaniku värvi lipp. Vana kivimüür kannab vihmajälgi, sammalt, samblikku ja luuderohtu.
- Väravatel on liikuvad pooled. Need on kinni kella 21.00–5.30, röövlisalga saabumise eel (alla 45 s), kui vaenlase vägi on kõrvalruudul ja lahingu ajal. Oma inimesele ja kõndivale mängijale avaneb värav, kui ta on 6,5 m kaugusel. See on ainult välimus: läbipääsu, piiramise ja röövretkede reeglid ei muutu.
- Kahjustatud, kuid püsti seisva müüri, torni ja värava saab parandada ehitajatega. Praegune hind ja tööaeg on kolmveerand puuduvast osast, sama määr kui müüri uuendamisel. **Hind on esialgne ja vajab mängus tasakaalustamist.** Varisenud lõik tuleb uuesti ehitada. Arvutilinnad parandavad oma müüre samade reeglite ja hindadega, üks lõik korraga.
- Rajatise paneel näitab, kas müüriring on suletud, mitu avaust, pooleli või varisenud lõiku on, ja kas torn on mehitatud. Avaused ja torni valveala on maapinnal näha.
- Majade aiad järgivad ajastut ja paikkonda: punutud vitsaed, kaldu lattidest aed, lippaed, kuivmüür, savimüür õlgkattega, krohvitud müür kivist või katusekividest kattega, tellismüür. Õuedes kasvavad viljapuud, köögivilja- ja oapeenrad, lillepeenrad ja viinapuu varjualune. Need on ainult välimus.

## 7. Trade, ports, goods and household needs

### Trade networks and merchant taxes

- Cities can place one-off orders and make standing supply agreements with other cities. Independent merchants have no home city. They look for stock surpluses and unmet household demand, then choose where to buy, sell and travel. Resident merchants are separate from independent merchants.
- A travelling merchant can cross a limited number of world tiles before resting. A town stop needs an inn, or a hotel in later eras, to provide lodging. Exact range and rest times are open balance values.
- Each city has a tax panel with separate settings for independent merchants, visiting merchants based in another city, resident merchants and households. Visiting and independent merchants pay the applicable entry duty in gold or as a percentage of cargo. A resident merchant pays their home city's sales tax on sales made in that city, not a duty for returning home. A single visit is not taxed twice at the harbor and gate. Higher household taxes reduce satisfaction.
- Cities start with the same default schedule for each tax category. Player and AI cities can change their rates afterward. AI cities use different tax strategies. An AI trade hub can prefer low duties to attract traffic, while another city can prioritize immediate revenue. Exact tax rates are open.
- A trade city emerges from sustained trade and redistribution, not from assigning it a label. A small river or coastal settlement can become a hub when routes, docks, exchanges, labor, lodging and taxes make it worth stopping. A proposed city view shows sources, destinations and why merchants choose that stop.

### Docks, freight and fishing

- A harbor starts with a player-built dock, not a combined harbor building. Ships can load and unload at a bare dock more slowly. An optional harbor master's office enables harbor duty collection and staffed unloading jobs. Assigned workers shorten unloading, and the detail view shows workers physically carrying cargo ashore. Cargo enters city stock as it is unloaded. The same simulation continues offscreen.
- New ships are built in a separate shipyard. The harbor master handles repairs to existing ships. A fisher can build their own small boat beside the fishing hut, where it may be stored against the wall. A separate boathouse is deferred.
- A small settlement can exchange cargo at a spot beside its market. Larger cities use a separate trade yard for bulk exchange and a market for household purchases. A port can feed the yard or warehouse and then the market or onward transport. Navigable larger rivers support fishing boats and trade boats, with trade boats serving constructed docks.
- Stone Age: spear fishing from riverbanks and coasts, with a much slower yield than later boat fishing. Bronze Age: add rod fishing from small boats on the sea and larger rivers, while keeping spear fishing. Iron Age: retain Bronze Age methods. Medieval: add nets for substantially greater yields. Renaissance: improve net fishing further. Exact catch rates and upgrade details remain open.

### Quays, breakwaters and other harbor structures (24.12.2026)

- The dock stays the first step of every harbor. From the Bronze Age on, the player draws quays along the water's edge the way walls are drawn. The sections follow the shore in straight runs, and neighboring sections join without a gap. Ships lie alongside a straight quay that is long enough for them and has no jetty in front of it.
- A breakwater is drawn from the shore out into the sea and keeps waves away from the berths behind it. A harbor crane stands on a finished quay and helps every berth it can reach. A lighthouse stands on dry ground or at the head of a breakwater, watches the sea and guides ships in.
- These structures use the ordinary build queue, builders and materials. A quay section unloads faster than a bare dock but does not replace the dock, the office or the shipyard. **Costs, build times, unloading rates and reach are provisional and need balancing in play.** The current values are in docs/HARBOR_WORKS.md.
- Harbor structures look like the buildings of their age: piles, planks, dressed stone, tiles, ropes and goods in true human scale. They are built in visible stages.
- A gentle beach no longer rules out a dock. A plankway carries people over the wet sand to the first dry ground, up to 44 m away. When the shore of an old save has moved, a stranded dock moves to the nearest free beach.
- AI towns do not draw quays yet.

### Household needs and production

- The quantity of basic food and the variety of goods are tracked separately. High satisfaction requires regular household access to different kinds of goods at the market. Unsold stock in a warehouse is not household access. Food and other goods do not spoil.
- Stone Age high-satisfaction target: two basic foods. Bronze Age: three basic foods, one clothing material and two distinct luxuries. Iron Age: at least four basic foods, two clothing materials with a third as a bonus, and three distinct luxury foods. From the Medieval era onward the target rises. Three clothing materials become the Medieval baseline, with the emphasis shifting toward luxury variety in later eras. Detailed later-era counts are balance proposals.
- When a product has both a raw and a processed form, both can be traded separately. For example, grapes are ordinarily cheaper per comparable unit than wine. A city can buy grapes for direct consumption, purchase finished wine for immediate distribution, or import grapes and send them to a local winery. That winery turns the grapes into wine the city can sell locally or export. Prices still respond to local supply and demand. The goods have separate stocks, prices, uses and production unlocks.
- A raw good can meet a household need directly only if it has an actual direct use in that form. The same stock can instead be spent as a production input. For example, households can eat grapes as a basic food, or a winery can consume those grapes to make wine, a separate luxury good. Do not count the same units as both consumed by households and processed. A good with no direct household use, such as raw amber, remains a tradable production input and does not satisfy a household need until processed into a usable good such as jewelry. Closely related grades of one finished product do not count as separate luxuries merely to inflate variety. Different goods, such as cinnamon and cloves, can count separately.
- New processing buildings or production lines should match their role. These are candidate names and recipes, not fixed costs or production rates.

| Tradable input | Processing building or line | Tradable output |
| --- | --- | --- |
| Grapes | Winery | Wine |
| Milk | Cheese dairy | Aged cheese |
| Honey | Meadery | Mead |
| Olives | Oil press | Olive oil |
| Flax, wool, cotton or raw silk | Weaving workshop and, where appropriate, dyehouse | Linen, wool cloth, cotton cloth or silk fabric |
| Amber, precious stones and precious metals | Jeweler | Jewelry |
| Sugarcane | Sugar mill or refinery | Cane sugar |
| Cacao | Chocolate workshop, later factory | Chocolate drink, later solid chocolate |
| Limestone, granite or marble | Stonecutter | Cut stone or polished slabs for suitable buildings |

### City needs panel

- Show available distinct goods against each current-era variety target. Let the player expand each row to see which goods count and which alternatives could fill the deficit. If a revealed neighbor offers a suggested good and trade is permitted, let the player open an import order directly from the panel.
- The panel reflects goods actually available to households. The example's suggestions are interchangeable eligible goods, not mandatory recipes or unique prerequisites.
- Approved illustrative example for Iron Age Uduoru:

| City needs | Available / target | Goods available |
| --- | --- | --- |
| Basic food | 4 / 4 | Grain, fish, berries, grapes |
| Clothing materials | 2 / 2 | Linen, wool cloth |
| Luxury food | 1 / 3 | Wine |

English status text: **Needs 2 more luxury foods for high satisfaction.** Suggested imports: **Aged cheese** and **Black pepper**, when available from a known trade partner.

### Goods by era

The list is a design catalogue, not a claim that every culture historically adopted each item at the same time. Local goods depend on geography, climate and technology. Remote markets also need a viable route. Earlier goods remain in circulation. Future-era examples and exact unlock technologies remain open for balancing.

| Era | Foods, drinks and spices | Clothing materials | Other luxuries and valuable materials |
| --- | --- | --- | --- |
| Stone Age | Wild honey, hazelnuts, wild berries, regional grapes and early wine. No mandatory luxuries. | Hides and furs, without a separate clothing-material requirement. | Shell jewelry, bone carvings, ochre, obsidian, flint, limestone, granite. |
| Bronze Age | Wider wine trade, mead, aged cheese, dried figs, dates, olives and olive oil. | Linen, wool cloth, soft leather. | Amber, gold and silver jewelry, cut gems, lapis lazuli, colored glass beads, painted pottery, salt. |
| Iron Age | Imported black pepper and ginger, seasoned olives, spiced fish sauce, sweet wine, almond pastries. | Fine wool, dyed linen, regional cotton, rare imported silk. | Blown glass, silverware, enameled jewelry, mosaic stone, polished marble, purple dye. |
| Medieval | Cinnamon, cloves, nutmeg, saffron, cane sugar, marzipan, spiced wine, candied fruit. | Velvet, brocade, fine dyed wool, more widely traded silk. | Fine carpets, imported porcelain, stained glass, decorated manuscripts, pearls, scented oils, dyes. |
| Renaissance | Cacao and cacao drink, vanilla, chili, pineapple and cashews on intercontinental routes. Coffee and tea as late-era arrivals in distant markets. | Printed cotton, lace, fine silk satin. | Large mirrors, fine glassware, perfume, mechanical clocks, lacquered furniture. |
| Industrial | Chocolate bars, milk chocolate, candies, canned tropical fruit, specialty preserves, bottled soft drinks. | Machine-woven fine cloth, merino wool, late-era viscose. | Crystal glass, porcelain sets, pianos, pocket watches, cameras, rubber goods, synthetic dyes. |
| Modern | Specialty coffee, regional cheeses and wines, premium chocolate, ice cream, gourmet foods. | Nylon, polyester, technical fabrics, fine cashmere. | Consumer electronics, designer furniture, premium cosmetics, audio equipment, composites and carbon fiber. |
| Future | Cultivated gourmet foods, rare greenhouse crops, precision-fermented cheeses and flavorings. | Self-repairing fabric, temperature-regulating textiles and biofibers. | Smart glass, luminous ceramics, engineered biocomposites, customizable jewelry and orbit-made rarities. |

Bananas are a regional tropical food, not a globally synchronized unlock. Initial trade-region examples are a northern coast exporting salt, amber and wool, warm valleys exporting grapes, wine, olives and figs, and eastern routes offering silk and pepper.

## 8. AI arendamise kohustuslikud reeglid

- Enne muudatust kontrolli käesoleva juhendi vastavat peatükki ja sõltuvaid süsteeme.
- Ära muuda kinnitatud visiooni ega lisa lahtistele süsteemidele omavoliliselt lõplikke reegleid.
- Hoia üks ühine simulatsiooni olek; eri kaardivaated ei tohi anda erinevaid tulemusi.
- Kontrolli muudatuse järel mänguloogikat, salvestamist, jõudlust, visuaalset sobivust ja ajastukohasust.
- Kirjelda tehtud muudatus, testid, võimalikud vastuolud ja küsimused. Dokumenti uuendatakse alles pärast otsuse kinnitamist.

## 9. Lahtised otsused ja järgmine arutelu

- Orkidega kauplemise ja looduse hoidmise kaudu suhete parandamise täpsed mehhanismid.
- Krundi joonistamise kasutajaliides, hoonete genereerimise algoritm, eraomanike ehitamise majanduslikud piirangud.
- Üüritulu ja maksude arvestus, majade müügihinna määramine, ehituspiirangute detailid.
- Järgmine teema: linnade omand, üürimine, eraarendus ja hoonete visuaalne mitmekesisus.

## 10. Rändkangelased ja elanike seiklused

### Kinnitatud põhimõtted

- Kangelane on iseseisev maailmategelane, mitte mängija tavaline sõdur. Ta rändab mööda läbitavaid radu, peatub asulates, reageerib tegelikele sündmustele ning otsustab ise, kas ülesanne vastu võtta, abi küsida või tagasi pöörduda. Simulatsioon töötab ka siis, kui mängija vaatab mujal.
- Kui kangelasel on päriselt abi vaja, pöördub ta ise sobiva linna poole. Linna puudutav abipalve jõuab teadetetahvlile koos vaikse, mängu mitte peatava märguandega. Mängija ei pea kangelast jälitama ega talle pidevalt käske andma. Vastuseta või tagasi lükatud palve ei peata maailma ega vähenda iseenesest lojaalsust.
- Suhe on **kangelase ja konkreetse linna vahel**, mitte kogu riigiga. Usaldus kasvab tegelikult kohale jõudnud abi kaudu, näiteks varustuse üleandmise, ravimise või koos saadud lahinguabi kaudu. Lubadus üksi ei anna usaldust. Kangelane kaalub varasemat abi, kui valib võrreldavate palvete vahel, ja võib oma sõbralinnale ise appi tulla.
- Lojaalsus võib vähendada sama raskusega tellimuse tasu. Hind ja selle põhjus peavad olema nähtavad enne nõustumist. Kangelane ei asenda linnavahti, armeed ega pealinna kaitset.

### Elanike eraretke ahel

1. **Maailmas juhtub päris sündmus.** Üksik goblin võib varitseda sobival kaubarajal ja varastada vankrist selle tegeliku koorma osa. Kaotatud kaup liigub koos vargaga peidikusse, mitte ei teki sinna uuesti. Võimalik tulemus on ka nurjunud vargus, poolelt teelt tagasisaadud kaup või lõplik kaotus.
2. **Kannatanu tegutseb ise.** Kaupmees võib pöörduda lähedal oleva vaba kangelase poole. Raiuja või potsepp saab sama teha siis, kui simulatsioon suudab kauba siduda tema saadetise või eravaruga. Linna ühisest laost kadunut ei nimetata tagantjärele kellegi erakaubaks.
3. **Kangelane valib ja tegutseb.** Ta arvestab kaugust, teed, ohtu ja oma pooleliolevat tööd. Ta võib jälgi ajada, varga kinni püüda, saagi peidikust koju viia või taganeda. Tagastatakse ainult see kaup, mis päriselt kätte saadi, ning see läheb kannatanule, mitte automaatselt linna varudesse. Kauba teekond ja ülesande seis peavad säilima salvestamisel.
4. **Mängija võib seda märgata, kuid ei pea.** Eratöö ei tekita kohustuslikku ülesannet, teadetetahvli märguannet ega kulu linna eelarvest. Mängija võib näha kangelast vankri juures, jälgi ajamas või kaubaga naasmas. Kõrtsijutt või linnalegend võib hiljem lähtuda päriselt toimunud teost. Kui juhtum on ise kasvanud avalikuks ohuks, kasutab linn oma tavalist ohuteadet, mitte eraretke ülesannet.

### Väiksemad ohud ja järjekord

- Ohud käituvad erinevalt ja tekivad sobivas kohas, mitte kangelasele töö loomiseks. Goblin hiilib ja peidab saaki; hundid ohustavad karja; rotid rikuvad laovaru. Näiteks sooelukas võib muuta kohaliku teelõigu ohtlikuks. Mõni juhtum nõuab lahingut, teine jälitamist, äratõrjumist või kahju piiramist. Orgid, goblinid ja teised rahvad ei ole pelgalt liigi tõttu alati vaenlased.
- **Esimene prototüüp katseharus:** pronksiajast rändavad kangelased, päris röövsalkadele reageerimine, linna abipalve teadetetahvlil ja tegelikul tarnel põhinev lojaalsus. Näidistasud 20, 15 ja 10 kulda ning neli leiba on katseväärtused, mitte lõplik tasakaal. Sihitud loogika ja nupud on kontrollitud; täismängu ega väljalaset ei ole selle põhjal kinnitatud.
- **Järgmine mängitav proov:** üks kaupmehe vanker, üks hiiliv goblin, ligipääsetav peidik ja üks autonoomne kangelane. Kontrolli nii edukat tagastust kui ka juhtumit, kus kangelane ei sekku. Mõlemad peavad toimuma ilma mängija käsu, märguande või linnakassast makseta ning ilma kauba dubleerimiseta. Alles seejärel laienda raiujate, potseppade ja teiste väikeste ohtudeni.
- Täpne ilmumissagedus, ajastute erandid, eratasude majandus ja laiem elukate valik jäävad tasakaalustada. Uus mängijale nähtav tekst on ingliskeelne ja lokaliseeritav, nagu sätestab põhivisioon.


## Kavandatud täiendus: modulaarne protseduuriline majageneraator (17.12.2026)

**Staatus 22.12.2026: osaliselt rakendatud katsena.** Autor palus hoonete kesta kiviajast keskajani uuesti teha (vt `docs/HERITAGE_HOUSES.md`). Krundi, hoovi ja sisustuse osa jäi alles. Hilisemad ajastud, 500 ja 2000 majaga jõudlustestid ning allolevad täpsustused on endiselt plaan.

Algne staatus (17.12.2026): plaan, mida ei pidanud veel rakendama.

- Säilitada olemasolev Blenderi hoonete, mööbli ja tekstuuride töö nii palju kui võimalik. Enne teostamist auditeerida praegust generaatorit ja varade struktuuri; taaskasutus pole veel kinnitatud.
- Blenderis valmistada kvaliteetsed korduvkasutatavad seinad, nurgad, talad, aknad, uksed, katusemoodulid, korstnad ja ajastukohased detailid. Godot 4 kombineerib neid mängu ajal krundipõhiselt.
- Eraldada krunt, hoone jalajälg ja hoov. Tänavavõrgust moodustada ebakorrapärased kvartalid ning tänavale ligipääsuga krundid. Hoone kohandub krundiga arhitektuuriliselt usutavalt, mitte kogu valmis mudelit mehaaniliselt venitades.
- Toetada varieeruvaid mõõtmeid, pöördenurki, ristküliku-, L-, T- ja U-kujulisi põhiplaane ning vajaduse korral ebakorrapäraseid lahendusi. Katused ja liitekohad peavad sobima tegeliku põhiplaaniga.
- Muuta korruste arvu, katuseprofiili, akende asetust, fassaadi, materjale ja väikseid detaile, säilitades ajastule ning kultuurile sobiva stiili. Linnakeskus on tihe, äärealad hõredamad; majad võivad lubatud juhtudel jagada külgseinu.
- Jõudluse huvides kasutada ühiseid materjale/atlaseid, korduvate detailide instantsimist, staatilise geomeetria koondamist, kauguspõhist LOD-i ning tükkhaaval genereerimist. Väga kaugel võib kuvada lihtsustatud kvartalimudeleid. Vältida iga maja kõigi detailide pidevat ümbergenereerimist.
- Salvestada maja põhiplaan, valikud ja deterministlik seed, et laadimisel säiliks sama maja. Hoida mänguloogika ja renderdatav geomeetria lahus.
- Tulevane katse: üks keskaegse maja prototüüpgeneraator, vähemalt 100 visuaalset varianti, seejärel jõudlustestid 500 ja 2000 majaga koos NPC-de, varjude ja maastikuga. FPS-i eesmärgid kinnitada mõõtmiste põhjal, mitte lubada ette.
- Enne arendamist võrrelda seda eilse Blenderi süsteemiga, otsustada üleminekuviis ja kooskõlastada muudatused käimasoleva Cloudi tööga. **Praegu ainult disainidokumendi täiendus.**


### Kavandatud täiendus: avatud ja nähtava tegevusega töökojad (17.12.2026)

**Staatus: DISAINIPLAAN — mitte veel mängus rakendada.** Rakendamine alles pärast seda, kui Cloud on oma käimasoleva mängu uuenduse lõpetanud; enne rakendamist kontrollida uut koodiseisu.

- Sepikojad ei pea olema kinnised kastikujulised hooned: lubada katusealuseid, avatud esikülgi, osaliselt avatud külgi, tugiposte, poolseinu ja kivist tulekindlat tagaseina. Avatud külgedelt peab olema näha sisemusse ning tööprotsessi.
- Blenderi modulaarne hoonesüsteem eristab kandekonstruktsiooni, katust, valikulisi seinasegmente, avasid ja töökoja sisustust. Krundi järgi varieeruv põhiplaan ei tohi sulgeda töökoja vajalikku avatud külge.
- Sepikoja funktsionaalsed tööpunktid: ääs, lõõts, alasi, tööpink, veetünn, tööriistahoidjad ja materjalide hoiuala; nende paigutus ning NPC liikumisteed peavad olema füüsiliselt loogilised.
- Tööprotsess peab olema mängijale nähtav: sepp liigub tööpunktide vahel, kuumutab, taob ja jahutab; tulevalgus, hõõguv metall, suits ja helid toetavad nähtavat tegevust. Animatsioonid peavad vastama tegelikule tootmistsüklile, mitte olema pelgalt juhuslik dekoratsioon.
- Sama avatud töökoja arhitektuuri põhimõte laieneb ajastule sobivalt puuseppadele, pottseppadele ja teistele käsitöölistele; kõik töökojad ei pea olema ühesugused.
- Inimeste liigutused on mängu oma töö (`tools/human_moves`): igal relvaliigil, tööriistal, istmel, lõkkel, pillil, mängul ja sõjamasina meeskonnal on oma liigutused; käed hoiavad eset, jalad seisavad maas. Uus tööriist, relv või iste saab lisamisel kohe ka oma liigutuse (kontroll: `tests/human_moves.gd`).
- Loomad ja sõjamasinad on samuti mängu oma töö (`tools/beasts`, `scripts/war_machines.gd`): igal loomaliigil on oma kehaehitus, karv, värvid ja liigutused, sammud vastavad läbitud maale; sõjamasinatel liiguvad päriselt rattad, õlad, torud ja roomikud ning meeskond hoiab kinni õigest osast. Uus loom või masin saab lisamisel kohe ka oma liigutused (`docs/ANIMALS_AND_WAR_MACHINES.md`; kontroll: `tests/livestock_assets.gd`, `tests/war_machines.gd`).
- Optimeerimine: ühised Blenderi moodulid ja materjalid, LOD, nähtavuspõhine detailide/animatsioonide juhtimine ning lihtsustatud kaugtegevus. Loogiline tootmine jätkub ka siis, kui detailanimatsiooni ei renderdata.
- Tuleohutus, ilmastikukaitse, korstnad/suitsu väljumine ning töökoja paigutus tänava ja hoovi suhtes peavad olema ajastukohased ja usutavad.


### Täpsustus: töökojad peavad olema ligipääsetavad ka esimese isiku vaates (17.12.2026)

**Staatus: tulevane disaininõue, mitte praegu rakendada.** Mängus on esimese isiku vaade; avatud sepikojad ja muud töökojad peavad olema selles vaates füüsiliselt läbitavad, mitte ainult väljast vaadeldavad dekoratsioonid.

- Hoone välis- ja sisemõõtmed, ukseavad, avatud seinad, tugipostid ja katuse kõrgus peavad sobima tegeliku mängijategelase mõõtude ja liikumisega; kasutada korrektseid kokkupõrkekujusid.
- Tööpunktide vahele jätta läbitavad käigud; mängija saab astuda sepikotta ja vaadelda ääsi, alasit, tööriistu ja sepa tööd lähedalt ilma NPC liikumist takistamata.
- Hoone otstarve peab olema arusaadav nii ülalt linnavaates kui silmade kõrguselt: eri hoonetel eristuvad siluett, suurus, hoov, avatud küljed, sisustus ja nähtav tööprotsess. Vältida ühesuguseid kuubikmaju.
- Käsitööhoonetel võib olla väiksem kinnine hooneosa ja suurem funktsionaalne hoov või varjualune. Avatud seinte ja sisustuse paigutus sõltub ametist, ajastust ning ilmastikukaitsest.
- LOD ja renderdusoptimiseeringud ei tohi lähedal või hoone sees eemaldada põrandaid, vajalikke seinu, tööpunkte ega kokkupõrkeid. Esimese isiku vaates kasutada täielikku sisemudelit; kaugel lihtsustatud varianti.
- See on nõue järgmise majasüsteemi kavandile; oodata Cloudi käimasoleva mänguuuenduse lõppu ja hinnata uut koodibaasi enne teostamist.


### Testimängu parandused (23.12.2026)

- **Iga mäng hoiab oma automaatsalvestuse.** Uus mäng ei kirjuta teist mängu üle: vanem mäng läheb eraldi faili ja on salvestuste lehel linna nime ja käiguga laaditav. Alles hoitakse viis viimast; kolme salvestuskohta ja eksporditud faile mäng ise ei kustuta.
- **Eksport pakub dokumentide kausta**, sest uuendaja vahetab mängu kausta iga kord välja. Mängu kausta eksportida ei saa.
- **Öö on hämar, aga linn jääb loetavaks;** esimene hommikutund pärast päikesetõusu on juba valge.
- **Lähedalt vaadatavad taimed** on kitsaste kaarduvate lehtedega ja loomulikus suuruses: pilliroog kuni 3 m. Liblikas on kõndija kõrval päris suuruses ja kasvab ainult linnavaate kauguselt vaadates.
- **Hoone koht on metsas alati näha:** põhiplaani joon ja sissepääs paistavad läbi võrade.
- **Keegi ei istu keset tänavat;** sööja või puhkaja otsib lähima vaba koha tee kõrval.

### Testimängu parandused (26.12.2026)

- **Pikk materjalivedu jõuab alati lõpule.** Kui ehitajaid jääb vähemaks, jäävad tööle need, kes on juba kaugel koormaga teel. Linna ruudult väljas viib ehitaja koorma kohale ka siis, kui teda enam vaja ei ole; oma linna ruudul viib ta selle lattu tagasi.
- **Teispoole jõge, kuhu käru ei pääse, vastane ehitust ei telli.** Kogu tee kontrollitakse ruutude piiridel enne tellimist. Kui koht jääb siiski kolm korda kättesaamatuks, tühistab vastane tellimuse ja saab materjali tagasi. Mängija tellimust ei tühistata kunagi.
- **Kahe või enama vastasega maailmas on alati vähemalt üks vallutaja.** Muidu saaksid kõik vastased sõpradeks ja ühtki sõda ei tekiks. Käimasoleva mängu valitsejaid see ei muuda.
- **Vastase riik rajab endale metalliahela.** Alates pronksiajast rajab ta esimesena puuduva vase- ja tinakaevanduse, rauaajal ka rauakaevanduse, ja teeb ühes kasarmuga linnas pronksivalukoja või rauasulatuse. Ta maksab ja veab kõik ise. Kui riigi maal mõnda maaki ei ole, jääb see ahel tegemata.
- **Vastase sõjalinnad tellivad metalli.** Kasarmu või vibulaskjate väljakuga linn küsib pronksiajal pronksi ja rauaajal ka rauda; kaup liigub tavaliste kaubakärudega oma riigi linnadest ja sõpradelt, tasuta ei teki midagi.
- **Võõra linna tänavad on näha ainult siis, kui linn ise on silma all.** Maju ja tänavaid näidatakse koos.
- **Hall ehituskaart vastab klõpsule** ja ütleb, mida ehitis ootab.

### Kuld, vesi ja röövlid (kasutaja soov 26.12.2026)

Põhimõte: mängijal peab olema põhjust valida ja riskida. **Kõik arvud on katseväärtused ja vajavad mängus tasakaalustamist.**

- **Sõjaväe palk.** Alates pronksiajast saavad sõdurid iga minut kulda (pronks 0,25, raud 0,4; eliit rohkem). Kiviaja sõdalased on tasuta. Kui palka ei maksta, hoiatab linn ja 8 minuti pärast hakkavad salgad koju minema; lahkuja saab uuesti elanikuks. Maksab kogu riik, rikkaim linn ees. Sama kehtib vastastele.
- **Palgasõdurid.** Turuga linnas on iga 10 minuti tagant uus salk (3 üksust). Nad maksavad kulda, mitte elanikke, on kohe valmis, tahavad 2,5-kordset palka ja lahkuvad maksmata jäädes 2 minuti pärast.
- **Lisakäed.** Pooleliolevale hoonele saab palgata tööjõudu: ehitamine käib kolm korda kiiremini. Materjali vedu see ei kiirenda. Ka rikas vastane teeb seda.
- **Suured ehitised.** Püstkivid, suur purskkaev ja triumfikaar maksavad peamiselt kulda. Igas linnas on igaühte üks ja igaühel on kasu: rahulolu, vesi 70 elanikule või 20% väiksem sõjaväe palk. Kulda ei veeta ehitusplatsile.
- **Vesi.** Üks kaev teenib 30 elanikku, jõgi või meri 30, allikas 22. Kui varu on otsas ja kaeve on vähe, kasvab puudus astmete kaupa: hoiatus, rahulolu langus, aeglasem kasv, lahkumine. Teade ütleb, mitu kaevu puudub. Öö puudust ei suurenda. Vastased ehitavad kaeve juurde.
- **Röövlid.** Linna kaks esimest rünnakut on tavalised. Hiljem tulevad vaheldumisi rüüstajad, karjavargad (ainult loomad ja liha), öised ründajad (linnavaht on poole nõrgem) ja lunaraha nõudjad. Lunaraha saab maksta teadetetahvlilt; makstes pöördub jõuk tagasi, aga tuleb järgmine kord suuremana.
- **Röövlilaager.** Varastatud kaup läheb laagrisse. Kui mängija vägi laagrisse jõuab, algab päris lahing. Võidu korral tuuakse saak koju ja laager vaikib 45 minutit, siis koguneb sinna uus jõuk. Veetagusesse laagrisse jõudmiseks on vaja laeva.
- **Lahtine:** kas ka vastased hakkavad röövlilaagreid põletama; kas veetaguse laagri röövlid peaksid kaardil paadiga liikuma.

### Targemad vastased (kasutaja soov 26.12.2026)

Vastane mängib samade reeglitega nagu mängija: ta maksab kõige eest, veab kauba kohale ja tasuta ei saa midagi. **Arvud on katseväärtused.**

- **Jõu hindamine.** Vastane võrdleb vägesid sõdurite elujõu, rünnaku, varustuse ja nälja järgi, mitte ainult peade arvu järgi. Linna puhul arvestab ta ka relvastatud elanikke, torne ja suletud müüriringi. Lootusetut sõda ta ei alusta.
- **Sihtmärk.** Eelistatud on lähem, rikkam ja nõrgemini kaitstud linn.
- **Sõjaretk.** Kaugemale kui 25 ruutu minnes koguneb vägi enne ja pakib teele toidu. Sõda kuulutatakse välja päeval, mil vägi teele läheb. Kui 30 minutiga valmis ei saada, jäetakse see siht pooleks tunniks rahule.
- **Moon (kehtib ka mängijale).** Väljaspool oma linna saab vägi poole toidust maastikult. Oma linnas seisev vägi pakib pika tee jaoks kogu moona, kuid linna enda varu ei puudutata.
- **Sõja pikkus.** Kahe vastase sõda kestab tavaliselt kuni tunni. Teel oleva väe pärast võib see kesta kuni 2,5 tundi. Lahingus löödud ja palju nõrgem pool pakub lunaraha eest rahu.
- **Taandumine.** Kui siht on vahepeal liiga tugevaks saanud, pöördub vägi koju.
- **Kaitse.** Nähtava vaenlase lähenedes kutsub linn lähimad väed appi ja palkab võimalusel palgasõdureid.
- **Relvad.** Linn ostab oma käsitöölistelt pronksi, rauda ja relvi ning maksab seisma jäänud valukojale ettemaksu. Vanad salgad käivad metalliga linnas uusi relvi saamas.
- **Järgmine ajastu.** Riigi suurim linn ehitab saeveski juba enne, kui rauaaeg planke küsib.
- **Kogemus.** Vastase sõdurid õpivad röövlite tõrjumisest sama moodi nagu mängija omad. Kogenud vägi loeb jõu võrdlemisel mitme uue väe eest.
- **Merretk.** Kai ääres ootavad salgad astuvad kohe laevale; laevad ei oota mitmekesi sama salka.
- **Suur lahing.** Üle 260 võitlejaga lahing arvutatakse ühtlaste sammudega, et mäng ei hakkiks. Reeglid ja kahju on samad.
- **Liidud.** Kaks sõbralikku riiki liituvad kiiremini, kui ühega neist sõdib kolmas vastane.

### Maailmakaardi välimus ja juhtimine (23.12.2026)

Eeskujuks on Civilization ja Humankind, aga maailmakaart ja detailkaart on sama maailma kaks vaadet. Tehniline kirjeldus: [WORLD_MAP.md](WORLD_MAP.md).

- **Linn on maailmakaardil sama paigutusega kui detailkaardil:** samad hooned, õued, põllud, müürid ja päriselt sisse käidud tänavad samadel kohtadel. Kaugemalt vaadates suurendatakse kogu linnaplaani korraga; ühtegi hoonet ei nihutata teise suhtes. Lähedale suumides on linn õiges suuruses ja vaade jätkub detailkaardil.
- **Suurendatud linn ei lähe merre ega jõkke:** plaan nihkub sisemaa poole või suureneb vähem; vette jäävaid hooneid kaugelt ei näidata (kai, sadam ja kalur jäävad).
- **Sama mõõtkava kehtib küladele ja asulatele.** Üksik onn ei tohi paista linnast suurem.
- **Loodus on kaugelt lihtsam ja selgem:** puhtad biotoobivärvid, hele kõrgem maa, triibulised kaljud, lumised tipud, sinised jõed ja heledam madal vesi. Puid on kaugelt vähem, aga need on suuremad, nii et metsa piir püsib.
- **Jõesuue on mõlemal kaardil sama kujuga:** jõe kaldad kaarduvad mõlemalt poolt sujuvalt mererannaks, jõevesi hajub meres ja rand jätkub suudmes ülesvoolu. Koolmekoht jääb suudmes madalaks. Lai jõgi, mis algab järve kõrvalt, voolab nähtavalt järvest välja.
- **Maavara ja istandus on maastiku osa:** rikkaim ruut ümbruskonnas saab maagimäe, savi- või kivimurru või suure istanduse (viinamarjad, oliivid, vürtsid, lina, värvitaimed jt). Koht on mõlemal kaardil sama. Suurus ja värv sobituvad ümbrusega: jalam läheb sujuvalt maapinnaks üle ja istandusel on ebakorrapärane serv.
- **Kasutusel kaevandus või istandus näeb välja töös olev:** murd või kaevandussuu, tõstuk, vagonetid, hunnikud ja kuur ajastu järgi. Tühi maardla on looduslik.
- **Kaart ei ole kunagi tühi ega udune:** igal loodusvööndil on oma selge maalitud pind ja maapinna reljeef. Avatud maal kasvavad metsasalud, jõgede ääres puud ja põõsad, mägedel okaspuud kuni lumepiirini. Salud järgivad sama puistu jaotust kui detailkaart.
- **Kaardil on elu:** karjad jahiulukitega ruutudel, kalaparved kajakatega, vaalad, rändlinnud, suits kaevanduste kohal ja pilvede varjud. See on ainult välimus ega muuda varusid.
- **Uurimata ala on vana paberkaart** pehme rebitud servaga; avastamata jõgesid ja teid sealt ei näe.
- **Riigi piir** on riigi värvi joon ja sissepoole hajuv toon, mitte ühtlane kate.
- **Lipik linna kohal** näitab nime, elanikke ja oma linnal järgmise elaniku valmimist, toidupuudust, röövretke ja piiramist; võõra linna lipik näitab sõda või sõprust. Lipikule klõpsates valitakse linn, topeltklõps avab selle.
- **Väel on kilp** sõdurite arvuga, röövlitel punane kilp.
- **Enne käsku on näha tee ja kohalejõudmise aeg.** Aeg arvutatakse samade reeglitega, millega vägi päriselt liigub.
- **Hiire all oleva ruudu info:** maastik, omanik, maavarad ja aeglane maa.
- **Suumimine on sujuv** ja hoiab hiire all oleva koha paigal. Kõige lähemalt edasi suumides avaneb ruut detailkaardil (kaks ratta sammu).


### Kasutajaliides ja valgus (24.12.2026)

- Ülaribal on vasakul riik või linn, raha, rahvas ja varud, paremal vaate valik „Maailm / Linn", ilm, kellaaeg, paus ja menüü.
- Ülariba on rahulik ühtlane riba peene kuldse äärega, ilma nikerduste ja ripatsita (kasutaja otsus 25.12.2026).
- All paremal on alati valitud linna, väe, asuniku, laeva või hoone kaart: nimi, tähtsamad andmed ja neli nimega käsku.
- Parem alumine nurk on vasaku kaardinurga paariline (kasutaja soov 25.12.2026): sama raam, ketas ja rõngad. Kettas on valitu pilt, selle all pärgamendil nimi ja allpool andmed; neli käsku on servarõngastes ja nende nimed pärgamentlipikutel. Suures rõngas on riigi vapp.
- Linnad, ehitus, väed, kaubandus, diplomaatia ja teated on ühe paneeli vahekaardid. Alamleht viib „Tagasi" oma vahekaardile.
- Üks stiil igal pool (25.12.2026): kaardinurga nikerdatud kuld, sinine email, pärgament ja ümmargused medaljonid. Ülemine rida, kaardinurk ning leiutamise vimpel mõlemal kaardil jäävad alles; teised aknad ja menüüd järgivad kaardinurka.
- Valikud on nähtaval korraga: lühikesed loendid on kõrvuti nupud, valitu on kuldne. Rippmenüü jääb pikkadele loenditele.
- Pika sisuga aken jaguneb vahekaartideks (linna ülevaade: linn, omand, kultuur, kaubandus, üksikasjad; seaded: liides, pilt, valgus, täpsemad, abi).
- Ehituskaart, hoone aken ja tehnoloogiapuu näitavad hoonet sellisena, nagu see selles ajastus päriselt ehitatakse. Igal kaubal on oma pilt.
- Kaardinurga ketas on väike päris kaart: maastik ja rannik, uurimata ala pärgamendina, riikide piirid lipuvärvi.
- Igal riigil on oma vapp: kilbi väli on lipuvärvi, märk on riigi oma.
- Tekst ja nupud kasvavad koos ekraaniga (alus 1920×1080); 3D-pilt kasutab alati akna kõiki piksleid.
- Uus nähtav tekst on inglise keeles ja `tr()` kaudu tõlgitav; liidese eesti tõlge on failis `data/i18n/interface.et.po`.
- Valgus: soe päike ja sinakas vari, kuldne hommik ja õhtu, sinine kuuvalge öö, milles tuled annavad valguse. Linn peab ka öösel loetav olema.
- Maailmakaart elab sama päeva: metsad ja linnad heidavad lähemal varje ning linnad helendavad öösel.
- Detailkaardil ja kõndides (25.12.2026):
  - Tõrvikud, laternad, kolded ja lõkked tekitavad varje. Varjud on korraga lähimatel tuledel ja liiguvad mängijaga sujuvalt kaasa.
  - Valgus põrkab maapinnalt ja seintelt edasi, nii et vari ei ole igal pool ühesugune.
  - Nurgad, räästaalused ja esemete alused on tumedamad.
  - Udus ja metsas on näha valguskiiri: kõige rohkem hommikul, selgel keskpäeval peaaegu mitte. Udu ei tohi linna strateegiavaates varjata.
  - Iga osa saab seadetes eraldi välja lülitada. Nõrgemal graafikakaardil töötab mäng ilma nendeta edasi.
- Oma linna saab alati avada, ka siis, kui uus asunik on valitud, linnas või teel.
- Asunike kaart avaneb seal, kus asunikud on. „Vali linna koht“ ei vii kunagi vanasse linna: kui sinna linna rajada ei saa, ütleb mäng põhjuse (näiteks kui kaugel on lähim linn) ja järgmine klõps kaardil viib asunikud edasi. Kui jalgealune koht on kallak, kivi või vesi, tuleb peamaja sama ruudu lähimale tasasele kohale (25.12.2026).
