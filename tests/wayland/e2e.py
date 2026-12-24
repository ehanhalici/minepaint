#!/usr/bin/env python3
"""Wayland uctan uca testi: GERCEK minepaint ikilisi (cpu:wayland) sahte bilesimciye (fake_compositor.py) baglanir.

Kullanim: python3 tests/wayland/e2e.py <ikili> [<asan-ikili>] [--only regex] [--jobs N]
Her senaryo kendi XDG_RUNTIME_DIR ve HOME'uyla ayri surecte kosar; gercek oturuma dokunulmaz. Senaryolar <asan-ikili> verildiyse
onunla (ASan + UBSan + LSan) kosar; "duz" isaretliler hep <ikili> iledir. Iddialar: cikis kodu, stderr'in TAM metni (beklenen log
satirlari ve baska hicbir sey), oturum dosyasi, ekran pikselleri, sizmayan dosya taniticisi ve fake_compositor.py'nin protokol
denetimleri. Hicbir senaryo atlanmaz.
"""
import concurrent.futures
import os
import random
import re
import resource
import shutil
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fake_compositor import GLOBALS, MOD_INVALID, Compositor, Gone, Timeout, memfile_raw  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SCENARIOS = []
KEY_ESC, KEY_Z, KEY_SPACE, KEY_LEFTCTRL = 1, 44, 57, 29
CTRL, SHIFT = 4, 1

# ABD duzeninin gereken tuslari (libxkbcommon ciktisinin bicimi).
KEYMAP = """xkb_keymap {
xkb_keycodes "t" { minimum = 8; maximum = 255; <ESC> = 9; <AE01> = 10; <AE02> = 11; <BKSP> = 22; <RTRN> = 36; <AB01> = 52; <SPCE> = 65; <AC01> = 38; };
xkb_types "t" { type "ALPHABETIC" { modifiers= Shift+Lock; map[Shift]= Level2; map[Lock]= Level2; };
 type "ONE_LEVEL" { modifiers= none; }; };
xkb_symbols "t" {
 key <ESC> { [ Escape ] };
 key <AB01> { type= "ALPHABETIC", symbols[Group1]= [ z, Z ] };
 key <AC01> { type= "ALPHABETIC", symbols[Group1]= [ a, A ] };
 key <SPCE> { [ space ] };
 key <AE01> { [ 1, exclam ] };
 key <AE02> { [ 2, at ] };
 key <BKSP> { [ BackSpace ] };
 key <RTRN> { [ Return ] };
};
};
"""


class Fail(Exception):
    pass


def check(cond, text):
    if not cond:
        raise Fail(text)


def line(level, event, status, reason, fallback):
    return '{"level":"%s","event":"%s","status":"%s","reason":"%s","fallback":"%s"}' % (level, event, status, reason, fallback)


def lost(reason):
    return line("error", "wl_protocol", "failed", reason, "save_and_quit")


def no_open(event, reason):
    return line("error", event, "failed", reason, "app_create_aborted")


def closed_driver(node):
    """NVIDIA'nin surucusu cikista kendi bellegini birakmaz ve kitapliklari bosalttigi icin cercevesi adlandirilamaz (bastirma
    dosyasi islemez): o kartta yalniz sizinti taramasi kapali, geri kalan ASan/UBSan aciktir. Sizinti Mesa'li kartta taranir."""
    return node is not None and os.path.basename(os.path.realpath(
        "/sys/class/drm/%s/device/driver" % os.path.basename(node))) == "nvidia"


class Run:
    """Bir uygulama sureci ve bilesimcisi."""

    def __init__(self, ctx, plain=False, cwd=None, env=None, limits=(), listen=True, preload=None, **comp):
        self.dir = tempfile.mkdtemp(prefix="wl.", dir=ctx["work"])
        self.home = os.path.join(self.dir, "home")
        os.makedirs(os.path.join(self.home, ".config"))
        comp.setdefault("node", ctx.get("node"))
        self.c = Compositor(os.path.join(self.dir, "wayland-t"), **comp) if listen else None
        e = {k: v for k, v in os.environ.items() if k not in ("DISPLAY", "WAYLAND_DISPLAY", "XDG_RUNTIME_DIR", "XDG_CONFIG_HOME")}
        # Surec kendi dizininde kosar: soket yolu gecici dizin ne kadar uzun olursa olsun sun_path'e sigar.
        e.update(HOME=self.home, XDG_RUNTIME_DIR="/proc/self/cwd", WAYLAND_DISPLAY="wayland-t",
                 ASAN_OPTIONS="detect_leaks=%d:abort_on_error=0:halt_on_error=1" % (not closed_driver(ctx.get("node"))),
                 LSAN_OPTIONS="suppressions=%s/tests/lsan.supp:print_suppressions=0" % ROOT,
                 UBSAN_OPTIONS="print_stacktrace=1:halt_on_error=1")
        for k, v in (env or {}).items():
            e.pop(k, None) if v is None else e.__setitem__(k, v)
        if preload:
            e["LD_PRELOAD"] = preload

        def before():
            for k, v in limits:
                resource.setrlimit(k, (v, v))
            if limits:
                signal.signal(signal.SIGXFSZ, signal.SIG_IGN)
        self.errpath = os.path.join(self.dir, "err")
        with open(self.errpath, "wb") as f:
            self.p = subprocess.Popen([ctx["bin"] if plain else ctx["asan"]], env=e, cwd=cwd or self.dir, stdin=subprocess.DEVNULL, stdout=f, stderr=f,
                                      preexec_fn=before if limits else None, restore_signals=not limits)

    def session(self):
        p = os.path.join(self.home, ".config", "minepaint", "session.conf")
        return open(p).read() if os.path.exists(p) else None

    def nfds(self):
        """Acik taniticilar. sync_file haric: NVIDIA surucusu suren her kare icin bir cit tutar, sayisi ekran kartinin yogunluguna
        gore oynar (program cit acmaz); onlar icin yalniz birikmedikleri sinanir."""
        d, n, fences = "/proc/%d/fd" % self.p.pid, 0, 0
        for f in os.listdir(d):
            try:
                fence = "sync_file" in os.readlink(os.path.join(d, f))
            except FileNotFoundError:           # sayarken kapandi
                continue
            fences, n = fences + fence, n + (not fence)
        check(fences < 16, "ekran karti citleri birikiyor: %d" % fences)
        return n

    def shm_left(self):
        return [f for f in os.listdir("/dev/shm") if f == "minepaint-%d" % self.p.pid] if os.path.isdir("/dev/shm") else []

    def wait(self, rc=0, lines=(), saved=True, timeout=15, any_of=None):
        """Istemci kapanana kadar surer, sonra butun iddialar."""
        end = time.monotonic() + timeout
        while self.p.poll() is None:
            if time.monotonic() > end:
                raise Fail("kapanmadi; stderr: %r" % open(self.errpath).read()[-1500:])
            try:
                if self.c and self.c.c and self.c.c.fileno() >= 0:
                    self.c.poll(0.05)
                else:
                    time.sleep(0.02)
            except Gone:
                self.c.c.close()
        got = open(self.errpath, errors="replace").read()
        check(self.p.returncode == rc, "rc=%s (beklenen %s); stderr: %r" % (self.p.returncode, rc, got[-1500:]))
        out = got.splitlines()
        if any_of is not None:
            check(len(out) == 1 and out[0] in any_of, "stderr %r" % got[-1500:])
        else:
            check(out == list(lines), "stderr %r, beklenen %r" % (got[-1500:], list(lines)))
        if self.c:
            check(not self.c.errors, "protokol: %s" % self.c.errors[:4])
        if saved is not None:
            check((self.session() is not None) == saved, "oturum dosyasi %s" % ("yok" if saved else "yazildi"))
        check(not self.shm_left(), "paylasilan bellek adi kaldi")

    def quit(self, **kw):
        c = self.c
        c.ev(c.one["wl_keyboard"], "key", c.next_serial(), c.ms(), KEY_ESC, 1)
        self.wait(**kw)

    def close(self):
        if self.p.poll() is None:
            self.p.kill()
        self.p.wait()
        if self.c:
            if self.c.c:
                self.c.c.close()
            self.c.lst.close()


def scenario(f):
    SCENARIOS.append(f)
    return f


def cpu_only(f):
    """Yalniz wl_shm yuzeyi (GL ikilisinde ekran bellegi POSIX'ten alinmaz)."""
    f.only = "cpu"
    return scenario(f)


def gpu_only(f):
    f.only = "gpu"
    return scenario(f)


def opened(ctx, keymap=KEYMAP, **kw):
    r = Run(ctx, **kw)
    r.c.ready()
    if r.c.one.get("wl_keyboard"):
        if keymap:
            r.c.keymap(keymap)
        r.c.ev(r.c.one["wl_keyboard"], "repeat_info", 0, 400)
        r.c.kbd_enter()
    if r.c.one.get("wl_pointer"):
        r.c.enter(400, 300)
    r.c.settle()
    return r


def diff(a, b):
    """Farkli pikseller (iki ekran ayni boyda)."""
    check(a[:2] == b[:2], "boy farkli: %s %s" % (a[:2], b[:2]))
    w = a[0]
    return [(i % w, i // w) for i, (p, q) in enumerate(zip(struct.iter_unpack("<I", a[2]), struct.iter_unpack("<I", b[2]))) if p != q]


# --- Pencere ve cizim ---
@scenario
def draw_undo_redo(ctx):
    r = opened(ctx)
    c = r.c
    check(c.title == "MinePaint", "baslik %r" % c.title)
    check(c.screen[:2] == (1000, 600), "boy %s" % (c.screen[:2],))
    a = c.screen
    c.stroke(200, 200, 12, 8)
    b = c.screen
    check(len(diff(a, b)) > 50, "vurus gorunmuyor")
    c.tap(KEY_Z, CTRL)
    check(c.screen == a, "geri al ilk goruntuyu vermedi")
    c.tap(KEY_Z, CTRL | SHIFT)
    check(c.screen == b, "yinele vurusu geri getirmedi")
    c.tap(KEY_Z)
    check(c.screen == b, "Control'suz z goruntuyu degistirdi")
    r.quit()


@scenario
def close_button(ctx):
    r = opened(ctx)
    r.c.ev(r.c.one["xdg_toplevel"], "close")
    r.wait()


@scenario
def wheel_and_pan(ctx):
    r = opened(ctx)
    c = r.c
    c.stroke(200, 200, 12, 8)
    a = c.screen
    for name in ("axis", "axis_discrete", "axis_value120"):
        c.move(300, 300)
        before = c.screen
        if name == "axis":
            c.ptr("axis", c.ms(), 0, 10.0)
        elif name == "axis_discrete" and c.one["wl_pointer"].ver < 8:
            c.ptr("axis_discrete", 0, 1)
            c.ptr("axis", c.ms(), 0, 10.0)
        elif c.one["wl_pointer"].ver >= 8:
            c.ptr("axis_value120", 0, 120)
            c.ptr("axis", c.ms(), 0, 10.0)
        c.ptr("frame")
        c.settle()
        check(c.screen != before, "%s yakinlastirmadi" % name)
    # yatay kaydirma etkisizdir
    before = c.screen
    c.ptr("axis", c.ms(), 1, 50.0)
    c.ptr("frame")
    c.settle()
    check(c.screen == before, "yatay kaydirma goruntuyu degistirdi")
    # orta tus: tuval kayar, cizilmez
    c.move(300, 300)
    c.button(True, 0x112)
    c.move(340, 330)
    c.settle()
    c.button(False, 0x112)
    c.settle()
    check(c.screen != before and c.screen != a, "orta tus kaydirmadi")
    r.quit()


@scenario
def old_versions(ctx):
    r = opened(ctx, globs={"wl_compositor": 4, "wl_shm": 1, "xdg_wm_base": 1, "wl_seat": 5, "wl_output": 1})
    c = r.c
    a = c.screen
    c.stroke(200, 200, 12, 8)
    check(c.screen != a, "vurus gorunmuyor")
    b = c.screen
    c.ptr("axis_discrete", 0, 1)
    c.ptr("axis", c.ms(), 0, 10.0)
    c.ptr("frame")
    c.settle()
    check(c.screen != b, "adimli tekerlek yakinlastirmadi")
    r.quit()


@scenario
def required_globals(ctx):
    need = {"wl_compositor": 4, "wl_shm": 1, "xdg_wm_base": 1, "wl_seat": 5}
    for k, v in need.items():
        for low in ([None, v - 1] if v > 1 else [None]):
            g = dict(GLOBALS)
            if low is None:
                del g[k]
            else:
                g[k] = low
            r = Run(ctx, globs=g)
            r.c.accept()
            r.wait(rc=1, saved=False, lines=[no_open("wl_globals", "required_interface_missing")])
            r.close()


@scenario
def resize(ctx):
    r = opened(ctx)
    c = r.c
    c.stroke(200, 200, 12, 8)
    base = c.screen
    base_fds = r.nfds()
    rnd = random.Random(1)
    for _ in range(40):
        w, h = rnd.randint(500, 1500), rnd.randint(300, 900)
        c.send_configure(w, h)
        c.until(lambda: c.screen[:2] == (w, h), "boy %dx%d gelmedi" % (w, h))
        check(c.one["wp_viewport"] is not None and c.main.d["viewport"].d["dest"] == (w, h), "hedef boy")
    c.send_configure(1000, 600)
    c.settle(8)
    check(c.screen == base, "gidis donusten sonra goruntu farkli")
    check(r.nfds() == base_fds, "tanitici sizdi: %d -> %d" % (base_fds, r.nfds()))
    check(c.high < 60, "nesne numaralari yeniden kullanilmiyor: %d" % c.high)
    c.send_configure(0, 0)            # boyutu program secer: degismez
    c.settle(6)
    check(c.screen == base, "0x0 boyutu degistirdi")
    r.quit()


@scenario
def resize_storm(ctx):
    """Araya kare girmeden cok sayida configure: son boy gecerli."""
    r = opened(ctx)
    c = r.c
    for k in range(200):
        c.send_configure(600 + k, 400 + k)
    c.until(lambda: c.screen[:2] == (799, 599), "son boy gelmedi")
    c.settle()
    r.quit()


@scenario
def late_release(ctx):
    r = opened(ctx)
    c = r.c
    c.release = "late"
    # shm iki tamponludur; ekran kartinda sinir uc yer ya da surucunun ayirdigi tampon sayisidir (surucuye gore 2 ya da 3).
    slots = (2, 3) if ctx["node"] else (2,)
    x = 200
    for _ in range(6):
        c.move(x, 200)
        c.button(True)
        c.spin(0.05)
        c.move(x + 60, 260)
        c.spin(0.15)          # iki tampon da bilesimcide: uygulama yazmadan bekler
        n = c.commits
        c.move(x + 90, 200)
        c.spin(0.1)
        check(c.commits == n, "tampon yokken kare gonderildi")
        check(len(c.held) in slots, "bilesimcideki tampon %d" % len(c.held))
        c.release_all()
        c.button(False)
        c.spin(0.05)
        c.release_all()
        x += 40
    c.release = "next"
    c.release_all()
    c.settle()
    late = c.screen
    c.send_configure(1001, 601)       # bastan cizim: birikmis bolge eksikse fark burada gorunur
    c.until(lambda: c.screen[:2] == (1001, 601), "boy")
    c.send_configure(1000, 600)
    c.until(lambda: c.screen[:2] == (1000, 600), "boy")
    c.settle()
    check(c.screen == late, "gec birakmadan sonra bayat bolge kaldi")
    r.quit()


@scenario
def resize_while_held(ctx):
    r = opened(ctx)
    c = r.c
    c.release = "late"
    for k in range(12):
        w, h = 700 + 37 * k, 420 + 11 * k
        c.send_configure(w, h)
        c.spin(0.08)
        c.release_all()
        c.until(lambda: c.screen[:2] == (w, h), "boy %dx%d" % (w, h))
    c.release = "now"
    c.release_all()
    c.settle()
    r.quit()


@scenario
def release_now(ctx):
    r = opened(ctx, release="now")
    a = r.c.screen
    r.c.stroke(200, 200, 12, 8)
    check(r.c.screen != a, "vurus gorunmuyor")
    r.quit()


@scenario
def ping(ctx):
    r = opened(ctx)
    for s in (7, 0xffffffff, 0):
        r.c.ev(r.c.one["xdg_wm_base"], "ping", s)
    r.c.settle()
    check(r.c.pongs == [7, 0xffffffff, 0], "pong %s" % r.c.pongs)
    r.quit()


# --- Olcek ve baslik ---
@scenario
def scale(ctx):
    for s120, q4 in ((120, 4), (150, 5), (180, 6), (240, 8)):
        r = opened(ctx, scale120=s120)
        c = r.c
        c.until(lambda: c.screen[:2] == (1000 * q4 // 4, 600 * q4 // 4), "olcek %d boyu %s" % (s120, c.screen[:2]))
        check(c.main.d["viewport"].d["dest"] == (1000, 600), "hedef %s" % (c.main.d["viewport"].d["dest"],))
        a = c.screen
        c.stroke(200, 200, 10, 5)
        d = diff(a, c.screen)
        box = (min(x for x, _ in d), min(y for _, y in d), max(x for x, _ in d), max(y for _, y in d))
        want = [v * q4 / 4 for v in (200, 200, 300, 250)]
        check(all(abs(g - w) < 40 * q4 / 4 for g, w in zip(box, want)), "olcek %d: vurus %s, beklenen %s" % (s120, box, want))
        r.quit()
        r.close()


@scenario
def output_scale(ctx):
    r = opened(ctx, output_scale=2, globs={k: v for k, v in GLOBALS.items() if k != "wp_fractional_scale_manager_v1"})
    r.c.until(lambda: r.c.screen[:2] == (2000, 1200), "boy %s" % (r.c.screen[:2],))
    r.quit()


@scenario
def scale_rejected(ctx):
    # wl_scale/out_of_range
    bad = line("warn", "wl_scale", "rejected", "out_of_range", "nearest_supported")
    r = opened(ctx, scale120=1200, size=(400, 300))
    r.quit(lines=[bad])


@scenario
def client_side_decoration(ctx):
    # wl_decoration/client_side_only
    r = opened(ctx, deco=1)
    r.quit(lines=[line("warn", "wl_decoration", "rejected", "client_side_only", "no_title_bar")])


# --- Klavye ---
@scenario
def key_repeat(ctx):
    r = opened(ctx)
    c = r.c
    blank = c.screen
    shots = []
    for k in range(5):
        c.stroke(150 + 60 * k, 200, 3, 9)
        shots.append(c.screen)
    # hiz 0: basili tutmak tek geri almadir
    c.mods(CTRL)
    c.key(KEY_Z, True)
    c.until(lambda: c.screen == shots[3], "geri al gorunmedi")
    c.spin(0.7)
    check(c.screen == shots[3], "tekrar kapaliyken birden cok geri al")
    c.key(KEY_Z, False)
    # 20/sn, 250 ms gecikme: once tek, gecikme dolunca hepsi. Yogun makinede kareler gec gelir ama ERKEN gelemez: sinanan, ilk
    # tekrarin tustan en az 200 ms sonra gorunmesidir.
    c.ev(c.one["wl_keyboard"], "repeat_info", 20, 250)
    start = time.monotonic()
    c.key(KEY_Z, True)
    c.until(lambda: c.screen != shots[3], "geri al gorunmedi")
    check(c.screen == shots[2] or time.monotonic() - start >= 0.2, "gecikme dolmadan tekrar etti")
    c.until(lambda: c.screen not in (shots[3], shots[2]), "basili tus tekrar etmedi")
    check(time.monotonic() - start >= 0.2, "gecikme dolmadan tekrar etti")
    c.until(lambda: c.screen == blank, "basili tus sonuna dek tekrar etmedi")
    c.key(KEY_Z, False)
    c.mods(CTRL | SHIFT)
    # odak gidince tekrar durur (uzun gecikme: odak, yogun makinede de ilk tekrardan once gider)
    c.ev(c.one["wl_keyboard"], "repeat_info", 20, 1500)
    c.key(KEY_Z, True)
    c.until(lambda: c.screen == shots[0], "yinele gorunmedi")
    c.ev(c.one["wl_keyboard"], "leave", c.next_serial(), c.main)
    c.spin(1.9)
    check(c.screen == shots[0], "odak gidince tekrar durmadi")
    c.kbd_enter()
    r.quit()


@scenario
def keymap_faults(ctx):
    # wl_keymap: unknown_format, size_not_confirmed, map_failed, no_escape_or_space; hepsinde ABD duzeni calisir
    want = []
    r = opened(ctx, keymap=None)
    c = r.c
    base = r.nfds()
    c.keymap(KEYMAP, fmt=0)
    want.append(line("warn", "wl_keymap", "rejected", "unknown_format", "us_layout"))
    c.keymap(KEYMAP, size=0)
    want.append(line("warn", "wl_keymap", "rejected", "unknown_format", "us_layout"))
    c.keymap(KEYMAP, size=1 << 30)
    want.append(line("warn", "wl_keymap", "rejected", "unknown_format", "us_layout"))
    # Bildirilenden kisa dosya: dosyanin otesindeki sayfaya dokunmak SIGBUS'tir, hic eslenmez.
    for data, size in ((KEYMAP.encode(), 200000), (KEYMAP.encode(), len(KEYMAP) + 1), (b"", 1), (b"x" * 4096, 4097)):
        c.keymap(memfile_raw(data), size=size)
        want.append(line("warn", "wl_keymap", "rejected", "size_not_confirmed", "us_layout"))
    rd, wr = os.pipe()
    os.close(wr)
    c.keymap(rd, size=100)                                                                    # borunun boyu yoktur
    want.append(line("warn", "wl_keymap", "rejected", "size_not_confirmed", "us_layout"))
    path = os.path.join(r.dir, "yalniz-yazma")
    c.keymap(os.open(path, os.O_CREAT | os.O_WRONLY), size=0)
    want.append(line("warn", "wl_keymap", "rejected", "unknown_format", "us_layout"))
    with open(path, "wb") as f:
        f.write(KEYMAP.encode() + b"\0")
    c.keymap(os.open(path, os.O_WRONLY), size=len(KEYMAP) + 1)                                # boyu yeter, okuma izni yok
    want.append(line("warn", "wl_keymap", "failed", "map_failed", "us_layout"))
    c.keymap("bu bir tus haritasi degil")
    want.append(line("warn", "wl_keymap", "rejected", "no_escape_or_space", "us_layout"))
    c.settle()
    check(r.nfds() == base, "tanitici sizdi: %d -> %d" % (base, r.nfds()))
    a = c.screen
    c.stroke(200, 200, 12, 8)
    c.tap(KEY_Z, CTRL)
    check(c.screen == a, "ABD duzeninde Ctrl+Z calismadi")
    r.quit(lines=want)


@cpu_only   # GL'de surucunun kendi fstat cagrilari da bozulurdu
def keymap_size_unknown(ctx):
    """fstat basarisiz: yazdigi boya bakilmaz, harita eslenmez; ABD duzeni calisir."""
    if not ctx["shim"]:
        return
    r = opened(ctx, plain=True, preload=ctx["shim"], env={"WL_FAULT": "fstat"})
    a = r.c.screen
    r.c.stroke(200, 200, 12, 8)
    r.c.tap(KEY_Z, CTRL)
    check(r.c.screen == a, "ABD duzeninde Ctrl+Z calismadi")
    r.quit(lines=[line("warn", "wl_keymap", "rejected", "size_not_confirmed", "us_layout")])


@scenario
def many_keymaps(ctx):
    """Taniticili mesaj seli: hepsi eslesir, hicbiri sizmaz."""
    r = opened(ctx)
    base = r.nfds()
    for _ in range(300):
        r.c.keymap(KEYMAP)
    r.c.settle()
    check(r.nfds() == base, "tanitici sizdi: %d -> %d" % (base, r.nfds()))
    r.quit()


@scenario
def missing_descriptor(ctx):
    # wl_protocol/missing_descriptor
    r = opened(ctx)
    k = r.c.one["wl_keyboard"]
    r.c.raw(r.c.pack(k, "keymap", 1, 100))
    r.wait(lines=[lost("missing_descriptor")])


@scenario
def seat_changes(ctx):
    r = opened(ctx)
    c = r.c
    seat, kb, p = c.one["wl_seat"], c.one["wl_keyboard"], c.one["wl_pointer"]
    base = r.nfds()
    for _ in range(20):
        # yok edilen aygita yoldaki olaylar (tanitici tasiyan dahil)
        c.raw(c.pack(seat, "capabilities", 0) + c.pack(p, "motion", 5, 10, 10))
        c.keymap(KEYMAP)
        c.until(lambda: kb.dead and p.dead, "aygitlar birakilmadi")
        c.ev(seat, "capabilities", 3)
        c.until(lambda: c.one["wl_keyboard"] is not kb and c.one["wl_pointer"] is not p, "aygitlar geri istenmedi")
        kb, p = c.one["wl_keyboard"], c.one["wl_pointer"]
    c.keymap(KEYMAP)
    c.kbd_enter()
    c.enter(300, 300)
    c.settle()
    check(r.nfds() == base, "tanitici sizdi: %d -> %d" % (base, r.nfds()))
    a = c.screen
    c.stroke(200, 200, 12, 8)
    check(c.screen != a, "aygit geri gelince cizilmedi")
    r.quit()


# --- Tablet ---
class Pen:
    def __init__(self, c, kind=0x140, pressure=True):
        ts = c.one["zwp_tablet_seat_v2"]
        self.c = c
        self.tablet = c.server_obj("zwp_tablet_v2", 1)
        c.ev(ts, "tablet_added", self.tablet)
        c.ev(self.tablet, "name", "sahte")
        c.ev(self.tablet, "id", 1, 2)
        c.ev(self.tablet, "done")
        self.tool = c.server_obj("zwp_tablet_tool_v2", 1)
        c.ev(ts, "tool_added", self.tool)
        c.ev(self.tool, "type", kind)
        if pressure:
            c.ev(self.tool, "capability", 2)
        c.ev(self.tool, "done")

    def ev(self, name, *a):
        self.c.ev(self.tool, name, *a)

    def frame(self):
        self.ev("frame", self.c.ms())

    def stroke(self, x, y, dx, dy, p, n=10):
        self.ev("proximity_in", self.c.next_serial(), self.tablet, self.c.main)
        self.ev("motion", x, y)
        self.frame()
        self.ev("down", self.c.next_serial())
        self.ev("pressure", p)
        self.frame()
        for i in range(1, n + 1):
            self.ev("motion", x + dx * i, y + dy * i)
            self.ev("pressure", p)
            self.frame()
            self.c.spin(0.012)
        self.ev("up")
        self.ev("pressure", 0)
        self.frame()
        self.ev("proximity_out")
        self.frame()
        self.c.settle()


@scenario
def tablet_pressure(ctx):
    r = opened(ctx)
    c = r.c
    blank = c.screen
    pen = Pen(c)
    pad = c.server_obj("zwp_tablet_pad_v2", 1)
    c.ev(c.one["zwp_tablet_seat_v2"], "pad_added", pad)
    c.ev(pad, "buttons", 4)
    c.ev(pad, "done")
    areas = []
    for p in (6000, 30000, 65535):
        pen.stroke(200, 200, 12, 6, p)
        areas.append(sum(1 for _ in diff(blank, c.screen)))
        c.tap(KEY_Z, CTRL)
        check(c.screen == blank, "geri al kalem vurusunu silmedi")
    check(areas[0] < areas[1] < areas[2], "basinc izi buyutmuyor: %s" % areas)
    check(c.cursors > 0, "kalem imleci ayarlanmadi")
    # fare vurusu son kalemin basincini almaz: kalemden once ve sonra ayni alan
    c.ev(pen.tablet, "removed")
    pen.ev("removed")
    c.ev(pad, "removed")
    c.until(lambda: pen.tablet.dead and pen.tool.dead and pad.dead, "aygitlar birakilmadi")
    c.stroke(200, 200, 12, 6)
    check(c.screen != blank, "kalem gidince fare cizmedi")
    r.quit()


@scenario
def tablet_eraser(ctx):
    r = opened(ctx)
    c = r.c
    blank = c.screen
    nib, rub = Pen(c), Pen(c, kind=0x141)
    nib.stroke(200, 200, 12, 0, 65535)
    drawn = len(diff(blank, c.screen))
    for _ in range(6):
        rub.stroke(200, 200, 12, 0, 65535)
    left = len(diff(blank, c.screen))
    check(left < drawn / 2, "silgi ucu silmedi: %d -> %d piksel" % (drawn, left))
    r.quit()


@scenario
def tablet_no_pressure(ctx):
    r = opened(ctx)
    blank = r.c.screen
    Pen(r.c, pressure=False).stroke(200, 200, 12, 6, 0)
    check(r.c.screen != blank, "basincsiz arac cizmedi")
    r.quit()


@scenario
def tablet_buttons(ctx):
    """Bir karede birden cok basma/birakma: hicbiri dusmez."""
    r = opened(ctx)
    c = r.c
    blank = c.screen
    pen = Pen(c)

    def walk(x, y):
        for k in range(8):
            pen.ev("motion", x + 6 * k, y)
            pen.frame()
            c.spin(0.012)
        c.settle()
    pen.ev("proximity_in", c.next_serial(), pen.tablet, c.main)
    pen.ev("motion", 300, 300)
    pen.ev("pressure", 65535)
    pen.frame()
    for n in ("down", "up", "down"):
        pen.ev(n, *([c.next_serial()] if n == "down" else []))
    pen.frame()
    walk(340, 330)
    a = c.screen
    check(a != blank, "ayni karedeki son basma dustu: hareket cizmedi")
    for n in ("up", "down", "up"):
        pen.ev(n, *([c.next_serial()] if n == "down" else []))
    pen.frame()
    c.settle()
    a = c.screen
    walk(420, 200)
    check(c.screen == a, "ayni karedeki son birakma dustu: hareket ciziyor")
    # BTN_STYLUS orta tus: kaydirir
    a = c.screen
    pen.ev("button", c.next_serial(), 0x14b, 1)
    pen.frame()
    pen.ev("motion", 340, 330)
    pen.frame()
    pen.ev("button", c.next_serial(), 0x14b, 0)
    pen.frame()
    c.settle()
    check(c.screen != a, "kalem dugmesi kaydirmadi")
    r.quit()


@scenario
def many_tablets(ctx):
    """Tabloya sigmayan aygitlar: olaylari atlanir, baglanti saglam kalir."""
    r = opened(ctx)
    pens = [Pen(r.c) for _ in range(120)]
    r.c.settle()
    pens[-1].stroke(200, 200, 12, 6, 40000)
    for p in pens:
        p.ev("removed")
        r.c.ev(p.tablet, "removed")
    r.c.settle()
    r.quit()


@scenario
def space_pan(ctx):
    """Bosluk basiliyken surukleme kaydirir, cizmez; odak gidince bosluk basili kalmaz."""
    r = opened(ctx)
    c = r.c
    c.stroke(200, 200, 12, 8)
    a = c.screen
    n = 0
    c.key(KEY_SPACE, True)
    c.stroke(300, 300, 5, 0)
    c.key(KEY_SPACE, False)
    c.settle()
    b = c.screen
    check(b != a, "bosluk + surukleme kaydirmadi")
    c.key(KEY_SPACE, True)
    c.stroke(350, 300, -5, 0)
    c.settle()
    check(c.screen == a, "ters surukleme ilk goruntuyu vermedi (cizim yapilmis)")
    c.ev(c.one["wl_keyboard"], "leave", c.next_serial(), c.main)
    c.kbd_enter()
    c.stroke(100, 400, 8, 0)
    check(len(diff(a, c.screen)) > n, "odak gidince bosluk basili kaldi: cizim yok")
    c.tap(KEY_Z, CTRL)
    check(c.screen == a, "son islem vurus degildi")
    # klavye, bosluk basiliyken `leave` gondermeden cikar
    c.key(KEY_SPACE, True)
    c.settle()
    seat, kb = c.one["wl_seat"], c.one["wl_keyboard"]
    c.ev(seat, "capabilities", 1)
    c.until(lambda: kb.dead, "klavye birakilmadi")
    c.stroke(100, 400, 8, 0)
    check(len(diff(a, c.screen)) > n, "klavye gidince bosluk basili kaldi: cizim yok")
    c.ev(seat, "capabilities", 3)
    c.until(lambda: c.one["wl_keyboard"] is not kb, "klavye geri istenmedi")
    c.keymap(KEYMAP)
    c.kbd_enter()
    c.tap(KEY_Z, CTRL)
    check(c.screen == a, "klavye gelince geri alma calismadi")
    r.quit()


def after_loss(c, what):
    """Birakma olayi gelmeden kaybolan aygittan sonra fare hareketi cizmez."""
    c.settle()
    a = c.screen
    for k in range(8):
        c.move(500 + 10 * k, 420)
        c.spin(0.012)
    c.settle()
    check(c.screen == a, "%s: hareket hala ciziyor" % what)
    c.stroke(150, 420, 10, 0)
    check(c.screen != a, "%s: sonraki vurus cizmedi" % what)


@scenario
def lost_while_pressed(ctx):
    r = opened(ctx)
    c = r.c
    # fare aygiti basiliyken gider
    c.move(200, 200)
    c.button(True)
    for k in range(5):
        c.move(200 + 10 * k, 200)
        c.spin(0.012)
    seat, p = c.one["wl_seat"], c.one["wl_pointer"]
    c.ev(seat, "capabilities", 2)
    c.until(lambda: p.dead, "fare birakilmadi")
    c.ev(seat, "capabilities", 3)
    c.until(lambda: c.one["wl_pointer"] is not p, "fare geri istenmedi")
    c.enter(500, 420)
    after_loss(c, "fare gitti")
    # isaretci basiliyken yuzeyden cikar (bilesimci tutmayi kesti)
    c.move(200, 250)
    c.button(True)
    for k in range(5):
        c.move(200 + 10 * k, 250)
        c.spin(0.012)
    c.ptr("leave", c.next_serial(), c.main)
    c.ptr("frame")
    c.enter(500, 420)
    after_loss(c, "yuzeyden cikti")
    # kalem basiliyken cekilir / arac yok olur
    for how in ("proximity_out", "removed"):
        pen = Pen(c)
        pen.ev("proximity_in", c.next_serial(), pen.tablet, c.main)
        pen.ev("motion", 300, 150)
        pen.ev("pressure", 50000)
        pen.ev("down", c.next_serial())
        pen.frame()
        for k in range(5):
            pen.ev("motion", 300 + 10 * k, 150)
            pen.frame()
            c.spin(0.012)
        pen.ev(how)
        if how == "proximity_out":
            pen.frame()
        c.enter(500, 420)
        after_loss(c, "kalem " + how)
    r.quit()


# --- Bozuk akis ---
@scenario
def partial_messages(ctx):
    for chunk in (1, 3, 7):
        r = opened(ctx, chunk=chunk)
        c = r.c
        a = c.screen
        c.stroke(200, 200, 12, 8, n=5)
        check(c.screen != a, "vurus gorunmuyor")
        c.tap(KEY_Z, CTRL)
        check(c.screen == a, "geri al")
        r.quit()
        r.close()


@scenario
def event_flood(ctx):
    """Olay kuyrugundan cok olay tek yazmada: hicbiri atilmaz, son birakma da gelir."""
    r = opened(ctx)
    c = r.c
    p = c.one["wl_pointer"]
    a = c.screen
    data = [c.pack(p, "motion", 1000, 200, 200), c.pack(p, "button", 1, 1000, 0x110, 1), c.pack(p, "frame")]
    for k in range(20000):
        data.append(c.pack(p, "motion", 1000 + k // 20, 200 + (k % 200), 200 + (k // 200) % 100) + c.pack(p, "frame"))
    data.append(c.pack(p, "button", 2, 2100, 0x110, 0) + c.pack(p, "frame"))
    blob = b"".join(data)
    ends, at = set(), 0
    for d in data:
        at += len(d)
        ends.add(at)
    sent = 0
    c.c.setblocking(False)
    end = time.monotonic() + 30
    while sent < len(blob):
        check(time.monotonic() < end, "istemci okumuyor")
        try:
            sent += c.c.send(blob[sent:sent + 65536])
        except BlockingIOError:
            pass
        # Bilesimcinin kendi olaylari ancak mesaj sinirinda araya girebilir.
        if sent == 0 or sent in ends:
            c.poll(0.002)
            c.c.setblocking(False)
        else:
            time.sleep(0.0005)
    c.settle(10)
    b = c.screen
    check(b != a, "sel cizilmedi")
    c.move(500, 450)
    c.settle()
    check(c.screen == b, "birakma olayi kayboldu: hareket hala ciziyor")
    r.quit()


@scenario
def malformed(ctx):
    # wl_protocol/malformed_message
    def cases(c):
        s, k = c.one["wl_seat"], c.one["wl_pointer"]
        reg = c.one["wl_registry"]
        yield struct.pack("<II", 1, 4 << 16)                                          # boy < 8
        yield struct.pack("<II", 1, 0)
        yield struct.pack("<III", s.id, 11 << 16, 0)                                    # 4'un kati degil
        yield struct.pack("<II", s.id, 8 << 16)                                         # argumani eksik
        yield struct.pack("<III", k.id, 12 << 16 | 2, 0)                                # motion kisa
        yield struct.pack("<IIII", reg.id, 16 << 16, 1, 0xffffffff)                     # dizge boyu tasar
        yield struct.pack("<IIIII", reg.id, 20 << 16, 1, 5, 0)                          # dizge mesaji asar
    n = 0
    while True:
        r = opened(ctx)
        todo = list(cases(r.c))
        try:
            r.c.raw(todo[n])
        except Gone:
            pass
        try:
            r.wait(lines=[lost("malformed_message")])
        except Fail as e:
            raise Fail("vaka %d: %s" % (n, e))
        r.close()
        n += 1
        if n == len(todo):
            return


@scenario
def compositor_error(ctx):
    # wl_protocol/compositor_error
    r = opened(ctx)
    r.c.ev(r.c.objs[1], "error", r.c.main, 3, "sahte hata")
    r.wait(lines=[lost("compositor_error")])


@scenario
def connection_closed(ctx):
    # wl_protocol/connection_closed ya da (yazma once gorurse) send_failed; yarim mesajla da
    for tail in (b"", struct.pack("<I", 1), struct.pack("<II", 1, 64 << 16)):
        r = opened(ctx)
        r.c.stroke(200, 200, 12, 8)
        if tail:
            r.c.raw(tail)
        r.c.c.close()
        r.wait(any_of=[lost("connection_closed"), lost("send_failed")])
        r.close()


@scenario
def send_failed(ctx):
    # wl_protocol/send_failed: bilesimci okumayi kapatir, yazmayi degil
    r = opened(ctx)
    r.c.c.shutdown(socket.SHUT_RD)
    r.wait(lines=[lost("send_failed")])


def fuzz(ctx, seeds):
    """Rastgele baytlar: her sonuc tanimli (tek satir, oturum kayitli); ASan/UBSan sessiz."""
    for seed in seeds:
        rnd = random.Random(seed)
        r = opened(ctx)
        ids = [o.id for o in r.c.objs.values()] + [0, 1, 999, 0xff000000, 0xffffffff]
        try:
            for _ in range(60):
                size = rnd.choice([8, 12, 16, 20, 24, 28, 32, 40, 64, 200])
                body = bytes(rnd.choice([0, 1, 2, 255, rnd.randrange(256)]) for _ in range(size - 8))
                r.c.raw(struct.pack("<II", rnd.choice(ids), size << 16 | rnd.choice([0, 1, 2, 3, 4, 5, 6, 10, 17, 65535])) + body)
            r.c.raw(rnd.randbytes(3000))
            r.c.spin(0.2)
            r.c.c.close()
        except Gone:
            pass
        r.c.errors = [e for e in r.c.errors if "configure" not in e]   # uydurma seri onaylanabilir
        end = time.monotonic() + 15
        while r.p.poll() is None and time.monotonic() < end:
            time.sleep(0.02)
        got = open(r.errpath, errors="replace").read()
        check(r.p.returncode == 0, "tohum %d rc=%s: %r" % (seed, r.p.returncode, got[-1500:]))
        check(all(re.match(r'\{"level":"(warn|error)","event":"(wl_|x_event)', x) for x in got.splitlines()), "tohum %d: %r" % (seed, got[-1500:]))
        check(r.session() is not None, "tohum %d: oturum kaydedilmedi" % seed)
        r.close()


def add_fuzz(k):
    def f(ctx):
        fuzz(ctx, range(k * 6, k * 6 + 6))
    f.__name__ = "fuzz_%d" % k
    SCENARIOS.append(f)


for _k in range(5):
    add_fuzz(_k)


# --- Acilis hatalari ---
@scenario
def no_socket(ctx):
    # wl_connect: no_socket_path, connect_failed, socket_failed
    r = Run(ctx, listen=False, env={"XDG_RUNTIME_DIR": None})
    r.wait(rc=1, saved=False, lines=[no_open("wl_connect", "no_socket_path")])
    r = Run(ctx, listen=False, env={"WAYLAND_DISPLAY": "/" + "x" * 200})
    r.wait(rc=1, saved=False, lines=[no_open("wl_connect", "no_socket_path")])
    r = Run(ctx, listen=False)
    r.wait(rc=1, saved=False, lines=[no_open("wl_connect", "connect_failed")])
    if ctx["shim"]:
        r = Run(ctx, plain=True, listen=False, preload=ctx["shim"])
        r.wait(rc=1, saved=False, lines=[no_open("wl_connect", "socket_failed")])


@scenario
def socket_names(ctx):
    r = Run(ctx)
    r.close()
    for env in ({"WAYLAND_DISPLAY": "MUTLAK"}, {"WAYLAND_DISPLAY": None}):
        r = Run(ctx, listen=False)
        r.close()
        d = r.dir
        name = "wayland-0" if env["WAYLAND_DISPLAY"] is None else "baska"
        c = Compositor(os.path.join(d, name), node=ctx["node"])
        e = {"WAYLAND_DISPLAY": None if env["WAYLAND_DISPLAY"] is None else "/proc/self/cwd/" + name}
        q = Run(ctx, listen=False, env=e, cwd=d)
        q.c = c
        c.ready()
        c.ev(c.one["xdg_toplevel"], "close")
        q.wait()
        q.close()


@scenario
def silent_registry(ctx):
    # wl_connect/no_globals
    r = Run(ctx, answer=False)
    r.c.accept()
    r.wait(rc=1, saved=False, lines=[no_open("wl_connect", "no_globals")])


@scenario
def silent_configure(ctx):
    # wl_connect/no_configure
    r = Run(ctx, configure=False)
    r.c.accept()
    r.wait(rc=1, saved=False, lines=[no_open("wl_connect", "no_configure")])


@scenario
def dropped_in_handshake(ctx):
    r = Run(ctx)
    r.c.accept()
    r.c.c.close()
    r.p.wait(15)
    got = open(r.errpath).read().splitlines()
    check(r.p.returncode == 1 and len(got) == 2 and got[1] == no_open("wl_connect", "no_globals"), "rc=%s %r" % (r.p.returncode, got))


# --- Bellek ---
@cpu_only
def no_shared_memory(ctx):
    # wl_buffer/shared_memory: buyuk pencere ayrilamaz, eski goruntu kalir, kuculunce toparlanir
    r = opened(ctx, limits=[(resource.RLIMIT_FSIZE, 1000 * 600 * 4)])
    c = r.c
    a = c.screen
    c.stroke(200, 200, 12, 8)
    check(c.screen != a, "vurus gorunmuyor")
    b = c.screen
    c.send_configure(1200, 800)
    c.spin(0.5)
    check(c.screen[:2] == (1000, 600), "sinir asildi: %s" % (c.screen[:2],))
    c.send_configure(1000, 600)
    c.settle(6)
    check(c.screen == b, "eski boyda goruntu geri gelmedi")
    r.quit(lines=[line("warn", "wl_buffer", "failed", "shared_memory", "keep_old_frame")])


@cpu_only
def no_cursor_memory(ctx):
    # wl_buffer/cursor_image: 10000 bayt sinirda imlec de ekran da ayrilamaz; program kapanmaz, kapat istegini isler
    r = Run(ctx, limits=[(resource.RLIMIT_FSIZE, 10000)])
    c = r.c
    c.accept()
    c.until(lambda: c.one.get("xdg_toplevel") and c.configs, "pencere acilmadi")
    c.spin(0.5)
    check(c.commits == 0, "bellek yokken kare geldi")
    c.ev(c.one["xdg_toplevel"], "close")
    r.wait(lines=[line("warn", "wl_buffer", "failed", "cursor_image", "compositor_cursor"),
                  line("warn", "wl_buffer", "failed", "shared_memory", "keep_old_frame")])


# --- Ekran karti (--gpu) ---
def refused(ctx, lines, **kw):
    r = Run(ctx, **kw)
    r.c.accept()
    r.wait(rc=1, saved=False, lines=lines)
    r.close()


@gpu_only
def gpu_no_dmabuf(ctx):
    for ver in (0, 3):
        refused(ctx, [no_open("wl_gpu", "no_dmabuf_feedback")], gpu_ver=ver)


@gpu_only
def gpu_no_cursor_memory(ctx):
    # imlec bellegi yok: pencere yine acilir ve cizilir
    r = opened(ctx, limits=[(resource.RLIMIT_FSIZE, 10000)], plain=True)
    a = r.c.screen
    r.c.stroke(200, 200, 12, 8)
    check(r.c.screen != a, "vurus gorunmuyor")
    r.quit(saved=None, lines=[line("warn", "wl_buffer", "failed", "cursor_image", "compositor_cursor")])


@gpu_only
def gpu_whole_frame(ctx):
    """Karenin SON cizilenleri (menu simgesinin uc cubugu) de kareye yetisir: glFinish takastan once gelmezse NVIDIA onlari yazmaz."""
    r = opened(ctx, plain=True)
    c = r.c
    for _ in range(5):
        w, _, px = c.screen
        bars = [min(px[(y * w + 942) * 4:(y * w + 942) * 4 + 3]) for y in (17, 22, 27)]
        check(min(bars) > 180, "menu cubuklari eksik: %s" % bars)
        n = c.commits
        c.until(lambda: c.commits > n, "yeni kare gelmedi")
    r.quit()


@gpu_only
def gpu_bad_feedback(ctx):
    node = os.stat(ctx["node"]).st_rdev

    def feed(table=None, size=None, dev=struct.pack("<Q", node), idx=b"", done=True):
        def f(c, fb):
            tab = struct.pack("<IIQ", 0x34325258, 0, 0) if table is None else table
            fd = memfile_raw(tab)
            c.ev(fb, "format_table", len(tab) if size is None else size, fds=(fd,))
            os.close(fd)
            if dev is not None:
                c.ev(fb, "main_device", dev)
            c.ev(fb, "tranche_formats", idx)
            c.ev(fb, "tranche_done")
            if done:
                c.ev(fb, "done")
        return f
    row = struct.pack("<H", 0)
    fine = lambda why: [no_open("wl_gpu", why)]
    refused(ctx, fine("feedback_incomplete"), gpu=lambda c, fb: None)
    refused(ctx, fine("feedback_incomplete"), gpu=feed(idx=row, done=False))
    refused(ctx, fine("feedback_incomplete"), gpu=feed(idx=row, dev=None))
    refused(ctx, fine("device_not_opened"), gpu=feed(idx=row, dev=struct.pack("<Q", 0)))
    refused(ctx, fine("device_not_opened"), gpu=feed(idx=row, dev=b"\xff" * 8))
    refused(ctx, fine("window_surface_failed"), gpu=feed())                                    # hicbir kademe yok
    refused(ctx, fine("window_surface_failed"), gpu=feed(idx=struct.pack("<3H", 1, 9, 65535)))  # satirlar tablonun disinda
    refused(ctx, fine("window_surface_failed"), gpu=feed(idx=row, table=b""))
    refused(ctx, fine("window_surface_failed"), gpu=feed(idx=row, size=65536))                  # dosya bildirilenden kisa
    refused(ctx, fine("window_surface_failed"), gpu=feed(idx=row, table=b"", size=16))
    refused(ctx, fine("window_surface_failed"), gpu=feed(idx=row, table=b"\x58\x52\x32"))        # yarim satir
    refused(ctx, fine("window_surface_failed"), gpu=feed(idx=row, table=struct.pack("<IIQ", 0x34325241, 0, 0)))   # baska bicim
    r = opened(ctx, gpu=feed(idx=b"\0\0\0"))                                                   # tek baytlik artik satir atlanir
    r.quit()
    refused(ctx, [lost("malformed_message")] + fine("feedback_incomplete"), gpu=feed(idx=row, dev=b"\1\2\3\4"))


@gpu_only
def gpu_failed_import(ctx):
    r = opened(ctx)
    c = r.c
    c.import_fail = c.imports + 2
    c.move(200, 200)
    c.button(True)
    c.move(260, 260)
    r.wait(lines=[line("error", "wl_gpu", "failed", "buffer_import_failed", "save_and_quit")])


@gpu_only
def gpu_too_large(ctx):
    """Kartin ayiramadigi boy: eski goruntu kalir, bir kez bildirilir, kuculunce toparlanir."""
    r = opened(ctx)
    c = r.c
    c.stroke(200, 200, 12, 8)
    b = c.screen
    c.send_configure(40000, 300)
    c.spin(0.6)
    check(c.screen[:2] == (1000, 600), "beklenmeyen boy %s" % (c.screen[:2],))
    c.send_configure(1000, 600)
    c.settle(6)
    check(c.screen == b, "eski boyda goruntu geri gelmedi")
    # Surucu bellegi yuzey acilirken (gpu_surface) ya da ilk takasta (gpu_frame_export; Mesa) ister.
    r.quit(any_of=[line("warn", "wl_buffer", "failed", why, "keep_old_frame") for why in ("gpu_surface", "gpu_frame_export")])


@gpu_only
def gpu_driver_layout(ctx):
    """Bilesimci yalniz DRM_FORMAT_MOD_INVALID bildirir: duzeni surucu secer; secemeyen surucuyle acilis tipli hatayla biter."""
    r = Run(ctx, mods=(MOD_INVALID,))
    c = r.c
    c.accept()
    try:
        c.until(lambda: c.imports >= 1, "kare gelmedi")
    except Gone:
        r.wait(rc=1, saved=False, lines=[no_open("wl_gpu", "window_surface_failed")])
        return
    c.ev(c.one["xdg_toplevel"], "close")
    r.wait()


@gpu_only
def gpu_faults(ctx):
    """EGL/GBM cagrisi basarisiz olur: acilista tipli ret, calisirken eski goruntu; her yolda kapanis temiz."""
    if not ctx["gpu_shim"]:
        return
    def go(fault):
        return Run(ctx, plain=True, preload=ctx["gpu_shim"], env={"GPU_FAULT": fault})
    for fault, why in (("gbm_create_device", "device_not_opened"), ("eglInitialize", "egl_display_failed"),
                       ("eglCreateContext", "gl_context_failed"), ("eglCreatePlatformWindowSurface", "window_surface_failed"),
                       ("eglMakeCurrent", "window_surface_failed")):
        r = go(fault)
        r.c.accept()
        r.wait(rc=1, saved=False, lines=[no_open("wl_gpu", why)])
        r.close()
    lost_frame = [line("warn", "wl_buffer", "failed", "gpu_frame_export", "keep_old_frame")]
    for fault in ("eglSwapBuffers:5", "gbm_surface_lock_front_buffer:5", "gbm_bo_get_fd:5", "gbm_bo_get_plane_count:5"):
        r = go(fault)
        c = r.c
        c.ready()
        # Bozulan kare sureyle degil satiriyla beklenir: yogun makinede sabit bir bekleme 5. kareden once biter.
        c.until(lambda: os.path.getsize(r.errpath) > 0, "%s: hata satiri gelmedi" % fault)
        c.spin(0.4)
        check(c.commits == 4, "%s: %d kare" % (fault, c.commits))
        c.ev(c.one["xdg_toplevel"], "close")
        r.wait(lines=lost_frame)
        r.close()
    for fault in ("eglCreatePlatformWindowSurface:2", "eglMakeCurrent:2"):      # yalniz boyutlandirma basarisiz
        r = go(fault)
        c = r.c
        c.ready()
        for size in ((1200, 700), (1100, 650)):
            c.send_configure(*size)
            c.spin(0.2)
            check(c.screen[:2] == (1000, 600), "%s: boy %s" % (fault, c.screen[:2]))
        n = c.commits
        c.until(lambda: c.commits > n, "eski yuzeyden kare gelmedi")
        c.ev(c.one["xdg_toplevel"], "close")
        r.wait(lines=[line("warn", "wl_buffer", "failed", "gpu_surface", "keep_old_frame")])
        r.close()
    r = go("eglReleaseCurrent")                                                # kapanista baglam birakilamaz: hicbir sey yikilmaz
    r.c.ready()
    r.c.ev(r.c.one["xdg_toplevel"], "close")
    r.wait()


def run_one(args):
    k, ctx = args
    f = SCENARIOS[k]
    t = time.monotonic()
    ctx = dict(ctx, work=tempfile.mkdtemp(prefix=f.__name__ + ".", dir=ctx["work"]))
    made = []
    init = Run.__init__

    def track(self, *a, **kw):
        made.append(self)
        init(self, *a, **kw)
    Run.__init__ = track
    try:
        f(ctx)
        res = None
    except (Fail, Timeout, Gone, AssertionError, OSError, KeyError) as e:
        last = made[-1] if made else None
        more = ""
        if last is not None and getattr(last, "c", None) is not None:
            more = " protokol=%s" % last.c.errors[:3]
        if last is not None and os.path.exists(getattr(last, "errpath", "")):
            more += " stderr=%r" % open(last.errpath, errors="replace").read()[-600:]
        res = "%s: %s%s" % (type(e).__name__, e, more)
    finally:
        Run.__init__ = init
        for r in made:
            if hasattr(r, "p"):
                r.close()
    return f.__name__, res, time.monotonic() - t


def has_interp(path):
    """ELF64 program basliklarinda PT_INTERP (3) var mi."""
    b = open(path, "rb").read(65536)
    off, size, n = struct.unpack_from("<Q", b, 32)[0], *struct.unpack_from("<HH", b, 54)
    return any(struct.unpack_from("<I", b, off + k * size)[0] == 3 for k in range(n))


def main(argv):
    only, jobs, node, pos = None, min(8, os.cpu_count() or 1), None, []
    it = iter(argv)
    for a in it:
        if a == "--only":
            only = re.compile(next(it))
        elif a == "--jobs":
            jobs = int(next(it))
        elif a == "--gpu":
            node = next(it)
            if not os.access(node, os.R_OK | os.W_OK):
                sys.exit("tests/wayland/e2e.py: %s acilamiyor" % node)
        else:
            pos.append(os.path.abspath(a))
    if not pos or not all(os.access(p, os.X_OK) for p in pos):
        sys.exit("kullanim: tests/wayland/e2e.py <ikili> [<asan-ikili>] [--only regex] [--jobs N]")
    work = tempfile.mkdtemp(prefix="mp-wl.")
    try:
        # Statik ikilinin yorumlayicisi yoktur: LD_PRELOAD ona islemez.
        shim = os.path.join(work, "shim.so") if has_interp(pos[0]) else None
        if shim:
            subprocess.run([os.environ.get("CC", "clang"), "-shared", "-fPIC", "-o", shim, os.path.join(ROOT, "tests/wayland/fault_shim.c")],
                           check=True)
        else:
            print("ATLANDI socket_failed ve keymap_size_unknown: ikili statik, LD_PRELOAD calismaz")
        gpu = os.path.join(work, "gpu_shim.so") if shim and node else None
        if gpu:
            subprocess.run([os.environ.get("CC", "clang"), "-shared", "-fPIC", "-o", gpu, os.path.join(ROOT, "tests/wayland/gpu_shim.c")],
                           check=True)
        ctx = {"bin": pos[0], "asan": pos[-1], "work": work, "shim": shim, "gpu_shim": gpu, "node": node}
        side = "gpu" if node else "cpu"
        ks = [k for k, f in enumerate(SCENARIOS) if getattr(f, "only", side) == side and (only is None or only.search(f.__name__))]
        fail = 0
        with concurrent.futures.ProcessPoolExecutor(jobs) as ex:
            for name, res, sec in ex.map(run_one, [(k, ctx) for k in ks]):
                fail += res is not None
                print("%s %-24s %5.1f sn%s" % ("FAIL" if res else "ok  ", name, sec, "  " + res if res else ""), flush=True)
        print("wayland uctan uca: senaryo=%d fail=%d" % (len(ks), fail))
        return 1 if fail or not ks else 0
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
