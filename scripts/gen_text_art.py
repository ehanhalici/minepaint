#!/usr/bin/env python3
"""Ekrandaki her yaziyi derleme zamaninda Noto Sans'tan vektor resme (ucgen + kenar seridi) cevirir ve
src/ui/text_art.sats + src/ui/text_art.dats dosyalarini yazar (uretilmis, depoya girer; elle duzenlenmez).

Kullanim (nix-shell -p noto-fonts python3Packages.fonttools):
  python3 scripts/gen_text_art.py <NotoSans.ttf> [--out DIZIN]
  --out verilmezse src/ui/ altina yazar. Ayni font + ayni liste -> bayt bayt ayni cikti (repro_check.sh sinar).
  python3 scripts/gen_text_art.py --list-sha   yalniz src/ui/text_art.list'in sha256'sini yazar (fonttools gerekmez).

Girdi: src/ui/text_art.list (satir: tur<TAB>ad<TAB>boyut<TAB>metin; tur `label` = sabit etiket, `glyph` = calisma
zamaninda yan yana dizilen tek karakter (sayi / hex alani)). Boyut mantiksal piksel cinsinden font boyudur (em).

Font: Noto Sans degisken fontunun (NotoSans.ttf, wght/wdth eksenleri) VARSAYILAN konumu = wght 400, wdth 100 = Regular.
glyf konturlari dogrudan varsayilan ana kopyadir (gvar uygulanmaz).

Yerlesim: glif ilerlemesi hmtx; ciftler arasi kerning GPOS `kern` ozelliginin PairPos (bicim 1 ve 2, Extension icinde
olanlar dahil) arama tablolarindan, ilk glifin Value1.XAdvance degeri (cihaz/degisken duzeltmeleri yok; GSUB
uygulanmaz: buyuk harf ve rakam etiketlerinde bag yok).

Geometri (birim 1/16 mantiksal piksel, int, y asagi, koken = kalem baslangici ve taban cizgisi):
  - Ikinci dereceden egriler esit parametre adimiyla duzlestirilir; adim sayisi n = ceil(sqrt(|P0 - 2 P1 + P2| / (4 t))),
    t = 1/16 piksel (etiketin boyunda font birimine cevrilmis): kirisin egriden en buyuk sapmasi <= t.
  - Kose 1/16 piksele yuvarlanir; ardisik ayni koseler ve dogrusal (alan sifir) koseler atilir.
  - Doldurma: sifirdan farkli (nonzero) sarim. Dis konturlar (TrueType: saat yonu) delikleriyle (ters yon, icerdigi en
    kucuk dis konturda) kopru kesmeyle tek cokgene birlestirilir ve kulak kirpma (ear clipping) ile ucgenlenir.
    Ortusen dis konturlar ayri ucgenlenir (ayni renk; ortusme gorunmez). Tamsayi aritmetigi, deterministik.
  - Kenar seridi: her kontur kosesinin disa bakan birim normali (komsu iki kenarin dis normallerinin ortalamasi,
    birimlenmis) x 8192 tamsayi. Cizici seridi kose +- normal * (yarim fiziksel piksel) arasinda alfa 1 -> 0 ile
    cizer; dolgu ucgenleri ic kenari (kose - normal * yarim piksel) kullanir.

Parca ve etiket: parca = tek basit glif tek boyutta (bilesik glifler bilesenlerine acilir: I + nokta, S + cedilla ...;
ayni glif + boyut bir kez saklanir); etiket = parca dizisi (kalem konumu + kerning ofseti). Dinamik glifler tek parca.

Cikti tablolari (her parca bir `TextPiece(t, c, v)` kurucusu; t ucgen, c kontur, v kose sayisi):
  piece_vtx(p, i)     : @(xy, normal); xy = (x + 16384) * 32768 + (y + 16384), normal = (nx + 8192) * 32768 + (ny + 8192)
  piece_tri_v(p, k)   : k. ucgen kosesinin kose indeksi (k < 3 t); ayni dizi (ayni glifin baska boyutu) tek tablodur
  piece_contour(p, j) : j. konturun kose araligi [a, b) (konturlar ardisik)
Kenar seridi tablosu yoktur: kontur basina bir GL_TRIANGLE_STRIP, eleman sirasi kose araligindan hesaplanir (her kose
ic + dis, ilk kose tekrarla kapanir). Parca cizim blogu 3 + 3 t + 2 v + 4 c komut.
Isaretli degerler (kalem ofseti, kutu, ilerleme, buyuk harf) +16384 ofsetle yazilir (negatif literal yok).
Tablolar `case+` koludur; son kol `_k` (indeks tipte natLt oldugundan tam olarak son indeks). Sessiz varsayilan
(`=> 0`) uretilmez: paketli degerler sifir olamaz, ucgen tablosunun son elemani sifirdan farkli secilir, veri degeri 0
satir sonunda durmaz.
"""
import hashlib
import math
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIST = os.path.join(ROOT, "src", "ui", "text_art.list")
SUB = 16            # koordinat birimi: 1/16 mantiksal piksel
NRM = 8192          # normal olcegi
OFF = 16384         # koordinat ofseti (paketleme)
TOL_PX = 1.0 / 16   # duzlestirme toleransi (mantiksal piksel)


def die(msg):
    print("gen_text_art: HATA: " + msg, file=sys.stderr)
    sys.exit(1)


def list_sha():
    with open(LIST, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def read_list():
    items = []
    names = set()
    with open(LIST, encoding="utf-8") as f:
        for ln, line in enumerate(f, 1):
            line = line.rstrip("\n")
            if not line.strip() or line.lstrip().startswith("#"):
                continue
            parts = line.split("\t")
            if len(parts) != 4:
                die("%s:%d: 4 sekmeyle ayrilmis alan bekleniyor (tur, ad, boyut, metin)" % (LIST, ln))
            kind, name, size, text = parts
            if kind not in ("label", "glyph"):
                die("%s:%d: tur label|glyph olmali" % (LIST, ln))
            if not name.isidentifier() or not name[0].isupper() or name in names:
                die("%s:%d: ad buyuk harfle baslayan tekil tanimlayici olmali: %r" % (LIST, ln, name))
            if kind == "glyph" and len(text) != 1:
                die("%s:%d: glyph tek karakter olmali" % (LIST, ln))
            names.add(name)
            items.append((kind, name, int(size), text))
    return items


# ---------------------------------------------------------------- font

class Font:
    def __init__(self, path):
        from fontTools.ttLib import TTFont
        self.tt = TTFont(path)
        if "fvar" in self.tt:
            for a in self.tt["fvar"].axes:
                if a.axisTag == "wght" and a.defaultValue != 400:
                    die("degisken fontun varsayilan agirligi 400 degil")
        self.upem = self.tt["head"].unitsPerEm
        self.cap = self.tt["OS/2"].sCapHeight
        self.cmap = self.tt.getBestCmap()
        self.hmtx = self.tt["hmtx"]
        self.gs = self.tt.getGlyphSet()
        self.kern_subtables = self._kern_subtables()

    def _kern_subtables(self):
        out = []
        if "GPOS" not in self.tt:
            return out
        g = self.tt["GPOS"].table
        idx = []
        for fr in g.FeatureList.FeatureRecord:
            if fr.FeatureTag == "kern":
                for li in fr.Feature.LookupListIndex:
                    if li not in idx:
                        idx.append(li)
        for li in sorted(idx):
            lk = g.LookupList.Lookup[li]
            subs = []
            for st in lk.SubTable:
                t = lk.LookupType
                if t == 9:
                    t = st.ExtensionLookupType
                    st = st.ExtSubTable
                if t == 2:
                    subs.append(st)
            if subs:
                out.append(subs)
        return out

    def glyph(self, ch):
        gid = self.cmap.get(ord(ch))
        if gid is None:
            die("fontta karakter yok: %r (U+%04X)" % (ch, ord(ch)))
        return gid

    def advance(self, gname):
        return self.hmtx[gname][0]

    def kern(self, a, b):
        total = 0
        for subs in self.kern_subtables:
            for st in subs:
                v = pair_value(st, a, b)
                if v is not None:
                    total += v
                    break
        return total


def pair_value(st, a, b):
    cov = st.Coverage.glyphs
    if a not in cov:
        return None
    if st.Format == 1:
        ps = st.PairSet[cov.index(a)]
        for pvr in ps.PairValueRecord:
            if pvr.SecondGlyph == b:
                v1 = pvr.Value1
                return getattr(v1, "XAdvance", 0) or 0 if v1 is not None else 0
        return None
    if st.Format == 2:
        c1 = st.ClassDef1.classDefs.get(a, 0)
        c2 = st.ClassDef2.classDefs.get(b, 0)
        rec = st.Class1Record[c1].Class2Record[c2]
        v1 = rec.Value1
        return (getattr(v1, "XAdvance", 0) or 0) if v1 is not None else 0
    return None


class FlatPen:
    """fontTools kalemi: konturlari font biriminde (kayan) nokta listelerine duzlestirir."""

    def __init__(self, glyphset, tol_units):
        from fontTools.pens.basePen import BasePen

        outer = self

        class P(BasePen):
            def _moveTo(self, p):
                outer.cur = [p]

            def _lineTo(self, p):
                outer.cur.append(p)

            def _curveToOne(self, p1, p2, p3):
                die("kubik egri beklenmiyordu (TrueType font)")

            def _qCurveToOne(self, p1, p2):
                p0 = outer.cur[-1]
                dx = p0[0] - 2 * p1[0] + p2[0]
                dy = p0[1] - 2 * p1[1] + p2[1]
                dd = math.hypot(dx, dy)
                n = max(1, math.ceil(math.sqrt(dd / (4.0 * outer.tol)))) if dd > 0 else 1
                for i in range(1, n + 1):
                    t = i / n
                    u = 1 - t
                    outer.cur.append((u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0],
                                      u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1]))

            def _closePath(self):
                outer.contours.append(outer.cur)
                outer.cur = []

            _endPath = _closePath

        self.tol = tol_units
        self.cur = []
        self.contours = []
        self.pen = P(glyphset)


# ---------------------------------------------------------------- geometri (tamsayi)

def area2(poly, pts):
    s = 0
    n = len(poly)
    for i in range(n):
        x0, y0 = pts[poly[i]]
        x1, y1 = pts[poly[(i + 1) % n]]
        s += x0 * y1 - x1 * y0
    return s


def cross(o, a, b):
    return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])


def clean(contour):
    """Ardisik ayni ve dogrusal koseleri at (kapali kontur)."""
    c = []
    for p in contour:
        if not c or c[-1] != p:
            c.append(p)
    while len(c) > 1 and c[0] == c[-1]:
        c.pop()
    changed = True
    while changed and len(c) >= 3:
        changed = False
        for i in range(len(c)):
            a, b, d = c[i - 1], c[i], c[(i + 1) % len(c)]
            if cross(a, b, d) == 0:
                del c[i]
                changed = True
                break
    return c if len(c) >= 3 else []


def point_in_poly(p, poly, pts):
    """Cift-tek isin testi (p kose uzerinde degilse yeterli; yalniz konturun icerme iliskisi icin)."""
    x, y = p
    inside = False
    n = len(poly)
    for i in range(n):
        x0, y0 = pts[poly[i]]
        x1, y1 = pts[poly[(i + 1) % n]]
        if (y0 > y) != (y1 > y):
            # x < x0 + (y - y0) * (x1 - x0) / (y1 - y0), paydasiz
            lhs = (x - x0) * (y1 - y0)
            rhs = (y - y0) * (x1 - x0)
            if (y1 - y0) > 0:
                if lhs < rhs:
                    inside = not inside
            elif lhs > rhs:
                inside = not inside
    return inside


def in_tri(p, a, b, c):
    """p, (a, b, c) CCW ucgeninin kesin icinde ya da kenarinda (koseler haric cagirandadir)."""
    return cross(a, b, p) >= 0 and cross(b, c, p) >= 0 and cross(c, a, p) >= 0


def bridge(outer, hole, pts):
    """Delik `hole`u (CW, y asagi sisteminde dis ile ters yon) dis cokgene (CCW) kopruyle ekler."""
    # deligin en sagdaki kosesi (esitlikte en kucuk y, sonra en kucuk indeks)
    mi = max(range(len(hole)), key=lambda i: (pts[hole[i]][0], -pts[hole[i]][1], -i))
    M = pts[hole[mi]]
    best = None   # (ix, kenar i)
    n = len(outer)
    for i in range(n):
        a, b = pts[outer[i]], pts[outer[(i + 1) % n]]
        if (a[1] > M[1]) == (b[1] > M[1]) and not (a[1] == M[1] or b[1] == M[1]):
            continue
        if a[1] == b[1]:
            continue
        if not (min(a[1], b[1]) <= M[1] <= max(a[1], b[1])):
            continue
        # isin y = M.y ile kesisim x'i (kesir): a.x + (M.y - a.y) * (b.x - a.x) / (b.y - a.y)
        num = a[0] * (b[1] - a[1]) + (M[1] - a[1]) * (b[0] - a[0])
        den = b[1] - a[1]
        if den < 0:
            num, den = -num, -den
        if num < M[0] * den:
            continue
        key = (num, den)
        if best is None or num * best[0][1] < best[0][0] * den:
            best = (key, i)
    if best is None:
        die("kopru: delik icin dis kenar bulunamadi")
    (num, den), i = best
    a, b = pts[outer[i]], pts[outer[(i + 1) % n]]
    # gorunur aday: kenarin x'i buyuk ucu
    pi = i if a[0] > b[0] else (i + 1) % n
    P = pts[outer[pi]]
    # M, I, P ucgeni icindeki refleks dis koseler: en kucuk aciyla (sonra en yakin) secilir
    Ix = (num, den)
    cand = pi
    best_key = None
    Md0 = (M[0] * den, M[1] * den)
    degenerate = cross(Md0, (Ix[0], M[1] * den), (P[0] * den, P[1] * den)) == 0
    for j in range(n if not degenerate else 0):
        q = pts[outer[j]]
        if q == P or j == pi or q[0] < M[0]:
            continue
        prev, nxt = pts[outer[j - 1]], pts[outer[(j + 1) % n]]
        if cross(prev, q, nxt) > 0:
            continue  # CCW'de dis bukey kose refleks degil
        # ucgen M, I, P (I = (Ix, M.y)) icinde mi: x kesirli, 'den' ile olcekle
        Md = (M[0] * den, M[1] * den)
        Id = (Ix[0], M[1] * den)
        Pd = (P[0] * den, P[1] * den)
        qd = (q[0] * den, q[1] * den)
        tri = (Md, Id, Pd) if cross(Md, Id, Pd) > 0 else (Md, Pd, Id)
        if not in_tri(qd, *tri):
            continue
        dx, dy = q[0] - M[0], q[1] - M[1]
        # aci ~ |dy| / dx (dx > 0); en kucuk, sonra en kisa
        k = (abs(dy) * 1.0 / dx if dx > 0 else float("inf"), dx * dx + dy * dy, j)
        if best_key is None or k < best_key:
            best_key = k
            cand = j
    pi = cand
    hole_seq = hole[mi:] + hole[:mi] + [hole[mi]]
    return outer[:pi + 1] + hole_seq + outer[pi:]


def ear_clip(poly, pts, stats):
    """CCW cokgen (indeks listesi, kopru tekrarlari olabilir) -> ucgenler (indeks uclusu, CCW)."""
    poly = list(poly)
    tris = []
    guard = 0
    while len(poly) > 3:
        n = len(poly)
        found = None
        for i in range(n):
            ia, ib, ic = poly[i - 1], poly[i], poly[(i + 1) % n]
            a, b, c = pts[ia], pts[ib], pts[ic]
            if cross(a, b, c) <= 0:
                continue
            ok = True
            for j in range(n):
                q = poly[j]
                if q in (ia, ib, ic):
                    continue
                qp = pts[q]
                if qp in (a, b, c):
                    continue
                if in_tri(qp, a, b, c):
                    ok = False
                    break
            if ok:
                found = i
                break
        if found is None:
            # yozlasmis kalinti: en buyuk alanli bukey kose, yoksa ilk kose (sayilir, raporlanir)
            stats["fallback"] += 1
            best = None
            for i in range(n):
                cr = cross(pts[poly[i - 1]], pts[poly[i]], pts[poly[(i + 1) % n]])
                if best is None or cr > best[0]:
                    best = (cr, i)
            found = best[1]
        i = found
        t = (poly[i - 1], poly[i], poly[(i + 1) % n])
        if cross(pts[t[0]], pts[t[1]], pts[t[2]]) != 0:
            tris.append(t)
        del poly[i]
        guard += 1
        if guard > 100000:
            die("kulak kirpma sonlanmadi")
    if len(poly) == 3 and cross(*(pts[i] for i in poly)) != 0:
        tris.append(tuple(poly))
    return tris


# ---------------------------------------------------------------- parca (tek basit glif, tek boyut)

def components(font, gname, dx=0, dy=0, depth=0):
    """Bilesik glifi basit gliflere acar: [(basit_glif, dx, dy)] (font birimi). Olcekli bilesen desteklenmez."""
    if depth > 8:
        die("bilesik glif cok derin: %s" % gname)
    glyf = font.tt["glyf"]
    g = glyf[gname]
    if not g.isComposite():
        return [(gname, dx, dy)] if g.numberOfContours > 0 else []
    out = []
    for c in g.components:
        if hasattr(c, "transform"):
            die("olcekli bilesen desteklenmiyor: %s" % gname)
        if hasattr(c, "firstPt"):   # ARGS_ARE_XY_VALUES yok: nokta esleme
            die("nokta eslemeli bilesen desteklenmiyor: %s" % gname)
        out += components(font, c.glyphName, dx + c.x, dy + c.y, depth + 1)
    return out


def build_piece(font, gname, size, stats):
    fb0 = stats["fallback"]
    scale = size * SUB / font.upem          # font birimi -> 1/16 piksel
    tol_units = TOL_PX * font.upem / size
    fp = FlatPen(font.gs, tol_units)
    font.gs[gname].draw(fp.pen)
    contours = []   # tamsayi kose listeleri (y asagi)
    for c in fp.contours:
        ic = clean([(round(x * scale), round(-y * scale)) for (x, y) in c])
        if ic:
            contours.append(ic)
    pts = []
    cidx = []
    for c in contours:
        base = len(pts)
        pts.extend(c)
        cidx.append(list(range(base, base + len(c))))
    if not pts:
        die("%s: bos parca" % gname)
    # yon: y asagi sistemde TrueType dis konturu (y yukari saat yonu) CCW (area2 > 0) olur
    outers = [c for c in cidx if area2(c, pts) > 0]
    holes = [c for c in cidx if area2(c, pts) < 0]
    groups = {id(o): [] for o in outers}
    for h in holes:
        p = pts[h[0]]
        owner = None
        for o in outers:
            if point_in_poly(p, o, pts):
                if owner is None or abs(area2(o, pts)) < abs(area2(owner, pts)):
                    owner = o
        if owner is None:
            die("%s: delik bir dis kontura ait degil" % gname)
        groups[id(owner)].append(h)
    tris = []
    for o in outers:
        poly = list(o)
        for h in sorted(groups[id(o)], key=lambda h: (-max(pts[i][0] for i in h), h[0])):
            poly = bridge(poly, h, pts)
        tris.extend(ear_clip(poly, pts, stats))
    # normaller: dolu bolge (y asagi, dis CCW) kenar yonunun solunda -> dis normal sagda: (dy, -dx)
    nrm = [None] * len(pts)

    def en(p, q):
        dx, dy = q[0] - p[0], q[1] - p[1]
        L = math.hypot(dx, dy)
        return (dy / L, -dx / L)

    for c in cidx:
        n = len(c)
        for k in range(n):
            ia, ib, ic = c[k - 1], c[k], c[(k + 1) % n]
            n1 = en(pts[ia], pts[ib])
            n2 = en(pts[ib], pts[ic])
            sx, sy = n1[0] + n2[0], n1[1] + n2[1]
            L = math.hypot(sx, sy)
            if L < 1e-9:
                sx, sy, L = n2[0], n2[1], 1.0
            nrm[ib] = (round(sx / L * NRM), round(sy / L * NRM))
    # son tablo elemani sifir olmasin (`=> 0` sessiz varsayilana benzemesin): son ucgenin kose sirasi dondurulur
    if tris and tris[-1][2] == 0:
        a, b, c = tris[-1]
        tris[-1] = (c, a, b) if b != 0 else (b, c, a)
    # Kenar seridi: kontur basina bir ucgen seridi; kose araliklari (konturlar pts'te ardisik).
    ranges = [(c[0], c[-1] + 1) for c in cidx]
    for (x, y) in pts:
        if not (-OFF < x < OFF and -OFF < y < OFF):
            die("%s: koordinat aralik disi" % gname)
    return {"pts": pts, "nrm": nrm, "tris": tris, "ranges": ranges, "fallback": stats["fallback"] - fb0,
            "glyph": gname, "size": size}


def piece_len(a):
    return 3 + 3 * len(a["tris"]) + 2 * len(a["pts"]) + 4 * len(a["ranges"])


def sanitize(gname):
    return "".join(ch if ch.isalnum() else "_" for ch in gname)


class Builder:
    def __init__(self, font):
        self.font = font
        self.pieces = {}    # (glif, boyut) -> parca (ekleme sirasi = cikti sirasi)
        self.stats = {"fallback": 0}

    def piece(self, gname, size):
        key = (gname, size)
        if key not in self.pieces:
            self.pieces[key] = build_piece(self.font, gname, size, self.stats)
        return key

    def text(self, text, size):
        """Metin -> [(parca, dx, dy)] (1/16 piksel), ilerleme, buyuk harf yuksekligi, murekkep kutusu."""
        font = self.font
        scale = size * SUB / font.upem
        pen = 0
        prev = None
        out = []
        for ch in text:
            g = font.glyph(ch)
            if prev is not None:
                pen += font.kern(prev, g)
            for (sg, cx, cy) in components(font, g):
                key = self.piece(sg, size)
                out.append((key, round((pen + cx) * scale), round(-cy * scale)))
            pen += font.advance(g)
            prev = g
        xs, ys = [], []
        for (key, dx, dy) in out:
            for (x, y) in self.pieces[key]["pts"]:
                xs.append(x + dx)
                ys.append(y + dy)
        box = (min(xs), min(ys), max(xs), max(ys)) if xs else (0, 0, 0, 0)
        return out, round(pen * scale), round(font.cap * scale), box


# ---------------------------------------------------------------- cikti

ROW = 12   # tablo kolu / satir (uretilmis veri tablosu: yogun bicim)


def neg(v):
    # Isaretli tablo degeri ofsetli yazilir (v + OFF >= 0): uretilen C'de negatif literal (kanitsiz g1int_neg) olmaz.
    assert -OFF < v < OFF, v
    return "%d" % (v + OFF)


def piece_name(key):
    return "Tp_%s_%d" % (sanitize(key[0]), key[1])


def emit(items, b, font_path, font_sha, lsha, out_dir):
    labels = [(n, s, t) for (k, n, s, t) in items if k == "label"]
    glyphs = [(n, s, t) for (k, n, s, t) in items if k == "glyph"]
    lab = {n: b.text(t, s) for (n, s, t) in labels}
    gly = {n: b.text(t, s) for (n, s, t) in glyphs}
    gsizes = sorted({s for (n, s, t) in glyphs})
    if len(gsizes) != 1:
        die("dinamik glifler tek boyutta olmali")
    for n, (pl, adv, cap, box) in gly.items():
        if len(pl) != 1:
            die("dinamik glif tek parca olmali: %s" % n)
    pieces = b.pieces
    keys = list(pieces.keys())
    span = max(piece_len(pieces[k]) for k in keys)
    nmax = max(len(lab[n][0]) for (n, s, t) in labels)
    hdr = [
        "// URETILMIS DOSYA - ELLE DUZENLEMEYIN (DO NOT EDIT). Uretici: scripts/gen_text_art.py; girdi: src/ui/text_art.list.",
        "// Font: Noto Sans (SIL OFL 1.1, THIRD_PARTY_NOTICES), degisken fontun varsayilan konumu (wght 400 = Regular).",
        "// font_path: %s" % font_path,
        "// font_sha256: %s" % font_sha,
        "// list_sha256: %s" % lsha,
    ]
    S = list(hdr)
    w = S.append
    w("// Vektor yazi: birim 1/16 mantiksal piksel, y asagi. Parca = tek basit glif tek boyutta (bilesik glifler")
    w("// bilesenlerine acilir; ayni glif + boyut bir kez saklanir). Etiket = parca dizisi (kalem + kerning ofsetleri).")
    w("// Parca p: TextPiece(t, c, v) (t ucgen, c kontur, v kose); koken parcanin kalem noktasi + taban cizgisi.")
    w("// Parca cizim blogu 3 + 3 t + 2 v + 4 c komut: renk, ucgen basi, 3 t dolgu kosesi, son; kontur basina (kose")
    w("// araligi [a, b)) serit basi, 2 (b - a) + 2 serit kosesi (her kose ic + dis, ilk kose tekrarla kapanir), son.")
    w("")
    w("// Paketli kose: (x + 16384) * 32768 + (y + 16384); paketli normal: (nx + 8192) * 32768 + (ny + 8192), |n| = 8192.")
    w("typedef ArtXY = [v:pos | v < 1073741824] int(v)")
    w("typedef ArtNrm = [v:pos | v < 1073741824] int(v)")
    w("// Isaretli tablo degeri (1/16 px; kalem ofseti, kutu, ilerleme, buyuk harf) ofsetli: deger + 16384 (ART_OFF).")
    w("#define ART_OFF 16384")
    w("typedef ArtCoord = [v:pos | v < 32768] int(v)")
    w("")
    w("// En uzun parca blogu (komut) ve en uzun etiketin parca sayisi.")
    w("#define TEXT_PIECE_SPAN %d" % span)
    w("#define TEXT_LABEL_PIECES_MAX %d" % nmax)
    w("")
    w("datatype TextPiece(int, int, int) =")
    for k in keys:
        a = pieces[k]
        w("    | %s(%d, %d, %d)" % (piece_name(k), len(a["tris"]), len(a["ranges"]), len(a["pts"])))
    w("")
    w("typedef TextPieceAny = [t,c,v:nat | 3 + 3 * t + 2 * v + 4 * c <= TEXT_PIECE_SPAN; 0 < c; c <= v] TextPiece(t, c, v)")
    w("")
    w("fun piece_ntri{t,c,v:int}(p: TextPiece(t, c, v)):<> int(t) = \"ext#ui_piece_ntri\"")
    w("fun piece_ncontour{t,c,v:int}(p: TextPiece(t, c, v)):<> int(c) = \"ext#ui_piece_ncontour\"")
    w("fun piece_nvtx{t,c,v:int}(p: TextPiece(t, c, v)):<> int(v) = \"ext#ui_piece_nvtx\"")
    w("fun piece_len{t,c,v:int}(p: TextPiece(t, c, v)):<> [l:pos | l == 3 + 3 * t + 2 * v + 4 * c; l <= TEXT_PIECE_SPAN] int(l) = \"ext#ui_piece_len\"")
    w("fun piece_vtx{t,c,v:int}(p: TextPiece(t, c, v), i: natLt(v)):<> @(ArtXY, ArtNrm) = \"ext#ui_piece_vtx\"")
    w("// k. dolgu ucgeni kosesinin kose indeksi.")
    w("fun piece_tri_v{t,c,v:int}(p: TextPiece(t, c, v), k: natLt(3 * t)):<> natLt(v) = \"ext#ui_piece_tri_v\"")
    w("// j. konturun kose araligi [a, b): konturlar ardisik (kontur 0 kose 0'dan baslar, sonuncusu v'de biter).")
    w("fun piece_contour{t,c,v:int}(p: TextPiece(t, c, v), j: natLt(c)):<> [a,b:nat | a < b; b <= v] @(int(a), int(b)) = \"ext#ui_piece_contour\"")
    w("")
    w("// Sabit etiketler (text_art.list `label` satirlari): TextLabel(n), n parca.")
    w("datatype TextLabel(int) =")
    for (n, s, t) in labels:
        w("    | Ta%s(%d) // %dpx %s" % (n, len(lab[n][0]), s, t.encode("ascii", "backslashreplace").decode()))
    w("")
    w("typedef TextLabelAny = [n:pos | n <= TEXT_LABEL_PIECES_MAX] TextLabel(n)")
    w("")
    w("fun label_n{n:int}(l: TextLabel(n)):<> [n > 0; n <= TEXT_LABEL_PIECES_MAX] int(n) = \"ext#ui_label_n\"")
    w("// i. parca ve kokeni (etiket kokenine gore: kalem baslangici + taban cizgisi).")
    w("fun label_piece{n:int}(l: TextLabel(n), i: natLt(n)):<> @(TextPieceAny, ArtCoord, ArtCoord) = \"ext#ui_label_piece\"")
    w("// Kalem ilerlemesi, buyuk harf yuksekligi (taban cizgisinden yukari) ve murekkep kutusu (x0, y0, x1, y1).")
    w("fun label_adv{n:int}(l: TextLabel(n)):<> ArtCoord = \"ext#ui_label_adv\"")
    w("fun label_cap{n:int}(l: TextLabel(n)):<> ArtCoord = \"ext#ui_label_cap\"")
    w("fun label_box{n:int}(l: TextLabel(n)):<> @(ArtCoord, ArtCoord, ArtCoord, ArtCoord) = \"ext#ui_label_box\"")
    w("// Tum etiketler, liste sirasiyla (testler).")
    w("#define TEXT_LABEL_N %d" % len(labels))
    w("fun label_at(i: natLt(TEXT_LABEL_N)):<> TextLabelAny = \"ext#ui_label_at\"")
    w("")
    w("// Dinamik metin (kaydirici degeri, hex alani): tampon bayti -> (glif var mi, parca, ilerleme). Yalniz")
    w("// text_art.list `glyph` satirlari; kucuk a f i n buyuk glife katlanir (\"nan\" / \"inf\"). Glifi olmayan bayt:")
    w("// (false, yer tutucu, 0), cizilmez. Glif boyu tek: buyuk harf yuksekligi glyph_cap.")
    w("fun glyph_of_byte(b: int):<> @(bool, TextPieceAny, ArtCoord) = \"ext#ui_glyph_of_byte\"")
    w("fun glyph_cap():<> ArtCoord = \"ext#ui_glyph_cap\"")
    w("// Yer tutucu parca (yazi durumunun ilk degeri; blok uzunlugu 0 ile tasinir, cizilmez).")
    w("fun piece_blank():<> TextPieceAny = \"ext#ui_piece_blank\"")

    D = list(hdr)
    w = D.append
    w("#define ATS_DYNLOADFLAG 0")
    w("#include \"share/atspre_define.hats\"")
    w("#include \"share/atspre_staload.hats\"")
    w("staload \"ui/text_art.sats\"")
    w("")
    w("// Tablolar: indeks tipte natLt(n) oldugundan son kol `_` tam olarak son indekstir (sessiz varsayilan yok).")
    w("// Yogun bicim: satir basina en az %d kol; veri degeri 0 satir sonunda durmaz." % ROW)
    w("")

    def table(fname, typ, idx_t, vals):
        w("fn %s(k: %s):<> %s =" % (fname, idx_t, typ))
        arms = ["| %d => %s" % (j, v) for j, v in enumerate(vals[:-1])] + ["| _k => %s" % vals[-1]]
        w("    case+ k of")
        # Satir en az ROW kol; veri degeri 0 olan kol satir sonuna gelmez (sessiz varsayilan `=> 0` deseniyle
        # karismasin: check_paranoid PX38 satir sonundaki `=> 0`'i arar; buradaki 0 bir veri degeridir, varsayilan degil).
        line = []
        for j, arm in enumerate(arms):
            line.append(arm)
            if len(line) >= ROW and not arm.endswith("=> 0") and j + 1 < len(arms):
                w("    " + " ".join(line))
                line = []
        w("    " + " ".join(line))
        w("")

    # Ucgen dizileri: ayni dizi (cogu kez ayni glifin baska boyutu) tek tablo (t_<ilk kullanan parca>).
    tri_of = {}
    tri_name = {}
    for k in keys:
        a = pieces[k]
        nm = piece_name(k)
        nv, nt = len(a["pts"]), len(a["tris"])
        vv = ["@(%d, %d)" % ((x + OFF) * 32768 + (y + OFF), (nx + NRM) * 32768 + (ny + NRM))
              for (x, y), (nx, ny) in zip(a["pts"], a["nrm"])]
        table("v_%s" % nm, "@(ArtXY, ArtNrm)", "natLt(%d)" % nv, vv)
        tv = [str(i) for tri in a["tris"] for i in tri]
        assert tv[-1] != "0"
        tkey = (nv, tuple(tv))
        if tkey not in tri_of:
            tri_of[tkey] = "t_%s" % nm
            table(tri_of[tkey], "natLt(%d)" % nv, "natLt(%d)" % (3 * nt), tv)
        tri_name[k] = tri_of[tkey]
        if len(a["ranges"]) > 1:
            cv = ["@(%d, %d)" % r for r in a["ranges"]]
            table("c_%s" % nm, "[a,b:nat | a < b; b <= %d] @(int(a), int(b))" % nv, "natLt(%d)" % len(cv), cv)

    def impl_p(fname, args, rhs_of):
        w("implement %s(%s) =" % (fname, args))
        w("    case+ p of")
        for k in keys:
            w("    | %s() => %s" % (piece_name(k), rhs_of(k, pieces[k])))
        w("")

    impl_p("piece_ntri", "p", lambda k, a: str(len(a["tris"])))
    impl_p("piece_ncontour", "p", lambda k, a: str(len(a["ranges"])))
    impl_p("piece_nvtx", "p", lambda k, a: str(len(a["pts"])))
    impl_p("piece_len", "p", lambda k, a: str(piece_len(a)))
    impl_p("piece_vtx", "p, i", lambda k, a: "v_%s(i)" % piece_name(k))
    impl_p("piece_tri_v", "p, k", lambda k, a: "%s(k)" % tri_name[k])
    # tek konturlu parca: tablo yok, aralik [0, v) (j tipte 0)
    impl_p("piece_contour", "p, j", lambda k, a: ("c_%s(j)" % piece_name(k)) if len(a["ranges"]) > 1
           else "@(0, %d)" % len(a["pts"]))

    for (n, s, t) in labels:
        pl = lab[n][0]
        vals = ["@(%s(), %s, %s)" % (piece_name(key), neg(dx), neg(dy)) for (key, dx, dy) in pl]
        table("l_%s" % n, "@(TextPieceAny, ArtCoord, ArtCoord)", "natLt(%d)" % len(pl), vals)

    def impl_l(fname, args, rhs_of):
        w("implement %s(%s) =" % (fname, args))
        w("    case+ l of")
        for (n, s, t) in labels:
            w("    | Ta%s() => %s" % (n, rhs_of(n, lab[n])))
        w("")

    impl_l("label_n", "l", lambda n, L: str(len(L[0])))
    impl_l("label_piece", "l, i", lambda n, L: "l_%s(i)" % n)
    impl_l("label_adv", "l", lambda n, L: neg(L[1]))
    impl_l("label_cap", "l", lambda n, L: neg(L[2]))
    impl_l("label_box", "l", lambda n, L: "@(%s, %s, %s, %s)" % tuple(neg(v) for v in L[3]))
    w("implement label_at(i) =")
    w("    case+ i of")
    for j, (n, s, t) in enumerate(labels[:-1]):
        w("    | %d => Ta%s()" % (j, n))
    w("    | _k => Ta%s()" % labels[-1][0])
    w("")
    w("implement glyph_of_byte(b) =")
    w("    case+ b of")
    fold = {"N": "n", "A": "a", "I": "i", "F": "f"}
    for (n, s, t) in glyphs:
        key = gly[n][0][0][0]
        arm = "@(true, %s(), %s)" % (piece_name(key), neg(gly[n][1]))
        w("    | %d => %s" % (ord(t), arm))
        if t in fold:
            w("    | %d => %s" % (ord(fold[t]), arm))
    w("    | _k => @(false, %s(), %s)" % (piece_name(gly[glyphs[0][0]][0][0][0]), neg(0)))
    w("")
    w("implement glyph_cap() = %s" % neg(gly[glyphs[0][0]][2]))
    w("")
    w("implement piece_blank() = %s()" % piece_name(gly[glyphs[0][0]][0][0][0]))
    with open(os.path.join(out_dir, "text_art.sats"), "w", encoding="utf-8") as f:
        f.write("\n".join(S) + "\n")
    with open(os.path.join(out_dir, "text_art.dats"), "w", encoding="utf-8") as f:
        f.write("\n".join(D) + "\n")
    return lab, gly, span, nmax


def main(argv):
    if argv[1:2] == ["--list-sha"]:
        print(list_sha())
        return 0
    if len(argv) < 2:
        print(__doc__)
        return 2
    font_path = argv[1]
    out_dir = os.path.join(ROOT, "src", "ui")
    if "--out" in argv:
        out_dir = argv[argv.index("--out") + 1]
    with open(font_path, "rb") as f:
        font_sha = hashlib.sha256(f.read()).hexdigest()
    font = Font(font_path)
    items = read_list()
    b = Builder(font)
    lab, gly, span, nmax = emit(items, b, os.path.realpath(font_path), font_sha, list_sha(), out_dir)
    P = b.pieces
    nv = sum(len(a["pts"]) for a in P.values())
    nt = sum(len(a["tris"]) for a in P.values())
    ns = sum(len(a["ranges"]) for a in P.values())
    print("gen_text_art: %d etiket, %d glif, %d parca, %d kose, %d ucgen, %d kontur, parca blogu en cok %d, "
          "etiket en cok %d parca, kulak yedegi %d" % (len(lab), len(gly), len(P), nv, nt, ns, span, nmax,
                                                       b.stats["fallback"]), file=sys.stderr)
    for name, (pl, adv, cap, box) in list(lab.items()) + list(gly.items()):
        x0, y0, x1, y1 = box
        cmds = sum(piece_len(P[k]) for (k, _, _) in pl)
        print("  %-14s %2d parca, %5d komut, ilerleme %6.2f, murekkep %6.2f x %5.2f (y %6.2f..%5.2f), cap %5.2f" % (
            name, len(pl), cmds, adv / SUB, (x1 - x0) / SUB, (y1 - y0) / SUB, y0 / SUB, y1 / SUB, cap / SUB),
            file=sys.stderr)
    for k, a in P.items():
        if a["fallback"]:
            print("  UYARI kulak yedegi: %s %d" % (piece_name(k), a["fallback"]), file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
