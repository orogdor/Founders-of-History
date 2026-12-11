"""Paint the game's HC UV islands. Positions are in the original 1024px atlas.

The source art supplies identity, lips and anatomical boundaries. Broad value
planes and tapered strokes are painted into the texture so they survive a
camera turn, skeletal animation, a different complexion and hardware mipmaps.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path("assets/painted/people")
SIZE = 1024


def bezier(points, steps=32):
    p = np.asarray(points, dtype=float)
    t = np.linspace(0.0, 1.0, steps)[:, None]
    return (1-t)**3*p[0]+3*(1-t)**2*t*p[1]+3*(1-t)*t*t*p[2]+t**3*p[3]


def ribbon(draw, points, width, colour, taper=.18):
    """Fill a single pointed brush mark with a slightly broader belly."""
    spine = bezier(points)
    tangent = np.gradient(spine, axis=0)
    normal = np.column_stack((-tangent[:, 1], tangent[:, 0]))
    normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), .001)
    t = np.linspace(0, 1, len(spine))
    radius = width*.5*(taper + (1.-taper)*np.sin(np.pi*t)**.73)
    sides = normal * radius[:, None]
    draw.polygon([tuple(pt) for pt in np.vstack((spine+sides, (spine-sides)[::-1]))], fill=colour)


def source_wash(im):
    # Edge-preserving washes leave eyes, collarbones, joints and fingers legible.
    sm = np.asarray(Image.fromarray(im).filter(ImageFilter.MedianFilter(5)),dtype=float)/255.
    value = sm@np.array([.299,.587,.114])
    steps = np.round(value*15.)/15.
    tone = np.maximum(value*.67+steps*.33, .01)
    out = sm * (tone / np.maximum(value,.01))[:, :, None]
    shadow = np.clip((.56-value)/.42, 0, 1)[:, :, None]
    light = np.clip((value-.54)/.40, 0, 1)[:, :, None]
    out *= 1. + shadow*np.array([.005,-.065,.105]) + light*np.array([.045,.014,-.02])
    return np.uint8(np.clip(out*255.,0,255))


def face_paint(sex):
    source = np.asarray(Image.open(ROOT/f"skin_{sex}.webp").convert("RGB"))
    from skin_planes import body_wash
    canvas = Image.fromarray(body_wash(source_wash(source), sex)).convert("RGBA")
    # The two original heads have separate UV unwraps. Measure each eye and
    # mouth on its own island before placing the brow, cheeks and philtrum.
    centre, eye_y = (189.5,179.) if sex=="male" else (188.5,178.)
    eye_x = 48. if sex=="male" else 53.
    rng = np.random.default_rng(1160 if sex=="male" else 1780)
    def layer():
        film = Image.new("RGBA", canvas.size)
        return film, ImageDraw.Draw(film)
    def finish(film):
        canvas.alpha_composite(film)
    def stroke(draw, p, w, col, side=1):
        ribbon(draw, [(centre+side*x,eye_y+y) for x,y in p],w,col)
    # Large wedges follow face planes. Keep the centre of the cheek warm
    # and reflect a little cool colour into the planes turned under the jaw.
    for side in (-1,1):
        film, d = layer()
        def poly(points, colour):
            d.polygon([(centre+side*x,eye_y+y) for x,y in points], fill=colour)
        poly([(24,30),(57,13),(99,11),(127,27),(104,40),(68,41)],(250,177,113,63))
        poly([(57,44),(107,30),(133,25),(124,64),(85,79),(47,85),(52,65)],(145,71,68,33))
        poly([(63,88),(110,65),(143,46),(126,89),(80,121),(28,141),(34,125)],(119,75,92,42))
        poly([(17,-30),(48,-54),(88,-59),(82,-47),(39,-27)],(252,193,119,42))
        poly([(8,-34),(18,-67),(43,-82),(67,-77),(45,-62),(27,-54)],(255,209,139,28))
        finish(film)
        film,d=layer()
        stroke(d,[(16,-9),(30,-21),(eye_x+10,-22),(eye_x+26,-13)],7,(107,58,51,106),side)
        stroke(d,[(25,-18),(38,-27),(57,-26),(69,-20)],3.8,(252,198,134,107),side)
        stroke(d,[(25,1),(32,-9),(eye_x+8,-10),(eye_x+20,-1)],3.8,(66,42,49,126),side)
        stroke(d,[(31,7),(39,15),(eye_x+11,15),(eye_x+20,7)],3.5,(255,190,126,94),side)
        stroke(d,[(10,-7),(8,9),(10,32),(13,42)],6,(113,62,54,76),side)
        stroke(d,[(20,50),(20,59),(14,63),(9,60)],3.4,(111,49,49,116),side)
        stroke(d,[(37,40),(61,28),(83,27),(99,28)],6,(255,196,137,80),side)
        stroke(d,[(52,46),(71,41),(86,40),(100,38)],4,(234,157,113,73),side)
        stroke(d,[(26,66),(33,68),(39,77),(43,81)],3.4,(157,76,69,66),side)
        stroke(d,[(35,106),(56,106),(78,98),(100,84)],6,(208,127,99,58),side)
        for j in range(7):
            x=rng.uniform(47.,108.);y=rng.uniform(22.,56.)
            stroke(d,[(x,y),(x+3,y-1),(x+7,y-3),(x+11,y-3)],rng.uniform(1.,2.8),(255,193,138,41),side)
        finish(film)
    film,d=layer()
    stroke(d,[(-3,0),(0,14),(0,34),(-1,43)],6,(255,204,142,107))
    stroke(d,[(-9,48),(-5,45),(4,45),(9,48)],5,(255,195,132,100))
    stroke(d,[(-27,93),(-18,83),(-5,86),(0,87)],3,(96,48,53,112))
    stroke(d,[(0,87),(7,85),(16,87),(29,92)],3,(103,47,51,108))
    stroke(d,[(-16,96),(-4,101),(6,100),(17,95)],4.7,(247,157,117,129))
    stroke(d,[(-16,117),(-9,113),(5,112),(16,116)],6,(248,181,125,62))
    finish(film)
    canvas.convert("RGB").save(ROOT/f"illustrated_skin_{sex}.webp",quality=95,method=6)


if __name__=="__main__":
    for sex in ("male","female"):
        face_paint(sex)
