"""Generate reusable, contact-safe animation layers from the game's own keyframes."""
import argparse
import json
import os
import struct
import time
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np
import torch
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation
from kimodo import load_model
from kimodo.constraints import FullBodyConstraintSet

MODEL = "kimodo-soma-rp-v1.2"


def no_text(prompts):
    # Kimodo zeroes both features and lengths for empty prompts. No LLM required.
    assert not any(prompts)
    return torch.zeros(len(prompts), 1, 4096), [0] * len(prompts)


def unit(x):
    return x / np.maximum(np.linalg.norm(x, axis=-1, keepdims=True), 1e-6)


def apply(rot, vec):
    return np.einsum("nij,nj->ni", rot, vec)


def soma_guide(clip, neutral):
    """Match limb directions to SOMA lengths. Both skeletons face +Z."""
    frames = np.asarray(clip["frames"])
    n = len(frames)
    trunk = frames[:, :21].reshape(n, 3, 7)
    pelvis, chest, head = [Rotation.from_quat(t[:, 3:]).as_matrix()
                           for t in trunk.transpose(1, 0, 2)]
    joints = np.zeros((n, 30, 3))
    joints[:, 0] = trunk[:, 0, :3]
    joints[:, 0, 2] += np.linspace(0, clip["stride"], n)
    limbs = frames[:, 21:].reshape(n, 2, 8, 3)
    # Match the two rigs' standing ankle levels without assuming equal hip height.
    joints[:, 0, 1] += 0.075

    def place(i, parent, rotation):
        joints[:, i] = joints[:, parent] + rotation @ (neutral[i] - neutral[parent])

    def along(i, parent, delta):
        length = np.linalg.norm(neutral[i] - neutral[parent])
        joints[:, i] = joints[:, parent] + unit(delta) * length

    for i, rot in enumerate([pelvis, pelvis, chest, chest, chest, head], 1):
        place(i, i-1, rot)
    for i in [7, 8, 9]:
        place(i, 6, head)
    for side, arm, leg in [(0, 11, 22), (1, 17, 26)]:
        chain = limbs[:, side]
        place(arm-1, 3, chest)
        place(arm, arm-1, chest)
        for k in (1, 2):
            along(arm+k, arm+k-1, chain[:, k] - chain[:, k-1])
        for k in (3, 4):
            along(arm+k, arm+2, chain[:, 3] - chain[:, 2])
        place(leg, 0, pelvis)
        for k in (1, 2, 3):
            along(leg+k, leg+k-1, chain[:, k+4] - chain[:, k+3])
    return joints, (pelvis, chest, head)


def constraints(skeleton, clip, joints, device):
    n = len(joints)
    step = 6 if clip["stride"] or not clip["loop"] else 10
    keys = sorted({0, n-1, *range(0, n, step), *(round(t*(n-1)) for t in clip["hits"])})
    # FullBodyConstraintSet uses positions, heading and root, ignores rotations.
    return [FullBodyConstraintSet(
        skeleton, torch.tensor(keys, device=device),
        torch.tensor(joints[keys], dtype=torch.float32, device=device),
        torch.eye(3, device=device).expand(len(keys), 30, 3, 3))]


def bounded(delta, limit):
    magnitude = np.linalg.norm(delta, axis=1, keepdims=True)
    return delta * np.minimum(1, limit / np.maximum(magnitude, 1e-6))


def residuals(clip, guide, output, indices):
    """Keep authored contact points, extract model weight shift and follow-through."""
    source, original = guide
    n = len(source)
    joints = output["posed_joints"][:n, indices]
    turns = output["global_rot_mats"][:n, indices]
    generated = (turns[:, 0], turns[:, 3], turns[:, 6])
    layers = [bounded(joints[:, 0] - source[:, 0], 0.055)]
    for i, limit in enumerate([14, 17, 20]):
        def local(rot):
            return rot[i-1].transpose(0, 2, 1) @ rot[i] if i else rot[i]
        diff = local(generated) @ local(original).transpose(0, 2, 1)
        # Rotation vectors in degrees are small deltas, with no Euler wrap.
        layers.append(bounded(np.rad2deg(Rotation.from_matrix(diff).as_rotvec()), limit))
    for arm in [11, 17]:
        def wrist(pos, chest):
            return apply(chest.transpose(0, 2, 1), pos[:, arm+2] - pos[:, arm])
        layers.append(bounded(wrist(joints, generated[1]) - wrist(source, original[1]), 0.13))
    for ankle in [24, 28]:
        layers.append(bounded(joints[:, ankle] - source[:, ankle], 0.06))
    data = np.stack(layers, axis=1)
    if not np.isfinite(data).all():
        raise ValueError(f"Nonfinite output in {clip['name']}")
    if clip["loop"]:
        # Periodic smoothing includes the join itself. Keep both endpoint keys identical.
        data = gaussian_filter1d(data[:-1], 1.55, axis=0, mode="wrap")
        data = np.concatenate((data, data[:1]))
    else:
        data = gaussian_filter1d(data, 1.2, axis=0)
        fade = np.minimum(np.arange(n), np.arange(n)[::-1])
        data *= np.sin(np.minimum(fade / 4, 1) * np.pi/2)[:, None, None] ** 2
    return data.astype("<f2")


@torch.inference_mode()
def generate(args):
    device = "cuda" if torch.cuda.is_available() else "cpu"
    model = load_model(MODEL, device=device, text_encoder=no_text)
    skel = model.skeleton
    indices = skel.get_skel_slice(model.output_skeleton)
    neutral = skel.neutral_joints.cpu().numpy()
    with args.guides.open() as src:
        clips = sorted(map(json.loads, src), key=lambda c: len(c["frames"]))
    torch.manual_seed(793)
    start = time.monotonic()
    if not clips or len({c["name"] for c in clips}) != len(clips):
        raise ValueError("Expected distinct motion guides")
    # Keep the previous bake intact if generation is interrupted.
    with TemporaryDirectory(dir=args.output.parent) as temp:
        path = Path(temp) / "kimodo.bin"
        with path.open("wb") as target:
            target.write(b"KMD1")
            for i in range(0, len(clips), args.batch):
                batch = clips[i:i+args.batch]
                guides = [soma_guide(c, neutral) for c in batch]
                hints = [constraints(skel, c, g[0], device) for c, g in zip(batch, guides)]
                headings = [h[0].global_root_heading[0] for h in hints]
                result = model(
                    [""] * len(batch), [len(g[0]) for g in guides], args.steps,
                    constraint_lst=hints, cfg_type="nocfg", return_numpy=True,
                    first_heading_angle=[float(torch.atan2(h[1], h[0])) for h in headings],
                    progress_bar=lambda x: x,
                )
                for k, (clip, guide) in enumerate(zip(batch, guides)):
                    frames = residuals(clip, guide, {key: result[key][k] for key in
                                       ("posed_joints", "global_rot_mats")}, indices)
                    name = clip["name"].encode("ascii")
                    target.write(struct.pack("<IH", len(name), len(frames)))
                    target.write(name)
                    target.write(frames.tobytes())
                target.flush()
                print(i + len(batch), "/", len(clips), batch[-1]["name"], round(time.monotonic()-start, 1), flush=True)
        os.replace(path, args.output)



if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("guides", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--steps", type=int, default=8)
    parser.add_argument("--batch", type=int, default=5)
    args = parser.parse_args()
    if args.batch < 1 or not 2 <= args.steps <= 1000:
        parser.error("Use a positive batch size and between 2 and 1000 steps")
    generate(args)
