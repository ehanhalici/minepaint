"""tests/windows ortak parcalari: ozel Xvfb ekrani, gecici WINEPREFIX, surec kapatma, goruntu okuma.

Kurallar: gercek ekrana ve ~/.wine'a dokunulmaz; her kosu kendi ekraninda ve kendi WINEPREFIX kopyasindadir (kopya, betik basina bir
kez kurulan sablondandir); yalniz burada baslatilan surecler, kendi tutamaclariyla kapatilir. Goruntu Xvfb'nin -fbdir dosyasindan
okunur (XWD bicimi, bellek eslemeli): surec baslatmadan, ekranin o anki pikselleri. Imlec o dosyaya cizildigi icin -nocursor.
"""
import os
import shutil
import signal
import struct
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import xclient  # noqa: E402

DISPLAYS = range(161, 260)


def on_term(*_):
    """Disaridan TERM gelince de `finally` calisir: Xvfb ve wine geride kalmaz. Ikinci TERM temizligi bolmez."""
    signal.signal(signal.SIGTERM, signal.SIG_IGN)
    sys.exit(143)


signal.signal(signal.SIGTERM, on_term)


class Fail(Exception):
    pass


def check(cond, text):
    if not cond:
        raise Fail(text)


def missing(wine):
    """Eksik araclar (bos liste: kosulabilir)."""
    miss = [t for t in ("Xvfb", "xdotool") if not shutil.which(t)]
    if wine and not os.access(os.environ.get("MINEPAINT_WINE", ""), os.X_OK):
        miss.append("MINEPAINT_WINE (nix-shell windows.nix)")
    return miss


def stop(p, sec=5):
    """Kendi baslattigimiz surec: once TERM, sonra KILL."""
    if p.poll() is None:
        p.terminate()
        try:
            p.wait(sec)
        except subprocess.TimeoutExpired:
            p.kill()
    return p.wait()


class Screen:
    """Xvfb. Bos ekran numarasi denenerek bulunur: iki betik ayni numarayi secerse kaybeden Xvfb hemen cikar ve siradaki denenir."""

    def __init__(self, work, w=1400, h=1000, dpi=96):
        self.w, self.h = w, h
        self.dir = os.path.join(work, "fb")
        for n in DISPLAYS:
            if os.path.exists("/tmp/.X%d-lock" % n) or os.path.exists("/tmp/.X11-unix/X%d" % n):
                continue
            shutil.rmtree(self.dir, ignore_errors=True)
            os.makedirs(self.dir)
            self.name = ":%d" % n
            self.p = subprocess.Popen(
                ["Xvfb", self.name, "-screen", "0", "%dx%dx24" % (w, h), "-nolisten", "tcp", "-noreset", "-nocursor", "-fbdir", self.dir],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            try:
                ok = self.ready()
            except BaseException:       # kosu tam acilirken kesildi: ekran henuz kimsenin elinde degil
                stop(self.p)
                raise
            if ok:
                break
            stop(self.p)
        else:
            raise Fail("bos Xvfb ekrani yok")
        self.x.set_dpi(dpi)
        self.fb = open(os.path.join(self.dir, "Xvfb_screen0"), "rb")
        h = struct.unpack(">25I", self.fb.read(100))
        self.bpl, self.off = h[12], h[0] + h[19] * 12
        check(h[11] == 32 and h[7] == 0, "Xvfb goruntusu 32 bit LSBFirst degil")

    def ready(self):
        for _ in range(200):
            if self.p.poll() is not None:
                return False
            # Goruntu dosyasi yalniz numarayi alan Xvfb'de olusur: baska bir Xvfb'nin ekranina baglanilmis olamaz.
            fb = os.path.join(self.dir, "Xvfb_screen0")
            if os.path.exists(fb) and os.path.getsize(fb) > self.w * self.h * 4 and os.path.exists("/tmp/.X11-unix/X" + self.name[1:]):
                try:
                    self.x = xclient.X(self.name)
                    return self.p.poll() is None
                except OSError:
                    pass
            time.sleep(0.02)
        return False

    def raw(self):
        self.fb.seek(self.off)
        return self.fb.read(self.bpl * self.h)

    def crop(self, x, y, w, h):
        """Ekranin (x, y)-(x + w, y + h) kesiti: w*h*4 bayt B, G, R, 0. Ekran disi istenemez."""
        check(x >= 0 and y >= 0 and x + w <= self.w and y + h <= self.h, "kesit ekran disinda: %s" % ((x, y, w, h),))
        d = self.raw()
        out = bytearray(b"".join(d[r * self.bpl + x * 4:r * self.bpl + (x + w) * 4] for r in range(y, y + h)))
        out[3::4] = bytes(w * h)
        return bytes(out)

    def settle(self, box, quiet=0.12, limit=8.0, need=None, turns=None):
        """Ekran durulana dek bekler: kesit `quiet` sn boyunca hic degismez (need: son goruntunun saglamasi gereken kosul). turns: programin
        tur sayaci (Turns); verilirse o surede program en az TURNS kez uyuyup uyanmis olmalidir. Yuklu makinede duran ekran isin bittigi
        anlamina gelmez, bos donen program gelir."""
        end = time.monotonic() + limit
        last, since, at = self.crop(*box), time.monotonic(), turns() if turns else 0
        while True:
            time.sleep(0.02)
            now, t = self.crop(*box), time.monotonic()
            if now != last:
                last, since, at = now, t, turns() if turns else 0
            still = t - since >= quiet and (turns is None or turns() - at >= TURNS)
            if still and (need is None or need(now)):
                return now
            if t > end:
                if need is not None and still:
                    return now
                raise Fail("ekran %g sn'de durulmadi" % limit)

    def close(self):
        self.fb.close()
        self.x.close()
        stop(self.p)


TURNS = 40      # bos dongude kare basina Linux'ta 1-6, wine'da 5 uyuma olculdu


class Turns:
    """Surecin ana is parcaciginin uyuma sayisi (/proc: voluntary_ctxt_switches). Biten surec bekletmez."""

    def __init__(self, pid):
        self.path = "/proc/%d/task/%d/status" % (pid, pid)

    def __call__(self):
        try:
            with open(self.path) as fh:
                return int(fh.read().split("\nvoluntary_ctxt_switches:")[1].split()[0])
        except (OSError, IndexError):
            return 1 << 60


def build_dll(src, out, exe=False):
    """tests/windows altindaki tek C dosyasindan sinama DLL'i ya da (exe) konsol programi (cflags.sh'nin Windows bayraklariyla)."""
    r = subprocess.run(["bash", "-c", """set -eu; . scripts/cflags.sh
        "$MP_CC" "${MP_SYSFLAGS[@]}" -Wall -Wextra -Wshadow -Werror -O2 -c -o "$2.o" "tests/windows/$1"
        "$MINEPAINT_DLLTOOL" -m i386:x86-64 -d cmake/windows_chkstk.def -l "$2.chkstk.a"
        "$MP_CC" --target=x86_64-w64-mingw32 -nostdlib -fuse-ld=lld $3 "$MINEPAINT_MINGW_LIB/$4" -o "$2" "$2.o" \\
          -L"$MINEPAINT_MINGW_LIB" -lmingw32 -lmingwex -lucrt "$2.chkstk.a" -lkernel32 -luser32 -ldxguid""", "build_dll", src, out] + (["", "crt2.o"] if exe else ["-shared", "dllcrt2.o"]),
                       cwd=ROOT, env=dict(os.environ, MINEPAINT_OS="win", MINEPAINT_WINDOW="win32", MINEPAINT_BACKEND="dx"),
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    check(r.returncode == 0, "%s derlenmedi: %s" % (src, r.stdout.decode(errors="replace")[-600:]))


def wine_env(prefix, display=None, **kv):
    e = dict(os.environ, WINEPREFIX=prefix, WINEDEBUG="-all", WINEDLLOVERRIDES="mscoree,mshtml=", **kv)
    e.pop("DISPLAY", None)
    e.pop("WAYLAND_DISPLAY", None)
    if display:
        e["DISPLAY"] = display
    return e


def wineserver(prefix, *a):
    exe = os.path.join(os.path.dirname(os.environ["MINEPAINT_WINE"]), "wineserver")
    return subprocess.run([exe] + list(a), env=wine_env(prefix), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=60).returncode


def make_template(path):
    """Bos WINEPREFIX sablonu (betik basina bir kez, ~3 sn). Ekran gerekmez."""
    subprocess.run([os.environ["MINEPAINT_WINE"], "wineboot", "-i"], env=wine_env(path), stdout=subprocess.DEVNULL,
                   stderr=subprocess.DEVNULL, timeout=120)
    wineserver(path, "-k")
    wineserver(path, "-w")
    check(os.path.exists(path + "/system.reg") and os.path.exists(path + "/drive_c/windows/system32/user32.dll"), "WINEPREFIX kurulamadi")
    # Xvfb'nin RandR kipinde yenileme hizi 0'dir; wine onu Windows'a 0 Hz diye bildirir ve dxvk ilk Present'te 0'a boler. RandR'siz 60 Hz.
    reg(path, "HKCU\\Software\\Wine\\X11 Driver", "UseXRandR", "REG_SZ", "N")
    return path


def copy_prefix(template, path):
    subprocess.run(["cp", "-a", "--reflink=auto", template, path], check=True)
    return path


def reg(prefix, key, name, kind, data):
    """Kayit degeri (yalniz gecici WINEPREFIX'te)."""
    subprocess.run([os.environ["MINEPAINT_WINE"], "reg", "add", key, "/v", name, "/t", kind, "/d", data, "/f"], env=wine_env(prefix),
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True, timeout=60)
    kill_prefix(prefix)     # reg ekransiz kosar; actigi ekransiz masaustu surerse sonraki program pencere acamaz


def kill_prefix(prefix):
    """Bu WINEPREFIX'in (yalniz onun) wineserver'i ve ona bagli surecler kapatilir."""
    if os.path.isdir(prefix):
        wineserver(prefix, "-k")
        wineserver(prefix, "-w")


def unlike(a, b, limit=0):
    """Kanal farki `limit`i asan pikseller: {sira: fark}. a, b: B, G, R, 0 baytlari. Esit parcalar atlanir."""
    out, step = {}, 2048
    for at in range(0, len(a), step):
        x, y = a[at:at + step], b[at:at + step]
        if x != y:
            for i in range(0, len(x), 4):
                if x[i:i + 4] != y[i:i + 4]:
                    d = max(abs(x[i] - y[i]), abs(x[i + 1] - y[i + 1]), abs(x[i + 2] - y[i + 2]))
                    if d > limit:
                        out[(at + i) // 4] = d
    return out


def diff(a, b):
    """(farkli piksel, en buyuk kanal farki, ilk farkin yeri)."""
    u = {} if a == b else unlike(a, b)
    return (len(u), max(u.values()), min(u)) if u else (0, 0, None)


def cluster(points, w):
    """Kenar kenara ya da kose koseye bitisik piksellerin en buyuk kumesinin boyu (w: goruntunun eni)."""
    left, best = set(points), 0
    while left:
        todo, n = [left.pop()], 0
        while todo:
            p = todo.pop()
            n += 1
            for q in (p - w - 1, p - w, p - w + 1, p - 1, p + 1, p + w - 1, p + w, p + w + 1):
                if q in left and abs(q % w - p % w) <= 1:
                    left.remove(q)
                    todo.append(q)
        best = max(best, n)
    return best


def png(path, w, h, bgrx):
    """Inceleme icin."""
    import zlib
    rgb = bytearray(w * h * 3)
    rgb[0::3], rgb[1::3], rgb[2::3] = bgrx[2::4], bgrx[1::4], bgrx[0::4]
    rows = b"".join(b"\0" + bytes(rgb[y * w * 3:(y + 1) * w * 3]) for y in range(h))

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(path, "wb") as fh:
        fh.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows, 3))
                 + chunk(b"IEND", b""))
