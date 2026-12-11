"""Read-only Blender inspection. Use Blender's Python, not system Python."""

import argparse
import json
from pathlib import Path
import sys

import bpy


def inventory(scene, max_influences=4):
    """Count source mesh elements and inspect the binding without applying modifiers."""
    meshes, rigs, attachments = {}, {}, {}
    for obj in sorted(scene.objects, key=lambda value: value.name):
        if obj.type == "MESH":
            mesh = obj.data
            mesh.calc_loop_triangles()
            modifier = next((item for item in obj.modifiers if item.type == "ARMATURE"), None)
            rig = modifier.object if modifier else None
            deform = set()
            if rig:
                deform = {bone.name for bone in rig.data.bones if bone.use_deform}
            groups = {group.index: group.name for group in obj.vertex_groups}
            unweighted = over_limit = bad_sum = incompatible = 0
            if rig:
                for vertex in mesh.vertices:
                    valid = []
                    for group in vertex.groups:
                        if group.weight <= 1e-6:
                            continue
                        if groups[group.group] in deform:
                            valid.append(group.weight)
                        else:
                            incompatible += 1
                    if not valid:
                        unweighted += 1
                    if len(valid) > max_influences:
                        over_limit += 1
                    if valid and abs(sum(valid) - 1) > 1e-4:
                        bad_sum += 1
            triangles = mesh.loop_triangles
            meshes[obj.name] = {
                "vertices": len(mesh.vertices),
                "triangles": len(triangles),
                "degenerate_triangles": sum(face.area < 1e-10 for face in triangles),
                "coincident_vertices": len(mesh.vertices) - len({
                    tuple(round(axis, 6) for axis in vert.co) for vert in mesh.vertices
                }),
                "dimensions": list(obj.dimensions),
                "scale": list(obj.scale),
                "materials": [mat.name for mat in mesh.materials if mat],
                "uv_layers": [layer.name for layer in mesh.uv_layers],
                "missing_material_faces": sum(
                    face.material_index >= len(mesh.materials)
                    or mesh.materials[face.material_index] is None for face in mesh.polygons
                ),
                "rig": rig.name if rig else None,
                "unweighted": unweighted,
                "over_limit": over_limit,
                "non_normalized": bad_sum,
                "other_weight_entries": incompatible,
            }
        elif obj.type == "ARMATURE":
            rigs[obj.name] = {
                "scale": list(obj.scale),
                "bones": {
                    bone.name: {
                        "parent": bone.parent.name if bone.parent else None,
                        "deform": bone.use_deform,
                        "length": bone.length,
                        "head": list(bone.head_local),
                        "tail": list(bone.tail_local),
                        "rest_matrix": [list(row) for row in bone.matrix_local],
                    } for bone in obj.data.bones
                },
            }
        elif obj.type == "EMPTY" and obj.name.startswith("ATT__"):
            attachments[obj.name[5:]] = {
                "bone": obj.parent_bone or None,
                "rig": obj.parent.name if obj.parent else None,
                "location": list(obj.matrix_world.translation),
            }
    textures = {}
    for image in bpy.data.images:
        if image.source not in {"FILE", "TILED", "SEQUENCE", "MOVIE"}:
            continue
        filename = bpy.path.abspath(image.filepath, library=image.library)
        textures[image.name] = {
            "dimensions": list(image.size),
            "packed": bool(image.packed_files),
            "missing": not image.packed_files and not Path(filename).is_file(),
            "path": image.filepath,
        }
    return {
        "blender": bpy.app.version_string,
        "unit_system": scene.unit_settings.system,
        "scale_length": scene.unit_settings.scale_length,
        "fps": scene.render.fps / scene.render.fps_base,
        "meshes": meshes,
        "rigs": rigs,
        "attachments": attachments,
        "textures": textures,
        "actions": {action.name: list(action.frame_range) for action in bpy.data.actions},
    }


def package_file(root, value):
    """Require an existing file inside the manifest package, including resolved symlinks."""
    relative = Path(value)
    assert not relative.is_absolute() and ".." not in relative.parts, f"path outside package: {value}"
    candidate = (root / relative).resolve(strict=True)
    assert candidate.is_relative_to(root) and candidate.is_file(), f"missing or external file: {value}"
    return candidate


def review_manifest(filename):
    record = json.loads(filename.read_text(encoding="utf-8"))
    assert record.get("schemaVersion") == 1, "unknown manifest version"
    status = record.get("status")
    assert status in {"pending", "fixture", "review", "approved"}, "unknown manifest status"
    root = filename.parent.resolve()
    if source := record.get("file"):
        package_file(root, source)
    else:
        assert status == "pending", "missing asset file"
    for texture in record.get("mesh", {}).get("textures", []):
        package_file(root, texture["path"])
    for level in record.get("lods", []):
        package_file(root, level["file"])
    if status in {"review", "approved"}:
        license_info = record.get("license", {})
        assert license_info.get("commercial") is True and license_info.get("modify") is True, "missing license rights"
        evidence = license_info.get("reference", "")
        assert license_info.get("origin") and evidence, "missing license evidence"
        if not evidence.startswith("https://"):
            package_file(root, evidence)
    return record


def main(argv):
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", type=Path, help="Existing .blend file. No file is saved by this audit.")
    parser.add_argument("--manifest", type=Path)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--max-influences", type=int, default=4)
    args = parser.parse_args(argv)
    assert 1 <= args.max_influences <= 16, "invalid influence threshold"
    manifest = review_manifest(args.manifest) if args.manifest else None
    if args.input:
        assert args.input.suffix == ".blend", "use Blender to inspect FBX on a separate import scene"
        input_path = args.input.resolve(strict=True)
        assert input_path != args.report.resolve(), "report cannot overwrite the source"
        bpy.ops.wm.open_mainfile(filepath=str(input_path), load_ui=False, use_scripts=False)
    if args.manifest:
        manifest_path = args.manifest.resolve()
        assert manifest_path != args.report.resolve(), "report cannot overwrite the manifest"
        if manifest and manifest.get("file"):
            source = package_file(manifest_path.parent, manifest["file"])
            assert source != args.report.resolve(), "report cannot overwrite the package asset"
    result = inventory(bpy.context.scene, args.max_influences)
    if manifest:
        result["manifest"] = {"id": manifest.get("id"), "status": manifest["status"]}
    args.report.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:])
