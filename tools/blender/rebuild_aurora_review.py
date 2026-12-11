"""Prepare a review-only Aurora surface from the preserved V2 and a bare V1 donor."""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def import_mesh(path):
    existing = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    meshes = [entry for entry in set(bpy.data.objects) - existing if entry.type == "MESH"]
    if len(meshes) != 1:
        raise ValueError(f"Expected one mesh in {path.name}, found {len(meshes)}")
    return meshes[0]


def clean_donor(mesh):
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=0.000002)
    bmesh.ops.dissolve_degenerate(bm, edges=list(bm.edges), dist=0.000002)
    pending = set(bm.verts)
    components = []
    while pending:
        root = pending.pop()
        region = [root]
        for vertex in region:
            for edge in vertex.link_edges:
                neighbor = edge.other_vert(vertex)
                if neighbor in pending:
                    pending.remove(neighbor)
                    region.append(neighbor)
        components.append(region)
    for region in sorted(components, key=len)[:-1]:
        bmesh.ops.delete(bm, geom=region, context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    stats = {"donor_components_welded": sorted(map(len, components), reverse=True),
             "boundary_edges_after_cleanup": sum(edge.is_boundary for edge in bm.edges),
             "nonmanifold_edges_after_cleanup": sum(not edge.is_manifold for edge in bm.edges)}
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    return stats


def uv_positions(mesh, width, height):
    """Rasterize donor surface coordinates through its original UV atlas."""
    uv = mesh.uv_layers.active.data
    mesh.calc_loop_triangles()
    positions = np.zeros((height, width, 3), dtype=np.float32)
    coverage = np.zeros((height, width), dtype=bool)
    for triangle in mesh.loop_triangles:
        corners = np.asarray([(uv[i].uv.x * width - 0.5, uv[i].uv.y * height - 0.5)
                              for i in triangle.loops])
        xmin, ymin = np.maximum(0, np.floor(corners.min(axis=0)).astype(int))
        xmax, ymax = np.minimum((width - 1, height - 1), np.ceil(corners.max(axis=0)).astype(int))
        if xmin > xmax or ymin > ymax:
            continue
        a, b = corners[1:] - corners[0]
        det = a[0] * b[1] - a[1] * b[0]
        if abs(det) < 0.000001:
            continue
        yy, xx = np.ogrid[ymin:ymax + 1, xmin:xmax + 1]
        x, y = xx - corners[0, 0], yy - corners[0, 1]
        v = (x * b[1] - y * b[0]) / det
        w = (a[0] * y - a[1] * x) / det
        u = 1.0 - v - w
        mask = (u >= -1e-5) & (v >= -1e-5) & (w >= -1e-5)
        surface = np.array([tuple(mesh.vertices[i].co) for i in triangle.vertices])
        positions[ymin:ymax + 1, xmin:xmax + 1][mask] = np.stack((u, v, w), axis=-1)[mask] @ surface
        coverage[ymin:ymax + 1, xmin:xmax + 1][mask] = True
    return positions, coverage


def ramp(a, b, x):
    u = np.clip((x - a) / (b - a), 0, 1)
    return u * u * (3 - 2 * u)


def oval(y, z, center_y, center_z, radius_y, radius_z, tilt=0):
    u = (y - center_y) / radius_y
    v = (z - center_z - tilt * (y - center_y)) / radius_z
    return np.sqrt(u * u + v * v)


def mix(a, b, weight):
    return a * (1 - weight[..., None]) + b * weight[..., None]


def pad_uv_edges(pixels, coverage, steps=3):
    """Carry atlas colors into empty texels for texture filtering, leaving all islands intact."""
    filled = coverage.copy()
    for _ in range(steps):
        next_filled = filled.copy()
        for axis in (0, 1):
            for step in (-1, 1):
                candidate = np.roll(filled, step, axis=axis)
                edge = 0 if step > 0 else -1
                if axis == 0:
                    candidate[edge, :] = False
                else:
                    candidate[:, edge] = False
                mask = candidate & ~next_filled
                pixels[mask] = np.roll(pixels, step, axis=axis)[mask]
                next_filled |= mask
        filled = next_filled


def save_png(name, pixels, directory, non_color=False):
    height, width, _ = pixels.shape
    image = bpy.data.images.new(name, width=width, height=height, alpha=True)
    image.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    image.pixels.foreach_set(np.asarray(pixels, dtype=np.float32).ravel())
    image.filepath_raw = str(directory / (name + ".png"))
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image


def paint(body, output):
    original = body.data.materials[0]
    base_socket = original.node_tree.nodes.get("Principled BSDF").inputs["Base Color"]
    source = base_socket.links[0].from_node.image
    width, height = source.size
    pixels = np.empty(width * height * 4, dtype=np.float32)
    source.pixels.foreach_get(pixels)
    pixels = pixels.reshape(height, width, 4)
    positions, coverage = uv_positions(body.data, width, height)
    x, y, z = positions[coverage].T
    rgb = pixels[coverage, :3]
    lightness = rgb @ np.array([0.22, 0.70, 0.08])
    coat = ramp(0.13, 0.38, lightness) * (rgb[:, 0] > rgb[:, 2] + 0.032)
    grain = 0.006 * np.sin(810 * y + 170 * x) * np.sin(420 * z - 49 * x)
    warm = np.clip(rgb * [1.045, 0.982, 0.942] + grain[:, None], 0, 1)
    rgb = mix(rgb, warm, coat * 0.72)

    # The tail pigment is continuous across the pale baked-in patches.
    tail = ramp(0.338, 0.415, y) * (1 - ramp(0.435, 0.54, z)) * (1 - ramp(0.061, 0.082, abs(x)))
    tail_detail = 0.007 * np.sin(700 * x + 35 * z) + 0.006 * np.sin(321 * x - 13 * z)
    tail_tone = np.clip(0.062 + 0.19 * np.minimum(lightness, 0.46) + tail_detail, 0.038, 0.17)
    rgb = mix(rgb, tail_tone[:, None] * [1.07, 1.00, 0.95], tail * 0.99)

    muzzle = (1 - ramp(0.55, 1.22, oval(y, z, -0.482, 0.638, 0.032, 0.031, 0.38)))
    muzzle_tone = (0.25 * lightness + 0.062 + grain * 0.7)[:, None] * [1.05, 0.98, 0.93]
    rgb = mix(rgb, muzzle_tone, muzzle * 0.68)
    muzzle_side = ramp(0.009, 0.020, abs(x))
    nostril = (1 - ramp(0.34, 1.0, oval(y, z, -0.478, 0.646, 0.012, 0.007, 0.53))) * muzzle_side
    rgb = mix(rgb, [0.036, 0.022, 0.021], nostril * 0.93)
    lip = (1 - ramp(0.1, 1.0, oval(y, z, -0.477, 0.615, 0.021, 0.003, 0.45))) * muzzle_side
    rgb = mix(rgb, [0.096, 0.067, 0.057], lip * 0.36)

    eye_y = np.where(x >= 0, -0.415, -0.413)
    eye_z = np.where(x >= 0, 0.717, 0.716)
    eye = oval(y, z, eye_y, eye_z, 0.0130, 0.0066, -0.16)
    eyelid_region = (1 - ramp(1.02, 2.45, eye)) * ramp(0.022, 0.034, abs(x))
    skin_light = np.clip(0.17 + lightness * 0.15 + grain, 0, 1)
    rgb = mix(rgb, skin_light[:, None] * [1.22, 0.88, 0.67], eyelid_region * 0.94)
    lash = (1 - ramp(0.91, 1.22, eye)) * ramp(0.023, 0.035, abs(x))
    rgb = mix(rgb, [0.100, 0.056, 0.040], lash)
    iris = (1 - ramp(0.73, 0.99, eye)) * ramp(0.024, 0.035, abs(x))
    pupil = (1 - ramp(0.76, 1.04, oval(y, z, eye_y - 0.001, eye_z, 0.0087, 0.0024, -0.13)))
    honey = (0.23 + 0.025 * np.sin(840 * y + 441 * z))[:, None] * np.array([1.06, 0.61, 0.35])
    rgb = mix(rgb, mix(honey, [0.020, 0.015, 0.013], pupil), iris)
    glint = (1 - ramp(0.30, 1.0, oval(y, z, eye_y - 0.0033, eye_z + 0.0019, 0.00185, 0.0014))) * iris
    rgb = mix(rgb, [0.70, 0.66, 0.57], glint * 0.75)
    pixels[coverage, :3] = np.clip(rgb, 0, 1)
    pad_uv_edges(pixels, coverage)
    albedo = save_png("Aurora_BaseColor", pixels, output)

    rough = np.empty((height, width, 4), dtype=np.float32)
    rough[:] = (1, 0.64, 0, 1)
    rough[coverage, 1] = np.clip(0.62 + tail * 0.13 + 0.085 * (0.47 - lightness)
                                - 0.16 * muzzle - 0.42 * iris, 0.16, 0.82)
    pad_uv_edges(rough, coverage)
    roughness = save_png("Aurora_Roughness", rough, output, non_color=True)
    material = bpy.data.materials.new("Aurora • castanha naturalista")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = 0
    bsdf.inputs["Specular IOR Level"].default_value = 0.29
    base = nodes.new("ShaderNodeTexImage")
    base.image = albedo
    links.new(base.outputs["Color"], bsdf.inputs["Base Color"])
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = roughness
    channel = nodes.new("ShaderNodeSeparateColor")
    links.new(texture.outputs["Color"], channel.inputs["Color"])
    links.new(channel.outputs["Green"], bsdf.inputs["Roughness"])
    body.data.materials.clear()
    body.data.materials.append(material)
    return {"covered_uv_texels": int(coverage.sum()), "resolution": [width, height],
            "color_and_roughness": [albedo.name, roughness.name]}


def refine_shape(body, v2_tree):
    moves = []
    for vertex in body.data.vertices:
        x, y, z = vertex.co
        side = 1 if x >= 0 else -1
        rump = (1 - float(ramp(0.0, 1.0, oval(y, z, 0.227, 0.494, 0.090, 0.052))))
        if rump > 0 and abs(x) > 0.045:
            # The right and left gluteal strips lie behind the equipment and above the rear limbs.
            hit, normal, _, _ = v2_tree.ray_cast(Vector((side * 0.24, y, z - 0.096)),
                                                Vector((-side, 0, 0)), 0.24)
            if hit and normal.x * side > 0.42 and 0.050 < abs(hit.x) < 0.13:
                delta = float(np.clip(hit.x - x, -0.018, 0.018)) * rump * 0.75
                vertex.co.x += delta
                moves.append(abs(delta))
        eye_y = -0.415 if side > 0 else -0.413
        eye_z = 0.717 if side > 0 else 0.716
        eye_arc = oval(y, z, eye_y, eye_z, 0.021, 0.014, -0.16)
        socket = (1 - float(ramp(0.22, 1.12, eye_arc))) * float(ramp(0.021, 0.039, abs(x)))
        vertex.co.x += side * 0.0040 * socket
        # Reduce throat thickness and lift the upper neck into the withers without moving the mane seams independently.
        lower_neck = 1 - float(ramp(0.12, 1.0, oval(y, z, -0.286, 0.582, 0.125, 0.101, -0.42)))
        crest = 1 - float(ramp(0.1, 1.0, oval(y, z, -0.240, 0.666, 0.120, 0.080, -0.39)))
        vertex.co.x *= 1 - 0.11 * lower_neck
        vertex.co.z += 0.010 * crest - 0.004 * lower_neck
        muzzle = 1 - float(ramp(0.1, 1.0, oval(y, z, -0.480, 0.641, 0.040, 0.044, 0.38)))
        vertex.co.x *= 1 + 0.065 * muzzle
        vertex.co.z += 0.0035 * muzzle
        # Guide the tail tip into one silhouette and away from the hocks.
        tail = float(ramp(0.385, 0.441, y) * (1 - ramp(0.30, 0.47, z)) * (1 - ramp(0.050, 0.076, abs(x))))
        vertex.co.y += 0.010 * tail
        vertex.co.x *= 1 - 0.10 * tail
    body.data.update()
    if not moves:
        raise ValueError("No verified V2 rump samples reached the new surface")
    return {"v2_surface_samples": len(moves), "max_v2_rump_delta_in_source_units": max(moves)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("v2", type=Path)
    parser.add_argument("v1", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    v2, v1 = args.v2.resolve(strict=True), args.v1.resolve(strict=True)
    out = args.output.resolve()
    if out.exists() and any(out.iterdir()):
        raise ValueError("Choose a fresh output directory")
    out.mkdir(parents=True, exist_ok=True)
    fingerprints = {path: digest(path) for path in (v2, v1)}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    original = import_mesh(v2)
    working = original.copy()
    working.data = original.data.copy()
    bpy.context.scene.collection.objects.link(working)
    bpy.data.objects.remove(original, do_unlink=True)
    rotation = Matrix.Rotation(np.pi / 2, 4, "Z")
    coords = [rotation @ vertex.co for vertex in working.data.vertices]
    polygons = [tuple(face.vertices) for face in working.data.polygons]
    surface = BVHTree.FromPolygons(coords, polygons)
    donor = import_mesh(v1)
    old_data = working.data
    working.data = donor.data.copy()
    bpy.data.meshes.remove(old_data)
    working.name = "Aurora_Revisao_Sem_Arreios"
    bpy.data.objects.remove(donor, do_unlink=True)
    geometry = clean_donor(working.data)
    paint_result = paint(working, out)
    fit = refine_shape(working, surface)
    bpy.ops.object.select_all(action="DESELECT")
    working.select_set(True)
    bpy.context.view_layer.objects.active = working
    bpy.ops.wm.save_as_mainfile(filepath=str(out / "Aurora_Revisao.blend"), compress=True)
    bpy.ops.export_scene.gltf(filepath=str(out / "Aurora_Revisao.glb"), export_format="GLB",
                              use_selection=True, export_animations=False)
    if any(digest(path) != before for path, before in fingerprints.items()):
        raise RuntimeError("Original GLB changed")
    report = {"blender": bpy.app.version_string, "review_only": True, "grade": "pending_visual_review",
              "source_sha256": {path.name: checksum for path, checksum in fingerprints.items()},
              "geometry": geometry, "surface_transfer": fit, "paint": paint_result,
              "units": "normalized source units, not a withers measurement", "front_in_blender": "-Y"}
    (out / "reconstruction.json").write_text(json.dumps(report, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
