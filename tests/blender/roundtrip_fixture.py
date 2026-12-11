"""Deterministic technical rig made of disconnected triangles. It is not an equine asset."""

import argparse
import hashlib
import json
import math
from pathlib import Path
import sys

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools" / "blender"))
from inspect_asset import inventory, review_manifest


def fixture(contract):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1
    scene.render.fps = 24
    armature = bpy.data.armatures.new("SyntheticBones")
    rig = bpy.data.objects.new("TechnicalRig", armature)
    scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bones = {}
    coordinates = {}
    pending = {"root": None, **contract["parents"]}
    for depth in range(len(pending)):
        for name, parent in list(pending.items()):
            if parent is not None and parent not in bones:
                continue
            index = len(bones)
            x, y, z = (index % 8) * 0.11, (index // 8) * 0.13, depth * 0.1 + index * 0.017
            bone = armature.edit_bones.new(name)
            bone.head = (x, y, z)
            bone.tail = (x, y, z + 0.09)
            if parent:
                bone.parent = bones[parent]
            bone.use_deform = name != "root"
            bones[name], coordinates[name] = bone, (x, y, z)
            del pending[name]
        if not pending:
            break
    assert not pending, f"unreachable fixture bones: {list(pending)}"
    bpy.ops.object.mode_set(mode="OBJECT")

    verts, faces = [], []
    names = [name for name in coordinates if name != "root"]
    for name in names:
        x, y, z = coordinates[name]
        start = len(verts)
        verts.extend([(x, y, z), (x + 0.03, y, z), (x, y + 0.03, z)])
        faces.append((start, start + 1, start + 2))
    mesh = bpy.data.meshes.new("SyntheticTriangles")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    mesh_obj = bpy.data.objects.new("TechnicalMesh", mesh)
    scene.collection.objects.link(mesh_obj)
    mesh_obj.parent = rig
    material = bpy.data.materials.new("TechnicalMaterial")
    mesh.materials.append(material)
    uv = mesh.uv_layers.new(name="FixtureUV")
    for i, row in enumerate(uv.data):
        row.uv = ((0, 0), (1, 0), (0, 1))[i % 3]
    for index, name in enumerate(names):
        mesh_obj.vertex_groups.new(name=name).add(list(range(index * 3, index * 3 + 3)), 1, "REPLACE")
    mesh_obj.modifiers.new("TechnicalSkin", "ARMATURE").object = rig

    objects = [rig, mesh_obj]
    for name, bone in contract["attachments"].items():
        marker = bpy.data.objects.new("ATT__" + name, None)
        scene.collection.objects.link(marker)
        marker.parent, marker.parent_type, marker.parent_bone = rig, "BONE", bone
        marker["expected_semantic_bone"] = bone
        objects.append(marker)

    moving = rig.pose.bones["front_radius_L"]
    moving.rotation_mode = "XYZ"
    for frame, angle in ((1, 0), (12, 0.5), (24, 0)):
        moving.rotation_euler[1] = angle
        moving.keyframe_insert(data_path="rotation_euler", frame=frame, group=moving.name)
    rig.animation_data.action.name = "TechnicalBend"
    scene.frame_start, scene.frame_end = 1, 24
    scene.frame_set(1)
    for obj in objects:
        obj.select_set(True)
    return scene, rig, mesh_obj


def bend_range(scene, rig):
    bone = rig.pose.bones["front_radius_L"]
    rotations = []
    for frame in (1, 12, 24):
        scene.frame_set(frame)
        rotations.append(bone.matrix_basis.to_quaternion())
    return rotations[0].rotation_difference(rotations[1]).angle


def measured_change(scene, obj):
    locations = []
    for frame in (1, 12):
        scene.frame_set(frame)
        deformed = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
        locations.append([deformed.matrix_world @ vertex.co for vertex in deformed.data.vertices])
    return max((a - b).length for a, b in zip(*locations))


def check(snapshot, contract):
    mesh = snapshot["meshes"]["TechnicalMesh"]
    assert mesh["triangles"] == len(contract["parents"]), mesh
    assert mesh["vertices"] == mesh["triangles"] * 3, mesh
    assert mesh["materials"] and mesh["uv_layers"] and mesh["rig"]
    assert not any(mesh[key] for key in ("unweighted", "over_limit", "non_normalized", "degenerate_triangles"))
    skeleton = next(iter(snapshot["rigs"].values()))["bones"]
    for name, parent in contract["parents"].items():
        assert skeleton[name]["parent"] == parent, (name, skeleton[name], parent)
    assert set(snapshot["attachments"]) == set(contract["attachments"])
    return mesh


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--rig-map", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    arg = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    out = arg.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    contract = json.loads(arg.rig_map.read_text())
    scene, rig, mesh = fixture(contract)
    before = inventory(scene)
    first = check(before, contract)
    pre_bend = bend_range(scene, rig)
    pre_deform = measured_change(scene, mesh)
    scene.frame_set(1)
    source, target = out / "technical_fixture.blend", out / "technical_fixture.fbx"
    bpy.ops.wm.save_as_mainfile(filepath=str(source))
    original_hash = hashlib.sha256(source.read_bytes()).hexdigest()
    result = bpy.ops.export_scene.fbx(
        filepath=str(target), use_selection=True, object_types={"ARMATURE", "MESH", "EMPTY"},
        axis_forward="-Z", axis_up="Y", apply_unit_scale=True, global_scale=1,
        add_leaf_bones=False, use_armature_deform_only=True, use_custom_props=True,
        bake_anim=True, bake_anim_use_nla_strips=False, bake_anim_use_all_actions=False,
        bake_anim_simplify_factor=0,
    )
    assert "FINISHED" in result and target.stat().st_size > 0
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.render.fps = 24
    bpy.ops.import_scene.fbx(filepath=str(target), use_anim=True, anim_offset=0, use_custom_props=True)
    scene.frame_set(1)
    after = inventory(scene)
    second = check(after, contract)
    assert first["vertices"] == second["vertices"] and len(before["rigs"]) == len(after["rigs"]) == 1
    for name, bone in contract["attachments"].items():
        assert before["attachments"][name]["bone"] == bone
        assert after["attachments"][name]["bone"] == bone, after["attachments"][name]
    err = max(abs(a - b) for a, b in zip(first["dimensions"], second["dimensions"]))
    assert err < 0.002, (first["dimensions"], second["dimensions"])
    new_rig = next(obj for obj in scene.objects if obj.type == "ARMATURE")
    post_bend = bend_range(scene, new_rig)
    post_deform = measured_change(scene, bpy.data.objects["TechnicalMesh"])
    assert before["actions"]["TechnicalBend"] == after["actions"]["TechnicalRig|Scene"] == [1.0, 24.0]
    assert abs(pre_bend - post_bend) < 0.03 and post_bend > 0.45, (pre_bend, post_bend)
    assert post_deform > 0.001 and abs(pre_deform - post_deform) < 0.002, (pre_deform, post_deform)
    assert original_hash == hashlib.sha256(source.read_bytes()).hexdigest()
    manifest = out / "technical_fixture.json"
    manifest.write_text(json.dumps({"schemaVersion": 1, "id": "technical_fixture", "status": "fixture",
                                    "file": target.name}, indent=2) + "\n")
    assert review_manifest(manifest)["status"] == "fixture"
    report = {
        "purpose": "Synthetic technical fixture. No Aurora asset, biomechanical or Roblox Studio approval.",
        "source_preserved": True,
        "roundtrip_max_dimension_delta_m": err,
        "bend_radians": [pre_bend, post_bend],
        "max_vertex_displacement_m": [pre_deform, post_deform],
        "before": before,
        "after": after,
    }
    (out / "roundtrip.json").write_text(json.dumps(report, sort_keys=True, indent=2) + "\n")
    print(f"OK synthetic roundtrip: {second['vertices']} vertices, {second['triangles']} triangles, "
          f"{len(contract['parents']) + 1} bones, {len(contract['attachments'])} bone attachments, "
          f"dimension delta {err:.7f} m, bend {post_bend:.6f} rad")


if __name__ == "__main__":
    main()
