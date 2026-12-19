#!/usr/bin/env python3
"""Gera o pacote de teste do Tabletop Simulator (ZIP) a partir do repositório.

Conteúdo: save pronto para carregar (Global.lua embutido, 4 zonas de mão em cruz, mesa grande),
Global.lua avulso, PNGs dos tapetes (cópia; o jogo os baixa sozinho do GitHub) e LEIA-ME.
Uso: python3 tools/empacotar_teste.py [saida.zip]
"""
import json, sys, zipfile, hashlib, re
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
VERSAO = re.search(r'M\.VERSAO\s*=\s*"([^"]+)"', (ROOT / "Global.lua").read_text(encoding="utf-8")).group(1)
NOME = f"TBDb_v{VERSAO}_TESTE"
DIST = 27.0  # distância das zonas de mão ao centro (escala 2.0 do layout precisa de ~26.3)

# cor, posição (x, z), rotY: frente=(sen yaw, cos yaw), todos olhando para o centro
SEATS = [("White", 0, -DIST, 0), ("Brown", 0, DIST, 180), ("Red", -DIST, 0, 90), ("Blue", DIST, 0, 270)]


def hand_zone(color, x, z, yaw, n):
    return {
        "GUID": f"{0xb00 + n:06x}", "Name": "HandTrigger",
        "Transform": {"posX": x, "posY": 3.0, "posZ": z, "rotX": 0, "rotY": yaw, "rotZ": 0,
                      "scaleX": 18.0, "scaleY": 4.0, "scaleZ": 3.0},
        "Nickname": "", "Description": "", "GMNotes": "", "AltLookAngle": {"x": 0, "y": 0, "z": 0},
        "ColorDiffuse": {"r": 0.5, "g": 0.5, "b": 0.5}, "LayoutGroupSortIndex": 0, "Value": 0,
        "Locked": True, "Grid": True, "Snap": True, "IgnoreFoW": False, "MeasureMovement": False,
        "DragSelectable": True, "Autoraise": True, "Sticky": True, "Tooltip": True,
        "GridProjection": False, "HideWhenFaceDown": False, "Hands": False,
        "FogColor": color, "LuaScript": "", "LuaScriptState": "", "XmlUI": "",
    }


def main():
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / f"{NOME}.zip"
    lua = (ROOT / "Global.lua").read_text(encoding="utf-8")
    save = {
        "SaveName": f"TBDb v{VERSAO} TESTE", "GameMode": "TBDb", "Date": "", "VersionNumber": "v13.2.3",
        "GameType": "", "GameComplexity": "", "Tags": [], "Gravity": 0.5, "PlayArea": 0.5,
        "Table": "Table_RPG", "Sky": "Sky_Museum", "Note": "", "TabStates": {},
        "Hands": {"Enable": True, "DisableUnused": False, "Hiding": 0},
        "LuaScript": lua, "LuaScriptState": "", "XmlUI": "",
        "ObjectStates": [hand_zone(c, x, z, yaw, i) for i, (c, x, z, yaw) in enumerate(SEATS, start=1)],
    }
    json.dumps(save)  # valida
    thumb = ROOT / "Docs" / "previa_mesa_v0.5.12.png"
    leia = (ROOT / "tools" / "LEIA-ME_TESTE.txt").read_text(encoding="utf-8").replace("{VERSAO}", VERSAO).replace("{NOME}", NOME)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr(f"{NOME}/LEIA-ME.txt", leia)
        z.writestr(f"{NOME}/1_Saves/{NOME}.json", json.dumps(save, ensure_ascii=False, indent=1))
        if thumb.exists():
            img = Image.open(thumb).convert("RGB"); img.thumbnail((512, 512))
            tmp = ROOT / ".thumb.png"; img.save(tmp); z.write(tmp, f"{NOME}/1_Saves/{NOME}.png"); tmp.unlink()
        z.writestr(f"{NOME}/2_Script_avulso/Global.lua", lua)
        for p in sorted((ROOT / "Assets").glob("*")):
            if p.is_file(): z.write(p, f"{NOME}/3_Assets_copia/{p.name}")
        z.write(ROOT / "Docs" / "LEIAME_TBDb_v0.5.12.md", f"{NOME}/4_Docs/LEIAME_TBDb_v0.5.12.md")
        z.write(ROOT / "Docs" / "RELATORIO_REVISAO_TBDb_v0.5.12.txt", f"{NOME}/4_Docs/RELATORIO_REVISAO_TBDb_v0.5.12.txt")
        z.write(ROOT / "Docs" / "previa_mesa_v0.5.12.png", f"{NOME}/4_Docs/previa_mesa_v0.5.12.png")
    print(out, hashlib.sha256(lua.encode()).hexdigest()[:12], out.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
