#!/usr/bin/env python3
"""Gera a tabela CARD_ATLAS do Global.lua a partir dos CSVs do Atlas800.

Fonte: Docs/atlas800/MAPEAMENTO_CATALOGO_100_PARA_ATLAS_800.csv (nome -> posicao no atlas)
       Docs/atlas800/INDICE_ATLAS_800_CARTAS.csv (800 posicoes, 10 reservas sem arte)

Folhas 1..11: 10 colunas x 7 linhas (70 posicoes). Folha 12: 10 x 3 (30 posicoes).
Nomes sem arte (RESERVADO_SEM_ARTE) viram {missing=true}: a carta aparece como bloco com o nome.

Uso (raiz do repositorio):  python3 tools/gerar_atlas800.py
"""
import csv
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / "Docs" / "atlas800"
GLOBAL = ROOT / "Global.lua"
BEGIN = "-- BEGIN ATLAS800 (gerado por tools/gerar_atlas800.py; nao editar a mao)"
END = "-- END ATLAS800"


# Correcoes conferidas visualmente (o OCR/mapeamento automatico casou "Villan sniper" com "sniper").
# valor: posicao global do atlas (1..800) ou None = sem versao de jogador encontrada (vira bloco com o nome).
CORRECOES = {
    "sniper lv1": 425,   # folha 7, casa 5: "sniper lv1" de jogador (a 673 e vilao)
    "sniper lv4": None,  # a 301 e "Villan sniper lv4" (vilao); versao de jogador nao localizada
}


def rows_for(sheet):
    return 3 if sheet == 12 else 7


def main():
    idx = {int(r["atlas_slot"]): r for r in csv.DictReader(
        open(DOCS / "INDICE_ATLAS_800_CARTAS.csv", encoding="utf-8-sig"), delimiter=";")}
    mp = list(csv.DictReader(open(DOCS / "MAPEAMENTO_CATALOGO_100_PARA_ATLAS_800.csv", encoding="utf-8-sig"), delimiter=";"))
    assert len(mp) == 100, len(mp)
    lines = [BEGIN, "local CARD_ATLAS = {"]
    for r in mp:
        name = r["nome_codigo"]
        slot_global = int(r["atlas_slot"])
        if name in CORRECOES:
            slot_global = CORRECOES[name]
            if slot_global is None:
                lines.append(f'  ["{name}"] = {{missing=true}},')
                continue
        item = idx[slot_global]
        status = "corrigido_visual" if name in CORRECOES else r["match_status"]
        if item["status"] != "ORIGINAL":
            lines.append(f'  [{name!r}] = {{missing=true}},'.replace("'", '"'))
            continue
        sheet = int(item["sheet"])
        slot = int(item["slot_in_sheet"])
        lines.append(f'  ["{name}"] = {{sheet={sheet}, slot={slot}, rows={rows_for(sheet)}, status="{status}"}},')
    lines.append("}")
    lines.append("TBDB.CARD_ATLAS = CARD_ATLAS")
    lines.append(END)
    block = "\n".join(lines) + "\n"

    src = GLOBAL.read_text(encoding="utf-8")
    if BEGIN in src:
        src = re.sub(re.escape(BEGIN) + r".*?" + re.escape(END) + r"\n", lambda _m: block, src, flags=re.S)
    else:
        start = src.index("local CARD_FACE_INDEX = {")
        stop = src.index("local CARD_SHEET_COLUMNS = 10")
        src = src[:start] + block + "\n" + src[stop:]
    GLOBAL.write_text(src, encoding="utf-8")
    print("OK: tabela CARD_ATLAS com", len(mp), "nomes")


if __name__ == "__main__":
    main()
