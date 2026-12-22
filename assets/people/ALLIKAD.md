# Inimeste varade allikad

- `hc/base/*`, `hc/hair/*`: Quaternius – *Universal Base Characters* (CC0, vt `hc/LICENSE_Quaternius_CC0.txt`), muudetud HumanCreatoris (näo kuju, kolmnurkade arv, nahatekstuur).
- `hc/outfits/*`: selle projekti jaoks tehtud riided ja programmiga maalitud tekstuurid (HumanCreator), vabalt kasutatavad.
- `hc/animations/moves_*.res`, `../soldiers/arms_moves.res`: selle projekti oma liigutused, tehtud kirjeldustest kaustas `tools/human_moves/`; väliseid liigutusi neis pole.

- `bodies/*.glb`: MakeHumani/MPFB2 baaskeha (hm08), makro-sihtkujud (sugu, vanus, rass), MPFB2 `game_engine` luustik ja kaalud. Allikas: github.com/makehumancommunity/mpfb2, CC0.
- Silmad: MakeHumani `high-poly` silmad ja `brown_eye.png`. Allikas: github.com/makehumancommunity/makehuman, CC0.
- `clothes/*/*.glb`: **automaatsed proovirõivad**, mis on tehtud skriptiga `tools/mpfb_bodies.py` MakeHumani abivõrkudest (`helper-tights`, `helper-skirt`, `helper-hair`) ja kehapinnast. Need on ajutised ja tuleb asendada päris MPFB2 riietega (vt `INIMESED.md`).
- Soengud ja habemed (`clothes/mh_*`), kulmud ja ripsmed (kehade failides) ning nende tekstuurid (`textures/mh_*`): MakeHumani CC0 varad, mis on üle kantud skriptiga `tools/mh_hair.py`. Allikas: https://github.com/Makehuman-2/MH2_Asset_Repository_CCO väljalase „CC0”: `hm08-mh_system_CC0.zip` (MakeHumani süsteemi soengud, kulmud, ripsmed; CC0 alates 2020, Data Collection AB, Joel Palmius, Jonas Hauquier), `legacy-community_hair_pack1_CC0.zip` (kogukonna soengud, CC0) ja `hm08-RP_Viking_set_CC0.zip` (Rehman Polanski viikingi soeng, habe ja vuntsid, CC0). Tekstuurid on muudetud halliks ja vähendatud 1024 pikslini.
- Päris riided ja jalanõud (`clothes/mhc_*`, `textures/mhc_*`): MakeHumani CC0 süsteemiriided (teksased ja särgid, jope, ülikond, töötunked, naiste pluus ja seelik, 6 paari kingi/tosse, kaabu; `hm08-mh_system_CC0.zip`) ja Rehman Polanski viikingi kuub, püksid ja saapad (`hm08-RP_Viking_set_CC0.zip`, CC0), sobitatud skriptiga `tools/mh_hair.py` (`CLOTHES`). Värvid on originaaltekstuurist.
- Kiivrite ja mütside kujud: tehtud skriptiga `tools/hair.py` sama keha pinnast.
- `../soldiers/split/*.glb`: mängu olemasolevad sõdurimudelid, mille `tools/split_soldiers.py` on jaganud kehaks ja varustuseks; uut sisu pole lisatud.
- `textures/`: kangaste ja naha tekstuurid on tehtud protseduuriliselt skriptiga `tools/textures.py`; nahk kasutab MPFB2 CC0 maske (`mpfb_lips`, `mpfb_eyelids`, `mpfb_ears`, `mpfb_fingernails`, `mpfb_toenails`). `eye_brown.png` on MakeHumani CC0 silmatekstuur.

- `animations/*.glb`: Quaternius Universal Animation Library 1 ja 2 (CC0, https://quaternius.com/packs/universalanimationlibrary.html), üle kantud skriptiga `tools/retarget_ual.py`. Litsents: `animations/LICENSE_UAL.txt`.

Uuesti tegemine (vajab numpy, scipy, Pillow):

```
python3 tools/outfits.py .
python3 tools/mpfb_bodies.py <mpfb2>/src/mpfb/data <makehuman>/makehuman/data . --clothes --mh-hair <lahtipakitud MakeHumani CC0 pakid: sys/, comm/, vik/>
python3 tools/split_soldiers.py .
python3 tools/retarget_ual.py <mpfb2>/src/mpfb/data <makehuman>/makehuman/data . UAL1_Standard.glb UAL2_Standard.glb
```

Rätsepa sobitatud rõivaste lähteks on projekti MPFB2 riided ja HC-kehad. Uued mütside ja kiivrite võrgud, kangapaneelide maskid, tööriistad ja näomaskid genereeritakse projekti skriptidega kaustas `tools/wardrobe/`. Kausta `hc/hair/fitted/` soengud kasutavad projekti MakeHumani juuksekaarte ja nende algseid tekstuure.


Rauaaja jalaväe ja ratsaväe avatud pronkskiivri kuju lähtub Walters Art Museumi etruski Negau-tüüpi eksemplarist, 5. sajand eKr, inventarinumber 54.167. Renessansi morioni harja, ülespööratud serva ja neetide eeskuju on Saksi kuurvürsti kaardiväe kiiver aastatest 1586–1591, inventarinumber 51.472. Mõlema mängumudeli geomeetria on joonistatud projekti jaoks. [Negau kiiver](https://purl.thewalters.org/art/54.167) · [Morion](https://purl.thewalters.org/art/51.472) · [Muuseumi avatud kataloog](https://github.com/WaltersArtMuseum/api-thewalters-org/blob/master/art.csv)


Rauaaja jalaväe kuue, pükste ja saabaste maalingud pärinevad projekti MakeHumani CC0-kollektsioonist. Mäng kasutab nende algset tekstuuripaigutust. Skript `tools/wardrobe/preserved_textiles.py` koondab kolm maalingut ühele tekstuurile ja eristab kuue rõngaskoe selle all olevast kangast.
