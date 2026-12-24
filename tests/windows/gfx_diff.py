#!/usr/bin/env python3
"""Ortak sahnenin (gfx_scene.c) karelerini karsilastirir.
  gfx_diff.py A B            kare basina en buyuk bilesen farki ve farki > 1 / > 2 / > 8 olan piksel sayisi
  gfx_diff.py --judge CPU GL DX   Direct3D karelerinin olcusu: CPU referansindan uzakligi, OpenGL'in uzakligini asamaz
     (kare basina en buyuk fark; toplamda her esikte piksel sayisi; kare basina en cok SLACK piksel fazla: beraberlikler).
  --judge-card CPU GL DX  ayni gercek ekran kartinda: kartin iki surucusu (GL, Vulkan) kenar beraberliklerini ve suzmeyi
     ayri yuvarlar. Toplam yine GL'ninkini asamaz (yuzde CARD_PCT pay); kare basina yalniz GORUNUR fark (> 8) sayilir ve
     GL'den en cok CARD_SLACK piksel fazla olabilir (olculen: AMD 24, NVIDIA 1)."""
import os
import struct
import sys

SLACK = 16
CARD_SLACK = 32
CARD_PCT = 1
LIMITS = (1, 2, 8)


def load(path):
    with open(path, "rb") as f:
        b = f.read()
    w, h = struct.unpack("<ii", b[:8])
    if len(b) != 8 + w * h * 3:
        raise SystemExit("bozuk kare: " + path)
    return w, h, b[8:]


def names(a):
    return sorted(n for n in os.listdir(a) if n.endswith(".rgb"))


def frame(a, b, n):
    wa, ha, pa = load(os.path.join(a, n))
    wb, hb, pb = load(os.path.join(b, n))
    if (wa, ha) != (wb, hb):
        raise SystemExit("%s: boyut %dx%d / %dx%d" % (n, wa, ha, wb, hb))
    worst, c = 0, [0, 0, 0]
    for y in range(ha):
        ra, rb = pa[y * wa * 3:(y + 1) * wa * 3], pb[y * wa * 3:(y + 1) * wa * 3]
        if ra == rb:
            continue
        for i in range(0, len(ra), 3):
            if ra[i:i + 3] != rb[i:i + 3]:
                d = max(abs(ra[i + k] - rb[i + k]) for k in range(3))
                worst = max(worst, d)
                for k, lim in enumerate(LIMITS):
                    c[k] += d > lim
    return worst, c


def same_list(*dirs):
    n = names(dirs[0])
    for d in dirs[1:]:
        if names(d) != n:
            raise SystemExit("kare listeleri farkli: %s / %s" % (dirs[0], d))
    if not n:
        raise SystemExit("kare yok: " + dirs[0])
    return n


def compare(a, b):
    tot = [0, 0, 0, 0]
    for n in same_list(a, b):
        w, c = frame(a, b, n)
        print("%-18s max=%3d  >1:%6d  >2:%6d  >8:%6d" % (n[:-4], w, *c))
        tot = [max(tot[0], w), tot[1] + c[0], tot[2] + c[1], tot[3] + c[2]]
    print("gfx_diff: max=%d over1=%d over2=%d over8=%d" % tuple(tot))
    return 0


def judge(cpu, gl, dx, card=False):
    bad, tg, td = 0, [0, 0, 0], [0, 0, 0]
    ns = same_list(cpu, gl, dx)
    for n in ns:
        (wg, cg), (wd, cd) = frame(cpu, gl, n), frame(cpu, dx, n)
        ok = cd[2] <= cg[2] + CARD_SLACK if card else wd <= wg and all(d <= g + SLACK for d, g in zip(cd, cg))
        tg, td = [a + b for a, b in zip(tg, cg)], [a + b for a, b in zip(td, cd)]
        bad += not ok
        print("%s %-18s gl max=%3d %s | dx max=%3d %s" % ("  ok" if ok else "FAIL", n[:-4], wg, cg, wd, cd))
    total_ok = all(d * 100 <= g * (100 + (CARD_PCT if card else 0)) for d, g in zip(td, tg))
    print("gfx_judge: frames=%d fail=%d gl=%s dx=%s total=%s" % (len(ns), bad, tg, td, "ok" if total_ok else "FAIL"))
    return 1 if bad or not total_ok else 0


if __name__ == "__main__":
    if sys.argv[1] in ("--judge", "--judge-card"):
        sys.exit(judge(*sys.argv[2:5], card=sys.argv[1] == "--judge-card"))
    sys.exit(compare(*sys.argv[1:3]))
