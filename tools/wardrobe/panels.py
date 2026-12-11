"""Paint reusable front-piece masks. Red is recess, green facing, blue hardware.
All silhouettes share this single linear mask atlas and retain their chosen dye.
"""
from pathlib import Path
from PIL import Image, ImageDraw

STYLES = ["plain","tunic","gown","doublet","waistcoat","workcoat","shirt","knit",
          "jeans","apron","belt","laced_boot","brogue","surcoat","buffcoat","greatcoat",
          "gambeson","breastplate","great_helm","visored_cap","shako","carrier","hard_hat",
          "hi_vis","hoodie"]
SIZE=256
SHADE=(190,0,0)
FAC=(80,215,0)
THREAD=(30,98,0)
BRASS=(30,0,225)

def panel(name):
    img=Image.new("RGB",(SIZE,SIZE))
    d=ImageDraw.Draw(img)
    def line(points,color=SHADE,w=4):
        d.line(points,fill=color,width=w,joint="curve")
    def edge(points):
        line(points,SHADE,5);line(points,THREAD,2)
    def buttons(x,ys,metal=True,r=3):
        for y in ys:
            d.ellipse((x-r-1,y-r,x+r+1,y+r+2),fill=SHADE)
            d.ellipse((x-r,y-r,x+r,y+r),fill=BRASS if metal else THREAD)
    def pockets(y,large=False):
        for x in (74,182):
            w=25 if large else 16
            edge([(x-w,y),(x-w+2,y+26),(x,y+32),(x+w-2,y+26),(x+w,y)])
            line([(x-w-2,y),(x+w+2,y)],FAC,5)
    def collar():
        for sign in (-1,1):
            p=[(128,38),(128+sign*24,9),(128+sign*40,24),(128+sign*13,57)]
            d.polygon(p,fill=FAC);line([p[1],p[2],p[3]],SHADE,2)
    if name in ["tunic","gown","surcoat"]:
        edge([(64,2),(81,16),(101,28),(125,34),(150,28),(176,15),(192,2)])
        edge([(125,34),(128,58),(133,34)])
        for y in [233,242]:line([(0,y),(255,y)],THREAD,3)
        if name=="gown":
            for y in range(40,100,10):line([(117,y),(137,y+8),(119,y+14)],THREAD,2)
        if name=="surcoat":
            p=[(108,70),(145,70),(142,92),(127,110),(113,93)]
            d.polygon(p,fill=FAC);line(p+[p[0]],SHADE,2)
            line([(126,74),(126,102)],BRASS,3);line([(117,83),(137,83)],BRASS,3)
    if name in ["doublet","waistcoat","workcoat","shirt","buffcoat","greatcoat","hoodie"]:
        collar();edge([(128,37),(127,242)])
        if name=="doublet":
            buttons(133,range(40,190,12));line([(0,193),(255,193)],FAC,8)
            for x in range(28,249,28):edge([(x,198),(x-4,252)])
        if name=="waistcoat":
            line([(77,0),(128,98),(180,0)],FAC,8);buttons(136,range(105,220,18))
            for x in (68,167):line([(x,172),(x+31,167)],FAC,5)
        if name=="shirt":buttons(134,range(53,195,27),False,2)
        if name in ["greatcoat","buffcoat"]:
            for x in [104,150]:buttons(x,range(46,195,23))
            edge([(59,216),(94,189)]);edge([(194,216),(161,189)])
            line([(37,21),(74,33)],FAC,7);line([(219,21),(181,33)],FAC,7)
        if name=="workcoat":pockets(94,True);buttons(134,range(50,210,27),False)
        if name=="hoodie":
            edge([(94,10),(120,53),(142,52),(165,11)])
            line([(113,44),(107,76)],THREAD,3);line([(145,44),(149,78)],THREAD,3)
            edge([(71,218),(86,182),(112,179)]);edge([(185,218),(170,182),(144,179)])
    if name=="knit":
        for y in range(18,51,10):
            for x in range(0,256,26):line([(x,y),(x+7,y-4),(x+13,y),(x+20,y+4),(x+26,y)],THREAD,3)
    if name=="jeans":
        line([(5,13),(252,13)],FAC,7);edge([(127,17),(133,42),(127,58)])
        edge([(37,17),(48,42),(82,46)]);edge([(219,17),(208,42),(173,46)])
        buttons(125,[13]);buttons(79,[45],True,2);buttons(176,[45],True,2)
        for x in (56,195):line([(x,9),(x+2,24)],THREAD,4)
    if name=="apron":
        edge([(51,0),(68,36),(186,36),(203,0)]);pockets(136,True)
        edge([(31,222),(37,247),(221,247),(227,222)])
    if name=="belt":
        d.rounded_rectangle((117,5,139,36),radius=4,outline=BRASS,width=4)
        line([(127,21),(140,21)],BRASS,3)
    if name in ["laced_boot","brogue"]:
        for x in (76,181):
            edge([(x-14,38),(x-9,189)]);edge([(x+14,38),(x+9,189)])
            for y in range(50,166,19):
                line([(x-9,y),(x+9,y+13)],THREAD,3);line([(x+9,y),(x-9,y+13)],THREAD,3)
    if name=="gambeson":
        for x in range(-255,490,20):
            line([(x,0),(x+185,255)],THREAD,3);line([(x,0),(x-185,255)],THREAD,3)
        edge([(128,12),(128,243)])
    if name=="breastplate":
        edge([(50,9),(77,64),(97,71),(128,67),(159,71),(181,64),(206,9)])
        for y in (170,193,215):
            edge([(40,y-12),(79,y),(128,y+7),(177,y),(216,y-12)])
        for x in (56,199):buttons(x,[36,154,183,206],True,3)
    if name in ["great_helm","visored_cap","hard_hat"]:
        band=120 if name=="great_helm" else 191
        line([(40,band),(216,band)],FAC,12)
        for x in range(62,202,18):buttons(x,[band],True,2)
        if name=="great_helm":
            for x in (95,147):
                d.rounded_rectangle((x-17,102,x+17,111),radius=3,fill=(255,0,0))
            line([(128,4),(128,171)],FAC,7)
            for x in range(84,174,11):
                for y in range(138,180,12):d.ellipse((x,y,x+4,y+4),fill=(255,0,0))
        else:
            for x in (94,162):edge([(117 if x<128 else 139,9),(x,66),(x,151)])
    if name=="shako":
        d.ellipse((105,81,151,145),fill=FAC);d.ellipse((112,89,144,135),outline=BRASS,width=4)
        line([(45,198),(211,198)],FAC,12)
    if name=="carrier":
        edge([(61,30),(81,64),(175,64),(196,30)])
        for y in [92,111,130,148]:line([(68,y),(186,y)],FAC,6)
        for x in [84,126,168]:
            d.rounded_rectangle((x-17,158,x+17,222),radius=5,outline=SHADE,width=4)
            line([(x-15,166),(x+15,166)],FAC,6)
    if name=="hi_vis":
        for x in (77,178):line([(x,7),(x-4,163)],(10,250,0),12)
        for y in (164,202):line([(0,y),(255,y)],(10,255,0),13)
    return img

def style(k,slot):
    if k=="mil_crossbelts":return "plain"
    if k=="work_hi_vis_vest":return "hi_vis"
    if k in ["mil_great_helm","mil_spangenhelm"]:return "great_helm"
    if k=="work_hard_hat":return "hard_hat"
    if k=="mil_plate_carrier":return "carrier"
    if k=="mil_gambeson":return "gambeson"
    if k in ["mil_shako","mil_kepi"]:return "shako"
    if k=="mil_team_surcoat":return "surcoat"
    if slot in ["cuirass","armarm"]:return "breastplate"
    if "helm" in k or k in ["mil_morion","mil_kettle_hat"]:return "visored_cap"
    if "waistcoat" in k or "jerkin" in k:return "waistcoat"
    if "doublet" in k or "bodice" in k:return "doublet"
    if "hoodie" in k:return "hoodie"
    if "sweater" in k or "cardigan" in k:return "knit"
    if k=="mil_team_coat" or "greatcoat" in k:return "greatcoat"
    if "coat" in k or "jacket" in k:return "workcoat"
    if "kirtle" in k or "gown" in k:return "gown"
    if "jeans" in k or "chinos" in k or "camo_trousers" in k:return "jeans"
    if slot=="apron":return "apron"
    if slot=="belt" and "sash" not in k:return "belt"
    if "boot" in k or "sneaker" in k:return "laced_boot"
    if slot=="shirt":return "shirt" if k.startswith(("ind_","mod_")) else "tunic"
    if slot=="torso":return "tunic"
    return "plain"

def save():
    tile=160
    atlas=Image.new("RGB",(tile*5,tile*5))
    for i,name in enumerate(STYLES):
        atlas.paste(panel(name).resize((tile,tile),Image.Resampling.LANCZOS),(i%5*tile,i//5*tile))
    atlas.save(Path("assets/people/hc/tailor/fitted/cut_details.png"),optimize=True)

if __name__=="__main__":save()
