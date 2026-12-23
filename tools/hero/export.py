"""Export only the moving head assemblies. No light, studio or clothing data."""

import json
import struct
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from portrait import ACT, build

print(bpy.app.version, flush=True)
for who in ("Observer", "Kit"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build(who, True)
    output = Path("v3/ridge") / (who.lower() + ".glb")
    assert "FINISHED" in bpy.ops.export_scene.gltf(
        filepath=str(output.resolve()),
        export_format="GLB",
        export_yup=True,
        export_morph=True,
        export_morph_normal=True,
        export_animations=False,
        export_vertex_color="ACTIVE",
        export_all_vertex_colors=False,
        export_cameras=False,
        export_lights=False,
        export_image_format="AUTO",
        export_tangents=True,
    )
    with output.open("rb") as stream:
        assert stream.read(4) == b"glTF"
        stream.seek(12)
        length = struct.unpack("<I", stream.read(4))[0]
        assert stream.read(4) == b"JSON"
        info = json.loads(stream.read(length))
    meshes = {
        n["name"]: info["meshes"][n["mesh"]] for n in info["nodes"] if "mesh" in n
    }
    assert {"EyeA", "EyeB", "Brows", "Performance", "Sweep"} <= meshes.keys()
    for name in ("Performance", "Brows", "Whiskers"):
        if name == "Whiskers" and who == "Kit":
            continue
        expected = list(ACT) + ([] if name == "Whiskers" else ["LookUp"])
        assert meshes[name]["extras"]["targetNames"] == expected
        assert not any(meshes[name].get("weights", [])), name
    attrs = meshes["Performance"]["primitives"][0]["attributes"]
    assert "COLOR_0" in attrs and "COLOR_1" not in attrs and "TEXCOORD_0" in attrs
    print("GLB_OK", output, output.stat().st_size, flush=True)
