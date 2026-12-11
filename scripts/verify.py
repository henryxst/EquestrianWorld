"""Verify the repository using local tools. Generated evidence stays under build/audit."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build" / "audit"


def executable(name, directory=None):
    if directory:
        candidate = (directory / (name + (".exe" if os.name == "nt" else ""))).resolve()
        if candidate.is_file():
            return str(candidate)
    else:
        result = shutil.which(name)
        if result:
            return str(Path(result).resolve())
    raise SystemExit(f"Ferramenta indisponível: {name}")


def verify_docs():
    documents = [*ROOT.glob("*.md"), *(ROOT / "docs").rglob("*.md")]
    for doc in documents:
        source = re.sub(r"(?ms)^(```|~~~).*?^\1[^\n]*", "", doc.read_text(encoding="utf-8"))
        for link in re.findall(r"\]\(([^\s)]+)\)", source):
            if "://" in link or link.startswith(("mailto:", "#")):
                continue
            destination = doc.parent / unquote(link.split("#", 1)[0])
            if not destination.exists():
                raise SystemExit(f"Link ausente em {doc.relative_to(ROOT)}: {link}")
    print(f"Links relativos verificados em {len(documents)} documentos.")


def verify_map():
    content = json.loads((BUILD / "sourcemap.json").read_text(encoding="utf-8"))
    roots = {
        ("ReplicatedStorage", "EquestrianShared"): ROOT / "src/shared",
        ("ServerScriptService", "EquestrianServer"): ROOT / "src/server",
        ("StarterPlayer", "StarterPlayerScripts", "EquestrianClient"): ROOT / "src/client",
    }
    expected = {}
    for prefix, folder in roots.items():
        for source in folder.rglob("*.luau"):
            name = source.stem
            kind = "Script" if name.endswith(".server") else "LocalScript" if name.endswith(".client") else "ModuleScript"
            expected[prefix + source.relative_to(folder).parts[:-1] + (name.removesuffix(".server").removesuffix(".client"),)] = kind

    def scripts(node, parents=()):
        for child in node.get("children", []):
            path = parents + (child["name"],)
            if child["className"] in {"Script", "LocalScript", "ModuleScript"}:
                yield path, child["className"]
            yield from scripts(child, path)

    actual = dict(scripts(content))
    if expected != actual:
        raise SystemExit(f"Sourcemap divergente: {expected.items() ^ actual.items()}")
    print(f"Sourcemap verificado para {len(actual)} scripts Roblox.")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--luau-dir", type=Path)
    cli.add_argument("--rojo", default="rojo")
    cli.add_argument("--lsp")
    cli.add_argument("--definitions", type=Path)
    cli.add_argument("--blender")
    args = cli.parse_args()
    if bool(args.lsp) != bool(args.definitions):
        cli.error("Informe --lsp e --definitions juntos.")
    if args.definitions and not args.definitions.is_file():
        cli.error("O arquivo de definições Roblox está ausente.")
    luau, analyze, compile_luau = (
        executable(name, args.luau_dir) for name in ("luau", "luau-analyze", "luau-compile")
    )
    rojo = executable(args.rojo)
    lsp = executable(args.lsp) if args.lsp else None
    blender = executable(args.blender) if args.blender else None
    git = executable("git")
    BUILD.mkdir(parents=True, exist_ok=True)
    phases = {}

    def run(label, command, cwd=ROOT, env=None, output=None):
        print(f"{label}: {subprocess.list2cmdline([str(part) for part in command])}", flush=True)
        log = output or BUILD / (label + ".log")
        with log.open("wb") as handle:
            code = subprocess.run(command, cwd=cwd, env=env, stdout=handle, stderr=subprocess.STDOUT, check=False).returncode
        phases[label] = code
        (BUILD / "resultados.json").write_text(json.dumps(phases, indent=2) + "\n", encoding="utf-8")
        if code:
            raise SystemExit(f"{label} falhou com código {code}. Consulte {log}.")

    for src in sorted((ROOT / "tests").glob("*.test.luau")):
        folder = BUILD / src.name.removesuffix(".test.luau")
        folder.mkdir(exist_ok=True)
        run(folder.name, [luau, "--coverage", src], cwd=folder, output=folder / "suite.log")
        print((folder / "suite.log").read_text(encoding="utf-8").splitlines()[-2])

    for script in sorted((ROOT / "scripts").glob("simulate-*.luau")):
        run(script.stem, [luau, script])
    run("benchmark", [luau, ROOT / "scripts/benchmark-world.luau"])
    sources = sorted((ROOT / "src").rglob("*.luau"))
    helpers = sorted([*(ROOT / "tests").rglob("*.luau"), *(ROOT / "scripts").rglob("*.luau")])
    engine_adapter_names = {
        "DataStoreAdapter", "PlayerLifecycle", "ServiceContainer", "PlayerActions",
        "RuralPieces", "RuralBuildings", "FloraRenderer",
    }
    pure = [
        file for file in sources
        if file.relative_to(ROOT).parts[1] in {"shared", "server"}
        and not file.stem.endswith((".server", "Service"))
        and file.stem not in engine_adapter_names
    ]
    run("luau-analyze", [analyze, *pure, *helpers])
    run("luau-compile", [compile_luau, "--null", *sources, *helpers])
    run("rojo-version", [rojo, "--version"])
    run("rojo-build", [rojo, "build", "default.project.json", "-o", BUILD / "EquestrianWorld.rbxlx"])
    run("rojo-sourcemap", [rojo, "sourcemap", "default.project.json", "--output", BUILD / "sourcemap.json"])
    verify_map()
    if lsp:
        run("lsp-version", [lsp, "--version"])
        run("luau-lsp", [lsp, "analyze", "--flag:LuauSolverV2=true", "--platform", "roblox",
                         "--sourcemap", BUILD / "sourcemap.json", f"--definitions:roblox={args.definitions.resolve()}",
                         *sources])
    else:
        print("Luau LSP omitido. Informe --lsp e --definitions para analisar as APIs Roblox.")
    if blender:
        directory = BUILD / "visual-fixture"
        directory.mkdir(exist_ok=True)
        env = dict(os.environ, BLENDER_USER_CONFIG=str(directory / "config"),
                   BLENDER_USER_EXTENSIONS=str(directory / "extensions"), XDG_CACHE_HOME=str(directory / "cache"))
        common = [blender, "--background", "--factory-startup", "--python-exit-code", "1"]
        mapping = directory / "rig-map.json"
        run("rig-map", [luau, "scripts/export-rig-map.luau"], output=mapping)
        run("blender-fixture", [*common, "--python", "tests/blender/roundtrip_fixture.py", "--",
                                "--rig-map", mapping, "--output", directory], env=env)
        run("blender-inspector", [*common, "--python", "tools/blender/inspect_asset.py", "--",
                                  "--input", directory / "technical_fixture.blend",
                                  "--manifest", directory / "technical_fixture.json",
                                  "--report", directory / "inspected.json"], env=env)
    else:
        print("Blender omitido. Informe --blender para reproduzir o ensaio técnico.")
    verify_docs()
    run("git-diff", [git, "diff", "HEAD", "--check"])
    print(f"Evidências em {BUILD.relative_to(ROOT)}.")


if __name__ == "__main__":
    sys.exit(main())
