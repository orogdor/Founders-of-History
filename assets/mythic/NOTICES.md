# Mythic creature asset provenance

This package contains 55 rigged detail models, 55 static overview models and 55 in-engine portraits for eleven species. Five appearances per species are selected deterministically and persist in saves.

The final appearances use **23 visually reviewed Hugging Face source meshes**. Some appearances have separate generated sources; others use locally authored changes to proportions, coloration and materials. These are not 55 independent successful text-to-3D generations. Rejected anatomy experiments are not included.

Reference images were generated with `mcp-tools/Qwen-Image-Fast`, using Qwen-Image and the LightX2V 8-step V1.1 adapter. Meshes were generated with `prithivMLmods/TRELLIS.2-Text-to-3D`, using TRELLIS.2-4B. Blender was used locally for mesh cleanup, texture padding, sizing, variants, skeletons, skinning, animation curves and overview meshes. The attempted hosted RigAnything service failed; it did not supply the shipped animations. Hosted generation stopped when its GPU quota was exhausted.

`provenance.json` records per-file SHA-256 hashes, reviewed source hashes, recorded generation requests, triangle counts, skeletons and animation lists. A null request means the original request record was not retained; no seed or URL is invented for it. Source generator outputs and rejected experiments are not needed at runtime and are not bundled here.

Upstream software/model notices, checked on 2026-12-02:

- [Microsoft TRELLIS.2](https://huggingface.co/microsoft/TRELLIS.2-4B): MIT. License copy: `licenses/TRELLIS.2-MIT.txt`.
- [Qwen-Image](https://huggingface.co/Qwen/Qwen-Image): Apache-2.0. License copy: `licenses/Qwen-Image-Apache-2.0.txt`.
- [Qwen-Image-Lightning](https://huggingface.co/lightx2v/Qwen-Image-Lightning): Apache-2.0, using the same standard license text.
- [TRELLIS.2 hosted wrapper](https://huggingface.co/spaces/prithivMLmods/TRELLIS.2-Text-to-3D): its published repository metadata declares Apache-2.0.

Model weights, inference code and hosted-service code are not redistributed. The licenses above describe the upstream components; they are not a claim that generated artwork automatically inherits a model-weight license. No third-party character design was requested. Local runtime and authoring changes follow the project's own licensing terms.

Each GLB embeds its material textures. Its checked-in Godot `.import` settings embed Basis Universal textures in the imported scene, avoiding dependencies on extracted temporary image files. `tools/mythic_assets/` contains the local authoring scripts.

## Orcs, goblins and trolls (December 2026)

`people/`, `gear/`, `tools/` and `village/` are the project's own work, made with `tools/mythic_assets`. The bodies are reshaped from Quaternius' *Universal Base Characters* and the heads from the MakeHuman/MPFB2 base (both CC0, see `assets/people/ALLIKAD.md`). Part of the clothes are the project's own historical pieces (`assets/heritage/attire`) fitted to the new bodies. The generated orc, goblin and troll models described above remain only as a fallback.
