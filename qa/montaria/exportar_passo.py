"""Bake Horse_walk from the user's GLB into a private local Studio build."""

import bisect
import hashlib
import json
import math
import struct
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ORIGINAL = "4e99f623ddaf165cbf445deb5e2f3916d79930f7438b4945ba9553d01d457c37"
IDENTITY = (0, 0, 0, 1)
ZERO = (0, 0, 0)


def mul(a, b):
    x, y, z, w = a
    i, j, k, h = b
    return (w*i+x*h+y*k-z*j, w*j-x*k+y*h+z*i, w*k+x*j-y*i+z*h, w*h-x*i-y*j-z*k)


def normalize(q):
    length = math.sqrt(sum(v*v for v in q))
    return tuple(v/length for v in q)


def inv(q):
    return (-q[0], -q[1], -q[2], q[3])


def rotate(q, vector):
    return mul(mul(q, (*vector, 0)), inv(q))[:3]


def value_at(times, values, time, rotation, step):
    i = bisect.bisect_right(times, time) - 1
    if i < 0:
        return values[0]
    if i == len(times) - 1 or step:
        return values[i]
    a, b = values[i:i+2]
    fraction = (time-times[i])/(times[i+1]-times[i])
    if rotation:
        a, b = normalize(a), normalize(b)
        dot = sum(x*y for x, y in zip(a, b))
        if dot < 0:
            b, dot = tuple(-v for v in b), -dot
        if dot < 0.9995:
            arc = math.acos(dot)
            left = math.sin(arc*(1-fraction))/math.sin(arc)
            right = math.sin(arc*fraction)/math.sin(arc)
            return normalize(tuple(x*left+y*right for x, y in zip(a, b)))
        return normalize(tuple(x+(y-x)*fraction for x, y in zip(a, b)))
    return tuple(x+(y-x)*fraction for x, y in zip(a, b))


def bake(source):
    raw = source.read_bytes()
    if hashlib.sha256(raw).hexdigest() != ORIGINAL:
        raise ValueError("Use Modelo/horse.glb do horse.zip original.")
    length = struct.unpack_from("<I", raw, 12)[0]
    data, buffer = json.loads(raw[20:20+length]), raw[28+length:]

    def access(index):
        acc = data["accessors"][index]
        view = data["bufferViews"][acc["bufferView"]]
        width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[acc["type"]]
        assert acc["componentType"] == 5126
        start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
        stride = view.get("byteStride", 4*width)
        return [struct.unpack_from("<"+str(width)+"f", buffer, start+i*stride) for i in range(acc["count"])]

    nodes = data["nodes"]
    parents = {child: i for i, node in enumerate(nodes) for child in node.get("children", [])}

    def rest(index):
        node = nodes[index]
        rotation = normalize(node.get("rotation", IDENTITY))
        translation = node.get("translation", ZERO)
        assert all(abs(v-1) < 0.001 for v in node.get("scale", (1,1,1)))
        if index not in parents:
            return rotation, translation
        parent_rotation, parent_translation = rest(parents[index])
        return normalize(mul(parent_rotation, rotation)), tuple(
            x+y for x,y in zip(parent_translation, rotate(parent_rotation, translation)))

    clip = next(a for a in data["animations"] if a["name"] == "Horse_walk")
    channels = {}
    for channel in clip["channels"]:
        path, node = channel["target"]["path"], channel["target"]["node"]
        sampler = clip["samplers"][channel["sampler"]]
        times = [item[0] for item in access(sampler["input"])]
        samples = access(sampler["output"])
        assert len(times) == len(samples) and sampler["interpolation"] in ("LINEAR", "STEP")
        if path == "scale":
            assert all(abs(v-1) < 0.001 for row in samples for v in row)
        else:
            channels[node,path] = times, samples, sampler["interpolation"] == "STEP"
    start = min(t[0] for t, _, _ in channels.values())
    end = max(t[-1] for t, _, _ in channels.values())
    frames = round((end-start)*30)
    bones = []

    def rounded(values):
        return [round(v, 7) for v in values]

    for index in data["skins"][0]["joints"]:
        node = nodes[index]
        bind_q, bind_t = normalize(node.get("rotation", IDENTITY)), node.get("translation", ZERO)
        moves = []
        for frame in range(frames+1):
            time = start+(end-start)*frame/frames
            rotation = value_at(*channels[index,"rotation"][:2], time, True, channels[index,"rotation"][2])
            translation = value_at(*channels[index,"translation"][:2], time, False, channels[index,"translation"][2])
            delta_q = normalize(mul(inv(bind_q), normalize(rotation)))
            delta_t = rotate(inv(bind_q), tuple(x-y for x,y in zip(translation, bind_t)))
            moves.append(rounded((*delta_t, *delta_q)))
        bones.append({"name": node["name"], "bind": rounded(rest(index)[0]), "frames": moves})
    by_name = {node["name"]: i for i, node in enumerate(nodes)}
    source_forward = rounded(x-y for x,y in zip(rest(by_name["scull"])[1], rest(by_name["spine.006"])[1]))
    return {"name": clip["name"], "duration": end-start, "forward": source_forward, "bones": bones}


if __name__ == "__main__":
    if len(sys.argv) != 4:
        raise SystemExit("Uso: exportar_passo.py horse.glb place-base.rbxlx place-com-animacao.rbxlx")
    source, base, output = map(Path, sys.argv[1:])
    tree = ET.parse(base)
    container = tree.find("./Item[@class='ReplicatedStorage']")
    if container is None:
        raise ValueError("O place-base precisa do ReplicatedStorage da pista.")
    for item in container.findall("./Item"):
        if item.findtext('./Properties/string[@name="Name"]') == "HorseMotionData":
            raise ValueError("Use o build-base da pista, sem HorseMotionData.")
    payload = bake(source)
    item = ET.SubElement(container, "Item", {"class": "StringValue", "referent": "RBX247F420924304FAB83A14E27F02EBECF"})
    props = ET.SubElement(item, "Properties")
    ET.SubElement(props, "string", {"name": "Name"}).text = "HorseMotionData"
    ET.SubElement(props, "string", {"name": "Value"}).text = json.dumps(payload, separators=(",", ":"))
    tree.write(output, encoding="utf-8", xml_declaration=True)
    print(f"{payload['name']}: {len(payload['bones'])} ossos, {len(payload['bones'][0]['frames'])} amostras, {payload['duration']:.3f} s")
