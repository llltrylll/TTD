#!/usr/bin/env python3
"""Visao de cima da mesa a partir do dump do mock (tests/dump_mesa_v0512.lua).
Uso: python3 tools/previa_mesa.py entrada.csv saida.png
Cada peca e um retangulo colorido por tipo; os tapetes (PLAYERMAT_*, SHOP) em contorno.
Sobreposicoes entre pecas de tipos que nao deveriam se cruzar sao listadas no terminal."""
import csv, sys
from PIL import Image, ImageDraw

COR = {"PLAYERMAT":(255,255,255),"PLAYERMAT_HAND":(120,200,255),"PLAYERMAT_TRACK":(255,160,80),
       "TRACKCELL":(255,120,60),"TRACKBOARD":(90,50,30),"TRACKTITLE":(255,200,120),
       "FIELDCELL":(80,200,120),"FIELDBOARD":(30,80,50),"FIELDTITLE":(120,255,160),
       "PILE":(200,200,120),"ACTIONBAR":(200,120,255),"ACTIONSLOT":(170,110,220),
       "MAPSLOT":(120,160,255),"MAPINVZONE":(70,100,200),"MAPSHOP":(90,130,255),
       "TERRAINSLOT":(255,220,120),"TERRAININVZONE":(190,160,70),"TERRAINSHOP":(230,190,90),
       "MARKET":(255,100,160),"DECKTOP":(240,240,240),"CARD":(255,255,255),
       "PLAYERHEADER":(200,200,200),"SHARED":(160,160,160),"GROUND":(40,40,50)}

def cat(memo):
    base = memo.split("|")[0]
    if memo.startswith("SHARED|SHOP_MAT") or memo=="SHOPMAT": return "PLAYERMAT"
    return base

def main(src, dst, px=22, lim=34):
    rows = list(csv.DictReader(open(src)))
    W = int(2*lim*px); im = Image.new("RGB",(W,W),(12,14,18)); d = ImageDraw.Draw(im)
    def P(x,z): return ((x+lim)*px, (z+lim)*px)
    def box(r,fill,outline=None,width=1):
        x1,y1=P(float(r["x1"]),float(r["z1"])); x2,y2=P(float(r["x2"]),float(r["z2"]))
        d.rectangle([min(x1,x2),min(y1,y2),max(x1,x2),max(y1,y2)], fill=fill, outline=outline, width=width)
    rects = []
    for r in rows:
        m = r["memo"]; c = cat(m)
        if m=="SHARED|GROUND": continue
        if c=="PLAYERMAT" or c.startswith("PLAYERMAT"):
            box(r,None,(230,230,230),3); continue
        col = COR.get(c,(200,200,200))
        if r["tag"]=="Card": col=(255,255,255)
        box(r,tuple(int(v*0.35) for v in col)+(255,) if False else tuple(int(v*0.35) for v in col), col, 1)
        rects.append((m,float(r["x1"]),float(r["x2"]),float(r["z1"]),float(r["z2"])))
    for k in range(-lim,lim+1,5):
        d.line([P(k,-lim),P(k,lim)],fill=(40,40,50)); d.line([P(-lim,k),P(lim,k)],fill=(40,40,50))
        d.text((P(k,-lim)[0]+2,4),str(k),fill=(120,120,120))
    d.text((8,W-14),"x->  z (cima = z negativo)",fill=(200,200,200))
    im.save(dst)
    # sobreposicoes entre pecas (exceto cartas dentro da mesma zona e pilhas de objetos)
    ov=[]
    def fundo(m):
        return (m.startswith("PLAYERMAT") or m.startswith("SHARED|GROUND") or m.startswith("SHARED|CENTRAL_MAT")
                or m.startswith("TRACKBOARD") or m.startswith("FIELDBOARD") or m.startswith("ACTIONBAR")
                or m.startswith("TRACKTITLE") or m.startswith("FIELDTITLE") or m.startswith("PLAYERHEADER"))
    rects=[r for r in rects if not fundo(r[0])] if False else rects
    for i in range(len(rects)):
        for j in range(i+1,len(rects)):
            a=rects[i]; b=rects[j]
            ox=min(a[2],b[2])-max(a[1],b[1]); oz=min(a[4],b[4])-max(a[3],b[3])
            if fundo(a[0]) or fundo(b[0]): continue
            if ox>0.05 and oz>0.05 and cat(a[0])!=cat(b[0]):
                ov.append((round(ox*oz,2),a[0][:34],b[0][:34]))
    ov.sort(reverse=True)
    print("sobreposicoes (area, a, b):", len(ov))
    for o in ov[:25]: print(" ",o)

if __name__=="__main__":
    main(sys.argv[1], sys.argv[2])
