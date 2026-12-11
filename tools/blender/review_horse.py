"""Inspect and render a GLB for visual review without modifying the source."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import struct
import sys

import bpy
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from inspect_asset import inventory


def glb_metadata(path):
    with path.open("rb") as file:
        magic, version, length, chunk_size, kind = struct.unpack("<5I", file.read(20))
        if (magic, version, kind) != (0x46546C67, 2, 0x4E4F534A) or length != path.stat().st_size:
            raise ValueError("invalid GLB header")
        return json.loads(file.read(chunk_size))


def midpoint(points):
    return Vector([(min(v[i] for v in points) + max(v[i] for v in points)) / 2 for i in range(3)])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("asset", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--front", choices=["+Y", "-Y", "+X", "-X"], required=True, help="Facing in Blender after glTF import")
    parser.add_argument("--withers", nargs=3, type=float, metavar=("X", "Y", "Z"))
    parser.add_argument("--ortho-scale", type=float, help="Fixed frame scale for comparisons in common units")
    parser.add_argument("--samples", type=int, default=10, help="Cycles samples per pixel")
    parser.add_argument("--studio", action="store_true", help="Add a neutral floor, warm key, fill and rim lights")
    parser.add_argument("--view", action="append", choices=("left", "right", "front", "rear", "three-quarter",
                        "three-quarter-right", "head", "head-right", "limbs", "wire-left", "wire-joints"),
                        help="Render only this view. Can be repeated.")
    parser.add_argument("--head-center", nargs=3, type=float, metavar=("X", "Y", "Z"),
                        help="Fixed head camera target for before/after comparisons")
    parser.add_argument("--skip-renders", action="store_true")
    parser.add_argument("--check-fbx", action="store_true", help="Technical geometry and material-slot round trip")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    if args.check_fbx and not args.skip_renders:
        parser.error("--check-fbx requires --skip-renders")
    if not 1 <= args.samples <= 256:
        parser.error("--samples must be between 1 and 256")
    if args.head_center and not all(math.isfinite(value) for value in args.head_center):
        parser.error("--head-center must be finite")
    path = args.asset.resolve(strict=True)
    args.output.mkdir(parents=True, exist_ok=True)
    metadata = glb_metadata(path)
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    scene = bpy.context.scene
    objects = [obj for obj in scene.objects if obj.type == "MESH"]
    if not objects:
        raise ValueError("GLB contains no imported meshes")
    points = [obj.matrix_world @ v.co for obj in objects for v in obj.data.vertices]
    lo, hi = ([fn(v[i] for v in points) for i in range(3)] for fn in (min, max))
    ground = lo[2]
    forward = Vector((1, 0, 0) if args.front.endswith("X") else (0, 1, 0))
    if args.front.startswith("-"):
        forward.negate()
    up = Vector((0, 0, 1))
    left = up.cross(forward)
    height = (args.withers[2] - ground) if args.withers else None
    if args.withers and (not all(math.isfinite(value) for value in args.withers)
                         or not all(lo[i] <= args.withers[i] <= hi[i] for i in range(3)) or height <= 0):
        raise ValueError("withers must be a finite, manually checked point inside the bounds above the ground")
    report = inventory(scene)
    report.update({
        "file": path.name, "sha256": digest, "blender_bounds": [lo, hi], "blender_front_user_verified": args.front,
        "glb_up": "+Y", "glb_counts": {k: len(metadata.get(k, [])) for k in ("meshes", "materials", "images", "skins", "animations")},
        "images_in_blender": [{"name": i.name, "pixels": list(i.size)} for i in bpy.data.images if i.has_data],
        "withers_point": args.withers, "ground_z_bounds_only": ground, "withers_height_in_input_units": height,
        "orientation_basis": "Front supplied by reviewer; bounding box base is a ground estimate.",
    })
    report_path = args.output / "mesh.json"
    if report_path.resolve() == path:
        raise ValueError("output would overwrite input")
    report_path.write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
    if args.check_fbx:
        check_path = (args.output / "technical.fbx").resolve()
        if check_path.exists():
            raise ValueError("technical.fbx already exists; use a fresh output directory")
        bpy.ops.export_scene.fbx(filepath=str(check_path), object_types={"MESH"},
                                 axis_forward="-Z", axis_up="Y", bake_anim=False,
                                 path_mode="COPY", embed_textures=True)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.fbx(filepath=str(check_path), use_anim=False)
        restored = inventory(bpy.context.scene)
        meshes = report["meshes"]
        again = restored["meshes"]
        if len(meshes) != 1 or len(again) != 1:
            raise ValueError("this FBX check expects exactly one source and one reimported mesh")
        source_mesh, restored_mesh = next(iter(meshes.values())), next(iter(again.values()))
        delta = max(abs(a - b) for a, b in zip(source_mesh["dimensions"], restored_mesh["dimensions"]))
        if source_mesh["triangles"] != restored_mesh["triangles"] or delta > 0.00001:
            raise RuntimeError("FBX round trip changed triangle count or dimensions")
        report["fbx_roundtrip"] = {
            "file": check_path.name, "triangles": restored_mesh["triangles"], "max_dimension_delta": delta,
            "material_slots": len(restored_mesh["materials"]), "uv_layers": restored_mesh["uv_layers"],
            "textures": restored["textures"],
        }
        report_path.write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
    if args.skip_renders:
        if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise RuntimeError("source changed during review")
        return

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = args.samples
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 900
    scene.render.resolution_y = 650
    scene.render.resolution_percentage = 100
    scene.world = bpy.data.worlds.new("Neutral gray")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.24, 0.24, 0.24, 1)
    scene.world.node_tree.nodes["Background"].inputs[1].default_value = 0.65
    center = midpoint(points)
    size = max(hi[i] - lo[i] for i in range(3))
    scale = args.ortho_scale or size * 1.45
    if not math.isfinite(scale) or scale <= 0:
        raise ValueError("orthographic scale must be finite and positive")
    lighting_size = scale / 1.45
    center.z = ground + scale * 0.32
    lights = ((left + up * 2 + forward, 105, (1, 1, 1), 1.5),
              (-left + up * 2 - forward, 55, (1, 1, 1), 1.5))
    if args.studio:
        scene.world.node_tree.nodes["Background"].inputs[1].default_value = 0.26
        scene.view_settings.exposure = -0.32
        lights = ((-left * 0.9 + up * 1.12 + forward * 0.8, 125, (1, 0.91, 0.82), 1.28),
                  (left * 0.85 + up * 0.63 + forward, 39, (0.88, 0.93, 1), 1.65),
                  (left * 0.3 + up * 0.95 - forward, 61, (1, 0.93, 0.85), 1.15))
        bpy.ops.mesh.primitive_plane_add(size=lighting_size * 200, location=(0, 0, ground - size * 0.0007))
        floor = bpy.context.object
        floor.name = "Neutral stage (render only)"
        material = bpy.data.materials.new("Warm gray backdrop")
        material.use_nodes = True
        floor_bsdf = material.node_tree.nodes["Principled BSDF"]
        floor_bsdf.inputs["Base Color"].default_value = (0.13, 0.12, 0.108, 1)
        floor_bsdf.inputs["Roughness"].default_value = 0.83
        floor.data.materials.append(material)
    for direction, energy, color, softness in lights:
        light = bpy.data.lights.new("Neutral softbox", "AREA")
        light.energy, light.size = energy * lighting_size ** 2, lighting_size * softness
        light.color = color
        lamp = bpy.data.objects.new(light.name, light)
        scene.collection.objects.link(lamp)
        lamp.location = center + direction * lighting_size
        lamp.rotation_euler = (center - lamp.location).to_track_quat("-Z", "Y").to_euler()
    camera = bpy.data.objects.new("Review camera", bpy.data.cameras.new("Review camera"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.type = "ORTHO"
    camera.data.clip_start = size * 0.001
    camera.data.clip_end = size * 25

    wire = bpy.data.materials.new("Topology diagnostic")
    wire.use_nodes = True
    nodes = wire.node_tree.nodes
    edge = nodes.new("ShaderNodeWireframe")
    edge.use_pixel_size = True
    edge.inputs[0].default_value = 0.85
    color = nodes.new("ShaderNodeMixRGB")
    color.inputs[1].default_value = (0.54, 0.65, 0.72, 1)
    color.inputs[2].default_value = (0.025, 0.025, 0.025, 1)
    wire.node_tree.links.new(edge.outputs[0], color.inputs[0])
    wire.node_tree.links.new(color.outputs[0], nodes["Principled BSDF"].inputs["Base Color"])

    max_front = max(v.dot(forward) for v in points)
    min_front = min(v.dot(forward) for v in points)
    head = [v for v in points if v.dot(forward) > max_front - (max_front - min_front) * 0.30
            and v.z > ground + (hi[2] - ground) * 0.57]
    head_center = Vector(args.head_center) if args.head_center else (midpoint(head) if head else center)
    limb_center = center.copy()
    limb_center.z = ground + (hi[2] - ground) * 0.30
    for name, direction, target, zoom, topology in (
        ("left", left, center, 1, False), ("right", -left, center, 1, False),
        ("front", forward, center, 1, False), ("rear", -forward, center, 1, False),
        ("three-quarter", left + forward * 0.72 + up * 0.12, center, 1, False),
        ("three-quarter-right", -left + forward * 0.66 + up * 0.09, center, 1, False),
        ("head", left + forward * 0.40, head_center, 0.40, False),
        ("head-right", -left + forward * 0.34, head_center, 0.40, False),
        ("limbs", left + forward * 0.12, limb_center, 0.78, False),
        ("wire-left", left, center, 1, True), ("wire-joints", left, limb_center, 0.78, True),
    ):
        if args.view and name not in args.view:
            continue
        camera.location = target + direction.normalized() * size * 3
        camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
        camera.data.ortho_scale = scale * zoom
        scene.view_layers[0].material_override = wire if topology else None
        output = args.output / (name + ".png")
        if output.resolve() == path:
            raise ValueError("render would overwrite input")
        scene.render.filepath = str(output.resolve())
        bpy.ops.render.render(write_still=True)
    if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
        raise RuntimeError("source changed during review")


if __name__ == "__main__":
    main()
