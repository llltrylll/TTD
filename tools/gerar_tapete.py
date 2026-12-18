#!/usr/bin/env python3
"""Gerador dos tapetes visuais do TBDb (v0.5.12).

Desenha o tapete do jogador e o tapete central a partir do layout REAL do
Global.lua (via tools/export_layout.lua). Nada é copiado à mão: se uma
coordenada mudar no Global.lua, basta rodar este script de novo.

Regras visuais (ver Docs/LEIAME_TBDb_v0.5.12.md):
  * só linhas, colchetes de canto, marcas '+' e texto monoespaçado;
  * sem imagens geradas por IA, sem pacotes de ícones, sem ilustrações;
  * nenhum botão falso: ações continuam sendo objetos nativos do TTS;
  * textos dinâmicos (contagens, nomes de cartas, cor do assento) ficam nos
    objetos nativos, não na imagem.

Uso (a partir da raiz do repositório):
  python3 tools/gerar_tapete.py
  python3 tools/gerar_tapete.py --global Global.lua --out Assets \
      --fixture tests/fixtures/mat_geometry_v0512.lua
"""
import argparse
import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

PPU = 256   # pixels de textura por unidade do TTS
SS = 2      # supersampling (suaviza as linhas finas)

FONT_REG = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"
FONT_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"

# Paleta discreta: fundo escuro, linhas cinza, texto claro e poucas cores de
# destaque, uma por categoria (mesmas famílias de cor dos blocos do Global.lua).
C = {
    "bg": (13, 17, 22),
    "line": (70, 82, 94),
    "dim": (40, 50, 60),
    "strong": (104, 118, 132),
    "text": (214, 222, 230),
    "mute": (126, 140, 154),
    "blue": (88, 166, 214),     # ações e deck
    "gray": (154, 167, 179),    # cemitério
    "slate": (127, 147, 176),   # inovação
    "violet": (176, 127, 196),  # invocação
    "gold": (201, 180, 88),     # extras
    "indigo": (124, 134, 216),  # mapas
    "brown": (200, 136, 74),    # terrenos
    "green": (93, 179, 138),    # campo
    "red": (216, 112, 79),      # trilha
}

_font_cache = {}


def font(size, bold=False):
    key = (size, bold)
    if key not in _font_cache:
        _font_cache[key] = ImageFont.truetype(FONT_BOLD if bold else FONT_REG, int(size * SS))
    return _font_cache[key]


def mix(color, bg, t):
    """Mistura color com bg (t=1 mantém color)."""
    return tuple(int(round(bg[i] + (color[i] - bg[i]) * t)) for i in range(3))


class Surface:
    """Superfície em unidades do TTS; +z para cima na imagem."""

    def __init__(self, x1, x2, z1, z2):
        self.x1, self.x2, self.z1, self.z2 = x1, x2, z1, z2
        self.w = round((x2 - x1) * PPU)
        self.h = round((z2 - z1) * PPU)
        self.img = Image.new("RGB", (self.w * SS, self.h * SS), C["bg"])
        self.d = ImageDraw.Draw(self.img)

    def X(self, x):
        return (x - self.x1) * PPU * SS

    def Y(self, z):
        return (self.z2 - z) * PPU * SS

    def line(self, p, q, color, width=2, dash=None):
        (xa, za), (xb, zb) = p, q
        a = (self.X(xa), self.Y(za))
        b = (self.X(xb), self.Y(zb))
        wpx = max(1, int(round(width * SS)))
        if not dash:
            self.d.line([a, b], fill=color, width=wpx)
            return
        on, off = dash[0] * SS, dash[1] * SS
        dx, dy = b[0] - a[0], b[1] - a[1]
        length = (dx * dx + dy * dy) ** 0.5
        if length == 0:
            return
        ux, uy = dx / length, dy / length
        pos = 0.0
        while pos < length:
            end = min(pos + on, length)
            self.d.line([(a[0] + ux * pos, a[1] + uy * pos), (a[0] + ux * end, a[1] + uy * end)],
                        fill=color, width=wpx)
            pos += on + off

    def rect(self, x1, x2, z1, z2, color, width=2, dash=None):
        self.line((x1, z1), (x2, z1), color, width, dash)
        self.line((x2, z1), (x2, z2), color, width, dash)
        self.line((x2, z2), (x1, z2), color, width, dash)
        self.line((x1, z2), (x1, z1), color, width, dash)

    def brackets(self, x1, x2, z1, z2, color, ln=0.10, width=3):
        for (cx, sx) in ((x1, 1), (x2, -1)):
            for (cz, sz) in ((z1, 1), (z2, -1)):
                self.line((cx, cz), (cx + sx * ln, cz), color, width)
                self.line((cx, cz), (cx, cz + sz * ln), color, width)

    def plus(self, x, z, color, r=0.04, width=2):
        self.line((x - r, z), (x + r, z), color, width)
        self.line((x, z - r), (x, z + r), color, width)

    def text(self, x, z, s, size, color, bold=False, anchor="mm"):
        self.d.text((self.X(x), self.Y(z)), s, font=font(size, bold), fill=color, anchor=anchor)

    def text_vertical(self, x, z, s, size, color, bold=False):
        """Texto girado 90° (lê de baixo para cima), centrado em (x, z)."""
        f = font(size, bold)
        l, t, r, b = self.d.textbbox((0, 0), s, font=f, anchor="ls")
        w, h = r - l + 8 * SS, (b - t) + 8 * SS
        tmp = Image.new("L", (w, h), 0)
        ImageDraw.Draw(tmp).text((4 * SS - l, h - 4 * SS - b), s, font=f, fill=255, anchor="ls")
        tmp = tmp.rotate(90, expand=True)
        px_ = int(round(self.X(x) - tmp.width / 2))
        py_ = int(round(self.Y(z) - tmp.height / 2))
        self.img.paste(Image.new("RGB", tmp.size, color), (px_, py_), tmp)

    def save(self, path):
        out = self.img.resize((self.w, self.h), Image.LANCZOS)
        out.save(path, optimize=True)
        return out


class Geometry:
    """Guarda cada moldura desenhada para os testes conferirem alinhamento."""

    def __init__(self):
        self.items = []

    def add(self, zid, kind, x1, x2, z1, z2):
        self.items.append({"id": zid, "kind": kind, "x1": round(x1, 4), "x2": round(x2, 4),
                           "z1": round(z1, 4), "z2": round(z2, 4)})


# ---------------------------------------------------------------------------
# Tapete do jogador (coordenadas locais do assento: dx à direita, dz à frente)
#
# Os blocos nativos (barra de ações, 5 pilhas, mapas/terrenos, campo e trilha)
# são OPACOS e ficam acima do tapete. Por isso o tapete só desenha o que de
# fato aparece: a coluna-índice da esquerda, a moldura da mão, as réguas nas
# folgas entre faixas, as divisórias entre células e a entrada/saída/curva
# da trilha. Não há números de casas nem caixas de ação: esses textos são
# botões nativos e continuam sendo.
# ---------------------------------------------------------------------------

SUPPORT = [  # (chave dx no layout, id, cor)
    ("deck_dx", "DECK", "blue"),
    ("discard_dx", "DISCARD", "gray"),
    ("innovation_dx", "INNOVATION", "slate"),
    ("invocation_dx", "INVOCATION", "violet"),
    ("extras_dx", "EXTRAS", "gold"),
]
# Tamanho dos blocos de inventário: literal {0.86,0.05,0.86} no Global.lua
# (add_map_zones / add_terrain_zones). O teste confere que ainda é verdade.
INVENTORY_ZONE = 0.86
# Blocos nativos: tamanho de ACTIONBAR e dos tabuleiros vem do layout.
HAND_X = (2.38, 9.12)  # extensão das cartas da mão (até 7 cartas, passo 0.95)


def build_player_tile(L, geo, tile):
    """Uma das três peças do assento (mão/ações, base, trilha), como no jogo físico.

    Todo o conteúdo é calculado em coordenadas do assento e recortado pela
    superfície da peça; só a peça dona de cada elemento o desenha.
    """
    x1, x2 = L["mat_x_min"], L["mat_x_max"]
    z1, z2 = tile["z1"], tile["z2"]
    s = Surface(x1, x2, z1, z2)
    g = geo.add
    px = 1.0 / PPU

    # Moldura própria da peça (dupla): deixa claro que cada peça é separada.
    s.rect(x1 + 3 * px, x2 - 3 * px, z1 + 3 * px, z2 - 3 * px, C["strong"], 3)
    s.rect(x1 + 10 * px, x2 - 10 * px, z1 + 10 * px, z2 - 10 * px, C["dim"], 2)
    g("tile:" + tile["id"], "tile", x1, x2, z1, z2)

    # --- faixas verticais (tudo derivado do layout) ------------------------
    hand_half = L["hand_scale"][2] / 2
    hand_lo, hand_hi = L["hand_dz"] - hand_half, L["hand_dz"] + hand_half
    act_half = L["action_scale"][2] / 2
    act_lo, act_hi = L["action_dz"] - act_half, L["action_dz"] + act_half
    pile_half = L["pile_scale"][2] / 2
    pile_lo, pile_hi = L["piles_dz"] - pile_half, L["piles_dz"] + pile_half
    map_half = L["map_scale"][2] / 2
    map_lo, map_hi = L["map_slot_dz"] - map_half, L["map_slot_dz"] + map_half
    fb_half = L["field_board_scale"][2] / 2
    field_c = L["field_rows"][1]
    field_lo, field_hi = field_c - fb_half, field_c + fb_half
    trk_half = L["track_scale"][2] / 2
    trk_c = (L["track_dz"][0] + L["track_dz"][1]) / 2
    trk_lo, trk_hi = trk_c - trk_half, trk_c + trk_half
    board_x1 = L["field_dx"] - L["field_board_scale"][0] / 2   # 2.30
    board_x2 = L["field_dx"] + L["field_board_scale"][0] / 2   # 9.20
    act_x1 = L["board_x"] - L["action_scale"][0] / 2           # 2.25
    act_x2 = L["board_x"] + L["action_scale"][0] / 2           # 9.25

    # --- coluna-índice da esquerda (x 1.95..2.25) --------------------------
    bar_x = x1 + 0.12
    txt_x = x1 + 0.205
    bands = [
        ("01", "MÃO", hand_lo - 0.005, hand_hi + 0.045, "mute"),
        ("02", "AÇÕES", act_lo, act_hi, "blue"),
        ("03", "APOIO", pile_lo, pile_hi, "slate"),
        ("04", "MAPAS · TERRENOS", map_lo, map_hi, "indigo"),
        ("05", "CAMPO 3x10", field_lo, field_hi, "green"),
        ("06", "TRILHA", trk_lo, trk_hi, "red"),
    ]
    for code, name, lo, hi, col in bands:
        s.line((bar_x, lo), (bar_x, hi), C[col], 3)
        s.line((bar_x, lo), (bar_x + 0.05, lo), C[col], 3)
        s.line((bar_x, hi), (bar_x + 0.05, hi), C[col], 3)
        s.text_vertical(txt_x, (lo + hi) / 2, f"{code} {name}", 18, C[col], bold=True)
        # marca espelhada, discreta, no lado direito
        s.line((x2 - 0.12, lo), (x2 - 0.12, hi), C["dim"], 2)
        g("band:" + code, "band", x1, x2, lo, hi)

    # --- cabeçalho: só texto fixo, fora do bloco PLAYERHEADER (x 3.80..7.70) -
    zh = L["mat_z_min"] + 0.068
    s.text(x1 + 0.62, zh, "TBDb //", 21, C["mute"], bold=True)
    s.text(x2 - 0.62, zh, "TAPETE", 21, C["mute"], bold=True)

    # --- 01 MÃO: moldura tracejada com colchetes ---------------------------
    h_lo = hand_lo - 0.005
    h_hi = hand_hi + 0.045
    s.rect(HAND_X[0], HAND_X[1], h_lo, h_hi, C["line"], 2, dash=(14, 9))
    s.brackets(HAND_X[0], HAND_X[1], h_lo, h_hi, C["strong"], 0.12, 3)
    g("hand", "hand", HAND_X[0], HAND_X[1], h_lo, h_hi)

    # --- réguas nas folgas entre as faixas --------------------------------
    # --- 03 APOIO: régua superior colorida por categoria + divisórias ------
    top_rule = pile_lo - 0.035
    bot_rule = (pile_hi + map_lo) / 2
    pitch = L["deck_dx"] - L["discard_dx"]
    pitch = abs(pitch)
    cell_edges = [L["deck_dx"] - pitch / 2 + k * pitch for k in range(6)]   # 2.40 .. 9.40
    s.line((cell_edges[0], top_rule), (cell_edges[-1], top_rule), C["dim"], 2)
    for key, zid, col in SUPPORT:
        cx = L[key]
        bx1, bx2 = cx - L["pile_scale"][0] / 2, cx + L["pile_scale"][0] / 2
        s.line((bx1, top_rule), (bx2, top_rule), C[col], 3)
        g("pile:" + zid, "pile", bx1, bx2, pile_lo, pile_hi)
    for ex in cell_edges:
        s.line((ex, top_rule), (ex, bot_rule), C["line"], 2)
    s.line((cell_edges[0], bot_rule), (cell_edges[-1], bot_rule), C["dim"], 2)
    g("support_row", "row", cell_edges[0], cell_edges[-1], top_rule, bot_rule)

    # --- 04 MAPAS E TERRENOS -----------------------------------------------
    cells = []
    for i, cx in enumerate(L["map_slot_dx"], start=1):
        cells.append((cx, L["map_slot_dz"], L["map_scale"][0], L["map_scale"][2], "indigo", f"mapslot:{i}", "mapslot"))
    cells.append((L["map_inventory_dx"], L["map_inventory_dz"], INVENTORY_ZONE, INVENTORY_ZONE, "indigo", "mapinv", "mapinv"))
    cells.append((L["terrain_x"], L["terrain_slot_dz"], L["terrain_scale"][0], L["terrain_scale"][2], "brown", "terrain", "terrain"))
    cells.append((L["terrain_inventory_x"], L["terrain_inventory_dz"], INVENTORY_ZONE, INVENTORY_ZONE, "brown", "terraininv", "terraininv"))
    for cx, cz, w, d, col, zid, kind in cells:
        zx1, zx2 = cx - w / 2 - 0.03, cx + w / 2 + 0.03
        zz1, zz2 = cz - d / 2 - 0.01, cz + d / 2 + 0.01
        s.brackets(zx1, zx2, zz1, zz2, C[col], 0.08, 3)
        g(zid, kind, cx - w / 2, cx + w / 2, cz - d / 2, cz + d / 2)
    # divisórias nas folgas (entre mapa2|inventário e terreno|inventário o
    # símbolo <-> indica o arraste; é sinalização, não botão)
    xs_gap = []
    ordered = sorted(cells, key=lambda c: c[0])
    for left, right in zip(ordered, ordered[1:]):
        xs_gap.append(((left[0] + left[2] / 2) + (right[0] - right[2] / 2)) / 2)
    for gx in xs_gap:
        s.line((gx, map_lo + 0.03), (gx, map_hi - 0.03), C["dim"], 2)
    inv_gaps = {"mapinv": xs_gap[1], "terraininv": xs_gap[3]}
    s.text(inv_gaps["mapinv"], L["map_slot_dz"], "<>", 24, C["indigo"], bold=True)
    s.text(inv_gaps["terraininv"], L["terrain_slot_dz"], "<>", 24, C["brown"], bold=True)
    # régua entre mapas e campo
    rule_map_field = (map_hi + field_lo) / 2
    s.line((act_x1, rule_map_field), (act_x2, rule_map_field), C["line"], 2)

    # --- 05 CAMPO / 06 TRILHA: só réguas e marcas de canto -----------------
    s.brackets(board_x1 - 0.035, board_x2 + 0.035, field_lo - 0.01, field_hi + 0.01, C["green"], 0.10, 3)
    # O bloco da trilha encosta na borda de cima da peça: só os cantos de baixo cabem.
    bx1, bx2, bz = board_x1 - 0.035, board_x2 + 0.035, trk_lo - 0.01
    for cx, sx in ((bx1, 1), (bx2, -1)):
        s.line((cx, bz), (cx + sx * 0.10, bz), C["red"], 3)
        s.line((cx, bz), (cx, bz + 0.10), C["red"], 3)
    g("fieldboard", "board", board_x1, board_x2, field_lo, field_hi)
    g("trackboard", "board", board_x1, board_x2, trk_lo, trk_hi)

    # trilha: entrada (casa 01), saída (casa 20) e curva 10 -> 11
    zr1, zr2 = L["track_dz"][0], L["track_dz"][1]
    s.text(txt_x, zr1, ">", 30, C["red"], bold=True)
    s.text(txt_x, zr2, "X", 28, C["red"], bold=True)
    turn_x = (board_x2 + x2) / 2 - 0.02
    s.line((board_x2 + 0.01, zr1), (turn_x, zr1), C["red"], 3)
    s.line((turn_x, zr1), (turn_x, zr2), C["red"], 3)
    s.line((turn_x, zr2), (board_x2 + 0.07, zr2), C["red"], 3)
    s.line((board_x2 + 0.07, zr2), (board_x2 + 0.145, zr2 + 0.045), C["red"], 3)
    s.line((board_x2 + 0.07, zr2), (board_x2 + 0.145, zr2 - 0.045), C["red"], 3)
    g("track_turn", "turn", board_x2, x2, zr1, zr2)
    return s


# ---------------------------------------------------------------------------
# Tapete da LOJA: quadrado 3.90 x 3.90 centrado na mesa, SEM TEXTO (quatro
# assentos o leem de lados diferentes). Os textos são as barras nativas.
# ---------------------------------------------------------------------------

# Posições das lojas compartilhadas em Global.lua: add_market_physical,
# add_map_shop_physical e add_terrain_shop_physical (literais lá). Os testes
# conferem que os objetos criados continuam caindo dentro destas molduras.
CENTER_MAT = {"x1": -1.95, "x2": 1.95, "z1": -1.95, "z2": 1.95}
TOWER_ROW = {"z": -1.18, "xs": [(i - 3) * 0.80 for i in range(1, 6)], "w": 0.70, "d": 0.96}
MAP_ROW = {"z": -0.02, "xs": [-1.20, 0.0, 1.20], "w": 0.54, "d": 0.76}
TERRAIN_ROW = {"z": 0.98, "xs": [-1.20, 0.0, 1.20], "w": 0.54, "d": 0.76}


def build_shop_mat(geo):
    m = CENTER_MAT
    s = Surface(m["x1"], m["x2"], m["z1"], m["z2"])
    g = geo.add
    px = 1.0 / PPU
    s.rect(m["x1"] + 3 * px, m["x2"] - 3 * px, m["z1"] + 3 * px, m["z2"] - 3 * px, C["strong"], 3)
    s.rect(m["x1"] + 10 * px, m["x2"] - 10 * px, m["z1"] + 10 * px, m["z2"] - 10 * px, C["dim"], 2)
    g("mat", "mat", m["x1"], m["x2"], m["z1"], m["z2"])

    def row(spec, col, kind, pad, ln):
        for i, cx in enumerate(spec["xs"], start=1):
            x1, x2 = cx - spec["w"] / 2 - pad, cx + spec["w"] / 2 + pad
            z1, z2 = spec["z"] - spec["d"] / 2 - pad, spec["z"] + spec["d"] / 2 + pad
            s.brackets(x1, x2, z1, z2, C[col], ln, 3)
            g(f"{kind}:{i}", kind, cx - spec["w"] / 2, cx + spec["w"] / 2,
              spec["z"] - spec["d"] / 2, spec["z"] + spec["d"] / 2)

    row(TOWER_ROW, "blue", "tower", 0.015, 0.08)
    row(MAP_ROW, "indigo", "map", 0.03, 0.11)
    row(TERRAIN_ROW, "brown", "terrain", 0.03, 0.11)

    # separador entre torres e mapas (entre mapas e terrenos fica a barra nativa)
    d1 = (TOWER_ROW["z"] + TOWER_ROW["d"] / 2 + MAP_ROW["z"] - MAP_ROW["d"] / 2) / 2
    s.line((m["x1"] + 0.12, d1), (m["x2"] - 0.12, d1), C["dim"], 2, dash=(16, 10))
    return s


def lua_value(v, indent=0):
    pad = "  " * indent
    if isinstance(v, dict):
        inner = ",\n".join(f"{pad}  {k}={lua_value(x, indent + 1)}" for k, x in v.items())
        return "{\n" + inner + "\n" + pad + "}"
    if isinstance(v, list):
        if all(isinstance(x, (int, float)) for x in v):
            return "{" + ",".join(str(x) for x in v) + "}"
        return "{\n" + ",\n".join(f"{pad}  {lua_value(x, indent + 1)}" for x in v) + "\n" + pad + "}"
    if isinstance(v, str):
        return json.dumps(v)
    return str(v)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--global", dest="global_lua", default="Global.lua")
    ap.add_argument("--out", default="Assets")
    ap.add_argument("--fixture", default="tests/fixtures/mat_geometry_v0512.lua")
    ap.add_argument("--version", default=None)
    args = ap.parse_args()

    root = Path(__file__).resolve().parent.parent
    raw = subprocess.run(["texlua", str(root / "tools" / "export_layout.lua"), args.global_lua],
                         check=True, capture_output=True, text=True).stdout
    data = json.loads(raw)
    L = data["layout"]
    version = args.version or data["versao"]

    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)

    names = {"hand": "Mao", "base": "Base", "track": "Trilha"}
    for old in out.glob("TBDb_Tapete_*_v*.png"):
        old.unlink()  # remove versões anteriores (Jogador/Central da primeira tentativa)
    items, seen, sizes, tiles = [], set(), {}, {}
    for tile in L["tiles"]:
        geo = Geometry()
        surf = build_player_tile(L, geo, tile)
        path = out / f"TBDb_Tapete_{names[tile['id']]}_v{version}.png"
        surf.save(path)
        sizes[tile["id"]] = [surf.w, surf.h]
        tiles[tile["id"]] = {"x1": L["mat_x_min"], "x2": L["mat_x_max"], "z1": tile["z1"], "z2": tile["z2"]}
        for it in geo.items:
            if it["id"] not in seen and it["kind"] != "tile":
                seen.add(it["id"])
                items.append(it)
    cgeo = Geometry()
    shop = build_shop_mat(cgeo)
    shop_path = out / f"TBDb_Tapete_Loja_v{version}.png"
    shop.save(shop_path)
    sizes["shop"] = [shop.w, shop.h]

    fixture = {
        "versao": version,
        "ppu": PPU,
        "png": sizes,
        "tiles": tiles,
        "player": items,
        "shop": cgeo.items,
    }
    fx = Path(args.fixture)
    fx.parent.mkdir(parents=True, exist_ok=True)
    body = "-- GERADO por tools/gerar_tapete.py; não editar à mão.\nreturn " + lua_value(fixture) + "\n"
    fx.write_text(body, encoding="utf-8")
    print(f"OK {sizes} {fx}")


if __name__ == "__main__":
    sys.exit(main())
