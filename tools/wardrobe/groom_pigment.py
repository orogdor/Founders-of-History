"""Paint coherent locks on the opaque HC hairstyles and on fitted hair cards.

Opaque pieces use their skinned bind-space shape; cards use the direction
already drawn into their licensed strand image. The original card silhouette
is retained, including the thin ends of braids, whiskers and flyaway hair.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, distance_transform_edt, map_coordinates
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from pigment_uv import surface_map
from groom_unwrap import unwrap
from fit import GLB,PEOPLE

DEST=Path("assets/painted/people/groom")
HC=PEOPLE/"hc"


def smooth(lo,hi,x):
    t=np.clip((x-lo)/(hi-lo),0,1)
    return t*t*(3.-2.*t)


def locks(xyz,normals,extent,name,style):
    x,y,z=xyz.T
    low,high=extent
    centre=(low+high)*.5
    radius=np.maximum((high-low)*.5,.001)
    h=(y-low[1])/(radius[1]*2.)
    radial=np.arctan2(x-centre[0],z-centre[2])
    if style=="coil":
        # A bun is wound around its side axis, independently of the scalp.
        ym=(y-centre[1])/radius[1];zm=(z-centre[2])/radius[2]
        rim=np.hypot(ym,zm)
        angle=np.arctan2(ym,zm)
        phase=rim*2.9+angle/(2*np.pi)*np.sign(centre[0])+.14*np.sin(angle*2.0+rim*3.)
        crest=.40+.60*np.clip(1.-abs(rim-.65),0,1)
    elif style=="fringe":
        # Each loose lock descends from its own root toward the cut tip.
        phase=(x-centre[0])/radius[0]*2.1+.63*np.sin(h*2.5+centre[0]*21.)
        phase+=.33*(z-centre[2])/radius[2]*h
        crest=.26+.74*np.exp(-((h-.58)/.30)**2)
    elif style=="beard":
        phase=radial/(2*np.pi)*15.+.57*np.sin(radial)*h+.17*np.sin(h*4.+radial)
        crest=.30+.70*np.exp(-((h-.52)/.38)**2)
    else:
        buzz=style=="cropped"
        part=.18 if "simpleparted" in name else -.21
        phase=radial/(2*np.pi)*(31 if buzz else 13)
        phase+=h*(.50 if buzz else .89)*np.sin(radial-part)+.19*np.sin(h*5.2+radial*1.6)+.14*np.sin(radial*4)
        crest=.19+.81*np.exp(-((h-(.69+.14*np.sin(radial*2)))/.31)**2)
    phase+=.15*np.sin(phase*1.21+h*2.8)
    t=phase%1.
    valley=np.exp(-((t-.18)/.12)**2)
    lock=smooth(.20,.48,t)*(1.-smooth(.61,.95,t))
    small=np.exp(-((t-.42)/.07)**2)*(.55+.45*np.cos(phase*.83+h*5.))
    soft=np.clip(.54+normals[:,1]*.19+.03*normals[:,2],.24,.85)
    if style=="cropped":
        # Broken, short strokes leave a velvet nap along the hairline.
        crop=.39+.61*smooth(-.52,.68,np.sin(h*45.+phase*2.23))
        lock*=crop*.50;valley*=crop*.46;small*=crop*.53
    value=soft+(.18*lock-.21*valley)*(.61+.39*crest)
    return np.vstack((value,(lock*.45+small*.39)*crest,valley*.55)).T


def component_faces(vertices,faces):
    _,index=np.unique(np.rint(vertices*100000).astype(int),axis=0,return_inverse=True)
    triangles=index[faces]
    edges=np.concatenate((triangles[:,[0,1]],triangles[:,[1,2]]))
    n=index.max()+1
    graph=coo_matrix((np.ones(len(edges)),(edges[:,0],edges[:,1])),shape=(n,n))
    count,labels=connected_components(graph,directed=False)
    return [faces[labels[triangles[:,0]]==i] for i in range(count)]


def brow_paint(male):
    y,x=(np.indices((128,256))+.5)/np.array([128.,256.])[:,None,None]
    lash=y>=.5
    h=(y%0.5-.025)/.45
    u=np.clip((x-.012)/.976,0,1)
    bend=.10*np.sin(u*np.pi)
    # Continuous belly, broken only at a few fine tips. The lash line
    # is narrower and follows the upper lid independently of the brow.
    middle=np.where(lash,.34,.49)+bend
    width=np.where(lash,.23,.43 if male else .39)
    width=width*(.87+.13*np.sin(np.pi*u))*(1.-.49*smooth(.70,1.,u))
    grain=.024*np.sin(u*166.+h*5.)+.014*np.sin(u*251.+h*1.1)
    alpha=1.-smooth(width*.70,width*1.24,abs(h-middle)+grain)
    alpha*=.63+.37*smooth(.0,.055,u)
    strand=.5+.5*np.cos((u*20.8+h*(.48+.38*u))*2*np.pi)
    value=np.where(lash,.37,.45+.21*strand+.08*(1.-h))
    glint=np.where(lash,.01,.25*strand*(1.-smooth(.49,.95,h)))
    depth=np.where(lash,.33,.23*(1.-strand))
    return Image.fromarray(np.uint8(np.clip(np.stack((value,glint,depth,alpha),axis=-1),0,1)*255))


def paint_solid(name):
    path=HC/("base" if name.startswith("eyebrows") else "hair")/(name+".glb")
    g=unwrap(path)
    if name.startswith("eyebrows"):
        brow_paint(name.endswith("_male")).save(DEST/(name+".png"),optimize=True)
        return
    size=512
    _,part,faces=next(g.parts())
    vertices=part["POSITION"]
    # Preserve the source UV0 for its original texture. Only our drawn
    # locks use the new distortion-controlled paint charts.
    part["TEXCOORD_0"]=part["TEXCOORD_1"]
    components=sorted(component_faces(vertices,faces),key=len,reverse=True)
    colour=np.zeros((size,size,3),np.float32)
    occupied=np.zeros((size,size),bool)
    for index,group in enumerate(components):
        points=vertices[np.unique(group)]
        extent=points.min(0),points.max(0)
        style="scalp"
        if "buzz" in name:style="cropped"
        elif "beard" in name:style="beard"
        elif "buns" in name and abs(points[:,0].mean())>.087:style="coil"
        elif index>0:style="fringe"
        pos,normal,used=surface_map(part,group,size)
        colour[used]=locks(pos[used],normal[used],extent,name,style)
        occupied|=used
    nearest=distance_transform_edt(~occupied,return_distances=False,return_indices=True)
    rgb=np.uint8(np.clip(colour[tuple(nearest)],0,1)*255)
    Image.fromarray(rgb).save(DEST/(name+".png"),optimize=True)


def strand_brush(luminance, coverage):
    """Lay tapered bristles along the locks already present in the UV chart."""
    dy, dx = np.gradient(gaussian_filter(luminance, 1.15))
    # The structure tensor gives an unsigned tangent, including at a curl
    # where a fixed top-to-bottom stroke would run straight across the lock.
    xx = gaussian_filter(dx * dx * coverage, 3.)
    yy = gaussian_filter(dy * dy * coverage, 3.)
    xy = gaussian_filter(dx * dy * coverage, 3.)
    angle = .5 * np.arctan2(2. * xy, xx - yy)
    tx, ty = -np.sin(angle), np.cos(angle)
    confidence = np.hypot(xx - yy, 2. * xy) / (xx + yy + .000012)
    random = np.random.default_rng(6259)
    ink = gaussian_filter(random.standard_normal(coverage.shape), 2.)
    y, x = np.indices(coverage.shape, dtype=np.float32)
    total, weights = ink.copy(), np.ones_like(ink)
    # Follow the local tangent in both directions. Keep a UV island's
    # pigment out of the empty space and the next lock across from it.
    for sign in (-1, 1):
        u, v = x.copy(), y.copy()
        along_x, along_y = tx * sign, ty * sign
        inside = coverage > .3
        for step in range(1, 13):
            u += 3. * along_x
            v += 3. * along_y
            point = [v, u]
            inside &= map_coordinates(coverage, point, order=1, mode="constant") > .30
            weight = (1. - step / 14.) * inside
            total += weight * map_coordinates(ink, point, order=1, mode="nearest")
            weights += weight
            next_x = map_coordinates(tx, point, order=1, mode="nearest")
            next_y = map_coordinates(ty, point, order=1, mode="nearest")
            flip = np.where(next_x * along_x + next_y * along_y < 0., -1., 1.)
            along_x, along_y = next_x * flip, next_y * flip
    stroke = total / weights
    low, high = np.quantile(stroke[coverage > .8], (.08, .92))
    return smooth(low, high, stroke), smooth(.12, .72, confidence)


def paint_card(asset):
    im=Image.open(asset).convert("RGBA")
    if max(im.size)>768:im.thumbnail((768,768),Image.Resampling.LANCZOS)
    src=np.asarray(im,dtype=float)/255.
    coverage=src[:,:,3]
    tint=src[:,:,:3]@np.array([.299,.587,.114])
    # Normalised convolution keeps transparent pixels from darkening tips.
    def wash(sigma):
        return gaussian_filter(tint*coverage,sigma)/np.maximum(.001,gaussian_filter(coverage,sigma))
    mid=wash(2.4);broad=wash(7.)
    lo,hi=np.quantile(mid[coverage>.8],[.08,.94])
    value=np.clip((mid-lo)/max(.15,hi-lo),0,1)
    value=.28+.50*value
    edge=np.clip(.28+(mid-broad)*3.2,0,1)
    glint=smooth(.52,.75,value)*smooth(.13,.60,edge)*.87
    creases=np.clip((broad-mid)*2.65+.08,0,.8)
    # Fine strands determine the direction. The broader highlight crosses
    # the fringe and would otherwise turn the brush sideways on a page cut.
    brush, direction = strand_brush(wash(.75)-wash(4.5), coverage)
    value += (brush - .5) * direction * .13
    glint += smooth(.61,.95,brush) * direction * (.09+.17*smooth(.28,.65,value))
    creases += (1.-smooth(.08,.51,brush)) * direction * .19
    rgba=np.clip(np.stack((value,glint,creases,coverage),axis=-1),0,1)
    Image.fromarray(np.uint8(rgba*255)).save(DEST/(asset.stem+".png"),optimize=True)


def eyes():
    # Keep the existing sclera and eyelid UV registration. Repaint the iris
    # ring, pupil and a single opaque catchlight at exactly its original centre.
    raw=Image.open(HC/"base/base_male_eye.png").convert("RGB")
    n=256;scale=3
    eye=raw.resize((n*scale,n*scale),Image.Resampling.BICUBIC)
    arr=np.asarray(eye,dtype=float)/255.;lum=arr@np.array([.24,.62,.14])
    y,x=(np.indices(lum.shape)+.5)/scale
    dx=x-127.65;dy=y-127.6
    r=np.hypot(dx,dy);angle=np.arctan2(dy,dx)
    white=np.clip((lum-.34)/.63,0,1)
    sclera=(np.array([.53,.28,.25])+(np.array([.90,.83,.70])-np.array([.53,.28,.25]))*white[:,:,None])
    colour=sclera.copy()
    ring=smooth(12.8,17.6,r)*(1.-smooth(23.1,26.8,r))
    ray=(.52+.48*np.cos(angle*21.+.60*np.sin(angle*7.)+.12*r))*ring
    sun=.32+.68*np.clip((dy+17.)/35.,0,1)
    amber=.25+.60*ring*sun+.13*ray
    iris=np.array([.12,.065,.044])+amber[:,:,None]*np.array([.58,.36,.15])
    iris*=1.-.33*np.exp(-((r-24.8)/1.8)**2)[:,:,None]
    pupil=1.-smooth(10.6,12.1,r)
    iris=iris*(1.-pupil[:,:,None])+np.array([.075,.046,.054])*pupil[:,:,None]
    highlight=np.clip(1.-smooth(2.,3.1,np.hypot((dx+7.)*.79,dy+7.)),0,1)
    iris=iris*(1.-highlight[:,:,None])+np.array([1.,.945,.81])*highlight[:,:,None]
    blend=(1.-smooth(26.,27.5,r))[:,:,None]
    colour=colour*(1.-blend)+iris*blend
    eye=Image.fromarray(np.uint8(np.clip(colour,0,1)*255)).resize((256,256),Image.Resampling.LANCZOS)
    eye.save(DEST/"iris.png",optimize=True)


if __name__=="__main__":
    DEST.mkdir(parents=True,exist_ok=True)
    for name in ("hair_buzzed","hair_buzzedfemale","hair_long","hair_simpleparted","hair_buns","hair_beard","eyebrows_male","eyebrows_female"):
        paint_solid(name)
    images=set()
    for path in (HC/"hair/fitted").glob("*.glb"):
        images.update((path.parent/i["uri"]).resolve() for i in GLB(path).doc.get("images",[]) if "uri" in i)
    for image in sorted(images):paint_card(image)
    eyes()
