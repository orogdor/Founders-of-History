# Tegelaste liikumine NVIDIA Kimodoga

Mäng loeb valmis Godoti animatsiooniteeke. Kimodo töötab ainult animatsioonide loomise ajal. Mängijal pole vaja mudelit alla laadida ega Pythonit installida.

## Kuidas liikumine tekib

1. `kimodo_export.gd` kasutab mängu inimeste, orkide, goblinite ja trollide võtmepoose ning lahendab need ühisel lähteluustikul. Kõnni ja jooksu korral lisab eksport sammu pikkusele vastava edasiliikumise. Väljundis on ligikaudu 30 asendit sekundis.
2. `kimodo_generate.py` sobitab jäsemete suunad SOMA luustikule. Mudel saab esimese, viimase ja tabamuse poosi ning sõltuvalt tegevusest iga kuuenda või kümnenda poosi. Tekstikirjeldus on tühi. Mudel loob nende piirangute põhjal liikumise.
3. `kimodo.bin` sisaldab 507 liigutuse parandusi. Neist 379 pärinevad inimeste tegevustest ja 128 on müütiliste rahvaste eriliigutused. Faili päisele `KMD1` järgnevad kirjed. Iga kirje algab nime pikkuse (u32), kaadrite arvu (u16) ja ASCII-nimega. Iga kaader sisaldab kaheksat kolmest f16 arvust koosnevat vektorit. Arvud on väikese baidijärjega. Vektorid määravad vaagna nihke, vaagna, rindkere ja pea pöörded ning kahe randme ja kahe pahkluu nihked. Nihked on meetrites, pöörded kraadides.
4. `kimodo_layer.gd` lisab parandused enne käte ja jalgade asendi lahendamist. See jätab tugijala paigale, säilitab istumiskõrguse ning vähendab paranduse tabamuse hetkel nullini. Pärast lahendamist hajutab see liigeste väga kiired pöörded naaberkaadrite vahel. Samast liigutusest sünnivad eri kehaehituse ja varustusega tegelastele erinevad klipid.
5. Mängus juhivad tempot endiselt mängu aeg ja tegelase liikumine. Esimeses isikus kasutavad käed kõndimise ja lähivõitluse ajal valmisklippide vaagna liikumist. Sammude heli järgib pärast kokkupõrgete arvestamist läbitud teepikkust.

## Teekide uuendamine salvestatud paranduste põhjal

Käivita projekti juurkaustas Godot 4.7.2-ga. Esimesel korral impordi mudelid käsuga `godot --headless --import`.

```sh
godot --headless -s tools/human_moves/bake.gd
godot --headless -s tools/mythic_assets/moves.gd
godot --headless -s tests/kimodo_motion.gd
godot --headless -s tests/human_moves.gd
godot --headless -s tests/human_motion_bench.gd
```

Esimene käsk salvestab inimeste ja lihtsustatud sõdurite teegid, teine salvestab orkide, goblinite ja trollide teegid. Test kontrollib ka tsükli ühenduskohta, liigeste pöördekiirust, valitud haardeid ja tugijala asendit. Kiirustest mõõdab 150 inimese liikumisloogikat ilma graafikata.

## Uue liigutuse lisamine või võtmepooside muutmine

Enne teekide uuendamist loo parandused uuesti. Kasutatud versioonid on [Kimodo](https://github.com/nv-tlabs/kimodo/tree/e1c219c99b4b94ba48be1fb6a1cbc64ecee4c954) (Apache 2.0) ja [NVIDIA Kimodo-SOMA-RP-v1.2](https://huggingface.co/nvidia/Kimodo-SOMA-RP-v1.2/tree/0e3c89024d896064b6851201373f7834784a386b) ([NVIDIA Open Model](https://www.nvidia.com/en-us/agreements/enterprise-software/nvidia-open-model-license/)). Mudeli kaale ja Kimodo lähtekoodi mänguga kaasa ei panda.

Paigalda Kimodo selle projekti juhendi järgi eraldi Pythoni keskkonda. Selles versioonis kasutasime Python 3.12, PyTorch 2.9.1 CPU ja Transformers 5.1.0. Mudeli võib lasta Kimodol alla laadida. Kohaliku koopia jaoks määra `CHECKPOINT_DIR` kataloogiks, mille all on `Kimodo-SOMA-RP-v1.2/{config.yaml,model.safetensors,stats/}`.

```sh
godot --headless -s tools/human_moves/kimodo_export.gd -- /tmp/foh-guides.jsonl
python tools/human_moves/kimodo_generate.py /tmp/foh-guides.jsonl tools/human_moves/kimodo.bin
```

Generaator valib CUDA olemasolul GPU, muidu CPU. Vaikimisi on juhuarvude algväärtus 793, partiis viis liigutust ja mudel teeb kaheksa sammu. Partii suuruse, seadme või versioonide muutmine võib tulemust muuta. Käivita pärast genereerimist mõlemad teekide loomise käsud ja testid.
