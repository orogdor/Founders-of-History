"""python3 tools/heritage/attire/catalog.py <build dir> -> data/attire.json (names, slots, fabrics, unit kits, body masks)."""
import json,sys,os,base64
import numpy as np
D=sys.argv[1]
def f(mat,c1,c2="#5a4632",c3="#c9b48c",**k):
    d=dict(mat=mat,pat="plain",c1=c1,c2=c2,c3=c3,scale=.05,trim="none",trimW=.028,t1="#7a3226",t2="#d8c39a",stitch="none",st="#d9c8a2",wear=.12);d.update(k);return d
U="undyed";W=lambda c,**k:f("wool",c,**k);Li=lambda c,**k:f("linen",c,**k);H=lambda c,**k:f("leather",c,**k);F=lambda c,**k:f("fur",c,**k)
B=lambda **k:f("bronze","#b98a4a",**k);I=lambda c="#8f959b",**k:f("iron",c,**k);S=lambda c="#a9b0b6",**k:f("steel",c,**k)
HIDE=["#a87d50","#8d6540","#7a5637","#b48a5c","#94714b"];FUR=["#5b4532","#6d5440","#4a3a2d","#7d6a55","#8a7358"];LIN=["#d9ceb4","#cdbf9f","#e2dac6","#c4b592"];WOOL=["#7c4a34","#8a6a3c","#5c6a44","#4a5f73","#6e5a47","#8d7a5f","#857a6c","#94602f"];MED=["#7a2f28","#2f4a68","#4c6138","#8a6426","#5a3a52","#6b5a48","#8d4a24","#3a3f52"]
# id: name, slot, order, eras, fabric, extra
A={
"shirt":("Linen shirt","shirt",1,[1,2,3],Li("#d9ceb4"),dict(colors=LIN)),
"buckskin":("Fringed buckskin shirt","torso",3,[0],H("#a87d50",stitch="whip",st="#5a3d25"),dict(layer=4,colors=HIDE)),
"furvest":("Fur vest","torso",3,[0],F("#5b4532"),dict(colors=FUR)),
"tunic_short":("Short-sleeved wool tunic","torso",3,[1],W("#8a6a3c",trim="zigzag",t1="#7a3226"),dict(colors=WOOL)),
"wrap":("Wrap-around gown with shoulder straps","torso",3,[1],W("#6e5a47",stitch="running",wear=.2),dict(colors=WOOL)),
"blouse":("Short wool blouse","torso",3,[1],W("#6e5a47",trim="band",t1="#8a6a3c",trimW=.02),dict(colors=WOOL)),
"tunic":("Belted wool tunic","torso",3,[2,3],W("#5c6a44",trim="diamond",t1="#7c2f25",weave="twill"),dict(colors=WOOL)),
"peplos":("Pinned peplos gown","torso",3,[1,2],W("#4a5f73",trim="zigzag",t1="#8a3a28"),dict(colors=WOOL)),
"cote":("Buttoned cote","torso",3,[3],W("#7a2f28",trim="band",t1="#c9a55a",trimW=.018),dict(colors=MED)),
"robe":("Long robe","torso",3,[3],W("#5a3a52",trim="diamond",t1="#c39a4e",t2="#5a2a24"),dict(colors=MED)),
"kirtle":("Laced kirtle","torso",3,[3],W("#2f4a68",trim="band",t1="#c9a55a",trimW=.022),dict(colors=MED)),
"leggings":("Hide leggings","legs",1,[0],H("#7a5637"),dict(layer=4,colors=HIDE)),
"loincloth":("Hide loincloth","legs",1,[0],H("#8d6540"),dict(layer=4,colors=HIDE)),
"kilt":("Wool kilt","legs",2,[1],W("#8d7a5f",trim="band",t1="#7a3226"),dict(colors=WOOL)),
"trousers":("Wool trousers","legs",1,[2],W("#6e5a47",pat="plaid",c2="#4a3a2c",c3="#a3875a",scale=.07),dict(colors=WOOL)),
"hose":("Wool hose","legs",1,[3],W("#4a3f3a"),dict(colors=["#4a3f3a","#7a2f28","#2f4a68","#4c5a38","#6b5a48"])),
"cordskirt":("Corded skirt","skirt",2,[1],W("#6e4a33",c2="#8a6038"),dict(colors=WOOL)),
"hideskirt":("Hide skirt","skirt",2,[0],H("#94714b",stitch="whip",st="#4a3322"),dict(layer=4,colors=HIDE)),
"skirt":("Long wool skirt","skirt",2,[1,2],W("#7c4a34",pat="plaid",c2="#3f4a3a",c3="#b08a4a",scale=.09,trim="band",t1="#3a2c22"),dict(colors=WOOL)),
"wraps":("Leg wraps","socks",2,[2],W("#8d7a5f",wear=.25),dict(colors=["#8d7a5f","#6e5a47","#59504a"])),
"moccasin":("Moccasins","feet",3,[0],H("#7a5637"),dict(layer=4,colors=HIDE)),
"furboots":("Fur boots","feet",3,[0],H("#6b4a30"),dict(layer=4,colors=HIDE)),
"shoes":("Turned leather shoes","feet",3,[1,2,3],H("#5a3b24"),dict(colors=["#5a3b24","#6e4a2c","#3f2b1d"])),
"boots":("Leather boots","feet",3,[2,3],H("#4a3020"),dict(colors=["#4a3020","#5f4028","#33241a"])),
"belt":("Leather belt with a pouch","belt",6,[1,2,3],H("#5a3b24"),dict(metal_age=1)),
"hidebelt":("Thong belt with a flint knife","belt",6,[0],H("#5a3b24"),{}),
"beltknife":("Belt with a sheathed knife","belt",6,[1,2,3],H("#4a3020"),dict(metal_age=1)),
"sash":("Woven sash","belt",6,[0,1,2,3],W("#7a3226",pat="stripes",c2="#c9a55a",c3="#7a3226",scale=.03),dict(colors=WOOL)),
"cloak":("Pinned wool cloak","outer",7,[1,2],W("#857a6c",trim="band",t1="#a3632f",trimW=.04),dict(colors=WOOL)),
"furcape":("Fur cape","outer",7,[0,1],F("#6d5440"),dict(colors=FUR)),
"mantle":("Long mantle","outer",7,[3],W("#4c6138",trim="diamond",t1="#c39a4e",t2="#5a2a24",trimW=.035),dict(colors=MED)),
"surcoat":("Surcoat","outer",5,[3],Li("#7a2f28",trim="band",t1="#d8c39a",trimW=.014),dict(colors=MED)),
"shawl":("Fringed shawl","outer",7,[1,2,3],W("#8a6a3c",pat="plaid",c2="#5c3a2a",c3="#d0b070",scale=.08),dict(colors=WOOL)),
"apron":("Work apron","apron",6,[1,2,3],H("#6b4a30"),dict(colors=["#6b4a30","#7d5a3a"])),
"linenapron":("Linen apron","apron",6,[2,3],Li("#d9ceb4",trim="stitch",t1="#7a3226"),dict(file="apron",colors=LIN)),
"bracers":("Laced leather bracers","arms",6,[0,1,2,3],H("#5a3b24"),{}),
"armring":("Spiral arm rings","arms",6,[1,2],B(),{}),
"beads":("Bone and tooth necklace","neck",4,[0],f("bone","#ddd2b6"),{}),
"amber":("Amber beads","neck",4,[0,1,2],f("amber","#c9782a",layer=9),dict(layer=9)),
"torc":("Twisted torc","neck",4,[1,2],B(),{}),
"hidearmour":("Rawhide armour","armor",4,[0],H("#7d5737",stitch="whip",st="#2c1d12"),dict(work=1)),
"lino":("Glued linen cuirass","armor",4,[1,2],Li("#d9ceb4",c2="#7a3226",trim="zigzag",t1="#7a3226",t2="#d8c39a",wear=.2),{}),
"cuirass":("Bronze muscle cuirass","armor",4,[1,2],B(),{}),
"scale":("Bronze scale shirt","armor",4,[1,2],B(),{}),
"mailshirt":("Short mail shirt","armor",4,[2,3],I(pat="mail"),{}),
"hauberk":("Long mail hauberk","armor",4,[3],I(pat="mail"),{}),
"lamellar":("Lamellar armour","armor",4,[2,3],I(),{}),
"gambeson":("Quilted gambeson","gambeson",3,[3],Li("#b7a27c",wear=.2),dict(colors=["#b7a27c","#8a4a34","#4c5a6a","#6b6a48"])),
"coatplates":("Coat of plates","armor",5,[3],H("#6e2a24",trim="band",t1="#c9a55a",trimW=.012),dict(colors=MED)),
"greaves":("Greaves","socks",3,[1,2],B(),{}),
"chausses":("Mail chausses","socks",2,[3],I(pat="mail"),{}),
"platelegs":("Plate leg harness","socks",2,[3],I(pat="mail"),{}),
"spaulders":("Lames for the shoulders","armarm",6,[3],S(),{}),
"hat_boartusk":("Boar-tusk helmet","head",8,[1],H("#5a3b24"),dict(helm=1)),
"hat_bell":("Bell helmet with a knob","head",8,[1],B(),dict(helm=1)),
"hat_crested":("Crested sheet-bronze helmet","head",8,[1],B(),dict(helm=1)),
"hat_corinthian":("Corinthian helmet","head",8,[1,2],B(),dict(helm=1,closed=1)),
"hat_negau":("Negau helmet","head",8,[2],B(),dict(helm=1)),
"hat_montefortino":("Montefortino helmet","head",8,[2],B(),dict(helm=1)),
"hat_spangen":("Banded helmet with a mail curtain","head",8,[2,3],I(pat="mail"),dict(helm=1)),
"hat_nasal":("Nasal helmet with a mail curtain","head",8,[3],I(pat="mail"),dict(helm=1)),
"hat_kettle":("Kettle hat","head",8,[3],S(),dict(helm=1)),
"hat_great":("Great helm","head",8,[3],S(),dict(helm=1,closed=1)),
"hat_bascinet":("Bascinet with a mail curtain","head",8,[3],S(pat="mail"),dict(helm=1)),
"hat_mailcoif":("Mail coif","coif",7,[2,3],I(pat="mail"),dict(helm=1)),
"hat_fur":("Fur hat","head",8,[0,1],F("#5b4532"),dict(colors=FUR)),
"hat_band":("Beaded headband","head",8,[0,1],H("#7a3226"),dict(open=1)),
"hat_felt":("Round felt cap","head",8,[1],f("felt","#59504a"),dict(colors=WOOL)),
"hat_phrygian":("Soft peaked cap","head",8,[1,2],f("felt","#7a3226"),dict(colors=WOOL)),
"hat_wool":("Rolled wool cap","head",8,[2],W("#5c6a44",c2="#8d7a5f"),dict(colors=WOOL)),
"hat_straw":("Straw hat","head",8,[2,3],f("straw","#c9a55a"),dict(layer=12)),
"hat_hood":("Hood with a tail","head",8,[2,3],W("#7a2f28",trim="band",t1="#c9a55a",trimW=.014),dict(colors=MED)),
"hat_coif":("Linen coif","head",8,[3],Li("#e2dac6"),dict(colors=LIN)),
"hat_veil":("Veil and wimple","head",8,[2,3],Li("#e2dac6",c2="#e8e2d2"),dict(colors=LIN)),
"hat_cloth":("Tied headcloth","head",8,[0,1,2,3],Li("#cdbf9f"),dict(colors=LIN)),
}
RIM={'felt': 1.712, 'wool': 1.708, 'phrygian': 1.708, 'straw': 1.722, 'cloth': 1.73, 'bell': 1.694, 'crested': 1.698, 'negau': 1.712, 'montefortino': 1.69, 'kettle': 1.73, 'boartusk': 1.698, 'fur': 1.716} # hair shows below the edge of these
for k,y in RIM.items():A['hat_'+k][5]['rim']=y
slot={"shirt":"alus","torso":"kuub","gambeson":"kuub","legs":"puksid","skirt":"seelik","feet":"jalad","socks":"saared","belt":"voo","head":"pea","outer":"ule","apron":"pell","neck":"kael","arms":"kaed"}
items={}
for k,(name,sl,order,eras,fab,ex) in A.items():
    e=dict(name=name,slot=sl,order=order,eras=eras,f=fab);e.update(ex);items[k]=e
fit={}
for k,e in items.items():
    fl=e.get("file",k)
    for sex in ("male","female"):
        p="%s/%s_%s.json"%(D,fl,sex)
        if os.path.exists(p):
            d=json.load(open(p))
            # The chin and the throat above the collar always stay.
            c=np.frombuffer(base64.b64decode(d["hide"]),"<i2").reshape(-1,3);c=c[c[:,1]<(1525 if sex=="male" else 1482)];d["hide"]=base64.b64encode(c.tobytes()).decode()
            fit[k+"_"+sex]=dict(hide=d["hide"],cover=d["cover"],file=fl+"_"+sex+".glb",tris=d["tris"])
civil={
"0_male":dict(kuub="buckskin furvest -",puksid="leggings loincloth",jalad="moccasin furboots",voo="hidebelt sash",pea="- hat_band hat_fur",ule="- furcape",kael="- beads amber",kaed="- bracers"),
"0_female":dict(kuub="buckskin furvest",seelik="- hideskirt",puksid="- leggings",jalad="moccasin furboots",voo="hidebelt sash",pea="- hat_band hat_fur hat_cloth",ule="- furcape",kael="beads amber -",kaed="- bracers"),
"1_male":dict(kuub="tunic_short wrap",puksid="kilt -",jalad="shoes",voo="belt sash beltknife",pea="- hat_felt hat_phrygian",ule="- cloak furcape",kael="- torc amber",kaed="- armring bracers",pell="- apron"),
"1_female":dict(kuub="blouse peplos tunic_short",seelik="skirt cordskirt -",jalad="shoes",voo="sash belt",pea="- hat_cloth hat_band",ule="- cloak shawl",kael="amber torc -",kaed="armring -",pell="- apron"),
"2_male":dict(alus="- shirt",kuub="tunic",puksid="trousers",saared="- wraps",jalad="shoes boots",voo="belt beltknife sash",pea="- hat_wool hat_hood hat_straw",ule="- cloak",kael="- torc amber",kaed="- armring",pell="- apron"),
"2_female":dict(alus="- shirt",kuub="peplos tunic",jalad="shoes boots",voo="belt sash beltknife",pea="- hat_veil hat_cloth hat_straw",ule="- cloak shawl",kael="torc amber -",kaed="- armring",pell="- linenapron apron"),
"3_male":dict(alus="shirt -",kuub="cote tunic robe",puksid="hose",jalad="shoes boots",voo="belt beltknife sash",pea="- hat_coif hat_hood hat_straw",ule="- mantle surcoat",pell="- apron"),
"3_female":dict(alus="shirt -",kuub="kirtle",jalad="shoes boots",voo="belt sash",pea="hat_veil hat_cloth hat_hood - hat_straw",ule="- mantle shawl surcoat",pell="- linenapron apron"),
}
# Team colour goes on the pieces marked with a star.
army={
"scout":"buckskin leggings moccasin sash* hat_fur beads","militia":"buckskin leggings moccasin sash* beads","stone_guard":"hidearmour leggings furboots bracers hat_band* beads",
"slinger":"furvest loincloth moccasin sash* hat_band* beads","spearman":"buckskin leggings moccasin furcape sash* hat_band*","axeman":"furvest leggings furboots bracers sash* hat_band* beads","archer":"buckskin leggings moccasin bracers sash* hat_band*",
"bronze_spearman":"tunic_short* cuirass greaves shoes hat_crested","bronze_axeman":"tunic_short* lino greaves shoes hat_bell bracers","bronze_archer":"tunic_short* shoes belt hat_felt bracers","chariot":"tunic_short* scale greaves shoes hat_boartusk armring",
"bronze_cavalry":"tunic* trousers shoes lino hat_montefortino","infantry":"tunic* trousers wraps shoes mailshirt belt hat_negau","cavalry":"tunic* trousers boots mailshirt belt cloak* hat_montefortino","iron_archer":"tunic* trousers wraps shoes beltknife hat_wool","javelinman":"tunic* trousers shoes belt hat_spangen","battering_ram":"tunic* trousers wraps shoes belt hat_wool","siege_tower":"tunic* trousers wraps shoes belt hat_hood",
"knight":"gambeson hauberk chausses boots surcoat* belt hat_great","heavy_cavalry":"gambeson hauberk coatplates* platelegs boots spaulders hat_bascinet","man_at_arms":"gambeson mailshirt hose boots surcoat* belt hat_nasal","halberdier":"gambeson* hose boots belt hat_mailcoif hat_kettle","crossbowman":"gambeson* hose shoes beltknife hat_kettle","catapult":"tunic* hose shoes belt hat_hood"}
# What the armoury offers for each unit slot.
wear={"0":dict(torso="buckskin furvest",armor="- hidearmour",legs="leggings loincloth",feet="moccasin furboots",head="- hat_band hat_fur",outer="- furcape",belt="sash hidebelt",arms="- bracers",neck="- beads amber"),
"1":dict(torso="tunic_short wrap",armor="- lino scale cuirass",socks="- greaves",legs="- kilt",feet="shoes",head="- hat_felt hat_boartusk hat_bell hat_crested hat_corinthian",outer="- cloak",belt="belt sash",arms="- bracers armring",neck="- torc"),
"2":dict(torso="tunic",armor="- lino cuirass scale lamellar mailshirt",legs="trousers",socks="- wraps greaves",feet="shoes boots",head="- hat_wool hat_negau hat_montefortino hat_spangen hat_corinthian",outer="- cloak",belt="belt beltknife sash",arms="- bracers",neck="- torc"),
"3":dict(torso="tunic gambeson",armor="- mailshirt hauberk lamellar coatplates",legs="hose",socks="- chausses platelegs",feet="shoes boots",coif="- hat_mailcoif",head="- hat_coif hat_hood hat_kettle hat_nasal hat_spangen hat_great hat_bascinet",outer="- surcoat mantle",armarm="- spaulders",belt="belt beltknife sash")}
# Old cuts in saves and issued clothing lots -> their successors.
legacy={"stone_hide_jerkin":"buckskin","stone_hide_trousers":"leggings","stone_fur_mantle":"furcape","stone_hide_belt":"hidebelt","stone_fur_boots":"furboots","stone_fur_cape":"furcape","stone_fur_hood":"hat_fur","stone_fur_vest":"furvest","stone_hide_leggings":"leggings","stone_hide_loincloth":"loincloth","stone_hide_tunic":"buckskin","stone_moccasins":"moccasin","mil_hide_armor":"hidearmour",
"bronze_belt":"belt","bronze_felt_cap":"hat_felt","bronze_kilt":"kilt","bronze_leather_shoes":"shoes","iron_belt_knife":"beltknife","iron_cloak_brooch":"cloak","iron_linen_shirt":"shirt","iron_pastlad":"shoes","iron_wool_cap":"hat_wool","iron_wool_trousers":"trousers","mhc_viking_boots":"boots","mhc_viking_pants":"trousers","mhc_viking_tunic":"tunic",
"med_apron":"linenapron","med_belt_pouch":"belt","med_boots":"boots","med_headcloth":"hat_cloth","med_hood":"hat_hood","med_kirtle_striped":"kirtle","med_linen_chemise":"shirt","med_linen_shirt":"shirt","med_long_robe":"robe","med_short_cote":"tunic","med_sideless_gown":"surcoat","med_surcoat":"surcoat","med_turnshoes":"shoes","med_wool_cote":"cote","med_wool_hose":"hose","med_wool_kirtle":"kirtle","med_wool_mantle":"mantle","work_leather_apron":"apron","work_straw_hat":"hat_straw",
"mil_bronze_cuirass":"cuirass","mil_bronze_helmet":"hat_bell","mil_gambeson":"gambeson","mil_great_helm":"hat_great","mil_iron_riveted_helm":"hat_spangen","mil_kettle_hat":"hat_kettle","mil_leather_cuirass":"lino","mil_mail_coif":"hat_mailcoif","mil_mail_hauberk":"hauberk","mil_mail_shirt":"mailshirt","mil_negau_bronze":"hat_negau","mil_plate_legs":"platelegs","mil_plate_cuirass":"coatplates","mil_spangenhelm":"hat_spangen","mil_team_sash":"sash","mil_team_surcoat":"surcoat","mil_team_tunic":"tunic"}
json.dump(dict(items=items,fit=fit,civil=civil,army=army,wear=wear,legacy=legacy,slot=slot),open(os.path.join(os.path.dirname(os.path.abspath(__file__)),"../../../data/attire.json"),"w"),ensure_ascii=False,separators=(",",":"))
miss=[k for k in items if not any(k+"_"+s in fit for s in ("male","female"))];print(len(items),"items",len(fit),"cuts; missing:",miss)
