"""Build and structurally verify all Rojo places without publishing them."""

import argparse
import json
from pathlib import Path
import subprocess
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
PLACES = ("home", "market", "competition", "breeding", "wild", "training", "exhibition")


def build(rojo: str, destination: Path):
    destination.mkdir(parents=True, exist_ok=True)
    report = {}
    for place in PLACES:
        project = ROOT / "projects" / (place + ".project.json")
        xml = destination / f"{place}.rbxlx"
        sourcemap = destination / f"{place}.sourcemap.json"
        subprocess.run([rojo, "build", str(project), "-o", str(xml)], check=True, cwd=ROOT)
        subprocess.run([rojo, "sourcemap", str(project), "--include-non-scripts", "--output", str(sourcemap)], check=True, cwd=ROOT)
        place_tree = ET.parse(xml).getroot()
        markers = []
        for instance in place_tree.iter("Item"):
            if instance.get("class") != "StringValue":
                continue
            property_list = instance.find("Properties")
            properties = {prop.get("name"): prop.text for prop in property_list} if property_list is not None else {}
            if properties.get("Name") == "EquestrianWorldId":
                markers.append(properties.get("Value"))
        assert markers == ["WORLD_" + place.upper()], (place, markers)
        jsonmap = json.loads(sourcemap.read_text(encoding="utf-8"))
        roots = {layer["name"] for layer in jsonmap["children"]}
        assert {"ReplicatedStorage", "ServerScriptService", "StarterPlayer", "ServerStorage"} <= roots
        report[place] = {"status": "build", "world": markers[0], "xml_bytes": xml.stat().st_size}
    (destination / "resultados.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rojo", default="rojo")
    parser.add_argument("--output", type=Path, default=ROOT / "build" / "places")
    args = parser.parse_args()
    rojo = str(Path(args.rojo).absolute()) if "/" in args.rojo or "\\" in args.rojo else args.rojo
    build(rojo, args.output.absolute())
