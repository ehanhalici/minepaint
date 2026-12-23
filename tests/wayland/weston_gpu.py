#!/usr/bin/env python3
"""GERCEK bilesimcide ekran karti yolu: weston (headless, GL cizer) minepaint'in dma-buf karelerini kendi kartina alir.

Kullanim: python3 tests/wayland/weston_gpu.py <gl-wayland-ikili>
Sahte bilesimci yalniz dogrusal duzeni okuyabilir; surucunun doseli / sikistirilmis duzenleri burada sinanir:
  (i) kareler alindi, `failed` ve protokol hatasi yok, tamponlar geri birakildi
  (s) weston'in cizdigi ekran, ayni kartta sahte bilesimcinin (dogrusal duzen) gordugu ekranla ayni: bilesen basina en cok 1 fark
weston, derleyici ya da karti acabilen bir weston yoksa ATLANIR (acik ileti, cikis 0).
"""
import glob
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import time
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import e2e  # noqa: E402


def png(path):
    """8 bit RGB/RGBA PNG -> (en, boy, RGB baytlari)."""
    b, at, idat, head = open(path, "rb").read(), 8, b"", None
    while at < len(b):
        n, kind = struct.unpack_from(">I4s", b, at)
        if kind == b"IHDR":
            head = struct.unpack_from(">IIBBBBB", b, at + 8)
        elif kind == b"IDAT":
            idat += b[at + 8:at + 8 + n]
        at += n + 12
    w, h, depth, color, _, _, lace = head
    bpp = {2: 3, 6: 4}[color]
    if depth != 8 or lace:
        raise ValueError("beklenmeyen PNG %r" % (head,))
    raw, st, prev, out = zlib.decompress(idat), w * bpp, bytearray(w * bpp), bytearray()
    for y in range(h):
        f, row = raw[y * (st + 1)], bytearray(raw[y * (st + 1) + 1:(y + 1) * (st + 1)])
        for i in range(st):
            a, u = row[i - bpp] if i >= bpp else 0, prev[i]
            c = prev[i - bpp] if i >= bpp else 0
            if f == 1:
                row[i] = (row[i] + a) & 255
            elif f == 2:
                row[i] = (row[i] + u) & 255
            elif f == 3:
                row[i] = (row[i] + (a + u) // 2) & 255
            elif f == 4:
                p = a + u - c
                pa, pb, pc = abs(p - a), abs(p - u), abs(p - c)
                row[i] = (row[i] + (a if pa <= pb and pa <= pc else u if pb <= pc else c)) & 255
        out += b"".join(row[k:k + 3] for k in range(0, st, bpp))
        prev = row
    return w, h, bytes(out)


CURSOR = (100, 100)      # weston koltugunun ilk imlec yeri


def upright(w, h, rgb):
    """Ekransiz weston goruntuyu alttan uste verebilir. Yon, yeri bilinen imlecten (beyaz arti) anlasilir; imlec karsilastirma disidir."""
    def white(y):
        return sum(min(rgb[(j * w + i) * 3:(j * w + i) * 3 + 3]) > 200 for j in range(y - 12, y + 12) for i in range(CURSOR[0] - 12, CURSOR[0] + 12))
    if white(CURSOR[1]) >= white(h - 1 - CURSOR[1]):
        return w, h, rgb
    return w, h, b"".join(rgb[y * w * 3:(y + 1) * w * 3] for y in reversed(range(h)))


def far(a, b, w):
    """(bilesen basina en buyuk fark, farkli bilesen sayisi); imlecin cevresi haric."""
    d = [abs(x - y) for i, (x, y) in enumerate(zip(a, b)) if x != y
         and not (abs(i // 3 % w - CURSOR[0]) < 20 and abs(i // 3 // w - CURSOR[1]) < 20)]
    return max(d, default=0), len(d)


def skip(why):
    print("weston_gpu: ATLANDI: %s" % why)
    return 0


def main(binary):
    if not shutil.which("weston") or not shutil.which("weston-screenshooter"):
        return skip("PATH'te weston yok")
    work = tempfile.mkdtemp(prefix="mp-wgpu.")
    run, home = os.path.join(work, "run"), os.path.join(work, "home")
    os.makedirs(home + "/.config")
    os.mkdir(run, 0o700)
    so = os.path.join(work, "seat.so")
    if subprocess.run([os.environ.get("CC", "clang"), "-shared", "-fPIC", "-o", so, os.path.join(ROOT, "tests/wayland/weston_seat.c")]).returncode:
        return skip("eklenti derlenemedi")
    # Soket yolu /proc/self/cwd uzerinden: gecici dizin ne kadar uzun olursa olsun sigar.
    env = {k: v for k, v in os.environ.items() if k not in ("DISPLAY", "WAYLAND_DISPLAY")}
    env.update(XDG_RUNTIME_DIR="/proc/self/cwd", HOME=home)
    log, procs = os.path.join(work, "weston.log"), []
    try:
        with open(log, "wb") as f:
            procs.append(subprocess.Popen(["weston", "--backend=headless", "--renderer=gl", "--width=1000", "--height=600", "--socket=wl-gpu",
                                           "--idle-time=0", "--shell=kiosk", "--no-config", "--debug", "--modules=" + so],
                                          cwd=run, env=dict(env, WAYLAND_DEBUG="server"), stdout=f, stderr=f))
        for _ in range(100):
            if os.path.exists(run + "/wl-gpu") or procs[0].poll() is not None:
                break
            time.sleep(0.1)
        text = open(log, errors="replace").read()
        if procs[0].poll() is not None:
            return skip("weston GL ile acilmadi: %s" % text.strip().splitlines()[-1:])
        name = re.search(r"GL renderer: (.*)", text)
        name = name.group(1) if name else "?"
        if "llvmpipe" in name or "softpipe" in name:
            return skip("weston ekran karti bulamadi (%s)" % name)
        cl = dict(env, WAYLAND_DISPLAY="wl-gpu")
        err = os.path.join(work, "app.err")
        with open(err, "wb") as f:
            procs.append(subprocess.Popen([binary], cwd=run, env=cl, stdout=f, stderr=f))
        time.sleep(2.5)
        shot = subprocess.run(["weston-screenshooter"], cwd=run, env=cl, capture_output=True, timeout=20)
        time.sleep(0.3)
        alive = procs[1].poll() is None
        text, said = open(log, errors="replace").read(), open(err, errors="replace").read()
        n = len(re.findall(r"zwp_linux_buffer_params_v1[@#]\d+\.create_immed", text))
        back = len(re.findall(r"wl_buffer[@#]\d+\.release", text))
        bad = re.findall(r".*(?:buffer_params_v1[@#]\d+\.failed|wl_display[@#]\d+\.error).*", text)
        mods = {(int(a) << 32) | int(b) for a, b in re.findall(r"buffer_params_v1[@#]\d+\.add\(fd \d+, \d+, \d+, \d+, (\d+), (\d+)\)", text)}
        dev = re.search(r"main_device\(array\[(\d+)\]", text)
        fails = 0

        def verdict(ok, what):
            nonlocal fails
            fails += not ok
            print("%s %s" % ("ok  " if ok else "FAIL", what))
        verdict(alive and not said and n >= 1 and not bad and dev is not None,
                "(i) %s: %d kare alindi, %d birakildi, duzen %s%s%s" % (
                    name, n, back, sorted(hex(m) for m in mods), " stderr=" + said[:300] if said else "", " " + str(bad[:2]) if bad else ""))
        files = glob.glob(run + "/*.png")
        if not files:
            verdict(False, "(s) ekran goruntusu alinamadi: %r" % shot.stderr[-300:])
            return 1
        w, h, got = upright(*png(files[0]))
        close = []
        for node in sorted(glob.glob("/dev/dri/renderD*")):
            if not os.access(node, os.R_OK | os.W_OK):
                continue
            r = e2e.Run({"bin": binary, "asan": binary, "work": work, "node": node}, plain=True)
            try:
                r.c.ready()
                r.c.settle()
                sw, sh, px = r.c.screen
            except (e2e.Gone, e2e.Timeout):
                continue                       # EGL yalniz bir surucuye kisitlanmis: bu kart acilamaz
            finally:
                r.close()
            ref = bytearray(sw * sh * 3)
            ref[0::3], ref[1::3], ref[2::3] = px[2::4], px[1::4], px[0::4]
            if (sw, sh) == (w, h):
                close.append((*far(got, ref, w), os.path.basename(node)))
        best = min(close) if close else None
        verdict(best is not None and best[0] <= 1 and len(set(got)) > 32, "(s) ekran %dx%d; (en buyuk fark, farkli bilesen, kart) = %s" % (w, h, best))
        return 1 if fails else 0
    finally:
        for p in reversed(procs):
            p.kill()
            p.wait()
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    if len(sys.argv) != 2 or not os.access(sys.argv[1], os.X_OK):
        sys.exit("kullanim: tests/wayland/weston_gpu.py <gl-wayland-ikili>")
    sys.exit(main(os.path.abspath(sys.argv[1])))
