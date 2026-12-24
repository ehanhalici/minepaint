#!/usr/bin/env python3
"""Win32 + CPU yuzeyi (src/surf_cpu_win32) wine'da: gercek GetDC / SetDIBitsToDevice, gercek gfx_cpu.

Kullanim (nix-shell windows.nix icinde): python3 tests/surf_cpu_win32/surf_test.py [--keep]
Surucu tests/surf_cpu_win32/surf_main.c iki kez derlenir: Windows .exe (yuzeyle) ve Linux (penceresiz; yalniz gfx_cpu). Iddialar:
  1. pencerenin ekrandaki pikselleri = "once duz renge boyanan pencere + gonderilen dikdortgenlerde goruntu": gonderilmeyen piksel
     degismez, gonderilen satir ve sutunlar dogrudur (tek satir, tek sutun, tek piksel, kose, kenar, iki dikdortgen, tam, bos);
  2. goruntu pencereden buyuk ya da kucukken (yeniden boyutlanma ani) tasan kisim kirpilir, gerisi dogrudur;
  3. ayni tohumlu gfx_cpu karesi Windows ve Linux derlemesinde bit bit aynidir;
  4. gizli / simge durumundaki / yikilmis pencerede cokme yoktur; hata ariza basina BIR kez loglanir ve sonraki kare butun
     pencereyi ister;
  5. GDI'nin eksik satir / birakilamadi donusleri (taklit) tipli sonuca, tek log satirina ve dogru sonraki kareye iner;
  6. 70000 gonderim: GDI tutamaci tukenmez (Windows sureci basina 10000, wine 65536; sizinti GetDC'yi NULL'a dusururdu).
"""
import os
import random
import shutil
import subprocess
import sys
import tempfile
import threading

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "windows"))
import wine  # noqa: E402
from wine import check  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
BUILD = r'''
set -eu
cd "$1"; W="$2"; mkdir -p "$W"
export MINEPAINT_BACKEND=cpu MINEPAINT_WINDOW="$3"
. scripts/cflags.sh
UNITS=(src/gfx_cpu/dab_kern_pure.dats src/gfx_cpu/blend_pure.dats src/gfx_cpu/patch_kern_pure.dats src/gfx_cpu/rot_pure.dats
       src/canvas/dab_pure.dats src/canvas/tile_pure.dats src/canvas/history_pure.dats src/canvas/mark_pure.dats src/canvas/view_pure.dats
       src/sys/nzfloat.dats src/sys/fmath.dats src/sys/ret.dats
       src/gfx_cpu/frame_pure.dats src/gfx_cpu/raster_pure.dats src/gfx_cpu/edge_pure.dats src/gfx_cpu/scene_pure.dats
       src/gfx_cpu/spare_pure.dats src/gfx_cpu/surf_pure.dats src/gfx_cpu/cpu_store.dats tests/gfx_cpu/scene_glue.dats)
WIN=(src/surf_cpu_win32/gdi_pure.dats src/surf_cpu_win32/gdi_send.dats src/surf_cpu_win32/surf_cpu_win32.dats tests/surf_cpu_win32/surf_glue.dats)
[ "$MP_OS" = win ] && UNITS+=("${WIN[@]}")
C=("${MP_SYSFLAGS[@]}" -std=gnu99 -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime" -O2 -march=x86-64-v3)
one() {
  b="$(echo "$1" | sed 's|/|_|g; s|\.dats$||')"
  # Donusu gormek icin yalniz iki GDI cagrisinin adi degistirilir (surf_main.c probe_*): cagri ve argumanlari aynidir.
  x=(); [ "$b" = src_surf_cpu_win32_gdi_send ] && x=(-DSetDIBitsToDevice=probe_SetDIBitsToDevice -DReleaseDC=probe_ReleaseDC)
  patsopt "${MP_IATS[@]}" -o "$W/$b.c" -d "$1" > "$W/$b.log" 2>&1 \
    && "$MP_CC" "${C[@]}" -w ${x[@]+"${x[@]}"} -c -o "$W/$b.o" "$W/$b.c" >> "$W/$b.log" 2>&1 \
    || { echo "FAIL $1"; grep -E "error" "$W/$b.log" | head -n 5; return 1; }
}
pids=()
for u in "${UNITS[@]}"; do
  while [ "$(jobs -rp | wc -l)" -ge "${JOBS:-5}" ]; do sleep 0.02; done
  one "$u" & pids+=($!)
done
for p in "${pids[@]}"; do wait "$p"; done
O=(); for u in "${UNITS[@]}"; do O+=("$W/$(echo "$u" | sed 's|/|_|g; s|\.dats$||').o"); done
"$MP_CC" "${C[@]}" -Wall -Wextra -Wshadow -Wno-unused-parameter -c -o "$W/main.o" tests/surf_cpu_win32/surf_main.c
if [ "$MP_OS" = win ]; then
  "$MINEPAINT_DLLTOOL" -m i386:x86-64 -d cmake/windows_chkstk.def -l "$W/libchkstk.a"
  L="$MINEPAINT_MINGW_LIB"
  "$MP_CC" --target=x86_64-w64-mingw32 -nostdlib -fuse-ld=lld -Wl,--subsystem,console "$L/crt2.o" -o "$W/surf.exe" "$W/main.o" "${O[@]}" \
    -L"$L" -lmingw32 -lmingwex -lucrt "$W/libchkstk.a" -lkernel32 -luser32 -lgdi32 2> "$W/link.log" || { cat "$W/link.log"; exit 1; }
else
  "$MP_CC" -o "$W/surf" "$W/main.o" "${O[@]}" -lm
fi
'''


class Driver:
    def __init__(self, argv, env, work, err):
        self.err = open(err, "wb+")
        self.p = subprocess.Popen(argv, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=self.err, cwd=work)
        self.last = []

    def say(self, *a, ok=True):
        self.p.stdin.write((" ".join(str(x) for x in a) + "\n").encode())
        self.p.stdin.flush()
        guard = threading.Timer(60, self.p.kill)
        guard.start()
        line = self.p.stdout.readline().decode().split()
        guard.cancel()
        check(line and (line[0] == "ok" or not ok), "surucu yaniti: %s -> %s" % (a, line))
        self.last = [int(x) for x in line[1:]]
        return self.last

    def close(self):
        if self.p.poll() is None:
            self.p.stdin.write(b"quit\n")
            self.p.stdin.close()
            try:
                self.p.wait(20)
            except subprocess.TimeoutExpired:
                self.p.kill()
        return self.p.wait()

    def stderr(self):
        self.err.seek(0)
        return self.err.read().decode(errors="replace").splitlines()


def load(path):
    with open(path, "rb") as fh:
        w, h = (int(x) for x in fh.readline().split())
        d = bytearray(fh.read())
    check(len(d) == w * h * 4 and not any(d[3::4]), "goruntu dosyasi: %dx%d, dolgu bayti 0" % (w, h))
    return w, h, bytes(d)


class Test:
    def __init__(self, work, tmpl, exe, lin):
        self.work = work
        self.screen = wine.Screen(work, 900, 700)
        self.prefix = wine.copy_prefix(tmpl, work + "/prefix")
        self.d = Driver([os.environ["MINEPAINT_WINE"], exe], wine.wine_env(self.prefix, self.screen.name), work, work + "/exe.err")
        self.lin = Driver([lin], dict(os.environ), work, work + "/lin.err")
        self.total = self.bad = 0
        self.rets = {}

    def expect(self, name, want, limit=3.0):
        """Butun ekran (pencere disi dahil) beklenen goruntu olana dek bekler."""
        s = self.screen
        got = s.settle((0, 0, s.w, s.h), quiet=0.03, limit=limit, need=lambda g: g == want)
        self.total += 1
        if got != want:
            n, big, first = wine.diff(got, want)
            self.bad += 1
            print("FAIL %s: %d piksel farkli (en buyuk %d), ilki (%d, %d)" % (name, n, big, first % s.w, first // s.w))
            if self.bad < 5:
                wine.png(self.work + "/fail%d.png" % self.bad, s.w, s.h, got)
            check(self.bad < 20, "cok hata, kosu birakildi")
        return got == want

    def want(self, name, cond, text=""):
        self.total += 1
        if not cond:
            self.bad += 1
            print("FAIL %s %s" % (name, text))

    def frame(self, d=None):
        p = "f%d" % self.total
        (d or self.d).say("dump", p)
        return load(os.path.join(self.work, p))

    def canvas(self, cw, ch, rgb):
        """Beklenen ekran: siyah kok, (0, 0)'da cw x ch duz renkli pencere."""
        s = self.screen
        px = bytes((rgb & 255, rgb >> 8 & 255, rgb >> 16 & 255, 0))
        return [bytearray(px * min(cw, s.w) + bytes(4 * (s.w - min(cw, s.w)))) if y < ch else bytearray(4 * s.w) for y in range(s.h)]

    def blit(self, rows, cw, ch, img, r):
        w, h, d = img
        x0, x1, y0, y1 = max(0, r[0]), min(r[1], w, cw, self.screen.w), max(0, r[2]), min(r[3], h, ch, self.screen.h)
        for y in range(y0, y1):
            if x0 < x1:
                rows[y][x0 * 4:x1 * 4] = d[(y * w + x0) * 4:(y * w + x1) * 4]

    def rects(self, name, cw, ch, img, a, b=(0, 0, 0, 0), color=0xFF00FF):
        self.d.say("paint", "%06X" % color)
        r = self.d.say("rects", *a, *b)
        self.rets.setdefault(name.split()[0], set()).add((r[0], r[5]))
        rows = self.canvas(cw, ch, color)
        self.blit(rows, cw, ch, img, a)
        self.blit(rows, cw, ch, img, b)
        return self.expect("%s %s %s" % (name, a, b), b"".join(rows))

    def run(self):
        d, rnd = self.d, random.Random(20261224)
        # --- 1. kismi dikdortgenler ---
        for w, h in ((301, 203), (640, 480), (1, 1), (7, 333), (800, 3)):
            d.say("size", w, h)
            d.say("pattern", w * 1000 + h)
            img = self.frame()
            fixed = [(0, w, 0, h), (0, w, 0, 1), (0, w, h - 1, h), (0, 1, 0, h), (w - 1, w, 0, h), (0, 1, 0, 1), (w - 1, w, h - 1, h),
                     (w // 2, w // 2 + 1, h // 3, h // 3 + 1), (0, w, h // 2, h // 2 + 1), (w // 2, w // 2 + 1, 0, h), (0, 0, 0, 0),
                     (0, 8192, 0, 8192)]
            for r in fixed:
                self.rects("sabit", w, h, img, r)
            for _ in range(25):
                x = sorted(rnd.randint(0, w) for _ in range(4))
                y = sorted(rnd.randint(0, h) for _ in range(4))
                a, b = (x[0], x[2], y[0], y[2]), (x[1], x[3], y[1], y[3])
                if rnd.random() < 0.5:
                    a, b = (x[0], x[1], y[2], y[3]), (x[2], x[3], y[0], y[1])
                self.rects("iki", w, h, img, a, b)
        # --- 2. goruntu ile pencere ayni boyda degil ---
        d.say("size", 400, 300)
        d.say("image", 520, 410)
        d.say("pattern", 5)
        img = self.frame()
        for r in ((0, 520, 0, 410), (390, 520, 290, 410), (0, 520, 300, 410), (400, 520, 0, 410), (399, 401, 299, 301)):
            self.rects("buyuk-goruntu", 400, 300, img, r)
        d.say("image", 250, 180)
        d.say("pattern", 6)
        img = self.frame()
        for r in ((0, 250, 0, 180), (0, 8192, 100, 8192), (249, 250, 179, 180), (260, 300, 0, 180)):
            self.rects("kucuk-goruntu", 400, 300, img, r)
        # Ekrandan genis pencere: ekranda gorunen kisim.
        d.say("size", 1000, 750)
        d.say("pattern", 7)
        self.rects("ekran-disi", 1000, 750, self.frame(), (0, 1000, 0, 750))
        self.rects("ekran-disi", 1000, 750, self.frame(), (850, 1000, 690, 750))
        # --- 3. gercek gfx_cpu kareleri ---
        for k, (w, h) in enumerate(((640, 480), (333, 211), (700, 600), (120, 90), (640, 480), (1, 40), (512, 512))):
            for seed in range(1, 5):
                d.say("size", w, h)
                self.lin.say("size", w, h)
                r = d.say("scene", k * 10 + seed)
                self.lin.say("scene", k * 10 + seed)
                a, b = self.frame(), self.frame(self.lin)
                self.want("sahne %dx%d/%d" % (w, h, seed), a == b, "Windows ve Linux goruntusu farkli: %s" % (wine.diff(a[2], b[2]),))
                self.want("sahne gonderildi", r[0] == 0 and r[1] == 0 and r[5] == h, str(r))
                rows = self.canvas(w, h, 0)
                self.blit(rows, w, h, a, (0, w, 0, h))
                self.expect("sahne %dx%d tohum %d" % (w, h, seed), b"".join(rows))
        # --- 4. gorunmeyen ve gecersiz pencere ---
        logs = d.last[2]
        self.want("hatasiz kosu loglamaz", logs == 0, str(logs))
        d.say("size", 200, 150)
        d.say("pattern", 9)
        for k, name in ((6, "simge"), (9, "geri"), (0, "gizli"), (5, "acik")):
            d.say("show", k)
            r = d.say("rects", 0, 200, 0, 150, 0, 0, 0, 0)
            self.rets[name] = {(r[0], r[5])}
        self.rects("geri-donus", 200, 150, self.frame(), (0, 200, 0, 150))
        # --- 5. GDI'nin hata donusleri: ariza basina tek satir; eksik satir tam gonderim ister, birakilamayan baglam istemez ---
        line = '{"level":"warn","event":"%s","status":"%s","reason":"%s","fallback":"%s"}'
        want = []
        for fault, fate, force, tail in ((1, 3, 1, ("failed", "rows_not_sent", "resend_next_frame")),
                                         (2, 3, 1, ("failed", "rows_not_sent", "resend_next_frame")),
                                         (3, 4, 0, ("rejected", "device_context_not_released", "ignored"))):
            d.say("fault", fault)
            for i in range(3):
                r = d.say("rects", 0, 50, 0, 50, 60, 70, 60, 70)
                self.want("ariza %d" % fault, (r[0], r[1]) == (fate, force), str(r))
            d.say("fault", 0)
            want.append(line % (("gdi_present",) + tail))
            r = d.say("rects", 0, 200, 0, 150, 0, 0, 0, 0)
            self.want("ariza %d gecti" % fault, (r[0], r[1], r[2]) == (0, 0, len(want)), str(r))
        d.say("nowindow")
        want.append('{"level":"error","event":"cpu_surface","status":"failed","reason":"no_window","fallback":"app_create_aborted"}')
        # --- 6. sizinti ---
        r = d.say("storm", 70000)
        logs = r[2]
        d.say("destroy")
        for i in range(4):
            r = d.say("rects", 0, 50, 0, 50, 0, 0, 0, 0)
            self.want("yikilmis pencere: hata tipli, tam gonderim istenir", r[0] == 2 and r[1] == 1, str(r))
        self.want("ariza basina tek log", r[2] == logs + 1, "%d -> %d" % (logs, r[2]))
        self.want("bos gonderim basarilidir", d.say("rects", 0, 0, 0, 0, 0, 0, 0, 0)[1] == 0)
        self.want("Windows cikis kodu", d.close() == 0)
        self.want("Linux cikis kodu", self.lin.close() == 0)
        want.append(line % ("gdi_present", "failed", "no_device_context", "resend_next_frame"))
        self.want("stderr", d.stderr() == want, str(d.stderr()[:8]))

    def close(self):
        for p in (self.d.p, self.lin.p):
            if p.poll() is None:
                p.kill()
                p.wait()
        wine.kill_prefix(self.prefix)
        self.screen.close()


def main(argv):
    miss = wine.missing(True)
    if miss:
        print("surf_test: ATLANDI: yok: %s" % ", ".join(miss))
        return 0
    work = tempfile.mkdtemp(prefix="mp-surf.")
    t = None
    try:
        for win, name in (("win32", "w"), ("x11", "l")):
            r = subprocess.run(["bash", "-c", BUILD, "build", ROOT, work + "/" + name, win])
            check(r.returncode == 0, "derleme (%s)" % win)
        tmpl = wine.make_template(work + "/tmpl")
        t = Test(work, tmpl, work + "/w/surf.exe", work + "/l/surf")
        t.run()
        for k in t.rets:
            print("  %-14s (sonuc, SetDIBitsToDevice): %s" % (k, sorted(t.rets[k])[:12]))
        print("surf_test: total=%d fail=%d" % (t.total, t.bad))
        return 1 if t.bad else 0
    except wine.Fail as e:
        print("surf_test: HATA: %s" % e)
        return 1
    finally:
        if t:
            t.close()
        if "--keep" in argv:
            print("calisma dizini: " + work)
        else:
            shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
