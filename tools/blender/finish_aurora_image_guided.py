"""Paint the approved image-guided Aurora mesh without remeshing or changing UVs."""
import argparse
from collections import Counter
import json
from pathlib import Path
import sys

import bpy
import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from rebuild_aurora_review import (digest, import_mesh, mix, oval, pad_uv_edges,
                                  ramp, save_png, uv_positions)


def pixels(image):
    w, h = image.size
    data = np.empty(w * h * 4, dtype=np.float32)
    image.pixels.foreach_get(data)
    return data.reshape(h, w, 4)


def triangle_inventory(obj):
    """Ignore vertex splitting and face ordering at GLB UV seams, but keep winding."""
    mesh = obj.data
    mesh.calc_loop_triangles()
    uv = mesh.uv_layers.active.data
    inventory = Counter()
    for triangle in mesh.loop_triangles:
        corners = []
        for loop_id in triangle.loops:
            point = obj.matrix_world @ mesh.vertices[mesh.loops[loop_id].vertex_index].co
            corners.append(tuple(round(value, 6) for value in (*point, *uv[loop_id].uv)))
        key = min(tuple(corners[start:] + corners[:start]) for start in range(3))
        inventory[key] += 1
    return inventory


def projected_polygon(x, z, outline, side, feather):
    """Soft mask from the recorded lateral render in Blender coordinates (+X forward)."""
    scale = 1.0027521848678589 * 1.45
    px = 450 - side * x * 900 / scale
    pz = 325 - (z - scale * 0.32) * 900 / scale
    inside = np.zeros_like(x, dtype=bool)
    distance = np.full_like(x, np.inf)
    for (ax, az), (bx, bz) in zip(outline, outline[1:] + outline[:1]):
        if bz != az:
            inside ^= ((az > pz) != (bz > pz)) & (px < ax + (pz - az) * (bx - ax) / (bz - az))
        dx, dz = bx - ax, bz - az
        t = np.clip(((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz), 0, 1)
        d = np.hypot(px - (ax + t * dx), pz - (az + t * dz))
        distance = np.minimum(distance, d)
    return ramp(-feather, feather, np.where(inside, distance, -distance))


def repaint(mesh_object, output):
    tree = mesh_object.active_material.node_tree
    bsdf = tree.nodes.get("Principled BSDF")
    source = bsdf.inputs["Base Color"].links[0].from_node.image
    albedo = pixels(source)
    h, w = albedo.shape[:2]
    positions, valid = uv_positions(mesh_object.data, w, h)
    x, y, z = positions[valid].T
    rgb = albedo[valid, :3]
    value = rgb @ np.array([0.22, 0.70, 0.08])
    warmth = np.clip(rgb[:, 0] - rgb[:, 2], 0, 1)
    coat = ramp(0.075, 0.24, warmth) * ramp(0.13, 0.30, value)
    fine = (np.sin(1700 * x + 710 * z) * np.cos(1347 * y - 920 * z)
            + np.sin(390 * x + 669 * y - 448 * z) * 0.32)
    shifts = np.sin(x * 15 + z * 6) * 0.013 + np.sin(y * 28 + x * 17 - z * 18) * 0.009
    rich = np.clip(rgb * [1.14, 1.04, 0.99] + (0.008 + shifts + fine * 0.005)[:, None], 0, 1)
    rgb = mix(rgb, rich, coat * 0.87)

    # Each side is painted independently because the sculpted head turns toward camera right.
    left_shape = [(212, 96), (250, 91), (277, 113), (308, 150), (339, 187),
                  (357, 222), (337, 259), (303, 286), (278, 263), (268, 221),
                  (258, 191), (240, 161), (225, 137)]
    right_shape = [(674, 91), (646, 92), (609, 113), (582, 148), (545, 192),
                   (514, 220), (490, 241), (474, 257), (502, 287), (527, 324),
                   (547, 317), (568, 288), (579, 251), (609, 213), (639, 149)]
    left_mane = projected_polygon(x, z, left_shape, 1, 9)
    right_mane = projected_polygon(x, z, right_shape, -1, 5)
    broad_side = ramp(-0.015, 0.020, y)
    mane = left_mane * broad_side + right_mane * (1 - broad_side)
    # Smooth hairs follow the fall of the neck, with warm reflected highlights over a dark base.
    flow = x + 0.49 * z + 0.34 * (z - 0.66) ** 2 + y * 0.18
    strands = (0.65 * np.sin(flow * 1150 + 1.8 * np.sin(z * 35))
               + 0.33 * np.sin(flow * 2500 + 3.2 * np.sin(z * 18))
               + 0.26 * np.sin(flow * 460) + 0.19 * np.cos(flow * 310 + z * 28))
    luminance = np.clip(0.054 + value * 0.145 + strands * 0.022, 0.031, 0.20)
    silk = luminance[:, None] * [1.07, 0.96, 0.90]
    rgb = mix(rgb, silk, mane * 0.92)

    muzzle = (1 - ramp(0.6, 1.2, oval(x, z, 0.477, 0.642, 0.032, 0.036, 0.30)))
    eye_shine = np.zeros_like(x)
    for cx, cy, cz, tilt in ((0.450, -0.039, 0.767, -0.19), (0.397, -0.117, 0.764, -0.21)):
        surface = 1 - ramp(0.010, 0.033, abs(y - cy))
        aperture = oval(x, z, cx, cz, 0.0168, 0.0068, tilt)
        eyelid = (1 - ramp(1.0, 2.1, aperture)) * surface
        detail = np.clip(0.17 + 0.22 * value + fine * 0.011, 0, 1)
        skin = detail[:, None] * [1.30, 0.87, 0.70]
        rgb = mix(rgb, skin, eyelid * 0.70)
        shaded_rim = (1 - ramp(1.0, 1.30, aperture)) * surface
        rgb = mix(rgb, [0.103, 0.062, 0.049], shaded_rim)
        iris = (1 - ramp(0.90, 1.06, aperture)) * surface
        iris_color = (0.205 + 0.03 * np.sin(900 * x + 610 * z))[:, None] * [1.08, 0.64, 0.42]
        pupil = 1 - ramp(0.76, 1.12, oval(x, z, cx + 0.001, cz + 0.0004, 0.0085, 0.003, tilt))
        rgb = mix(rgb, mix(iris_color, [0.023, 0.016, 0.013], pupil), iris)
        catchlight = (1 - ramp(0.15, 1.0, oval(x, z, cx + 0.004, cz + 0.0025, 0.0023, 0.00135))) * iris
        rgb = mix(rgb, [0.75, 0.71, 0.65], catchlight * 0.72)
        eye_shine = np.maximum(eye_shine, iris)

    albedo[valid, :3] = np.clip(rgb, 0, 1)
    pad_uv_edges(albedo, valid)
    base = save_png("Aurora_Satin_BaseColor", albedo, output)
    rough = np.empty_like(albedo)
    rough[:] = (1, 0.55, 0, 1)
    rough[valid, 1] = np.clip(0.57 - 0.095 * coat - 0.045 * mane - 0.14 * muzzle - 0.40 * eye_shine
                              + fine * 0.012, 0.17, 0.61)
    pad_uv_edges(rough, valid)
    satin = save_png("Aurora_Satin_Roughness", rough, output, non_color=True)
    for key in ("Base Color", "Roughness", "Metallic"):
        for link in list(bsdf.inputs[key].links):
            tree.links.remove(link)
    bsdf.inputs["Metallic"].default_value = 0
    bsdf.inputs["Specular IOR Level"].default_value = 0.34
    color = tree.nodes.new("ShaderNodeTexImage")
    color.image = base
    tree.links.new(color.outputs["Color"], bsdf.inputs["Base Color"])
    rough_image = tree.nodes.new("ShaderNodeTexImage")
    rough_image.image = satin
    green = tree.nodes.new("ShaderNodeSeparateColor")
    tree.links.new(rough_image.outputs["Color"], green.inputs["Color"])
    tree.links.new(green.outputs["Green"], bsdf.inputs["Roughness"])
    return {"atlas": [w, h], "painted_texels": int(valid.sum()),
            "mane_texels": int((mane > 0.50).sum()), "eye_texels": int((eye_shine > 0.50).sum())}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    source = args.source.resolve(strict=True)
    output = args.output.resolve()
    if output.exists() and any(output.iterdir()):
        raise ValueError("Choose a fresh output directory")
    output.mkdir(parents=True, exist_ok=True)
    original_hash = digest(source)
    if original_hash != "953b7f446e1f26f989813eca0f072524da29e848eecd3b0256cd8d964149e9c8":
        raise ValueError("The paint coordinates apply to the approved image-guided source only")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    body = import_mesh(source)
    body.name = "Aurora_Acabamento"
    mesh = body.data
    original_geometry = triangle_inventory(body)
    paint = repaint(body, output)
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.wm.save_as_mainfile(filepath=str(output / "Aurora_Acabamento.blend"), compress=True)
    candidate = output / "Aurora_Acabamento.glb"
    bpy.ops.export_scene.gltf(filepath=str(candidate), export_format="GLB", use_selection=True,
                              export_animations=False)
    if digest(source) != original_hash:
        raise RuntimeError("Original changed during review")
    report = {"source_sha256": original_hash, "candidate_sha256": digest(candidate),
              "authority": "visual_review_pending", "blender": bpy.app.version_string,
              "source_vertices": len(mesh.vertices), "source_faces": len(mesh.polygons), "paint": paint}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    restored = import_mesh(candidate)
    if triangle_inventory(restored) != original_geometry:
        raise RuntimeError("The candidate changed triangle positions, UVs or winding")
    report["reimport"] = {"positions_uv_and_winding_preserved": True, "precision_decimals": 6,
                          "vertices": len(restored.data.vertices),
                          "triangles": sum(original_geometry.values())}
    (output / "acabamento.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
