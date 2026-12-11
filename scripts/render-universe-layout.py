"""Produce the Fase 18 technical preview from the authoritative Luau map data."""

import argparse
import csv
from collections import defaultdict
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon, Rectangle

PAPER = "#f6f0e3"
INK = "#23352c"
MUTED = "#516052"
OLIVE = "#829367"
ROAD = "#d5ae80"
BLUE = "#548698"
GOLD = "#d4a373"
DARK = "#263c33"


def layout(path):
    records = defaultdict(list)
    with path.open(encoding="utf-8", newline="") as stream:
        for kind, *row in csv.reader(stream, delimiter="\t"):
            records[kind].append(row)
    return records


def margin(axis, bounds):
    axis.set(xlim=bounds[:2], ylim=bounds[2:], aspect="equal")
    axis.set_facecolor(OLIVE)
    axis.set_xticks([])
    axis.set_yticks([])
    for edge in axis.spines.values():
        edge.set_color("#556448")


def mark(axis, x, z, label):
    axis.text(x, z, label, ha="center", va="center", color=PAPER, fontsize=9, weight="bold", zorder=5,
              bbox={"boxstyle": "circle,pad=.27", "facecolor": DARK, "edgecolor": PAPER, "linewidth": .6})


def visual(source, output):
    fig = plt.figure(figsize=(13, 8), facecolor=PAPER)
    fig.text(.06, .94, "Equestrian World", color=INK, fontsize=37, weight="bold", va="top")
    fig.text(.063, .854, "FASE 18   /   TERRITÓRIO, COMÉRCIO E VIAGENS", color=MUTED, fontsize=10, weight="bold")
    vale = fig.add_axes([.06, .136, .425, .63])
    market = fig.add_axes([.54, .35, .39, .416])
    fig.text(.06, .786, "Vale dos Marchadores", color=INK, fontsize=19, weight="bold")
    fig.text(.54, .786, "Centro Comercial", color=INK, fontsize=19, weight="bold")

    margin(vale, (-192, 192, 192, -192))
    river = [(float(x), float(z)) for x, z in source["river"]]
    xs, zs = zip(*river)
    vale.plot(xs, zs, color=BLUE, linewidth=11, solid_capstyle="butt")
    for x1, z1, x2, z2 in source["road"]:
        vale.plot([float(x1), float(x2)], [float(z1),float(z2)], color=ROAD, linewidth=1.35, alpha=.9)
    for i, (_, px, pz, wa, db, territory, cut, cost) in enumerate(source["plot"], 1):
        x,z,a,b,extent,c = map(float,(px,pz,wa,db,territory,cut))
        contour=[(-a+c,-extent),(a-c,-extent),(a,-extent+c),(a,extent-c),
                 (a-c,extent),(-a+c,extent),(-a,extent-c),(-a,-extent+c)]
        vale.add_patch(Polygon([(x+dx,z+dz) for dx,dz in contour], closed=True,
                               alpha=.85, edgecolor=PAPER, facecolor="#566c51", linewidth=.9))
        vale.add_patch(Rectangle((x-a,z-b),2*a,2*b, fill=False, edgecolor="#f1d1a2", linestyle="--", linewidth=.61))
        mark(vale,x,z,str(i))
    margin(market,(-70,70,59,-59))
    for path in source["marketpath"]:
        x,z,w,d=map(float,path)
        market.add_patch(Rectangle((x-w/2,z-d/2),w,d,facecolor=ROAD,edgecolor="none"))
    x,z,w,d=map(float,source["terminal"][0])
    market.add_patch(Rectangle((x-w/2,z-d/2),w,d,facecolor="#735745",edgecolor=PAPER,linewidth=.8))
    palette=["#788952","#4e767d","#9f634e","#a27754","#587660","#5c7d77"]
    for i, (_, px,pz, width,depth) in enumerate(source["shop"],1):
        x,z,w,d=map(float,(px,pz,width,depth))
        market.add_patch(Rectangle((x-w/2,z-d/2),w,d,facecolor=palette[i-1],edgecolor=PAPER,linewidth=1.2))
        mark(market,x,z,str(i))
    for px,pz in source["vendor"]:
        market.scatter(float(px),float(pz),c=[PAPER],edgecolors=INK,s=18,marker="D")
    for key, x,z in source["station"]:
        mark(vale if key=="WORLD_HOME" else market, float(x),float(z),"E")
    for i,(title,*_) in enumerate(source["shop"],1):
        fig.text(.545+((i-1)%2)*.22,.292-((i-1)//2)*.043,f"{i:02d}   {title}",fontsize=9,color=INK)
    fig.text(.062,.092,"Contorno claro: parcela  ·  Tracejado: envelope de construção  ·  E: estação",fontsize=9,color=INK)
    fig.text(.546,.126,"◆ Atendimento   ·   Lojas 24 h   ·   E: estação",fontsize=9,color=INK)
    fig.text(.061,.038,"Prévia técnica gerada dos catálogos e coordenadas do jogo · Sem captura do Roblox Studio",fontsize=9,color=MUTED)
    fig.savefig(output,dpi=150,facecolor=PAPER)


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("layout",type=Path)
    parser.add_argument("output",type=Path)
    args=parser.parse_args()
    visual(layout(args.layout),args.output)
