#!/usr/bin/env python3
"""MyPaint firca onizleme resimlerini (*_prev.png) kucuk renkli dikdortgen kumelerine (vektor) cevirir ve
src/brushes/art_<set>.dats dosyalarini yazar.

Kullanim: gen_brush_art.py <mypaint-brushes/brushes dizini> [ImageMagick bin dizini]
Kaynak: https://github.com/mypaint/mypaint-brushes (resimler CC0 / CC-BY-SA; THIRD_PARTY_NOTICES).
Her resim: kenar kirpilir, GRID x GRID hucreye indirgenir, K renge nicemlenir (k-means), en sik renk zemin olur,
kalan renklerin hucreleri acgozlu dikdortgen birlestirmeyle dikdortgenlere ayrilir.
Dikdortgen kodu (ATS int): renk * 2^20 + x * 2^15 + y * 2^10 + (w - 1) * 2^5 + (h - 1)."""
import os, re, subprocess, sys, random

GRID = 32
ART_MAX = 160
CROP = 10
SETS = [  # (ats adi, mypaint dizini, ATS dosya adi)
    ("dieterle", "Dieterle"), ("classic", "classic"), ("deevad", "deevad"), ("ramon", "ramon"),
    ("experimental", "experimental"), ("tanda", "tanda"), ("kaerhon", "kaerhon_v1"),
]

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = sys.argv[1]
imbin = sys.argv[2] if len(sys.argv) > 2 else ""
conv = os.path.join(imbin, "magick") if imbin and os.path.exists(os.path.join(imbin, "magick")) else os.path.join(imbin, "convert")


def load(path):
    n = 128 - 2 * CROP
    out = subprocess.run([conv, path, "-background", "white", "-alpha", "remove", "-crop", f"{n}x{n}+{CROP}+{CROP}",
                          "+repage", "-filter", "Box", "-resize", f"{GRID}x{GRID}!", "-depth", "8", "rgb:-"],
                         capture_output=True, check=True).stdout
    assert len(out) == GRID * GRID * 3, path
    return [tuple(out[i:i + 3]) for i in range(0, len(out), 3)]


def d2(a, b):
    return (a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2


def kmeans(px, k):
    rnd = random.Random(7)
    cents = [px[rnd.randrange(len(px))]]
    while len(cents) < k:  # farthest-point
        far = max(px, key=lambda p: min(d2(p, c) for c in cents))
        if min(d2(far, c) for c in cents) < 150:
            break
        cents.append(far)
    for _ in range(12):
        groups = [[] for _ in cents]
        for p in px:
            groups[min(range(len(cents)), key=lambda i: d2(p, cents[i]))].append(p)
        cents = [tuple(sum(c[j] for c in g) // len(g) for j in range(3)) if g else cents[i] for i, g in enumerate(groups)]
    return cents


def rects(cells, ncol, bg):
    seen = [[False] * GRID for _ in range(GRID)]
    out = []
    for y in range(GRID):
        for x in range(GRID):
            c = cells[y][x]
            if c == bg or seen[y][x]:
                continue
            w = 1
            while x + w < GRID and cells[y][x + w] == c and not seen[y][x + w]:
                w += 1
            h = 1
            while y + h < GRID and all(cells[y + h][x + i] == c and not seen[y + h][x + i] for i in range(w)):
                h += 1
            for j in range(h):
                for i in range(w):
                    seen[y + j][x + i] = True
            out.append((c, x, y, w, h))
    return out


def mode_filter(cells):
    out = [row[:] for row in cells]
    for y in range(GRID):
        for x in range(GRID):
            cnt = {}
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < GRID and 0 <= xx < GRID:
                        cnt[cells[yy][xx]] = cnt.get(cells[yy][xx], 0) + 1
            best = max(cnt.values())
            if cnt[cells[y][x]] < best:
                out[y][x] = next(k for k, v in cnt.items() if v == best)
    return out


def vectorize(path):
    px = load(path)
    for k in (6, 5, 4, 3, 2):
        cents = kmeans(px, k)
        idx = [min(range(len(cents)), key=lambda i: d2(p, cents[i])) for p in px]
        cells = [idx[y * GRID:(y + 1) * GRID] for y in range(GRID)]
        for _ in range(3):
            cnt = {}
            for r in cells:
                for c in r:
                    cnt[c] = cnt.get(c, 0) + 1
            bg = max(cnt, key=cnt.get)
            rs = rects(cells, len(cents), bg)
            if len(rs) <= ART_MAX:
                break
            cells = mode_filter(cells)
        if len(rs) <= ART_MAX:
            break
    # kullanilan renkleri 0..n-1'e yeniden numarala (zemin ayri)
    used = sorted({r[0] for r in rs})
    remap = {c: i for i, c in enumerate(used)}
    pal = [cents[c] for c in used]
    rs = [(remap[c], x, y, w, h) for (c, x, y, w, h) in rs]
    return cents[bg], pal, rs


def hexc(c):
    return (c[0] << 16) | (c[1] << 8) | c[2]


def names(setname):
    t = open(os.path.join(root, "src/brushes", setname + ".dats")).read()
    m = re.search(r'brush_name\(k\) = let(.*?)\nin\n', t, re.S)
    return re.findall(r'v = "([^"]*)"', m.group(1))


total = 0
for setname, mdir in SETS:
    nm = names(setname)
    L = []
    w = L.append
    w("// Uretilmis dosya (scripts/gen_brush_art.py): MyPaint onizleme resimlerinin vektor (dikdortgen kumesi) karsiligi.")
    w("// Elle duzenlenmez. Kaynak: mypaint-brushes (CC0 / CC-BY-SA, THIRD_PARTY_NOTICES). Dikdortgen kodu:")
    w("// renk * 2^20 + x * 2^15 + y * 2^10 + (w - 1) * 2^5 + (h - 1); hucre izgarasi 32 x 32.")
    w("#define ATS_DYNLOADFLAG 0")
    w("#include \"share/atspre_define.hats\"")
    w("#include \"share/atspre_staload.hats\"")
    w("")
    w("staload \"brushes/brush_art.sats\"")
    w("staload \"brushes/brush_sets.sats\"")
    w("")
    data = []
    for i, n in enumerate(nm):
        p = os.path.join(src, mdir, n + "_prev.png")
        if not os.path.exists(p):
            print("EKSIK", p, file=sys.stderr)
            data.append((0x808080, [], []))
            continue
        data.append(vectorize(p))
    for i, (bg, pal, rs) in enumerate(data):
        w(f"fn {setname}_art_{i}(k: natLt(ART_MAX)):<> ArtCode =")
        w("    case+ k of")
        for j, (c, x, y, ww, hh) in enumerate(rs):
            w(f"    | {j} => {(c << 20) | (x << 15) | (y << 10) | ((ww - 1) << 5) | (hh - 1)}")
        w("    | _k => 0")
        w("")
        total += len(rs)
    w(f"implement {setname}_art_count(i) =")
    w("    case+ i of")
    for i, (bg, pal, rs) in enumerate(data):
        w(f"    | {i} => {len(rs)}")
    w("    | _k => 0")
    w("")
    w(f"implement {setname}_art_rect(i, k) =")
    w("    case+ i of")
    for i in range(len(data)):
        w(f"    | {i} => {setname}_art_{i}(k)")
    w("    | _k => 0")
    w("")
    w(f"implement {setname}_art_bg(i) =")
    w("    case+ i of")
    for i, (bg, pal, rs) in enumerate(data):
        w(f"    | {i} => {hexc(bg)}")
    w("    | _k => 0")
    w("")
    w(f"implement {setname}_art_color(i, c) =")
    w("    case+ i of")
    for i, (bg, pal, rs) in enumerate(data):
        w(f"    | {i} => (case+ c of")
        for j, col in enumerate(pal):
            w(f"        | {j} => {hexc(col)}")
        w("        | _k => 0)")
    w("    | _k => 0")
    open(os.path.join(root, "src/brushes", f"art_{setname}.dats"), "w").write("\n".join(L) + "\n")
    print(setname, len(data), "firca", sum(len(r[2]) for r in data), "dikdortgen", max(len(r[2]) for r in data), "en cok")
print("toplam", total)
