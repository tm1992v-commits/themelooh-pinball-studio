#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Mappa dell'ORDINE DI DISEGNO pallina <-> pezzi alti (02/12/2026). Confronta la scansione a griglia del gioco
(tools/scansione_ordine.tscn: quanto si vede una pallina ferma in ogni punto) con quello che DEVE succedere secondo l'altezza vera dei pezzi
nella cottura di VPX: dove la superficie visibile sta più in alto della soglia (play2d.json «soglia_sopra», 60 unità VPX = pallina 50 + margine)
la pallina deve essere coperta. L'altezza si ricava da distanza.bin + camera + inv_vp (stessa formula del cuocitore).
Scrive una immagine (verde = coperta come deve, azzurro = visibile come deve, ROSSO = si vede ma dovrebbe essere coperta,
GIALLO = coperta ma dovrebbe vedersi, ARANCIO = sul bordo di un pezzo, coperta solo in parte: normale) e l'elenco delle zone sbagliate con i nomi dei pezzi VPX. Esce con codice 1 se ci sono zone rosse.
Uso: python3 tools/mappa_ordine.py --scansione scan.json --cottura DIR_COTTURA --png mappa.png [--testo zone.txt]
"""
import argparse, json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw

ap = argparse.ArgumentParser()
ap.add_argument("--scansione", required=True)
ap.add_argument("--cottura", required=True)
ap.add_argument("--png", required=True)
ap.add_argument("--testo", default="")
ap.add_argument("--quote-out", default="", help="scrive i punti dove sta un pezzo alto, con la sua quota, per la prova «pallina SOPRA la superficie»")
ap.add_argument("--sulla-superficie", action="store_true", help="la scansione era fatta con la pallina SOPRA la superficie (--quote): deve vedersi sempre")
ap.add_argument("--minimo-pixel", type=int, default=3, help="zone rosse con meno punti di così sono solo segnalate, non contano")
a = ap.parse_args()

MM = 0.53975
s = json.load(open(a.scansione))
dim = s["dim"]
raggio_mm = s["raggio_pallina"] * 0.7
j = json.load(open(os.path.join(a.cottura, "play2d.json")))
W, H = j["larghezza"], j["altezza"]
inv = np.array(j["inv_vp"], dtype=np.float64).reshape(4, 4)
vp = np.linalg.inv(inv)
cam = np.array(j["camera"], dtype=np.float64)
zv = float(j.get("z_vicino", 0.0))
soglia = float(j.get("soglia_sopra", 60.0))
d = np.fromfile(os.path.join(a.cottura, "distanza.bin"), dtype=np.float32).reshape(H, W)
xs = (np.arange(W) + 0.5) / W * 2 - 1
ys = 1 - (np.arange(H) + 0.5) / H * 2
X, Y = np.meshgrid(xs, ys)

def punto(z):
    p = np.stack([X, Y, np.full_like(X, z), np.ones_like(X)], -1) @ inv
    return p[..., :3] / p[..., 3:4]

A, B = punto(zv), punto(zv + 0.5)
dv = B - A
dv /= np.linalg.norm(dv, axis=-1, keepdims=True)
quota = (cam + dv * d[..., None])[..., 2]
alto = (quota > soglia) & ~(d > 1e8)          # pixel dove sta qualcosa più in alto della pallina

def px(x_vpx, y_vpx):
    q = np.array([x_vpx, y_vpx, 0, 1.0]) @ vp
    return ((q[0] / q[3] + 1) * 0.5 * W - 0.5, (1 - q[1] / q[3]) * 0.5 * H - 0.5)

# pixel del tavolo per mm: dai due angoli
p0 = np.array(px(0, 0)); p1 = np.array(px(dim[0] / MM, 0)); p2 = np.array(px(0, dim[1] / MM))
ax_ = (p1 - p0) / dim[0]; ay_ = (p2 - p0) / dim[1]
r_px = raggio_mm * np.linalg.norm(ax_)
yy, xx = np.mgrid[0:H, 0:W]

def coperto_atteso(x, y):
    c = p0 + ax_ * x + ay_ * y
    x0, x1, y0, y1 = int(c[0] - r_px) - 1, int(c[0] + r_px) + 2, int(c[1] - r_px) - 1, int(c[1] + r_px) + 2
    sub = alto[max(y0, 0):y1, max(x0, 0):x1]
    gy, gx = np.mgrid[max(y0, 0):y1, max(x0, 0):x1]
    m = (gx - c[0]) ** 2 + (gy - c[1]) ** 2 <= r_px ** 2
    return float(sub[m].mean()) if m.any() else 0.0

# nomi dei pezzi alti: forme d'urto con la sommità sopra la pallina + pezzi con posizione (primitive, flasher, decalcomanie)
nomi = []
try:
    e2 = json.load(open(os.path.join(a.cottura, "editor2d.json")))
    for q in e2.get("urti_tutti", []):
        b = q.get("box")
        if b and b[5] > 55:
            nomi.append((q.get("parte", "?"), b[0], b[1], b[3], b[4], b[5], "forma d'urto"))
    pos = []
    for q in e2.get("elementi", []):
        p = q.get("proprieta", {})
        if q.get("tipo") in ("primitiva", "flasher", "decalcomania") and "X" in p and "Y" in p:
            z = p.get("Z", p.get("Height", 0.0))
            if z and float(z) > 55:
                pos.append((q["nome"], float(p["X"]), float(p["Y"]), q["tipo"], float(z), str(p.get("Image", p.get("ImageA", "")))))
except Exception as ex:
    e2, pos = {}, []

def nome_punti(x, y):
    xv, yv = x / MM, y / MM
    r = set()
    for n, x0, y0, x1, y1, z1, t in nomi:
        if x0 - 3 <= xv <= x1 + 3 and y0 - 3 <= yv <= y1 + 3:
            r.add("%s (forma, sommità %.0f)" % (n, z1))
    for n, px_, py_, t, z, im in pos:
        if math.hypot(px_ - xv, py_ - yv) < 120:
            r.add("%s (%s, quota %.0f%s)" % (n, t, z, ", immagine " + im if im else ""))
    return sorted(r)[:6]

punti = s["punti"]
passo = s["passo"]

def quota_centro(x, y):
    c = p0 + ax_ * x + ay_ * y
    xi, yi = int(round(c[0])), int(round(c[1]))
    if not (0 <= xi < W and 0 <= yi < H) or d[yi, xi] > 1e8:
        return 0.0
    return float(quota[yi, xi])

if a.quote_out:
    out = [[x, y, round(quota_centro(x, y), 1)] for x, y, _v in punti if quota_centro(x, y) > soglia + 5]
    json.dump({"dim": dim, "passo": passo, "raggio_pallina": s["raggio_pallina"], "punti": out}, open(a.quote_out, "w"))
    print("punti con un pezzo alto:", len(out))
    sys.exit(0)

if a.sulla_superficie:
    brutti = [(x, y, v) for x, y, v, *_ in punti if v < 0.5]
    img = Image.new("RGB", (int(dim[0] * 2), int(dim[1] * 2)), (20, 20, 24))
    dr = ImageDraw.Draw(img)
    for x, y, v, *_ in punti:
        col = (40, 160, 70) if v >= 0.5 else (255, 40, 40)
        dr.rectangle([x * 2 - 10, y * 2 - 10, x * 2 + 10, y * 2 + 10], fill=col)
    img.save(a.png)
    testo = "Palline messe SOPRA un pezzo alto (quota del pezzo + raggio): %d punti, nascoste (sbagliato): %d" % (len(punti), len(brutti))
    for x, y, v in brutti[:40]:
        testo += "\n  nascosta in (%.0f, %.0f) mm, visibile %.2f: %s" % (x, y, v, "; ".join(nome_punti(x, y)) or "?")
    print(testo)
    if a.testo:
        open(a.testo, "w").write(testo + "\n")
    sys.exit(1 if brutti else 0)
S = 2.0
img = Image.new("RGB", (int(dim[0] * S), int(dim[1] * S)), (20, 20, 24))
dr = ImageDraw.Draw(img)
sbagliati, gialli = [], []
bordi = 0
n_ok_cop = n_ok_vis = 0
for x, y, v in punti:
    att = coperto_atteso(x, y)
    visibile = v > 0.5
    coperta = v < 0.15
    if att >= 0.9 and visibile:
        col = (255, 40, 40)               # tutta la pallina sta sotto un pezzo alto e si vede per più di metà: sbagliato
    elif att > 0.6 and visibile:
        col = (255, 150, 40); bordi += 1  # sul bordo di un pezzo (fili di una rampa, orli): coperta solo in parte, normale
        sbagliati.append((x, y, v, att))
    elif att < 0.05 and coperta:
        col = (255, 220, 0)
        gialli.append((x, y, v, att))
    elif att > 0.6 and coperta:
        col = (40, 160, 70); n_ok_cop += 1
    elif att < 0.05 and visibile:
        col = (70, 120, 200); n_ok_vis += 1
    else:
        col = (70, 70, 80)
    h = passo * S * 0.5
    dr.rectangle([x * S - h, y * S - h, x * S + h, y * S + h], fill=col)
img.save(a.png)

# zone sbagliate: gruppi di punti vicini
def gruppi(lista):
    rest = list(lista); out = []
    while rest:
        g = [rest.pop()]; i = 0
        while i < len(g):
            for q in rest[:]:
                if abs(q[0] - g[i][0]) <= passo * 1.5 and abs(q[1] - g[i][1]) <= passo * 1.5:
                    g.append(q); rest.remove(q)
            i += 1
        out.append(g)
    return sorted(out, key=lambda g: -len(g))

righe = ["Punti: %d | coperti come deve: %d | visibili come deve: %d | ROSSI (sotto un pezzo alto per intero, ma si vedono): %d | GIALLI (coperti ma dovrebbero vedersi): %d | arancio (sul bordo di un pezzo, normale): %d" % (
    len(punti), n_ok_cop, n_ok_vis, len(sbagliati), len(gialli), bordi)]
zone_vere = 0
for g in gruppi(sbagliati):
    cx = sum(q[0] for q in g) / len(g); cy = sum(q[1] for q in g) / len(g)
    x0, x1 = min(q[0] for q in g), max(q[0] for q in g); y0, y1 = min(q[1] for q in g), max(q[1] for q in g)
    if len(g) >= a.minimo_pixel:
        zone_vere += 1
    righe.append("ROSSA %d punti, centro (%.0f, %.0f) mm, da (%.0f,%.0f) a (%.0f,%.0f): %s" % (
        len(g), cx, cy, x0, y0, x1, y1, "; ".join(nome_punti(cx, cy)) or "nessun pezzo alto trovato per nome"))
for g in gruppi(gialli)[:10]:
    cx = sum(q[0] for q in g) / len(g); cy = sum(q[1] for q in g) / len(g)
    righe.append("gialla %d punti, centro (%.0f, %.0f) mm" % (len(g), cx, cy))
testo = "\n".join(righe)
print(testo)
if a.testo:
    open(a.testo, "w").write(testo + "\n")
sys.exit(1 if zone_vere > 0 else 0)
