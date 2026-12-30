"""Rysuje ramki z atrapy API (tests/mock.lua) bez gry. Wspolne dla dodatkow Bystander; uzywa tego tools/preview.py.

Czcionka to Arial Narrow z systemu, a w miejscu ikon gry sa kolorowe pola.
"""
from functools import lru_cache
from itertools import groupby
from pathlib import Path
import re
import zlib

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
STRATA = ["BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP"]
LAYERS = {"BACKGROUND": 0, "BORDER": 1, "ARTWORK": 2, "OVERLAY": 3}
FONTS = ["/System/Library/Fonts/Supplemental/Arial Narrow.ttf", "C:/Windows/Fonts/ARIALN.TTF", "DejaVuSansCondensed.ttf"]
WORDS = ("FontString", "Font")
RECT = """
local function rect(o)
    if #o.pts == 0 and not o.parent or o == UIParent then return 0, 0, o.w > 0 and o.w or 1365, o.h > 0 and o.h or 768 end
    local s = 1 do local f = o while f do s = s * (f.scale or 1) f = f.parent end end
    local words, w, h = o.kind == "FontString" or o.kind == "Font", (o.w or 0) * s, (o.h or 0) * s
    if words and w == 0 then w = o:GetStringWidth() * s end
    if words and h == 0 then h = (o.font or 12) * s end
    local X, Y = {}, {}
    for _, p in ipairs(o.pts) do
        local l, b, r, t = rect(type(p[2]) == "table" and p[2] or o.parent or UIParent)
        local ax = p[3]:find("LEFT") and l or p[3]:find("RIGHT") and r or (l + r) / 2
        local ay = p[3]:find("TOP") and t or p[3]:find("BOTTOM") and b or (t + b) / 2
        X[p[1]:find("LEFT") and "l" or p[1]:find("RIGHT") and "r" or "c"] = ax + p[4] * s
        Y[p[1]:find("TOP") and "t" or p[1]:find("BOTTOM") and "b" or "c"] = ay + p[5] * s
    end
    local l, r, b, t
    if X.l and X.r then l, r = X.l, X.r elseif X.l then l, r = X.l, X.l + w elseif X.r then l, r = X.r - w, X.r else l = (X.c or 0) - w / 2 r = l + w end
    if Y.b and Y.t then b, t = Y.b, Y.t elseif Y.b then b, t = Y.b, Y.b + h elseif Y.t then b, t = Y.t - h, Y.t else b = (Y.c or 0) - h / 2 t = b + h end
    return l, b, r, t
end
return rect
"""


@lru_cache(None)
def font(size):
    for f in FONTS:
        try: return ImageFont.truetype(f, size)
        except OSError: pass
    return ImageFont.load_default(size)


def glyph(name):
    """Kostka, moneta, krysztal i krzyzyk w miejscu przyciskow gry."""
    im = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if "Dice" in name:
        d.rounded_rectangle((18, 18, 110, 110), 18, fill=(205, 60, 50), outline=(60, 10, 10), width=6)
        for x, y in ((42, 42), (86, 42), (64, 64), (42, 86), (86, 86)): d.ellipse((x - 9, y - 9, x + 9, y + 9), fill=(255, 240, 225))
    elif "Coin" in name:
        d.ellipse((14, 14, 114, 114), fill=(235, 180, 50), outline=(95, 60, 5), width=7)
        d.ellipse((34, 34, 94, 94), outline=(150, 100, 15), width=7)
    elif "DE" in name:
        d.polygon(((64, 8), (100, 52), (64, 120), (28, 52)), fill=(150, 95, 235), outline=(45, 15, 90))
        d.polygon(((64, 8), (64, 120), (28, 52)), fill=(195, 150, 255))
    else:
        for w, c in ((30, (70, 10, 10)), (18, (225, 60, 50))):
            d.line((28, 28, 100, 100), fill=c, width=w)
            d.line((28, 100, 100, 28), fill=c, width=w)
    return np.asarray(im, float) / 255


@lru_cache(None)
def texture(name):
    name = name.replace("/", "\\")
    if name.endswith("WHITE8X8"): return np.ones((8, 8, 4))
    if "Interface\\AddOns\\" in name:
        path = ROOT.joinpath(*name.split("AddOns\\")[1].split("\\"))
        for end in ("", ".tga", ".blp"):
            if path.with_name(path.name + end).is_file(): return np.asarray(Image.open(path.with_name(path.name + end)).convert("RGBA"), float) / 255
        raise FileNotFoundError(name)
    if "SizeGrabber" in name or "Highlight" in name:                # znane, ale zbyt drobne, zeby je odtwarzac
        return np.zeros((8, 8, 4))
    if "UI-GroupLoot-" in name: return glyph(name)
    h = zlib.crc32(name.encode())                                   # ikona gry: kolorowe pole
    a = np.ones((16, 16, 4))
    a[..., :3] = np.array([0.3 + (h >> s & 255) / 420 for s in (0, 8, 16)]) * np.linspace(1.15, 0.7, 16)[:, None, None]
    return a.clip(0, 1)


class Shot:
    def __init__(self, lua, rect, k=2, sky=((0.29, 0.34, 0.36), (0.34, 0.32, 0.25))):
        self.lua, self.k, (self.l, self.b, self.r, self.t) = lua, k, rect
        self.w, self.h = round((self.r - self.l) * k), round((self.t - self.b) * k)
        way = np.linspace(0, 1, self.h)[:, None, None]
        self.px = np.array(sky[0]) * (1 - way) + np.array(sky[1]) * way + np.zeros((self.h, self.w, 3))
        self.rect = lua.execute(RECT)
        self.frames = []
        for root in ("WorldFrame", "UIParent"):
            top = lua.eval(f'rawget(_G, "{root}")')
            if top: self.walk(top, 1.0, 1.0, "MEDIUM", 0)
        # jak w grze: ramki z tego samego poziomu rysuja sie warstwami na przemian, a nie jedna po drugiej
        self.frames.sort(key=lambda v: v[:3])
        for _, group in groupby(self.frames, key=lambda v: v[:2]):
            group = [v[3:] for v in group]
            for v in group: self.backdrop(*v)
            for v in group: self.status(*v)
            parts = [(LAYERS[c.layer or "ARTWORK"], c.kind in WORDS, n, c, alpha, scale) for n, (f, alpha, scale) in enumerate(group)
                     for c in f.kids.values() if c.kind in ("Texture",) + WORDS and c.shown]
            for _, words, _, c, alpha, scale in sorted(parts, key=lambda v: v[:3]):
                if words: self.text(c, alpha * (c.alpha or 1), scale)
                else: self.image(c, alpha * (c.alpha or 1))
            for f, alpha, scale in group:
                if f.kind == "EditBox" and f.text: self.edit(f, alpha, scale)

    def walk(self, f, alpha, scale, strata, level):
        if not f.shown: return
        alpha, scale, strata, level = alpha * (f.alpha or 1), scale * (f.scale or 1), f.strata or strata, f.level if isinstance(f.level, (int, float)) else level
        self.frames.append((STRATA.index(strata), level, len(self.frames), f, alpha, scale))
        for c in f.kids.values():
            if c.kind not in ("Texture",) + WORDS: self.walk(c, alpha, scale, strata, level + 1)

    def backdrop(self, f, alpha, scale):
        if not f.bd: return
        l, b, r, t = self.rect(f)
        tint = list(f.bdc.values()) if f.bdc else [1, 1, 1, 1]
        rim = list(f.bdb.values()) if f.bdb else [1, 1, 1, 1]
        tint, rim = [(c + [1] * (4 - len(c))) for c in (tint, rim)]
        gap = f.bd.insets
        if f.bd.bgFile:
            x0, y0, x1, y1 = self.span((l + (gap.left if gap else 0) * scale, b + (gap.bottom if gap else 0) * scale, r - (gap.right if gap else 0) * scale, t - (gap.top if gap else 0) * scale))
            if x1 > x0 and y1 > y0:
                a, w, h = texture(f.bd.bgFile), x1 - x0, y1 - y0
                if f.bd.tile:
                    size = max(1, round((f.bd.tileSize or 16) * scale * self.k))
                    a = np.asarray(Image.fromarray((a * 255).astype("uint8")).resize((size, size), Image.BILINEAR), float) / 255
                    a = np.tile(a, (h // size + 1, w // size + 1, 1))[:h, :w]
                else: a = np.asarray(Image.fromarray((a * 255).astype("uint8")).resize((w, h), Image.BILINEAR), float) / 255
                self.put(x0, y0, a * [*tint[:3], tint[3] * alpha])
        if f.bd.edgeFile:
            a, n = texture(f.bd.edgeFile), max(1, round((f.bd.edgeSize or 1) * scale * self.k))
            if a.shape[1] == a.shape[0]: a = np.tile(a[:1, :1], (8, 64, 1))
            x0, y0, x1, y1 = self.span((l, b, r, t))
            size = a.shape[0]
            cells = [Image.fromarray((a[:, i * size:(i + 1) * size] * 255).astype("uint8")).resize((n, n), Image.LANCZOS) for i in range(8)]
            cells = [np.asarray(c, float) / 255 * [*rim[:3], rim[3] * alpha] for c in cells]
            w, h = max(0, x1 - x0 - 2 * n), max(0, y1 - y0 - 2 * n)
            def run(c, long): return np.tile(c, (long // n + 1, 1, 1))[:long]
            for x, y, part in ((x0, y0 + n, run(cells[0], h)), (x1 - n, y0 + n, run(cells[1], h)),
                               (x0 + n, y0, run(cells[2], w).transpose(1, 0, 2)), (x0 + n, y1 - n, run(cells[3], w).transpose(1, 0, 2)),
                               (x0, y0, cells[4]), (x1 - n, y0, cells[5]), (x0, y1 - n, cells[6]), (x1 - n, y1 - n, cells[7])):
                self.put(x, y, part)

    def status(self, f, alpha, scale):
        if f.kind != "StatusBar" or not f.sbt or not f.val: return
        l, b, r, t = self.rect(f)
        part = max(0, min(1, f.val / (f.top or 1)))
        x0, y0, x1, y1 = self.span((l, b, l + (r - l) * part, t))
        if x1 <= x0: return
        im = Image.fromarray((texture(f.sbt) * 255).astype("uint8"))
        a = np.asarray(im.resize((x1 - x0, y1 - y0), Image.BILINEAR, box=(0, 0, im.width * part, im.height)), float) / 255
        c = list(f.sbc.values()) if f.sbc else [1, 1, 1]
        self.put(x0, y0, a * [*c[:3], (c[3] if len(c) > 3 else 1) * alpha])

    def span(self, box):
        l, b, r, t = box
        return round((l - self.l) * self.k), round((self.t - t) * self.k), round((r - self.l) * self.k), round((self.t - b) * self.k)

    def put(self, x0, y0, a, add=False):
        h, w = a.shape[:2]
        cx, cy = max(0, -x0), max(0, -y0)
        a = a[cy:max(cy, min(h, self.h - y0)), cx:max(cx, min(w, self.w - x0))]
        if not a.size: return
        spot = self.px[y0 + cy:y0 + cy + a.shape[0], x0 + cx:x0 + cx + a.shape[1]]
        spot[:] = spot + a[..., :3] * a[..., 3:] if add else spot * (1 - a[..., 3:]) + a[..., :3] * a[..., 3:]

    def fill(self, box, color, alpha):
        x0, y0, x1, y1 = self.span(box)
        a = np.empty((max(1, y1 - y0), max(1, x1 - x0), 4))
        a[:] = [*color[:3], (color[3] if len(color) > 3 else 1) * alpha]
        self.put(x0, y0, a)

    def image(self, t, alpha):
        if t.rgba and not t.tex:
            c = list(t.rgba.values())
            if t.vc: c = [x * y for x, y in zip(c, list(t.vc.values()) + [1])]
            return self.fill(self.rect(t), c, alpha)
        if not t.tex or t.mark or not len(t.pts): return
        x0, y0, x1, y1 = self.span(self.rect(t))
        if x1 <= x0 or y1 <= y0 or x1 - x0 > 4000: return
        a, w, h = texture(t.tex), x1 - x0, y1 - y0
        H, W = a.shape[:2]
        im = Image.fromarray((a * 255).astype("uint8"))
        tc = list(t.tc.values()) if t.tc else (0, 1, 0, 1)
        if len(tc) == 8:                                            # obrocona: ul, ll, ur, lr
            ulx, uly, llx, lly, urx, ury, *_ = tc
            im = im.transform((w, h), Image.AFFINE, ((urx - ulx) * W / w, (llx - ulx) * W / h, ulx * W, (ury - uly) * H / w, (lly - uly) * H / h, uly * H), Image.BILINEAR)
        else:
            l, r, top, low = tc
            if l > r: im, l, r = im.transpose(Image.FLIP_LEFT_RIGHT), 1 - l, 1 - r
            im = im.resize((w, h), Image.BILINEAR, box=(l * W, top * H, max(r * W, l * W + 0.01), max(low * H, top * H + 0.01)))
        a = np.asarray(im, float) / 255
        if t.grey: a[..., :3] = (a[..., :3] * [0.3, 0.59, 0.11]).sum(-1, keepdims=True)
        if t.grad:
            way, *c = t.grad.values()
            c1, c2 = np.array(c[:4]), np.array(c[4:])
            v = np.linspace(1, 0, a.shape[0])[:, None, None] if way == "VERTICAL" else np.linspace(0, 1, a.shape[1])[None, :, None]
            a = a * (c1 * (1 - v) + c2 * v)
        elif t.vc: a = a * np.array((list(t.vc.values()) + [1])[:4])
        a[..., 3] *= alpha
        self.put(x0, y0, a.clip(0, 1), t.blend == "ADD")

    def draw(self, runs, size, x, y, alpha, edge=0):
        im = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
        d, f = ImageDraw.Draw(im), font(size)
        for p, c in runs:
            if not edge: d.text((x + max(1, self.k * 0.8), y + max(1, self.k * 0.8)), p, font=f, anchor="lm", fill=(0, 0, 0, 230))
            d.text((x, y), p, font=f, anchor="lm", fill=tuple(int(v * 255) for v in c[:3]) + (255,), stroke_width=edge, stroke_fill=(0, 0, 0, 255))
            x += f.getlength(p)
        cut = im.getbbox()
        if cut: self.put(cut[0], cut[1], np.asarray(im.crop(cut), float) / 255 * [1, 1, 1, alpha])

    def text(self, t, alpha, scale):
        if not t.text or not len(t.pts): return
        base = tuple(t.tcol.values()) if t.tcol else (1, 1, 1)
        runs, color = [], base
        for piece in re.split(r"(\|c[0-9a-fA-F]{8}|\|r|\|T.*?\|t)", t.text):
            if piece.startswith("|c"): color = tuple(int(piece[i:i + 2], 16) / 255 for i in (4, 6, 8))
            elif piece == "|r": color = base
            elif piece.startswith("|T"): runs.append(("\u25a0", (0.85, 0.7, 0.3)))
            elif piece: runs.append((piece, color))
        size = max(5, round(t.font * scale * self.k))
        f = font(size)
        l, b, r, top = self.rect(t)
        fixed = t.w or len(t.pts) > 1
        if t.w and not t.h and len(runs) == 1 and f.getlength(runs[0][0]) > (r - l) * self.k:     # zawijanie jak w grze
            lines = [""]
            for word in runs[0][0].split():
                if f.getlength(lines[-1] + word) > (r - l) * self.k: lines.append("")
                lines[-1] += word + " "
            for i, line in enumerate(lines): self.draw([(line, runs[0][1])], size, (l - self.l) * self.k, (self.t - top) * self.k + size * (i + 0.5) * 1.1, alpha)
            return
        if fixed:
            room, cut = (r - l) * self.k, []
            for p, c in runs:
                while p and f.getlength(p) > room + 1: p = p[:-1]
                room -= f.getlength(p)
                cut.append((p, c))
            runs = cut
        width = sum(f.getlength(p) for p, _ in runs)
        first = [p[1] for p in t.pts.values()][0]
        side = "L" if "LEFT" in first else "R" if "RIGHT" in first else "C"
        if fixed and t.j: side = {"LEFT": "L", "RIGHT": "R"}.get(t.j, "C")
        x = {"L": (l - self.l) * self.k, "R": (r - self.l) * self.k - width, "C": ((l + r) / 2 - self.l) * self.k - width / 2}[side]
        edge = max(1, round(0.8 * self.k * scale)) * (2 if t.outline == "THICKOUTLINE" else 1) if t.outline else 0
        self.draw(runs, size, x, (self.t - (b + top) / 2) * self.k, alpha, edge)

    def edit(self, e, alpha, scale):
        l, b, r, t = self.rect(e)
        self.draw([(e.text, (1, 1, 1))], max(5, round((e.font or 12) * scale * self.k)), (l - self.l + 5) * self.k, (self.t - (b + t) / 2) * self.k, alpha)

    def save(self): return Image.fromarray((self.px.clip(0, 1) * 255).astype("uint8"))


def shoot(lua, frames, k=2, gap=14):
    """Kadr wokol podanych ramek (wyrazen Lua)."""
    rect = lua.execute(RECT)
    boxes = [rect(lua.eval(f)) for f in frames]
    return Shot(lua, (min(b[0] for b in boxes) - gap, min(b[1] for b in boxes) - gap, max(b[2] for b in boxes) + gap, max(b[3] for b in boxes) + gap), k).save()


def join(images, cols, gap=6, back=(24, 25, 28)):
    w, h = max(i.width for i in images), max(i.height for i in images)
    rows = -(-len(images) // cols)
    out = Image.new("RGB", (cols * (w + gap) - gap, rows * (h + gap) - gap), back)
    for n, i in enumerate(images): out.paste(i, (n % cols * (w + gap), n // cols * (h + gap)))
    return out


def strip(lua, frames, k=2, gap=14, back=(68, 74, 72)):
    """Kazde okno osobno, bez reszty ekranu, ulozone obok siebie."""
    alone = lua.eval("function(f) for _, c in ipairs(UIParent.kids) do c.shown = c == f end end")
    shots = []
    for name in frames:
        frame = lua.eval(name)
        alone(frame)
        shots.append(Shot(lua, [v + d * gap for v, d in zip(lua.execute(RECT)(frame), (-1, -1, 1, 1))], k, sky=[[c / 255 for c in back]] * 2).save())
    out = Image.new("RGB", (sum(i.width for i in shots), max(i.height for i in shots)), back)
    x = 0
    for i in shots:
        out.paste(i, (x, 0))
        x += i.width
    return out
