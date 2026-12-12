"""Draw a technical timeline from simulate-living-world.luau."""

import argparse
import csv
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Patch, Rectangle

PAPER = "#f6f0e3"
INK = "#23352c"
LANES = ("Atendimento", "Manada", "Clima")
PALETTE = {
    "turno 1": "#718859", "turno 2": "#627d89", "turno 3": "#63516f",
    "repouso": "#676e81", "pastar": "#8b9a52", "beber": "#4b8591",
    "deslocar": "#b38c62", "sol": "#d4a373", "tempestade": "#48596a",
}


def figure(layout: Path, output: Path):
    with layout.open(encoding="utf-8", newline="") as stream:
        data = list(csv.reader(stream, delimiter="\t"))
    schedule = [row for row in data if row[0] == "hora"]
    cases = [row for row in data if row[0] == "cenario"]
    fig = plt.figure(figsize=(12.6, 7.25), facecolor=PAPER)
    fig.text(.08, .93, "Um dia no Vale", size=36, weight="bold", color=INK, va="top")
    fig.text(.082, .818, "FASE 19   /   ROTINAS, CLIMA E MANADA", size=11, weight="bold", color="#52675a")
    axis = fig.add_axes([.205, .51, .711, .25])
    axis.set(xlim=(0, 24), ylim=(-.5, 2.5), yticks=(2, 1, 0), yticklabels=LANES)
    axis.set_xticks(range(0, 25, 3), [f"{h:02d} h" for h in range(0, 25, 3)])
    axis.tick_params(axis="both", length=0, labelsize=10, pad=8, colors=INK)
    axis.set_facecolor(PAPER)
    for spine in axis.spines.values():
        spine.set_visible(False)
    for _, h, action, shift, herd, weather in schedule:
        for index, category in enumerate((f"turno {shift}", herd, weather)):
            axis.add_patch(Rectangle((int(h)+.03, 2-index-.30), .94, .60, facecolor=PALETTE[category],
                                     edgecolor=PAPER, linewidth=.15,
                                     hatch="////" if index == 0 and "abrigado" in action else None))
    keys = [Patch(facecolor=color, label=key.capitalize()) for key, color in PALETTE.items()]
    fig.legend(handles=keys, loc="center", bbox_to_anchor=(.55, .42), ncol=5, fontsize=9, frameon=False)
    fig.text(.082, .36, "Cenários reproduzidos em Luau", size=18, color=INK, weight="bold")
    for index, (_, key, result) in enumerate(cases):
        x = .082+(.46 if index >= 5 else 0)
        y = .30-(index % 5)*.047
        fig.text(x, y, f"{key}   {result}", size=9.4, color=INK)
    fig.text(.082, .036, "Prévia técnica derivada do simulador · Traço no atendimento indica mudança para abrigo",
             size=9, color="#52675a")
    fig.savefig(output, dpi=150, facecolor=PAPER)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("layout", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    figure(args.layout, args.output)
