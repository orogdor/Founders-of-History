"""Stage one GLB per game animal outside the asset tree. No network unless --generate."""
import argparse
import json
import shutil
import struct
import tempfile
from pathlib import Path

SPACE = "Upsampler/trellis-2"


def inspect_glb(path):
    with path.open("rb") as stream:
        magic, version, size, length, kind = struct.unpack("<4sIIII", stream.read(20))
        if (magic, version, size, kind) != (b"glTF", 2, path.stat().st_size, 0x4E4F534A) or length > size-20:
            raise ValueError(f"{path}: invalid GLB header")
        doc = json.loads(stream.read(length))
        body, chunk = struct.unpack("<II", stream.read(8))
        if chunk != 0x004E4942 or body + stream.tell() != size:
            raise ValueError(f"{path}: incomplete binary chunk")
    if any("uri" in entry for key in ("images", "buffers") for entry in doc.get(key, [])):
        raise ValueError(f"{path}: expected self-contained model")
    triangles = 0
    textured = False
    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            pos = primitive["attributes"]["POSITION"]
            count = doc["accessors"][primitive.get("indices", pos)]["count"]
            if primitive.get("mode", 4) != 4 or count % 3:
                raise ValueError(f"{path}: expected triangles")
            triangles += count // 3
            if "material" in primitive:
                pbr = doc["materials"][primitive["material"]].get("pbrMetallicRoughness", {})
                textured |= "baseColorTexture" in pbr and "TEXCOORD_0" in primitive["attributes"]
    if not triangles or not textured or not doc.get("images"):
        raise ValueError(f"{path}: missing mesh, UVs or embedded colour texture")
    return {"triangles": triangles, "bytes": size, "skins": len(doc.get("skins", [])),
            "clips": len(doc.get("animations", []))}


def connect():
    from gradio_client import Client
    from huggingface_hub import get_token
    client = Client(SPACE, token=get_token())
    endpoints = client.view_api(return_format="dict", print_info=False)["named_endpoints"]
    params = endpoints["/image_to_glb"]["parameters"]
    keys = {item["parameter_name"] for item in params}
    options = dict(image=None, resolution="1024", texture_size=2048, decimation_target=24000, seed=42)
    required = {item["parameter_name"] for item in params if not item.get("parameter_has_default")}
    if not {"image", "decimation_target"} <= keys or required - options.keys():
        raise ValueError(f"Check changed endpoint before uploading: {params}")
    return client, {k: v for k, v in options.items() if k in keys}


def generate(connection, image, target):
    from gradio_client import handle_file
    client, options = connection
    result = client.predict(**dict(options, image=handle_file(str(image))), api_name="/image_to_glb")
    results = result if isinstance(result, (tuple, list)) else (result,)
    for value in results:
        if isinstance(value, dict):
            value = value.get("path")
        if isinstance(value, str) and value.lower().endswith(".glb") and Path(value).is_file():
            metrics = inspect_glb(Path(value))
            with tempfile.TemporaryDirectory(dir=target.parent) as temp:
                staged = Path(temp) / target.name
                shutil.copyfile(value, staged)
                staged.replace(target)
            return metrics
    raise RuntimeError("The Space returned no downloadable GLB. Batch stopped.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("ids", nargs="*", help="By default inspect all. Select IDs or 'all' for generation.")
    parser.add_argument("--generate", action="store_true", help="Upload selected PNGs to the public Space")
    args = parser.parse_args()
    if args.generate and not args.ids:
        parser.error("Choose explicit animal IDs or 'all' to upload")
    folder = args.folder
    models = folder / "staging"
    data = json.loads((folder / "references.json").read_text(encoding="utf-8"))
    ids = {x["id"] for x in data}
    selected = ids if not args.ids or args.ids == ["all"] else set(args.ids)
    if selected - ids:
        parser.error(f"Unknown IDs: {selected - ids}")
    connection = None
    for entry in data:
        name = entry["id"]
        if name not in selected:
            continue
        if not name.replace("_", "").isalnum() or entry["image"] != name + ".png":
            raise ValueError("Unexpected filename")
        image = folder / entry["image"]
        if image.is_symlink() or image.read_bytes()[:8] != b"\x89PNG\r\n\x1a\n":
            raise ValueError(f"Missing source PNG: {image}")
        target = models / (name + ".glb")
        if target.exists():
            print(name, "existing", inspect_glb(target))
        elif args.generate:
            if connection is None:
                connection = connect()
            models.mkdir(exist_ok=True)
            metrics = generate(connection, image, target)
            print(name, "staged for rigging and visual review", metrics, flush=True)
        else:
            print(name, "reference ready", "preserve skeleton" if entry["rigged"] else "check shader motion")


if __name__ == "__main__":
    main()
