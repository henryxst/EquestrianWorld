"""Draw a technical preview from the exact coordinates exported by Luau."""
import csv
import sys

import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle

TITLES = {
    "WORLD_BREEDING": "Centro de Reprodução",
    "WORLD_TRAINING": "Centro de Treinamento",
    "WORLD_COMPETITION": "Parque de Competições",
    "WORLD_EXHIBITION": "Parque de Exposições",
}
COLORS = {"ground": "#e4e8d7", "arena": "#d7ba87", "facility": "#a3664d"}


def main(source, output):
    with open(source, encoding="utf-8-sig", newline="") as file:
        data = list(csv.DictReader(file, delimiter="\t"))
    fig, axes = plt.subplots(2, 2, figsize=(12, 10), layout="constrained")
    fig.suptitle("Equestrian World · Fase 20\nPlanta técnica dos Places locais", fontsize=19, color="#243727")
    for (place, title), ax in zip(TITLES.items(), axes.flat):
        for row in data:
            if row["place"] != place:
                continue
            x, z, w, d = (float(row[key]) for key in ("x", "z", "width", "depth"))
            kind = row["type"]
            if kind in COLORS:
                ax.add_patch(Rectangle((x - w / 2, z - d / 2), w, d, facecolor=COLORS[kind], edgecolor="#56624b"))
            if kind == "ground":
                ax.set_xlim(x - w / 2 - 4, x + w / 2 + 4)
                ax.set_ylim(z + d / 2 + 4, z - d / 2 - 4)
            elif kind in ("facility", "arena"):
                ax.annotate(row["name"], (x, z), xytext=(0, 9), textcoords="offset points",
                            ha="center", fontsize=8, color="#232720",
                            bbox={"facecolor": "#fffaf0", "alpha": 0.92, "edgecolor": "none", "pad": 2})
            else:
                ax.scatter([x], [z], color="#2b5b75" if kind == "arrival" else "#273521",
                           marker="o" if kind == "arrival" else "D", s=21)
                ax.annotate(row["name"], (x, z), xytext=(8, 0), textcoords="offset points", fontsize=8)
        ax.set_title(title, fontsize=13, color="#243727")
        ax.set_aspect("equal")
        ax.set_xlabel("X · studs")
        ax.set_ylabel("Z · studs")
    fig.savefig(output, dpi=150, facecolor="#f8f6ed")


if __name__ == "__main__":
    main(*sys.argv[1:])
