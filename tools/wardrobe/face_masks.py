"""Paint soft cheek, freckle and expression masks in the supplied HC UV maps."""
import numpy as np
from PIL import Image,ImageDraw,ImageFilter
from fit import GLB,PEOPLE

def gaussian(x,center,width):return np.exp(-((x-center)/width)**2)
def bake(sex):
    hc=GLB(PEOPLE/f"hc/base/base_{sex}.glb")
    parts={name:(p,f) for name,p,f in hc.parts()}
    p,faces=parts["Body"]
    eyes=parts["Eyes"][0]["POSITION"]
    eye_y=eyes[:,1].mean()
    uv=p["TEXCOORD_0"]
    pos=p["POSITION"];normal=p["NORMAL"]
    size=512
    # Rasterise UV triangles and interpolate bind-space face coordinates. Only
    # pixels on the face are touched, even where an atlas seam splits a cheek.
    masks=np.zeros((size,size,3),float)
    rng=np.random.default_rng(921)
    freckles=[(rng.uniform(-.064,.064),eye_y+rng.uniform(-.045,-.012),rng.uniform(.0008,.0020)) for _ in range(84)]
    for face in faces:
        xyz=pos[face];nr=normal[face]
        if xyz[:,1].max()<eye_y-.1 or xyz[:,1].min()>eye_y+.047 or nr[:,2].max()<.25:continue
        tri=uv[face]*size
        lo=np.maximum(np.floor(tri.min(0)).astype(int),0);hi=np.minimum(np.ceil(tri.max(0)).astype(int),size-1)
        if np.any(hi<lo):continue
        delta=np.array([tri[1]-tri[0],tri[2]-tri[0]]).T
        if abs(np.linalg.det(delta))<1e-6:continue
        xx,yy=np.meshgrid(np.arange(lo[0],hi[0]+1),np.arange(lo[1],hi[1]+1))
        bc=(np.stack([xx+.5-tri[0,0],yy+.5-tri[0,1]],axis=-1)@np.linalg.inv(delta).T)
        inside=(bc[:,:,0]>=0)&(bc[:,:,1]>=0)&(bc.sum(axis=2)<=1)
        b=np.concatenate([1-bc.sum(axis=2,keepdims=True),bc],axis=2)
        loc=b@xyz;x,y=loc[:,:,0],loc[:,:,1]
        front=np.clip(((b@nr)[:,:,2]-.18)*2,0,1)
        red=(gaussian(abs(x),.049,.030)*gaussian(y,eye_y-.031,.025)+gaussian(x,0,.014)*gaussian(y,eye_y-.018,.023)*.48)*front
        spots=np.zeros_like(red)
        for cx,cy,r in freckles:
            if x.min()-r*2<=cx<=x.max()+r*2 and y.min()-r*2<=cy<=y.max()+r*2:
                spots=np.maximum(spots,np.exp(-((x-cx)**2+(y-cy)**2)/r**2))
        creases=gaussian(abs(x),.054,.016)*gaussian(y,eye_y-.006+(abs(x)-.051)*.34,.0018)
        creases+=gaussian(abs(x),.036,.016)*gaussian(y,eye_y-.051+(abs(x)-.032)*.82,.0023)
        patch=masks[lo[1]:hi[1]+1,lo[0]:hi[0]+1]
        values=np.stack([red,spots*front,creases*front],-1)
        patch[inside]=values[inside]
    out=PEOPLE/"hc/base"/f"face_marks_{sex}.png"
    Image.fromarray(np.uint8(np.clip(masks,0,1)*255)).save(out,optimize=True)
if __name__=="__main__":
    for sex in ["male","female"]:bake(sex)
