"""Small painted occupational props, authored about the animated right-hand grip.
Run from the project root. Each glTF batches all surfaces of one material.
"""
from pathlib import Path
import json
import struct
import numpy as np
from math import cos, sin, tau

OUT=Path("assets/people/equipment")
COLORS={"wood":"9e7447","grain":"cba270","wrap":"63442e","bronze":"b79350","iron":"636967",
        "steel":"98a4a8","edge":"ccd1ca","rope":"b4a07b","cloth":"9e6d55","dark":"354043",
        "case":"bc7639","thread":"b8a695","yarn":"865044","paper":"d8c998"}
class Prop:
    def __init__(self):self.faces={}
    def face(self,mat,*points):
        for i in range(1,len(points)-1):
            self.faces.setdefault(mat,[]).append([points[0],points[i],points[i+1]])
    def rod(self,mat,a,b,r=.014,r2=None,n=7):
        a,b=np.array(a),np.array(b);axis=b-a;axis=axis/np.linalg.norm(axis)
        x=np.cross(axis,[1.,0.,0.] if abs(axis[0])<.9 else [0.,1.,0.]);x/=np.linalg.norm(x)
        z=np.cross(axis,x)
        rings=[[a+(x*cos(i*tau/n)+z*sin(i*tau/n))*r for i in range(n)],
               [b+(x*cos(i*tau/n)+z*sin(i*tau/n))*(r if r2 is None else r2) for i in range(n)]]
        for i in range(n):
            j=(i+1)%n;self.face(mat,rings[0][i],rings[0][j],rings[1][j],rings[1][i])
        self.face(mat,*rings[0][::-1]);self.face(mat,*rings[1])
    def prism(self,mat,outline,depth,z=0):
        # Convex sections; adjacent sections may share an edge in silhouette.
        a=[(x,y,z-depth*.5) for x,y in outline];b=[(x,y,z+depth*.5) for x,y in outline]
        if sum(x*y2-x2*y for (x,y),(x2,y2) in zip(outline,outline[1:]+outline[:1]))<0:
            a=a[::-1];b=b[::-1]
        self.face(mat,*a[::-1]);self.face(mat,*b)
        for i in range(len(a)):
            j=(i+1)%len(a);self.face(mat,a[i],a[j],b[j],b[i])
    def grip(self,top,bottom=-.10):
        self.rod("wood",(0,bottom,0),(.004,top,0),.014,.012)
        for h in [-.04,-.033,-.026]:self.rod("wrap",(0,h,0),(0,h+.004,0),.015)
    def write(self,key):
        blob=bytearray();views=[];access=[];mats=[];prims=[]
        def add(vals,width):
            arr=np.array(vals,dtype="<f4").reshape(-1,width)
            views.append({"buffer":0,"byteOffset":len(blob),"byteLength":arr.nbytes});blob.extend(arr.tobytes())
            access.append({"bufferView":len(views)-1,"componentType":5126,"type":"VEC3","count":len(arr),
                           "min":arr.min(0).tolist(),"max":arr.max(0).tolist()})
            return len(access)-1
        for mat,tris in self.faces.items():
            pos=np.array(tris);norm=np.cross(pos[:,1]-pos[:,0],pos[:,2]-pos[:,0])
            keep=np.linalg.norm(norm,axis=1)>1e-10;pos=pos[keep];norm=norm[keep]
            norm=norm/np.linalg.norm(norm,axis=1)[:,None]
            hexcode=COLORS[mat];rgb=[(int(hexcode[i:i+2],16)/255)**2.2 for i in (0,2,4)]
            metal=mat in ["bronze","steel","iron","edge"]
            mats.append({"name":mat,"pbrMetallicRoughness":{"baseColorFactor":rgb+[1.],
                         "metallicFactor":.46 if metal else .0,"roughnessFactor":.46 if metal else .84}})
            prims.append({"attributes":{"POSITION":add(pos,3),"NORMAL":add(np.repeat(norm,3,axis=0),3)},"material":len(mats)-1})
        doc={"asset":{"version":"2.0"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0,"name":key}],
             "meshes":[{"name":key,"primitives":prims}],"materials":mats,"accessors":access,"bufferViews":views,"buffers":[{"byteLength":len(blob)}]}
        text=json.dumps(doc,separators=(",",":")).encode();text+=b" "*((-len(text))%4)
        (OUT/(key+".glb")).write_bytes(struct.pack("<4sIIII",b"glTF",2,28+len(text)+len(blob),len(text),0x4e4f534a)+text+struct.pack("<II",len(blob),0x004e4942)+blob)

def make(key):
    p=Prop()
    metal=next((m for m in ["bronze","iron","steel"] if key.startswith(m)), "steel")
    if key.endswith("hammer"):
        p.grip(.28)
        if key=="bronze_hammer":p.rod(metal,(-.072,.25,0),(.078,.25,0),.039,.034,8)
        else:
            p.prism(metal,[(-.095,.272),(.060,.277),(.073,.257),(.065,.223),(-.047,.225),(-.088,.243)],.055)
            p.rod("edge",(.063,.251,0),(.08,.251,0),.035,.035,8)
    elif key.endswith("axe"):
        p.grip(.38)
        outline=[(-.034,.34),(.032,.326),(.10,.305),(.15,.303),(.141,.393),(.075,.384),(-.032,.379)]
        p.prism(metal,outline,.028);p.prism("edge",[(.129,.305),(.15,.303),(.141,.393),(.125,.389)],.030)
    elif key.endswith("chisel"):
        p.rod("wood",(0,-.09,0),(0,.075,0),.025,.022)
        p.rod(metal,(0,.07,0),(0,.18,0),.016,.016,6)
        p.prism("edge",[(-.012,.17),(.012,.17),(.022,.222),(-.022,.222)],.011)
    elif key.endswith("pick"):
        p.grip(.38,-.16)
        p.prism(metal,[(-.19,.309),(-.115,.363),(-.025,.39),(.076,.384),(.186,.329),(.091,.353),(.018,.351),(-.101,.34)],.026)
    elif key.endswith("tongs"):
        for side in (-1,1):
            p.rod(metal,(side*.025,-.13,0),(-side*.045,.196,0),.008)
            p.rod(metal,(-side*.045,.196,0),(-side*.012,.243,0),.011,.005)
        p.rod("bronze",(0,.05,-.012),(0,.05,.012),.013)
    elif "sickle" in key or key=="scythe":
        top=.52 if key=="scythe" else .13;p.grip(top,-.28 if key=="scythe" else -.1)
        path=[(0,top),(.074,top+.066),(.16,top+.088),(.235,top+.058),(.285,top-.004)]
        for i in range(4):
            a,b=path[i:i+2];t=.022*(4-i)/4
            p.prism(metal,[a,b,(b[0],b[1]+t*.7),(a[0],a[1]+t)],.011)
    elif key=="pitchfork":
        p.grip(.56,-.30);p.rod(metal,(-.08,.56,0),(.08,.56,0),.012)
        for x in [-.08,-.027,.027,.08]:p.rod(metal,(x,.56,0),(x,.73,.02),.009,.003)
    elif key=="iron_fishing_net":
        p.grip(.26)
        ring=[(.13*cos(i*tau/16),.37+.13*sin(i*tau/16),0) for i in range(16)]
        for i,a in enumerate(ring):
            p.rod("wood",a,ring[(i+1)%16],.007)
            p.rod("rope",a,(a[0]*.37,.37+(a[1]-.37)*.37,-.18),.0025)
        for depth in [.35,.67,1.0]:
            ring2=[(x*(1-depth*.63),.37+(y-.37)*(1-depth*.63),-.18*depth) for x,y,z in ring]
            for i,a in enumerate(ring2):p.rod("rope",a,ring2[(i+1)%16],.0025,n=4)
    elif key=="saw_two_man" or key=="chainsaw":
        if key=="chainsaw":
            p.prism("case",[(-.09,-.045),(.10,-.04),(.11,.06),(.065,.101),(-.086,.072)],.083)
            p.rod("dark",(-.06,.07,0),(-.07,.15,0),.016);p.rod("dark",(-.07,.15,0),(.04,.14,0),.016)
        else:p.rod("wood",(0,-.07,0),(0,.10,0),.019)
        length=.52 if key=="saw_two_man" else .37
        p.prism("steel",[(.025,.005),(length,.018),(length,.055),(.03,.065)],.009)
        for i in range(int((length-.07)/.022)):
            x=.06+i*.022;p.prism("edge",[(x,.015),(x+.018,.015),(x+.013,-.009)],.008)
        if key=="saw_two_man":p.rod("wood",(length,-.056,0),(length,.1,0),.016)
    elif key=="power_drill":
        p.prism("dark",[(-.04,-.11),(.025,-.11),(.041,.045),(-.015,.06)],.044)
        p.prism("case",[(-.066,.027),(.084,.035),(.105,.068),(.076,.105),(-.066,.108)],.066)
        p.rod("steel",(.083,.068,0),(.157,.068,0),.022,.004)
    elif key=="tailor_spindle":
        p.rod("wood",(0,-.105,0),(0,.19,0),.008,.005)
        p.rod("wood",(0,-.075,0),(0,-.048,0),.042,.035)
        p.rod("yarn",(0,-.037,0),(0,.071,0),.031,.021,12)
        for y in [-.03,-.014,.003,.021,.040]:p.rod("thread",(0,y,0),(0,y+.004,0),.03-.07*y)
    elif key=="tailor_flake":
        p.prism("dark",[(-.037,-.028),(-.012,-.056),(.026,-.036),(.038,.011),(.009,.058),(-.023,.041)],.018)
        p.face("edge",(-.023,.041,.009),(.009,.058,.009),(.038,.011,.009),(.022,.010,.012))
    elif key=="tailor_bronze_edge":
        p.rod("wood",(0,-.071,0),(0,.012,0),.013,.011)
        p.prism("bronze",[(-.009,.008),(.012,.008),(.022,.081),(.007,.112),(-.008,.076)],.007)
    elif key=="tailor_spring_shears":
        bow=[(-.025,.036,0),(-.026,-.028,0),(-.018,-.054,0),(0,-.062,0),(.018,-.054,0),(.026,-.028,0),(.025,.036,0)]
        for a,b in zip(bow,bow[1:]):p.rod("iron",a,b,.005,n=6)
        for side in (-1,1):
            p.prism("iron",[(side*.025,.026),(side*.034,.052),(side*.013,.137),(side*.012,.065)],.007)
    elif key=="tailor_shears":
        for side in [-1,1]:
            ring=[(side*.024+.018*cos(i*tau/10),-.045+.03*sin(i*tau/10),0) for i in range(10)]
            for i,a in enumerate(ring):p.rod("dark",a,ring[(i+1)%10],.005,n=5)
            p.prism("steel",[(side*.024,-.016),(0,.037),(-side*.035,.12),(-side*.022,.035)],.007)
    else:return
    p.write(key)

if __name__=="__main__":
    data=json.loads(Path("data/human_outfits.json").read_text())
    for name in sorted({k for e in data["eras"] for k in e["tools"].values()}|{"tailor_spindle","tailor_shears","tailor_flake","tailor_bronze_edge","tailor_spring_shears"}):make(name)
