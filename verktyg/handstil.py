#!/usr/bin/env python3
"""Tar fram appens handstil ur typsnittet Caveat: två vikter till App/Fonts och pennlinjerna till design/handstil.json.

Pennlinjen är mitten av varje streck, så att appen kan skriva bokstäverna streck för streck med samma penna som i teckningarna.
Kör: python3 verktyg/handstil.py Caveat.ttf   (behöver fonttools, uharfbuzz, numpy, pillow och scikit-image)
"""
import io, json, math, sys
import numpy as np
import uharfbuzz as hb
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from PIL import Image, ImageDraw, ImageFont
from skimage.morphology import skeletonize

CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZÅÄÖÉÜabcdefghijklmnopqrstuvwxyzåäöéü0123456789.,:;?!-–…”’()/&%+"
EM, PAD = 500, 150


def instance(path, weight, style):
    font = instantiateVariableFont(TTFont(path), {"wght": weight})
    names = {1: "Caveat", 2: style, 4: f"Caveat {style}", 6: f"Caveat-{style}"}
    for n in list(font["name"].names):
        if n.nameID in names: n.string = names[n.nameID]
        elif n.nameID in (16, 17, 21, 22, 25): font["name"].removeNames(nameID=n.nameID)
    bold = style == "Bold"
    font["OS/2"].usWeightClass = weight
    font["OS/2"].fsSelection = (font["OS/2"].fsSelection & ~0x61) | (0x20 if bold else 0x40)
    font["head"].macStyle = 1 if bold else 0
    if "STAT" in font: del font["STAT"]
    return font


def edges(mask):
    """Skelettet som linjer mellan ändar och korsningar."""
    on = {tuple(p) for p in np.argwhere(mask)}
    def near(p):
        y, x = p
        straight = [q for q in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)) if q in on]
        # En diagonal räknas bara om den inte redan går runt hörnet.
        return straight + [(y + a, x + b) for a in (-1, 1) for b in (-1, 1) if (y + a, x + b) in on and (y + a, x) not in on and (y, x + b) not in on]
    links = {p: near(p) for p in on}
    crossing = {p for p in on if len(links[p]) > 2}
    knot, center = {}, []
    for p in crossing:
        if p in knot: continue
        todo, group = [p], []
        while todo:
            q = todo.pop()
            if q in knot: continue
            knot[q] = len(center); group.append(q); todo += [r for r in links[q] if r in crossing]
        center.append(np.mean(group, axis=0))
    out, used = [], set()
    def walk(first, second):
        path, last, now = [first, second], first, second
        while now not in crossing and len(links[now]) == 2:
            step = [q for q in links[now] if q != last]
            if not step or step[0] == first and len(path) > 2: path.append(first); break
            last, now = now, step[0]; path.append(now)
        return path
    for p in sorted(on):
        if len(links[p]) == 2 and p not in crossing: continue
        for q in links[p]:
            if (p, q) in used or (p in crossing and q in crossing): continue
            path = walk(p, q); used |= {(path[0], path[1]), (path[-1], path[-2])}; out.append(path)
    seen = {q for path in out for q in path}
    for p in sorted(on):
        if p in seen or p in crossing: continue
        if not links[p]: out.append([p, p]); continue
        path = walk(p, links[p][0]); seen |= set(path); out.append(path)
    return [(np.array(e, float), knot.get(e[0]), knot.get(e[-1])) for e in out], center


def strokes(font, char, half):
    size = EM + 2 * PAD
    image = Image.new("L", (size, size + 100), 0)
    ImageDraw.Draw(image).text((PAD, PAD + 380), char, font=font, fill=255, anchor="ls", features=["-calt", "-liga"])
    pieces, centers = edges(skeletonize(np.array(image) > 127))
    length = lambda e: float(np.hypot(*np.diff(e, axis=0).T).sum())
    # Korta sidosprång är spår av strecksluten, inte egna streck.
    pieces = [e for e in pieces if not ((e[1] is None) != (e[2] is None) and length(e[0]) < half * 1.9)]
    ends = [[(i, 0), (i, 1)] for i in range(len(pieces))]
    def heading(i, side):
        e = pieces[i][0] if side == 0 else pieces[i][0][::-1]
        k = min(len(e) - 1, int(half * 2.2)); d = e[k] - e[min(k, int(half * 0.5))]
        return d / (np.hypot(*d) or 1)
    join = {}
    for node in range(len(centers)):
        here = [(i, s) for i, p in enumerate(pieces) for s in (0, 1) if p[1 + s] == node]
        pairs = sorted((float(heading(*a) @ heading(*b)), a, b) for n, a in enumerate(here) for b in here[n + 1:])
        taken = set()
        for dot, a, b in pairs:
            if a in taken or b in taken or dot > (-0.35 if len(here) > 2 else 2): continue
            join[a], join[b] = b, a; taken |= {a, b}
    left, lines = set(range(len(pieces))), []
    while left:
        free = [(i, s) for i in left for s in (0, 1) if (i, s) not in join]
        i, s = min(free or [(i, 0) for i in left], key=lambda t: (lambda p: p[1] + 0.8 * p[0])(pieces[t[0]][0][0 if t[1] == 0 else -1]))
        line = []
        while i in left:
            left.discard(i); e, a, b = pieces[i]
            line += list(e if s == 0 else e[::-1])
            node = (a, b)[1 - s]
            if node is not None: line.append(centers[node])
            if (i, 1 - s) not in join: break
            i, s = join[(i, 1 - s)]
        lines.append(np.array(line))
    done = []
    for line in lines:
        if length(line) < 3:
            y, x = line.mean(axis=0); r = half * 0.5
            line = np.array([[y - r, x + r * 0.3], [y + r, x - r * 0.3]])
        closed = np.hypot(*(line[0] - line[-1])) < 4 and length(line) > 40
        step = np.r_[0, np.hypot(*np.diff(line, axis=0).T).cumsum()]; keep = np.r_[True, np.diff(step) > 0]
        at = np.arange(0, step[-1], 1.0); line = np.c_[np.interp(at, step[keep], line[keep, 0]), np.interp(at, step[keep], line[keep, 1])]
        r = min(9, len(line) // 5)
        if r > 1:
            k = np.exp(-np.linspace(-2, 2, 2 * r + 1) ** 2); k /= k.sum()
            pad = np.pad(line, ((r, r), (0, 0)), mode="wrap") if closed else np.r_[2 * line[0] - line[r:0:-1], line, 2 * line[-1] - line[-2:-r - 2:-1]]
            line = np.c_[np.convolve(pad[:, 0], k, "valid"), np.convolve(pad[:, 1], k, "valid")]
        if closed: line = np.r_[line, line[:8]]
        elif length(line) > 12:
            # Skelettet slutar en halv streckbredd för tidigt.
            for end in (0, -1):
                inner = line[min(8, len(line) - 1)] if end == 0 else line[-min(9, len(line))]
                d = line[end] - inner; d = d / (np.hypot(*d) or 1) * half * 0.75
                line = np.r_[[line[0] + d], line] if end == 0 else np.r_[line, [line[-1] + d]]
        n = max(2, round(length(line) / 11)); pick = np.linspace(0, len(line) - 1, n + 1).round().astype(int)
        done.append(line[pick])
    # Prickar och tvärstreck sist, annars från vänster som när man skriver.
    big = max(length(l) for l in done) if done else 0
    done.sort(key=lambda l: (length(l) < big * 0.34 or np.ptp(l[:, 0]) < 0.2 * np.ptp(l[:, 1]), l[:, 1].min()))
    return [[round(float(v) * 1000 / EM) for y, x in l for v in (x - PAD, y - PAD - 380)] for l in done]


def main(path):
    data = {}
    for weight, style in ((400, "Regular"), (700, "Bold")):
        font = instance(path, weight, style); font.save(f"App/Fonts/Caveat-{style}.ttf"); data[style] = font
    file = io.BytesIO(); data["Regular"].save(file)
    face = hb.Font(hb.Face(file.getvalue()))
    def wide(text):
        b = hb.Buffer(); b.add_str(text); b.guess_segment_properties(); hb.shape(face, b, {"calt": False, "liga": False}); return sum(p.x_advance for p in b.glyph_positions)
    one = {c: wide(c) for c in CHARS + " "}
    pairs = {a + b: k for a in one for b in one if abs(k := wide(a + b) - one[a] - one[b]) >= 8}
    file.seek(0); pil = ImageFont.truetype(file, EM)
    out = {"space": one[" "], "glyphs": {c: {"w": one[c], "s": strokes(pil, c, 16)} for c in CHARS}, "pairs": pairs}
    with open("design/handstil.json", "w") as f: json.dump(out, f, ensure_ascii=False, separators=(",", ":"))
    print(len(out["glyphs"]), "tecken,", sum(len(g["s"]) for g in out["glyphs"].values()), "streck,", len(pairs), "par")


main(sys.argv[1])
