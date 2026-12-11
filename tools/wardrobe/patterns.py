"""Wardrobe inventories. Each slot is ordered from everyday issue to optional cuts."""
import json
from pathlib import Path
from panels import STYLES, style
from preserved_textiles import ITEMS as PAINTED

# Separate compatible combinations for the two mannequin shapes. The civilian
# editor can combine individual patterns; a whole issued order supersedes these.
CLOTHES = {
    3: {
        "male": {"alus":"med_linen_shirt", "kuub":"med_wool_cote med_short_cote med_long_robe",
                 "puksid":"med_wool_hose", "jalad":"med_turnshoes med_boots", "voo":"med_belt_pouch",
                 "pea":"- med_hood work_straw_hat","ule":"- med_wool_mantle med_surcoat","pell":"- work_leather_apron"},
        "female": {"alus":"med_linen_chemise","kuub":"med_wool_kirtle med_kirtle_striped","jalad":"med_turnshoes med_boots",
                   "voo":"med_belt_pouch","pea":"med_headcloth med_hood -","ule":"- med_wool_mantle med_sideless_gown","pell":"- med_apron work_leather_apron"}},
    4: {
        "male":{"alus":"ren_shirt","kuub":"ren_doublet ren_doublet_brocade","puksid":"ren_breeches ren_trousers",
                "saared":"ren_stockings","jalad":"ren_shoes ren_boots","pea":"ren_flat_cap -","ule":"- ren_jerkin ren_coat","pell":"- work_leather_apron"},
        "female":{"alus":"ren_smock","kuub":"ren_bodice ren_bodice_gown","seelik":"ren_skirt ren_skirt_striped",
                  "jalad":"ren_shoes ren_boots","pea":"ren_coif ren_flat_cap -","ule":"- ren_shawl ren_coat","pell":"- ren_apron work_leather_apron"}},
    5: {
        "male":{"alus":"ind_cotton_shirt","kuub":"ind_waistcoat ind_sweater -","puksid":"ind_trousers_braces","jalad":"ind_boots",
                "pea":"ind_flat_cap ind_bowler -","ule":"- ind_greatcoat ind_wool_jacket work_oilskin_coat","pell":"- work_leather_apron"},
        "female":{"alus":"ind_blouse","seelik":"ind_long_skirt ind_skirt_striped ind_skirt_plaid","jalad":"ind_boots",
                  "pea":"ind_headscarf ind_flat_cap -","ule":"ind_cardigan ind_wool_shawl work_oilskin_coat -","pell":"- ind_apron work_leather_apron"}},
    6: {
        "male":{"alus":"mod_shirt mod_tshirt","kuub":"- mod_sweater","puksid":"mod_jeans mod_chinos","jalad":"mod_shoes mod_sneakers",
                "pea":"- mod_cap work_hard_hat","ule":"- mod_hoodie mod_work_jacket work_oilskin_coat work_hi_vis_vest"},
        "female":{"alus":"mod_blouse mod_tshirt","kuub":"- mod_sweater","puksid":"mod_chinos mod_jeans","jalad":"mod_sneakers mod_shoes",
                  "pea":"- mod_cap work_hard_hat","ule":"- mod_work_jacket mod_hoodie work_oilskin_coat work_hi_vis_vest"}},
}

SOURCE = json.loads(Path("data/human_outfits.json").read_text())
SOURCE["items"]["mil_negau_bronze"] = dict(SOURCE["items"]["mil_bronze_helmet"], name="Negau-type bronze helmet")
# Use the unit's own period, even when a later-age realm still fields the unit.
ARMY = {unit:spec["items"] for unit,spec in SOURCE["units"].items()}
for unit, spec in SOURCE["units"].items():
    if spec["era"] == 2:
        ARMY[unit] = ["mil_negau_bronze" if item == "mil_spangenhelm" else item for item in spec["items"]]

# Full-figure plate in place of a more open metal hat suits the mounted elite.
EXTRAS = ["mil_spangenhelm","mil_mail_coif","mil_kettle_hat","mil_felt_hat","mil_team_sash",
          "stone_fur_hood","bronze_felt_cap","iron_wool_cap","mil_kepi","mod_cap"]

def assets():
    needed = {sex:set() for sex in ["male","female"]}
    for wardrobes in CLOTHES.values():
        for sex, slots in wardrobes.items():
            for cuts in slots.values():needed[sex].update(cuts.split())
    needed["male"].update(EXTRAS)
    for kit in ARMY.values():needed["male"].update(kit)
    for sex in needed:
        needed[sex].discard("-")
        needed[sex].update(["work_leather_apron","work_straw_hat","med_belt_pouch"])
    return needed

# These are visual game materials and the simulation stocks consumed by the
# tailor. The first era is the period in which this wardrobe offers the finish.
FINISHES = {
    "cotton": ("Cotton weave", 9, 4, "cloth"),
    "silk": ("Silk damask", 10, 3, "silkcloth"),
    "velvet": ("Velvet", 11, 3, "silkcloth"),
    "twill": ("Heavy twill", 12, 3, "cloth"),
    "denim": ("Indigo denim", 12, 5, "cloth"),
    "knit": ("Knitted wool", 13, 3, "wool_cloth"),
    "oilcloth": ("Oiled canvas", 14, 5, "oil"),
    "rubber": ("Rubber", 15, 5, "rubber"),
    "nylon": ("Ripstop nylon", 16, 6, "oil"),
    "composite": ("Helmet composite", 17, 6, "oil"),
    "steel": ("Polished steel", 6, 3, "steel"),
}
def cloth(item, info):
    material = info["mat"]
    fabric = {"hide":"leather","straw":"bast","brocade":"silk","plate":"steel",
              "metal":"iron","mail":"iron","plaid":"wool","stripe":"linen",
              "herringbone":"wool","jersey":"cotton","camo":"nylon","quilted":"linen"}.get(material, material)
    if "bronze" in item and material=="plate":fabric="bronze"
    if item=="mil_spangenhelm":fabric="iron"
    if "cotton" in item: fabric="cotton"
    if item=="mil_combat_helmet" or item=="work_hard_hat": fabric="composite"
    if item=="mil_plate_carrier" or item=="work_hi_vis_vest": fabric="nylon"
    if "sneakers" in item: fabric="rubber"
    palette=["#"+c for c in info.get("tints",[])] or ["#365a80"]
    pattern={"brocade":"diamond","herringbone":"herring","plaid":"plaid","stripe":"stripes",
             "mail":"mail","quilted":"quilted","camo":"camouflage"}.get(material,"plain")
    if item in PAINTED:
        fabric={"mhc_viking_tunic":"iron","mhc_viking_pants":"wool","mhc_viking_boots":"leather"}[item]
        palette=[{"mhc_viking_tunic":"#68645c","mhc_viking_pants":"#78553e","mhc_viking_boots":"#865d3e"}[item]]
    accent=palette[1] if len(palette)>1 else "#5a574d"
    if pattern=="camouflage":palette=["#626743"];accent="#39463b"
    return {"mat":fabric,"pat":pattern,"c1":palette[0],"c2":accent,"c3":"#948975",
            "scale":.014 if pattern=="mail" else .092 if pattern=="camouflage" else .065 if pattern in ["plaid","diamond"] else .034,
            "cutDetail":STYLES.index(style(item,info["slot"]))+1,
            **({"paint":PAINTED.index(item)+1} if item in PAINTED else {}),
            "stitch":"none",
            "wear":.12}

def write_catalog():
    items = sorted(set.union(*assets().values()))
    book = {"outfits":CLOTHES,"army":ARMY,
            "finishes":{k:{"name":name,"code":code,"eras":list(range(first,7)),"stock":stock}
                        for k,(name,code,first,stock) in FINISHES.items()},
            "items":{key:{"name":SOURCE["items"][key]["name"],"slot":SOURCE["items"][key]["slot"],"f":cloth(key,SOURCE["items"][key]),
                          "hides_hair":SOURCE["items"][key].get("hides_hair",False),
                          "team":SOURCE["items"][key].get("team",False),
                          "colors":["#"+v for v in SOURCE["items"][key].get("tints",[])]} for key in items}}
    book["finishes"]["steel"]["metal"]="#aab1b6"
    Path("data/wardrobe_patterns.json").write_text(json.dumps(book,indent=2,ensure_ascii=False)+"\n")

if __name__=="__main__":
    write_catalog()
