"""Blender 4.3 batch authoring. Run from a clean Blender background session."""

import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
import wildlife
from sculpt import Sculpt


def build():
    args = sys.argv[sys.argv.index("--") + 1 :]
    out = Path(args[0]).resolve()
    glb = out / "glb"
    glb.mkdir(exist_ok=True, parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.edit.use_global_undo = False
    bpy.context.preferences.filepaths.save_version = 0
    mat = bpy.data.materials.new("Gouache")
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = 0.84
    attr = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Pigment"
    attr.location = (-340, 120)
    mat.node_tree.links.new(attr.outputs["Color"], shader.inputs["Base Color"])
    models = [(name, False, wildlife.sculpt) for name in wildlife.PALETTES]
    if "animals" not in args:
        import landscape

        models.extend((k, far, landscape.sculpt) for far in [False, True] for k in landscape.KINDS)
    for i, (name, far, sculpt) in enumerate(models):
        if "scenery" in args and i < 18:
            continue
        model = Sculpt(name, far)
        sculpt(model)
        obj = model.build(mat)
        slug = name.replace(" ", "_") + ("_far" if far else "")
        obj.name = slug
        obj.data.name = slug
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        assert not obj.data.validate(), slug
        res = bpy.ops.export_scene.gltf(
            filepath=str(glb / (slug + ".glb")),
            export_format="GLB",
            use_selection=True,
            export_animations=False,
            export_cameras=False,
            export_lights=False,
            export_vertex_color="ACTIVE",
            export_materials="EXPORT",
            export_yup=True,
        )
        assert "FINISHED" in res, slug
        obj.select_set(False)
        obj.location = ((i % 6 - 2.5) * 2.6, (4 - i // 6) * 2.15, 0)
        print("Built", slug, len(obj.data.polygons), flush=True)
    for space in bpy.context.screen.areas:
        if space.type == "VIEW_3D":
            space.spaces.active.shading.color_type = "VERTEX"
            space.spaces.active.shading.show_cavity = True
            space.spaces.active.overlay.show_overlays = False
            space.spaces.active.region_3d.view_distance = 21
    bpy.ops.wm.save_as_mainfile(filepath=str(out / "Living_Atlas.blend"), compress=True)


build()
