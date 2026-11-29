"""Restore and verify the exact Godot graphics updates from base assets."""
from base64 import b64decode
from hashlib import sha256
from pathlib import Path
import argparse
import json
import os
import shutil
import struct
import subprocess
import sys
import tarfile
import tempfile


def git(repo, *args, input=None, capture=True):
    return subprocess.run(
        ["git", "-C", str(repo), *args], input=input, capture_output=capture, check=True
    ).stdout


def extract_sidecar(repo, destination, glb, index):
    raw = (repo / glb).read_bytes()
    size = struct.unpack_from("<I", raw, 12)[0]
    model = json.loads(raw[20:20 + size])
    view = model["bufferViews"][model["images"][index]["bufferView"]]
    start = 28 + size + view.get("byteOffset", 0)
    (repo / destination).write_bytes(raw[start:start + view["byteLength"]])


def rebuild(repo, payload, already_baked):
    manifest = json.loads((payload / "manifest.json").read_text())
    base = manifest["base"]
    if git(repo, "rev-parse", "HEAD").decode().strip() != base:
        raise SystemExit("The repository checkout is not at the expected base commit")
    with tempfile.TemporaryDirectory() as directory:
        staging = Path(directory)
        archive_file = staging / "changes.tar.gz"
        with archive_file.open("wb") as output:
            for item in manifest["parts"]:
                content = (payload / item["name"]).read_bytes()
                if len(content) != item["bytes"] or sha256(content).hexdigest() != item["sha256"]:
                    raise SystemExit(f"Wrong payload digest for {item['name']}")
                output.write(content)
        with tarfile.open(archive_file) as archive:
            archive.extractall(staging, filter="data")
        for revision in manifest["revisions"]:
            expected_commit = revision["commit"]
            for path in revision["supplied"]:
                target = repo / path
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(staging / expected_commit / path, target)
            if revision["bake"]:
                if not already_baked:
                    subprocess.run(
                        [sys.executable, "tools/repaint_world_textures.py", "--swatches",
                         str(repo / "assets/painted/material_sources"), "--jobs", "3"],
                        cwd=repo, env={**os.environ, "OPENBLAS_NUM_THREADS": "1"}, check=True,
                    )
                for path, (glb, index) in manifest["sidecars"].items():
                    extract_sidecar(repo, path, glb, index)
            for path in revision["removed"]:
                git(repo, "rm", "-f", "--ignore-unmatch", "--", path)
            pathspec = "\0".join(revision["changed"]).encode() + b"\0"
            git(repo, "add", "-f", "--pathspec-from-file=-", "--pathspec-file-nul", input=pathspec)
            tree = git(repo, "write-tree").decode().strip()
            if tree != revision["tree"]:
                raise SystemExit(f"Rebuilt tree differs at {expected_commit}: {tree}")
            commit = git(repo, "hash-object", "-w", "-t", "commit", "--stdin", input=b64decode(revision["raw"])).decode().strip()
            if commit != expected_commit:
                raise SystemExit(f"Unexpected commit SHA: {commit}")
            print(f"VERIFIED {commit} {tree}", flush=True)
    if manifest["head"] != manifest["revisions"][-1]["commit"]:
        raise SystemExit("The final commit is not the expected head")
    return manifest["head"]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("payload", type=Path)
    parser.add_argument("--already-baked", action="store_true")
    args = parser.parse_args()
    print("PUBLISH_HEAD", rebuild(args.source.resolve(), args.payload.resolve(), args.already_baked))


if __name__ == "__main__":
    main()
