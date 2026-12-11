"""Render technical views from the Luau Vale export. Requires matplotlib and numpy."""

import argparse
from collections import defaultdict
import csv
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import to_rgb
from matplotlib.lines import Line2D
from matplotlib.patches import Patch, Rectangle
import numpy as np


BACKGROUND = "#f7f3e8"
INK = "#263d35"
MATERIALS = {
    "capim": "#879961", "folhas": "#486a58", "terra": "#b2835b",
    "terra_seca": "#bb9568", "lama": "#866a53", "areia": "#bba77e", "rocha": "#92928a",
}
HOUSE_COLORS = {
    "baias": "#8d4b34", "deposito": "#758751", "administracao": "#58755e",
    "descanso": "#a17955", "alimentos": "#758751", "equipamentos": "#537981", "cavalos": "#a65c47",
}


def read_layout(path):
    index = defaultdict(list)
    with path.open(encoding="utf-8", newline="") as stream:
        for kind, *record in csv.reader(stream, delimiter="\t"):
            index[kind].append(record)
    return index


def surface(data):
    size, _, step, _ = map(int, data["meta"][0])
    n = size // step
    records = data["terrain"]
    x = np.array([float(row[0]) for row in records]).reshape(n, n)
    z = np.array([float(row[1]) for row in records]).reshape(n, n)
    y = np.array([float(row[2]) for row in records]).reshape(n, n)
    water = np.array([row[3] == "agua" for row in records]).reshape(n, n)
    brush = np.array([to_rgb("#558492" if row[3] == "agua" else MATERIALS[row[4]]) for row in records]).reshape(n, n, 3)
    dz, dx = np.gradient(y, step, step)
    relief = np.clip(1 + (-dx*0.19 + dz*0.13)/(1+dx*dx+dz*dz)**0.5 + (y-18)*0.0017, 0.76, 1.21)
    relief[water] = 1
    return size, x, z, y, water, np.clip(brush*relief[:, :, None], 0, 1)


def style(axis):
    axis.set_facecolor(BACKGROUND)
    axis.tick_params(labelsize=7, colors=INK)
    for side in axis.spines.values():
        side.set_color("#b9b4a5")


def base_map(axis, data, scene):
    size, x, z, y, water, colors = scene
    axis.imshow(colors, extent=(-size/2, size/2, -size/2, size/2), origin="lower", interpolation="nearest")
    axis.contour(x, z, np.ma.masked_where(water, y), levels=list(range(10, 73, 6)),
                 colors="#ede8bb", alpha=0.30, linewidths=0.40)
    for name, ax, az, bx, bz, _ in data["road"]:
        axis.plot([float(ax), float(bx)], [float(az), float(bz)],
                  color="#f3cea0" if "Trilha" not in name else "#f4e0ac", alpha=0.86, linewidth=0.70)
    for kind, px, pz, scale, variant, *_ in data["flora"]:
        if kind in ("arvore", "pedra", "margem"):
            color = {"arvore": "#294838", "pedra": "#e1d7bd", "margem": "#254f4b"}[kind]
            axis.scatter(float(px), float(pz), s=(4+int(variant)*3)*float(scale),
                         color=color, linewidths=0, alpha=0.85)
    for name, px, pz, width, depth in data["pen"]:
        footprint(axis, px, pz, width, depth, "#5b4830", fill=False, linewidth=1.2)
    for name, px, pz, width, depth, key in data["house"]:
        footprint(axis, px, pz, width, depth, HOUSE_COLORS[key], linewidth=0.85, edge="#f8e7c9")
    footprint(axis, *data["bridge"][0], "#73533c", edge="#e1bc8d")
    axis.set_aspect("equal")
    axis.invert_yaxis()
    axis.set_xlabel("X · studs", fontsize=8, color=INK)
    axis.set_ylabel("Z · studs", fontsize=8, color=INK)
    style(axis)


def footprint(axis, px, pz, width, depth, color, fill=True, linewidth=0.8, edge=None):
    x, z, w, d = map(float, (px, pz, width, depth))
    axis.add_patch(Rectangle((x-w/2, z-d/2), w, d, facecolor=color if fill else "none",
                             edgecolor=edge or color, linewidth=linewidth, zorder=15))


def marker(axis, label, x, z):
    axis.text(x, z, label, va="center", ha="center", color="#fff4dc", fontsize=7, fontweight="bold", zorder=20,
              bbox={"boxstyle": "circle,pad=0.3", "facecolor": INK, "edgecolor": "#ecdbb7", "linewidth": 0.8})


def finish(fig, title, subtitle, output):
    fig.patch.set_facecolor(BACKGROUND)
    fig.text(0.075, 0.953, title, fontsize=28, fontweight="bold", color=INK, va="top")
    fig.text(0.076, 0.883, subtitle, fontsize=10, color="#53685b")
    fig.text(0.076, 0.028, "Prévia técnica gerada pelo Luau do projeto · Sem captura do Roblox Studio",
             fontsize=8, color=INK)
    fig.savefig(output, dpi=150, facecolor=BACKGROUND)
    plt.close(fig)


def landscape(data, scene, output):
    fig = plt.figure(figsize=(12, 8))
    axis = fig.add_axes([0.07, 0.10, 0.72, 0.76])
    base_map(axis, data, scene)
    axis.set_xlim(-192, 192)
    axis.set_ylim(192, -192)
    sites = {key:(float(x),float(z)) for key,x,z,_,_ in data["pad"]}
    points = {key:(title,float(x),float(z)) for title,x,z,key in data["interest"]}
    lake_x,lake_z,*_ = map(float,data["lake"][0])
    bridge_x,bridge_z,*_ = map(float,data["bridge"][0])
    labels = [
        ("Haras inicial", *sites["haras"]), ("Vila comercial", *sites["vila"]), points["selvagem"],
        points["mirante"], points["fazenda"], ("Lago da Vargem",lake_x,lake_z),
        points["pista"], points["exposicao"], ("Ponte dos Marchadores",bridge_x,bridge_z),
        ("Lotes do haras", (sites["lote_2"][0]+sites["lote_5"][0])/2, sites["lote_2"][1]),
    ]
    for i, (name, px, pz) in enumerate(labels, start=1):
        marker(axis, str(i), px, pz)
        fig.text(0.755, 0.805-(i-1)*0.043, f"{i:02d}   {name}", fontsize=9, color=INK, weight="medium")
    for name, px, pz, width, depth in data["pad"]:
        if name.startswith("lote_"):
            footprint(axis, px, pz, width, depth, "#e6d0a2", fill=False)
    axis.plot([-174, -134], [174, 174], linewidth=3, color="#fcf5dd")
    axis.text(-154, 168, "40 studs", ha="center", fontsize=7, color="#fff7e3")
    key = [Patch(facecolor=MATERIALS["capim"], label="Pastagem"),
           Patch(facecolor=MATERIALS["folhas"], label="Mata e margem"),
           Patch(facecolor="#558492", label="Água"),
           Patch(facecolor=MATERIALS["rocha"], label="Afloramento"),
           Line2D([0], [0], color=MATERIALS["terra"], label="Caminho")]
    fig.legend(handles=key, loc="lower right", bbox_to_anchor=(0.952, 0.12), frameon=False, fontsize=9)
    span, seed, *_ = data["meta"][0]
    finish(fig, "Vale dos Marchadores", f"Planta geral · {span} × {span} studs · Seed {seed} · Fase 17", output)


def settlements(data, scene, output):
    fig, (haras, vila) = plt.subplots(1, 2, figsize=(12, 7))
    fig.subplots_adjust(top=0.84, bottom=0.21, left=0.08, right=0.95, wspace=0.24)
    for axis, label, bounds in [(haras, "Haras inicial", (-155, -73, 82, 15)),
                                 (vila, "Vila comercial", (-153, -60, -80, -126))]:
        base_map(axis, data, scene)
        axis.set_xlim(bounds[0], bounds[1])
        axis.set_ylim(bounds[2], bounds[3])
        axis.set_title(label, fontsize=14, color=INK, loc="left", pad=11)
    for i, (label, x, z, width, depth, code) in enumerate(data["house"], start=1):
        axis = haras if i<=4 else vila
        marker(axis, str(i), float(x), float(z))
        if i<=4:
            fig.text(0.08+(i-1)%2*0.22, 0.142-(i-1)//2*0.044, f"{i}   {label}", fontsize=9, color=INK)
        else:
            fig.text(0.55+(i-5)%2*0.19, 0.142-(i-5)//2*0.044, f"{i}   {label}", fontsize=9, color=INK)
    for key, x, z in data["vendor"]:
        vila.scatter(float(x), float(z), color="#fff0bb", edgecolor=INK, marker="D", s=34, zorder=20)
    sx, sz, width, depth = data["spawn"][0]
    haras.scatter(float(sx), float(sz), color="#fff0bb", edgecolor=INK, marker="D", s=40, zorder=20)
    haras.annotate("Entrada", (float(sx)+1, float(sz)-3), fontsize=8, color="#f8f1da")
    fig.text(0.73, 0.098, "◆ Interação com NPC", fontsize=9, color=INK)
    finish(fig, "Haras e vila comercial", "Implantação dos edifícios, das entradas e dos pontos de interação", output)


def profiles(data, scene, output):
    fig, axes = plt.subplots(2, 1, figsize=(10, 7.5))
    fig.subplots_adjust(top=0.83, bottom=0.14, hspace=0.52, left=0.12, right=0.93)
    _, x, z, y, water, _ = scene
    bridge_x, bridge_z, length, _ = map(float, data["bridge"][0])
    lake_x,lake_z,*_ = map(float,data["lake"][0])
    waterline = float(data["meta"][0][3])
    for axis, center, title, limits in [(axes[0], bridge_z, "Rio principal · ponte", (-35, 37)),
                                        (axes[1], lake_z, "Lago da Vargem · margem oeste e leito", (lake_x-45,lake_x+29))]:
        match = int(np.argmin(abs(z[:, 0]-center)))
        xx = x[match]
        yy = y[match]
        axis.fill_between(xx, 0, yy, color="#987451", alpha=0.90)
        axis.plot(xx, yy, color="#504136", linewidth=1.15)
        axis.fill_between(xx, yy, waterline, where=water[match], color="#568893", alpha=0.93, interpolate=True)
        if center == bridge_z:
            axis.plot([bridge_x-length/2, bridge_x+length/2],[18,18], color="#4d372a", linewidth=4, label="Tablado a 18 studs")
            axis.legend(loc="upper right", frameon=False)
        axis.set_title(title, loc="left", color=INK, fontsize=12, pad=10)
        axis.set(xlim=limits, ylim=(0,25), xlabel="X · studs", ylabel="Altura · studs")
        style(axis)
    finish(fig, "Cortes de terreno", f"Perfis amostrados da malha analítica · Água a {waterline:g} studs", output)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("layout", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    data = read_layout(args.layout)
    scene = surface(data)
    landscape(data, scene, args.output/"Vale-Fase17-planta.png")
    settlements(data, scene, args.output/"Vale-Fase17-haras-vila.png")
    profiles(data, scene, args.output/"Vale-Fase17-cortes.png")


if __name__ == "__main__":
    main()
