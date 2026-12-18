#!/usr/bin/env python3
"""Prévia visual do TBDb v0.5.12 (não é textura do jogo).

Combina as duas imagens de tapete com as pegadas REAIS dos objetos nativos,
exportadas pelo teste do mock (TBDB_DUMP=...), para conferir o resultado:
  TBDB_DUMP=/tmp/dump.json texlua tests/test_mat_v0512.lua Global.lua
  python3 tools/gerar_previa.py /tmp/dump.json
Os blocos nativos são opacos, como no TTS: o que a prévia mostra de tapete é
exatamente o que o jogador verá.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"
# Assentos do teste: posição, "direita" e "frente" no plano x/z.
SEATS = {  # mesmos quadros do teste: frente=(sen y, cos y), direita=(cos y, -sen y)
    "White": ((0, -10), (1, 0), (0, 1)),
    "Brown": ((0, 10), (-1, 0), (0, -1)),
    "Red": ((-10, 0), (0, -1), (1, 0)),
    "Blue": ((10, 0), (0, 1), (-1, 0)),
}
X1, X2, Z1, Z2 = 1.95, 9.55, 1.80, 9.52   # tapete do jogador (layout)
COLORS = {
    "ACTIONBAR": (26, 43, 59), "PILE": (56, 64, 79), "MAPSLOT": (61, 51, 79),
    "MAPINVZONE": (48, 56, 84), "TERRAINSLOT": (102, 74, 41), "TERRAININVZONE": (97, 71, 36),
    "FIELDBOARD": (33, 92, 133), "TRACKBOARD": (56, 66, 77), "PLAYERHEADER": (28, 51, 69),
    "CARD": (38, 82, 133), "DECKTOP": (38, 82, 133), "MARKET": (64, 82, 120),
    "MAPSHOP": (61, 51, 79), "TERRAINSHOP": (102, 74, 41), "SHARED": (30, 77, 115),
}


def color_for(memo):
    return COLORS.get(memo.split("|")[0], (60, 70, 80))


TABLE = (36, 29, 27)  # cor de "mesa" da prévia: aparece nas folgas entre as peças
TILE_FILES = {"PLAYERMAT_HAND": "Mao", "PLAYERMAT": "Base", "PLAYERMAT_TRACK": "Trilha"}


def seat_composite(items, scale):
    w, h = round((X2 - X1) * scale), round((Z2 - Z1) * scale)
    img = Image.new("RGB", (w, h), TABLE)
    d = ImageDraw.Draw(img)
    # peças do assento, cada uma na sua posição real (com a folga entre elas)
    for it in items:
        kind = it["memo"].split("|")[0]
        if kind not in TILE_FILES or it["tag"] != "Custom_Tile":
            continue
        tex = Image.open(ROOT / "Assets" / f"TBDb_Tapete_{TILE_FILES[kind]}_v0.5.12.png").convert("RGB")
        tw, th = round(it["w"] * scale), round(it["d"] * scale)
        x = round((it["x"] - it["w"] / 2 - X1) * scale)
        y = round((Z2 - it["z"] - it["d"] / 2) * scale)
        img.paste(tex.resize((tw, th), Image.LANCZOS), (x, y))
    order = ["PLAYERHEADER", "ACTIONBAR", "FIELDBOARD", "TRACKBOARD", "PILE", "MAPSLOT",
             "MAPINVZONE", "TERRAINSLOT", "TERRAININVZONE", "CARD", "DECKTOP"]
    items = sorted(items, key=lambda i: order.index(i["memo"].split("|")[0]) if i["memo"].split("|")[0] in order else 99)
    for it in items:
        if it["memo"].split("|")[0] not in COLORS:
            continue
        x1 = (it["x"] - it["w"] / 2 - X1) * scale
        x2 = (it["x"] + it["w"] / 2 - X1) * scale
        y1 = (Z2 - it["z"] - it["d"] / 2) * scale
        y2 = (Z2 - it["z"] + it["d"] / 2) * scale
        d.rectangle([x1, y1, x2, y2], fill=color_for(it["memo"]), outline=(120, 135, 150))
    return img


def main():
    dump = json.load(open(sys.argv[1]))
    out = ROOT / "Docs"
    out.mkdir(exist_ok=True)

    # 1) um assento, 150 px por unidade
    s1 = 150
    seat_composite([i for i in dump if i["scope"] == "White"], s1).save(out / "previa_tapete_jogador_v0.5.12.png")

    # 2) mesa inteira, 4 assentos + loja central, vista de cima (+z para cima)
    s2 = 46
    R = 11.0
    size = round(2 * R * s2)
    canvas = Image.new("RGB", (size, size), TABLE)
    cx = cy = size / 2
    comp = seat_composite
    for pid, ((px, pz), (rx, rz), (fx, fz)) in SEATS.items():
        src = comp([i for i in dump if i["scope"] == pid], s2)

        def src_uv(X, Y):
            x, z = (X - cx) / s2, (cy - Y) / s2
            dx = (x - px) * rx + (z - pz) * rz
            dz = (x - px) * fx + (z - pz) * fz
            return (dx - X1) * s2, (Z2 - dz) * s2

        u0, v0 = src_uv(0, 0)
        u1, v1 = src_uv(1, 0)
        u2, v2 = src_uv(0, 1)
        mask = Image.new("L", src.size, 255)
        coef = (u1 - u0, u2 - u0, u0, v1 - v0, v2 - v0, v0)
        warped = src.transform(canvas.size, Image.AFFINE, coef, resample=Image.BICUBIC)
        wmask = mask.transform(canvas.size, Image.AFFINE, coef, resample=Image.NEAREST)
        canvas.paste(warped, (0, 0), wmask)
    # tapete central + lojas
    cm = Image.open(ROOT / "Assets" / "TBDb_Tapete_Loja_v0.5.12.png").convert("RGB")
    cs = round(3.90 * s2)
    cm = cm.resize((cs, cs), Image.LANCZOS)
    canvas.paste(cm, (round(cx - cs / 2), round(cy - cs / 2)))
    d = ImageDraw.Draw(canvas)
    for it in [i for i in dump if i["scope"] == "world"]:
        x1, x2 = cx + (it["x"] - it["w"] / 2) * s2, cx + (it["x"] + it["w"] / 2) * s2
        y1, y2 = cy - (it["z"] + it["d"] / 2) * s2, cy - (it["z"] - it["d"] / 2) * s2
        d.rectangle([x1, y1, x2, y2], fill=color_for(it["memo"]), outline=(120, 135, 150))
    f = ImageFont.truetype(FONT, 14)
    for pid, ((px, pz), _, (fx, fz)) in SEATS.items():
        d.text((cx + px * s2 - 20 + (-fx * 30), cy - pz * s2 - 8 + (fz * 30)), pid, font=f, fill=(190, 200, 210))
    canvas.save(out / "previa_mesa_v0.5.12.png")
    print("OK", out / "previa_tapete_jogador_v0.5.12.png", out / "previa_mesa_v0.5.12.png")


if __name__ == "__main__":
    main()
