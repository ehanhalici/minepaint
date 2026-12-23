#!/usr/bin/env python3
"""X11 <-> Wayland: ayni girdide iki CPU ikilisinin ekran pikselleri BIT BIT aynidir (RGB; dolgu bayti haric).

Kullanim: python3 tests/wayland/compare_x11.py <x11-cpu-ikili> <wayland-cpu-ikili>
X11 ikilisi ozel bir Xvfb'de xdotool ile, Wayland ikilisi fake_compositor.py ile surulur; ekran xwd ile ve bilesimcinin gordugu
goruntuden okunur; her adim ekrani degistirmek zorundadir (etkisiz adim hatadir). Vurus YOKTUR: firca motoru duvar saatindeki kare araligina baglidir, iki kosuda ayni olamaz (motorun kendisi
ortaktir ve tests/engine'de sabit saatle denetlenir). Xvfb, xdotool, xwd ya da xrdb yoksa atlanir (acik ileti, cikis 0).
"""
import concurrent.futures
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import e2e  # noqa: E402

LINUX_KEY = {"Escape": 1, "1": 2, "2": 3, "BackSpace": 14, "Return": 28}

# (ad, islem, argumanlar); noktalar mantiksaldir.
STEPS = [
    ("yan cubuk boyu", "size", 1000, 900),
    ("swatch", "click", 943, 65),
    ("ton", "click", 870, 123),
    ("renk alani", "click", 850, 180),
    ("kaydirici", "drag", 860, 286, 930, 286),
    ("hex alani", "click", 830, 238),
    ("hex yazma", "key", "1"),
    ("hex silme", "key", "BackSpace"),
    ("hex iki", "key", "2"),
    ("hex Enter", "key", "Return"),
    ("firca grubu", "click", 900, 580),
    ("liste tekerlegi", "wheel", 870, 750, 2),
    ("yan cubuk kapali", "click", 975, 25),
    ("yan cubuk acik", "click", 975, 25),
    ("kucuk pencere", "size", 600, 360),
    ("ayarlar", "click", 542, 22),
    ("sol dock", "click", 426, 106),
    ("arka plan sayfasi", "click", 106, 126),
    ("arka plan rengi", "click", 324, 193),
    ("ayarlari kapat", "key", "Escape"),
    ("buyuk pencere", "size", 1200, 700),
    ("ilk boy", "size", 1000, 600),
]


def rgb(data, n):
    """BGRX -> dolgu bayti sifir."""
    out = bytearray(data)
    out[3::4] = bytes(n)
    return bytes(out)


class XSide:
    def __init__(self, binary, work, dpi, f, disp):
        self.f = f
        for n in range(disp, disp + 40):
            if not os.path.exists("/tmp/.X%d-lock" % n) and not os.path.exists("/tmp/.X11-unix/X%d" % n):
                break
        self.env = dict(os.environ, DISPLAY=":%d" % n, HOME=os.path.join(work, "xh"))
        os.makedirs(self.env["HOME"] + "/.config")
        self.xv = subprocess.Popen(["Xvfb", self.env["DISPLAY"], "-screen", "0", "2600x1900x24", "-nolisten", "tcp", "-noreset"],
                                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.app = None
        for _ in range(100):
            if self.run("xdotool", "getdisplaygeometry", ok=False).returncode == 0:
                break
            time.sleep(0.05)
        subprocess.run(["xrdb", "-nocpp", "-load", "-"], input=b"Xft.dpi:\t%d\n" % dpi, env=self.env, check=True)
        self.app = subprocess.Popen([binary], env=self.env)
        for _ in range(100):
            r = self.run("xdotool", "search", "--name", "^MinePaint$", ok=False)
            if r.returncode == 0 and r.stdout.split():
                break
            time.sleep(0.05)
        self.w = r.stdout.split()[0].decode()
        self.do("windowfocus", self.w)
        time.sleep(0.5)

    def run(self, *a, ok=True):
        return subprocess.run(a, env=self.env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=ok)

    def do(self, *a):
        self.run("xdotool", *[str(x) for x in a])
        time.sleep(0.04)

    def move(self, x, y):
        self.do("mousemove", "--window", self.w, x * self.f, y * self.f)

    def button(self, b, down):
        self.do("mousedown" if down else "mouseup", b)

    def wheel(self, n):
        for _ in range(abs(n)):
            self.do("click", 5 if n > 0 else 4)

    def key(self, k):
        self.do("key", "--window", self.w, k)

    def size(self, w, h):
        self.do("windowsize", self.w, w * self.f, h * self.f)

    def settle(self):
        time.sleep(0.25)

    def shot(self):
        d = self.run("xwd", "-id", self.w, "-silent").stdout
        h = struct.unpack(">25I", d[:100])
        w, hh, bpl, off = h[4], h[5], h[12], h[0] + h[19] * 12
        return w, hh, rgb(b"".join(d[off + y * bpl:off + y * bpl + w * 4] for y in range(hh)), w * hh)

    def close(self):
        rc = None
        if self.app:
            self.key("Escape")
            try:
                rc = self.app.wait(10)
            except subprocess.TimeoutExpired:
                self.app.kill()
        self.xv.terminate()
        self.xv.wait()
        return rc


class WSide:
    def __init__(self, binary, work, s120):
        self.r = e2e.opened({"bin": binary, "asan": binary, "work": work}, scale120=s120)
        self.c = self.r.c
        self.c.enter(0, 0)

    def move(self, x, y):
        self.c.move(x, y)
        self.c.spin(0.04)

    def button(self, b, down):
        self.c.button(down, {1: 0x110, 2: 0x112, 3: 0x111}[b])
        self.c.spin(0.04)

    def wheel(self, n):
        for _ in range(abs(n)):
            self.c.ptr("axis_value120", 0, 120 if n > 0 else -120)
            self.c.ptr("axis", self.c.ms(), 0, 10.0 if n > 0 else -10.0)
            self.c.ptr("frame")
            self.c.spin(0.04)

    def key(self, k):
        self.c.tap(LINUX_KEY[k])

    def size(self, w, h):
        self.c.send_configure(w, h)

    def settle(self):
        self.c.spin(0.25)

    def shot(self):
        w, h, d = self.c.screen
        return w, h, rgb(d, w * h)

    def close(self):
        self.r.quit()
        return 0


def step(s, op, a):
    if op == "click":
        s.move(a[0], a[1])
        s.button(1, True)
        s.button(1, False)
    elif op in ("drag", "pan"):
        b = 1 if op == "drag" else 2
        s.move(a[0], a[1])
        s.button(b, True)
        s.move((a[0] + a[2]) // 2, (a[1] + a[3]) // 2)
        s.move(a[2], a[3])
        s.button(b, False)
    elif op == "wheel":
        s.move(a[0], a[1])
        s.wheel(a[2])
    elif op == "key":
        s.key(a[0])
    elif op == "size":
        s.size(a[0], a[1])
    s.settle()


def compare(xbin, wbin, dpi, s120, f, disp):
    work = tempfile.mkdtemp(prefix="mp-cmp.")
    fail, x, w = 0, None, None
    try:
        x = XSide(xbin, work, dpi, f, disp)
        w = WSide(wbin, work, s120)
        prev = None
        for name, op, *a in STEPS:
            step(x, op, a)
            step(w, op, a)
            p, q = x.shot(), w.shot()
            same = p == q
            moved = p != prev
            fail += not same or not moved
            n = -1 if p[:2] != q[:2] else sum(1 for i, j in zip(struct.iter_unpack("<I", p[2]), struct.iter_unpack("<I", q[2])) if i != j)
            print("%s olcek=%d %-20s %dx%d fark=%d%s" % ("ok  " if same and moved else "FAIL", f, name, p[0], p[1], n,
                                                       "" if moved else " (degismedi)"), flush=True)
            prev = p
        rc = (x.close(), w.close())
        x = None
        if rc != (0, 0):
            fail += 1
            print("FAIL cikis kodlari %s" % (rc,))
    finally:
        if x:
            x.app.kill()
            x.app.wait()
            x.xv.terminate()
            x.xv.wait()
        if w:
            w.r.close()
        shutil.rmtree(work, ignore_errors=True)
    return fail


def main(argv):
    if len(argv) != 2:
        sys.exit("kullanim: tests/wayland/compare_x11.py <x11-cpu-ikili> <wayland-cpu-ikili>")
    miss = [t for t in ("Xvfb", "xdotool", "xwd", "xrdb") if not shutil.which(t)]
    if miss:
        print("x11 karsilastirmasi: ATLANDI: PATH'te yok: %s" % " ".join(miss))
        return 0
    b = [os.path.abspath(a) for a in argv]
    with concurrent.futures.ProcessPoolExecutor(2) as ex:
        runs = [ex.submit(compare, b[0], b[1], 96, 120, 1, 190), ex.submit(compare, b[0], b[1], 192, 240, 2, 230)]
        fail = sum(r.result() for r in runs)
    print("x11 <-> wayland ekran karsilastirmasi: fail=%d" % fail)
    return 1 if fail else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
