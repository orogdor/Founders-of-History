"""Bake original painted swatches into the game's colour and relief textures.

Run from a clean copy of the source assets with Python, NumPy and Pillow:
    python tools/repaint_world_textures.py --swatches assets/painted/material_sources
"""

import argparse
from concurrent.futures import ThreadPoolExecutor
from functools import lru_cache
from hashlib import blake2b
from io import BytesIO
import json
from pathlib import Path
import re
import struct

import numpy as np
from PIL import Image, ImageFilter


PROJECT = Path(__file__).resolve().parents[1]
VARIANTS = PROJECT / "assets/painted/variants"
LUMA = np.array((0.2126, 0.7152, 0.0722), dtype=np.float32)
STANDARD_SURFACES = {
    "bronze_home": {"bronze": "metal", "earth": "earth", "kiln": "brick", "linen": "linen", "matting": "weave", "plaster": "plaster", "rubble": "stone", "wood": "wood"},
    "iron_age": {"brick": "brick", "lime": "plaster", "stone": "stone", "tile": "tile"},
}
SPECIAL_STOCK = {"ecccb9e5": "weave"}
REPEAT_FAMILIES = {"reed", "wood", "stone", "plaster", "tile", "meadow", "forest", "soil", "bark", "foliage", "sand", "linen", "hide", "metal", "brick", "water", "earth", "weave"}
ATLAS_GUTTER = 16
SUPPORTED = {"image/png": "PNG", "image/jpeg": "JPEG", "image/webp": "WEBP"}


def raster(image):
    return np.asarray(image, dtype=np.float32) / 255.0


def picture(values):
    return Image.fromarray(np.uint8(np.rint(np.clip(values, 0, 1) * 255)))


def gaussian(image, radius):
    return raster(picture(image).filter(ImageFilter.GaussianBlur(radius)))


def height_from(color):
    light = color @ LUMA
    smooth = gaussian(light, 1.9)
    relief = smooth - 0.23 * (gaussian(smooth, 12) - np.median(smooth))
    low, high = np.percentile(relief, (5, 93))
    if high - low < 0.014:
        return np.full_like(relief, 0.50)
    x = np.clip((relief - low) / (high - low), 0, 1)
    return x * (0.63 + 0.37 * x * (3 - 2 * x))


def normal_from(height, strength=5.0):
    dx = (np.roll(height, 1, axis=1) - np.roll(height, -1, axis=1)) * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * strength
    normal = np.stack((dx, dy, np.ones_like(height)), axis=-1)
    return 0.5 + 0.5 * normal / np.linalg.norm(normal, axis=-1, keepdims=True)


def seed(key):
    return int.from_bytes(blake2b(key.encode(), digest_size=4).digest(), "little")


def finish_for(name):
    name = name.lower()
    if any(word in name for word in ("fresco", "frieze", "mosaic", "aspis", "shield", "spiral", "eye")):
        return None
    for material, markers in (
        ("foliage", ("leaf", "needles", "foliage")),
        ("reed", ("reed", "thatch", "straw")),
        ("weave", ("weave", "matting")),
        ("linen", ("linen", "fabric", "khaki", "canvas", "wool", "felt", "cloth", "trousers", "shawl")),
        ("hide", ("leather", "pelt", "shoe", "hide", "fur")),
        ("bark", ("bark",)),
        ("wood", ("wood", "timber", "cedar", "plank", "pine", "siding", "shingle")),
        ("plaster", ("plaster", "stucco", "lime", "concrete")),
        ("brick", ("brick", "reticulatum")),
        ("tile", ("tile", "slate")),
        ("metal", ("metal", "bronze", "castiron", "corrugation", "iron_iron", "chainmail", "_mail", "helmet", "armor")),
        ("earth", ("cutclay", "dampclay", "clayroof", "earth", "atlas-clay")),
        ("soil", ("dirt", "soil", "gravel", "ballast", "asphalt")),
        ("meadow", ("sod", "grass", "meadow")),
        ("stone", ("stone", "rubble", "basalt", "travertine", "cyclopean", "marble", "flags", "paving", "rock")),
    ):
        if any(marker in name for marker in markers):
            return material
    return None


class Painter:
    def __init__(self, swatches):
        self.swatches = swatches

    @lru_cache(maxsize=160)
    def brush(self, family, size):
        color = Image.open(self.swatches / f"{family}.webp").convert("RGB")
        relief = Image.open(self.swatches / f"{family}_height.png").convert("L")
        return tuple(raster(image.resize(size, Image.Resampling.LANCZOS)) for image in (color, relief))

    def variation(self, family, size, number):
        color, height = self.brush(family, size)
        if number == 3:
            return color, height
        rng = np.random.default_rng(seed(family) + number)
        shift = (int(rng.integers(size[1])), int(rng.integers(size[0])))
        color = np.roll(color, shift, axis=(0, 1))
        height = np.roll(height, shift, axis=(0, 1))
        if number % 2 == 0:
            color, height = color[:, ::-1], height[:, ::-1]
        gain = rng.uniform(0.935, 1.052)
        pigment = np.array((1.018, 1.0, 0.984)) if number % 3 == 0 else np.array((0.985, 1.002, 1.014))
        return np.clip(color * pigment * gain, 0, 1), height

    def repaint(self, image, family, amount):
        color = raster(image.convert("RGB"))
        luma = color @ LUMA
        smooth = gaussian(color, 0.72)
        soft_luma = smooth @ LUMA
        tiers = np.rint(soft_luma * 21.0) / 21.0
        painted = color * 0.39 + smooth * 0.61
        painted += ((tiers - soft_luma) * 0.25)[..., None]
        pigment = (0.5 - np.abs(soft_luma - 0.49)) * amount
        painted += pigment[..., None] * (smooth - soft_luma[..., None])
        cast = (np.clip(luma, 0.12, 0.88) - 0.48) * amount
        painted += cast[..., None] * np.array((0.105, 0.023, -0.099))
        if family is not None:
            brush_size = tuple(min(size, 512) for size in image.size)
            swatch = Image.open(self.swatches / f"{family}.webp").convert("L")
            grain = swatch.resize(brush_size, Image.Resampling.LANCZOS).resize(image.size, Image.Resampling.LANCZOS)
            signal = raster(grain)
            grain_detail = signal - gaussian(signal, 3.2)
            painted *= (1.0 + grain_detail * amount * 0.52)[..., None]
        return np.clip(painted, 0, 1)

    def build_family(self, job):
        family, numbers = job
        canonical = family in REPEAT_FAMILIES
        source_name = family.removeprefix("period_").removeprefix("designer_")
        atlas_path = VARIANTS / f"{family}_atlas.png"
        atlas = Image.new("RGBA", (1664, 832)) if atlas_path.exists() or family in {"sand", "bark", "foliage", "water"} else None
        for index in numbers:
            key = f"{family}_{index}"
            color_path = VARIANTS / f"{key}.png"
            height_path = VARIANTS / f"{key}_height.png"
            normal_path = VARIANTS / f"{key}_normal.png"
            if canonical:
                size = (384, 384)
                color, height = self.variation(family, size, index)
                rgba = True
            else:
                original = Image.open(color_path)
                previous_height = Image.open(height_path).convert("L")
                named_finish = SPECIAL_STOCK.get(source_name.removeprefix("stock_").split("_")[0], finish_for(source_name))
                color = self.repaint(original, named_finish, 0.72)
                derived = height_from(color)
                height = 0.69 * raster(previous_height.resize(original.size, Image.Resampling.LANCZOS)) + 0.31 * derived
                rgba = original.mode == "RGBA" and not family.startswith(("stock_", "designer_"))
            painted = picture(np.dstack((color, height)) if rgba else color)
            painted.save(color_path, compress_level=6)
            picture(height).save(height_path, compress_level=6)
            if canonical or normal_path.exists():
                normal = picture(normal_from(height, 5.6 if family in {"stone", "reed", "tile", "bark"} else 4.0))
                normal.resize((256, 256), Image.Resampling.LANCZOS).save(normal_path, compress_level=6)
            if atlas is not None:
                tile = Image.fromarray(np.pad(np.asarray(painted.convert("RGBA")), ((ATLAS_GUTTER, ATLAS_GUTTER), (ATLAS_GUTTER, ATLAS_GUTTER), (0, 0)), mode="wrap"))
                atlas.paste(tile, (index % 4 * 416, index // 4 * 416))
        if atlas is not None:
            atlas.save(atlas_path, compress_level=6)
        if canonical:
            color, _ = self.brush(family, (512, 512))
            picture(color).save(VARIANTS.parent / f"{family}.webp", quality=94)
        return len(numbers)

    def standard(self):
        for folder, materials in STANDARD_SURFACES.items():
            for path, family in materials.items():
                root = PROJECT / "assets" / folder
                color, height = self.brush(family, (512, 512))
                picture(color).save(root / f"{path}.webp", quality=95)
                picture(height).save(root / f"{path}_height.png")
                picture(normal_from(height)).save(root / f"{path}_normal.png")
        for path, name in (("grass", "meadow"), ("forest", "forest"), ("soil", "soil")):
            root = PROJECT / "assets/ground"
            color, height = self.brush(name, (512, 512))
            picture(color).save(root / f"{path}-color.webp", quality=95)
            picture(normal_from(height, 3.6)).save(root / f"{path}-normal.webp", lossless=True)
            picture(height).save(root / f"{path}-height.png")

    def encoded(self, raw, encoding, label):
        with Image.open(BytesIO(raw)) as source:
            if source.width < 8 or source.height < 8:
                return None
            family = finish_for(label)
            strength = 0.28 if re.search(r"skin|eye|hair|face", label, flags=re.I) else 0.64
            out = picture(self.repaint(source, family, strength))
            if "A" in source.getbands() or "transparency" in source.info:
                out.putalpha(source.convert("RGBA").getchannel("A"))
            rendered = BytesIO()
            save_image(out, rendered, encoding)
            return rendered.getvalue()


def save_image(image, stream, encoding):
    if encoding == "JPEG":
        image.convert("RGB").save(stream, "JPEG", quality=93, subsampling=0)
    elif encoding == "WEBP":
        image.save(stream, "WEBP", quality=92)
    else:
        image.save(stream, "PNG", compress_level=6)


def color_image_ids(scene):
    textures = scene.get("textures", [])
    color, data = set(), set()
    for material in scene.get("materials", []):
        pbr = material.get("pbrMetallicRoughness", {})
        for key, slots in (("baseColorTexture", color), ("metallicRoughnessTexture", data)):
            if key in pbr:
                slots.add(pbr[key]["index"])
        for key in ("normalTexture", "occlusionTexture", "emissiveTexture"):
            if key in material:
                data.add(material[key]["index"])

    def images(slots):
        for slot in slots:
            direct = textures[slot].get("source")
            if direct is not None:
                yield direct
            for kind in ("EXT_texture_webp", "KHR_texture_basisu"):
                derived = textures[slot].get("extensions", {}).get(kind, {}).get("source")
                if derived is not None:
                    yield derived

    return set(images(color)), set(images(data))


def glb_chunks(path):
    raw = path.read_bytes()
    version = struct.unpack_from("<I", raw, 4)[0]
    if raw[:4] != b"glTF" or version != 2:
        return None
    chunks = {}
    cursor = 12
    while cursor < len(raw):
        length, kind = struct.unpack_from("<I4s", raw, cursor)
        cursor += 8
        chunks[kind] = raw[cursor:cursor + length]
        cursor += length
    return chunks


def write_glb(path, chunks):
    packed = b"".join(struct.pack("<I4s", len(value), kind) + value for kind, value in chunks.items())
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, len(packed) + 12) + packed)


def embedded_sidecar(path, name, encoding):
    suffix = {"PNG": ".png", "WEBP": ".webp", "JPEG": ".jpg"}[encoding]
    if name:
        return path.with_name(f"{path.stem}_{name.replace(':', '_')}{suffix}")
    return None


def scan_scene(path):
    chunks = glb_chunks(path)
    scene = json.loads(chunks[b"JSON"])
    color, data = color_image_ids(scene)
    noncolor_views = {image.get("bufferView") for index, image in enumerate(scene.get("images", ())) if index not in color - data}
    external = {}
    embedded = []
    for index in color | data:
        image = scene["images"][index]
        uri = image.get("uri")
        if uri and not uri.startswith("data:"):
            file = (path.parent / uri).resolve()
            if PROJECT in file.parents and file.is_file():
                external[file] = index in color and index not in data
        elif index in color - data and "bufferView" in image and image["bufferView"] not in noncolor_views and image.get("mimeType") in SUPPORTED:
            embedded.append(index)
    return path, external, embedded


def repaint_scene(painter, path, indices):
    if not indices:
        return 0
    chunks = glb_chunks(path)
    scene = json.loads(chunks[b"JSON"])
    original = chunks[b"BIN\0"]
    replacements = {}
    for index in indices:
        image = scene["images"][index]
        view_index = image["bufferView"]
        view = scene["bufferViews"][view_index]
        offset = view.get("byteOffset", 0)
        old = original[offset:offset + view["byteLength"]]
        name = image.get("name")
        encoding = SUPPORTED[image["mimeType"]]
        color = painter.encoded(old, encoding, path.stem + " " + (name or ""))
        if color is None:
            continue
        replacements[view_index] = color
        sidecar = embedded_sidecar(path, name, encoding)
        if sidecar is not None and sidecar.exists():
            sidecar.write_bytes(color)
    if not replacements:
        return 0
    chunks[b"BIN\0"] = replace_images(scene["bufferViews"], original, replacements)
    scene["buffers"][0]["byteLength"] = len(chunks[b"BIN\0"])
    manifest = json.dumps(scene, ensure_ascii=False, separators=(",", ":")).encode()
    chunks[b"JSON"] = manifest + b" " * (-len(manifest) % 4)
    write_glb(path, chunks)
    return len(indices)


def replace_images(views, original, replacements):
    # Preserve every non-image buffer range and keep the accessor offsets valid.
    locations = sorted((view.get("byteOffset", 0), i) for i, view in enumerate(views) if view.get("buffer", 0) == 0)
    output = bytearray()
    end = 0
    shift = 0
    for offset, index in locations:
        view = views[index]
        view["byteOffset"] = offset + shift
        if index not in replacements:
            if offset < end:
                raise ValueError("Image view overlaps an unrelated GLB buffer view")
            continue
        color = replacements[index]
        length = view["byteLength"]
        if offset < end:
            raise ValueError("Image buffer views overlap")
        output.extend(original[end:offset])
        output.extend(color)
        padding = (length - len(color)) % 4
        output.extend(b"\0" * padding)
        view["byteLength"] = len(color)
        end = offset + length
        shift += len(color) + padding - length
    output.extend(original[end:])
    return bytes(output)


def embedded_assets(painter, threads):
    top = PROJECT / "assets"
    scenes = sorted(p for p in top.rglob("*.glb") if p.relative_to(top).parts[0] not in {"house_designer"})
    with ThreadPoolExecutor(max_workers=threads) as pool:
        manifest = list(pool.map(scan_scene, scenes))
        allow, block = set(), set()
        for _, files, _ in manifest:
            for file, enabled in files.items():
                (allow if enabled else block).add(file)
        allow.update((top / "people/hc/outfits/textures").glob("*.jpg"))
        allow = sorted(allow - block)

        def repaint_file(file):
            encoding = {".jpg": "JPEG", ".jpeg": "JPEG", ".png": "PNG", ".webp": "WEBP"}.get(file.suffix.lower())
            if encoding is not None:
                data = painter.encoded(file.read_bytes(), encoding, file.stem)
                if data is not None:
                    file.write_bytes(data)

        list(pool.map(repaint_file, allow))
        work = [(file, images) for file, _, images in manifest if images]
        counts = list(pool.map(lambda item: repaint_scene(painter, *item), work))
    print(f"Reference colour textures: {len(allow)}. Embedded colour textures: {sum(counts)} in {sum(bool(n) for n in counts)} models.")


def add_model_normals(path):
    chunks = glb_chunks(path)
    scene = json.loads(chunks[b"JSON"])
    if b"BIN\0" not in chunks:
        return 0
    data = chunks[b"BIN\0"]
    additions = bytearray()
    normal_textures = {}
    for material in scene.get("materials", []):
        if "normalTexture" in material or material.get("alphaMode", "OPAQUE") != "OPAQUE":
            continue
        color_slot = material.get("pbrMetallicRoughness", {}).get("baseColorTexture")
        if not color_slot:
            continue
        texture = scene["textures"][color_slot["index"]]
        image_id = texture.get("source", texture.get("extensions", {}).get("EXT_texture_webp", {}).get("source"))
        if image_id is None:
            continue
        source = scene["images"][image_id]
        if re.search(r"eye|hair|brow|skin|glass", source.get("name", ""), flags=re.I):
            continue
        if image_id not in normal_textures:
            if "bufferView" not in source or source.get("mimeType") not in SUPPORTED:
                continue
            view = scene["bufferViews"][source["bufferView"]]
            offset = view.get("byteOffset", 0)
            with Image.open(BytesIO(data[offset:offset + view["byteLength"]])) as image:
                if min(image.size) < 16:
                    continue
                color = image.convert("RGB")
                color.thumbnail((192, 192), Image.Resampling.LANCZOS)
            normal = picture(normal_from(height_from(raster(color)), 1.5))
            raw = BytesIO()
            normal.save(raw, "PNG", compress_level=6)
            image_name = source.get("name") or f"painted_{image_id}"
            blob = raw.getvalue()
            scene["images"].append({"name": image_name + "_painted_normal", "mimeType": "image/png", "bufferView": len(scene["bufferViews"])})
            scene["bufferViews"].append({"buffer": 0, "byteOffset": len(data) + len(additions), "byteLength": len(blob)})
            additions.extend(blob)
            additions.extend(b"\0" * (-len(additions) % 4))
            normal_image = {"source": len(scene["images"]) - 1}
            if "sampler" in texture:
                normal_image["sampler"] = texture["sampler"]
            normal_textures[image_id] = len(scene["textures"])
            scene["textures"].append(normal_image)
        material["normalTexture"] = {"index": normal_textures[image_id], "texCoord": color_slot.get("texCoord", 0), "scale": 0.61}
    if not additions:
        return 0
    chunks[b"BIN\0"] = data + additions
    scene["buffers"][0]["byteLength"] = len(chunks[b"BIN\0"])
    manifest = json.dumps(scene, ensure_ascii=False, separators=(",", ":")).encode()
    chunks[b"JSON"] = manifest + b" " * (-len(manifest) % 4)
    write_glb(path, chunks)
    return len(normal_textures)


def extra_relief(threads):
    experience = PROJECT / "assets/people/hc/outfits/textures"
    for path in sorted(experience.glob("*.jpg")):
        color = Image.open(path).convert("RGB")
        color.thumbnail((384, 384), Image.Resampling.LANCZOS)
        height = height_from(raster(color))
        picture(height).save(path.with_name(path.stem + "_height.png"), compress_level=6)
        picture(normal_from(height, 2.3)).save(path.with_name(path.stem + "_normal.png"), compress_level=6)
    scenes = [file for group in ("house_items", "people", "world", "soldiers", "sapling-trees") for file in sorted((PROJECT / "assets" / group).rglob("*.glb"))]
    with ThreadPoolExecutor(max_workers=threads) as pool:
        count = sum(pool.map(add_model_normals, scenes))
    print(f"Material relief for {len(list(experience.glob('*.jpg')))} outfit swatches and {count} embedded surfaces.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--swatches", type=Path, required=True)
    parser.add_argument("--jobs", type=int, default=4)
    parser.add_argument("--phase", choices=("palette", "models", "relief", "all"), default="all")
    args = parser.parse_args()
    painter = Painter(args.swatches)
    if args.phase in {"palette", "all"}:
        names = {match[1] for path in VARIANTS.glob("*.png") if (match := re.fullmatch(r"(.+)_[0-7]", path.stem))}
        with ThreadPoolExecutor(max_workers=args.jobs) as pool:
            variants = sum(pool.map(painter.build_family, ((family, range(8)) for family in sorted(names | REPEAT_FAMILIES))))
        painter.standard()
        print(f"Painted colour, relief and normal map variants: {variants}.")
    if args.phase in {"models", "all"}:
        embedded_assets(painter, args.jobs)
    if args.phase in {"relief", "all"}:
        extra_relief(args.jobs)


if __name__ == "__main__":
    main()
