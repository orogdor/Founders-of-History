"""Pack the project's three CC0 Norse costume paintings for their fitted meshes.

The alpha channel marks the mail panels. It describes the surface finish and
does not cut holes. Texture coordinates remain those of the original artist.
"""
from pathlib import Path
from PIL import Image, ImageDraw

ITEMS = ("mhc_viking_tunic", "mhc_viking_pants", "mhc_viking_boots")
SOURCE = Path("assets/people/textures")
TARGET = Path("assets/people/hc/tailor/fitted/costume_paint.png")

def bake():
    atlas = Image.new("RGBA", (1024, 1024), (54, 45, 37, 0))
    for index, item in enumerate(ITEMS):
        colour = Image.open(SOURCE / (item + "_albedo.png")).convert("RGB")
        colour = colour.resize((512, 512), Image.Resampling.LANCZOS)
        mask = Image.new("L", colour.size, 128)
        if item == "mhc_viking_tunic":
            # The open armholes, collar and hem on the artist's front and
            # back panels border the woven under-tunic.
            draw = ImageDraw.Draw(mask)
            outline = [(33,62),(54,53),(69,61),(82,57),(100,54),
                       (121,63),(109,88),(108,99),(120,105),
                       (119,154),(31,154),(30,104),(42,99),(42,87)]
            for offset in (0,160):
                draw.polygon([((x+offset)*512/340,y*512/340) for x,y in outline], fill=255)
        colour.putalpha(mask)
        atlas.paste(colour, ((index%2)*512,(index//2)*512))
    atlas.save(TARGET, optimize=True)

if __name__ == "__main__":
    bake()
