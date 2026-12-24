#!/usr/bin/env python3
"""Butun program wine'da: Windows .exe'leri ile Linux X11 + CPU ikilisi ayni girdiyi alir, ekranlari ve dosyalari karsilastirilir.

Kullanim (nix-shell windows.nix icinde):
  python3 tests/windows/e2e.py CPU_EXE [DX_EXE] --linux LINUX_X11_CPU [--linux-gl LINUX_X11_GL] [--dxvk ICD]... [--dx-esik N]
                               [--only REGEX] [--jobs N] [--keep]
  python3 tests/windows/e2e.py --linux LINUX_X11_CPU            yalniz Linux (surucunun kendi denetimi: iki kosu birbiriyle ayni mi)
  CPU_EXE   MINEPAINT_BACKEND=cpu: ekran Linux'unkiyle PIKSEL PIKSEL aynidir.
  DX_EXE    MINEPAINT_BACKEND=dx, wine'in kendi Direct3D'siyle; ornegi --linux-gl ikilisidir (MINEPAINT_BACKEND=gl, yazilim cizimi;
            verilmezse DX_EXE kosulamaz). CPU cizimi ornek olamaz: ekran karti kural geregi cerceveleri bir piksel oteye koyar ve GL de
            CPU'dan ayni yerlerde ayrilir. Kanal farki en cok --dx-esik (varsayilan DX_ESIK, gercek kartta DX_ESIK_KART); en buyuk fark ve farkli piksel sayisi
            raporlanir.
  --dxvk    DX_EXE bir kez de dxvk ile kosar; ICD: /run/opengl-driver/share/vulkan/icd.d altinda ad oneki ya da .json yolu.

Her senaryo once Linux'ta kosar ve kayit birakir (ekran goruntuleri, oturum dosyasi, gunluk satirlari, cikis kodu), sonra ayni
islev Windows ikilisini surer ve her kaydin ayni olmasini bekler. Girdi zamana bagli degildir: Linux'ta ekranin durulmasi, wine'da
beklenen goruntunun gelmesi beklenir (gelmezse durulan goruntunun farki raporlanir).

Vuruslar: firca motoru gercek zamana baglidir (yumusatma, hiz, bekleme tiki). Piksel piksel karsilastirilan vuruslar yumusatmasiz ve
hizdan bagimsiz fircalarla tek dogru parcasidir (LINE); serbest vurusta yalniz ayni kosunun icindeki iddialar denetlenir
(gorunur, geri alinca eskisi, yineleyince ayni).

Yalitma: her kosu kendi Xvfb'sinde, kendi gecici HOME / WINEPREFIX'indedir; yalniz baslatilan surecler kapatilir.
"""
import argparse
import concurrent.futures
import ctypes
import glob
import multiprocessing
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import traceback

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wine  # noqa: E402
from wine import Fail, check  # noqa: E402
from xclient import ButtonLeft, ButtonMiddle, ButtonRight, WheelDown, WheelUp  # noqa: E402

# Direct3D ile OpenGL cizimi arasinda izin verilen kanal farki. Renk gecisinde yuvarlama 1 birim ayrilir.
DX_ESIK = 2
# Ayni esik gercek ekran kartinda (--dxvk nvidia, radeon): ornek yazilim cizimidir, kart yarim saydam kenarlari baska yuvarlar.
# Ayni kartta OpenGL ile Direct3D'yi gfx_run.sh (GFX_DRM) karsilastirir.
DX_ESIK_KART = 8
# Esigi asan piksel yalniz tek tuk olabilir: cerceve cizgisinin son pikselini iki kart kurali farkli sayar (kose pikselleri).
DX_KUME = 2
DX_NOKTA = 400
SCREEN = (1500, 1100)
TITLE = "MinePaint"
LIMIT = 150         # bir senaryonun (bir ikilide) en uzun suresi, sn
ICD_DIR = "/run/opengl-driver/share/vulkan/icd.d"

SCENES = {}


def scene(**opt):
    def add(f):
        SCENES[f.__name__] = (f, opt)
        return f
    return add


# ---------------------------------------------------------------------------------------------------------------- kosucu
class Variant:
    """kind: linux | linux-gl | cpu | dx | dxvk. base: kaydi, sonraki ikililerin ornegidir."""

    def __init__(self, kind, binary, icd=None, esik=0, base=False):
        self.kind, self.binary, self.icd, self.esik, self.base = kind, binary, icd, esik, base
        self.name = kind if icd is None else "dxvk(%s)" % os.path.basename(icd).split("_icd")[0]
        self.wine = not kind.startswith("linux")


class Side:
    """Bir ikilinin bir senaryodaki kosusu. ref None: kayit alinir; degilse her kayit onunla karsilastirilir."""

    def __init__(self, v, work, tmpl, ref):
        self.v, self.work, self.ref = v, work, ref
        self.rec, self.notes, self.bad = [], [], []
        # DX olcumu: en buyuk kanal farki, en cok farkli piksel, en cok esigi asan piksel, onlarin en buyuk kumesi
        self.big = self.count = self.over = self.lump = 0
        self.seen, self.verdict = None, False
        self.app = self.screen = self.err = None
        self.n_err = 0
        self.stub = None                # vekil DLL ile kosan program kopyasi
        self.f = 1.0
        os.makedirs(work)
        self.home = work + "/home"
        self.prefix = work + "/prefix"
        if v.wine:
            wine.copy_prefix(tmpl, self.prefix)
            self.conf_dir = self.appdata() + "/MinePaint"
            if v.kind == "dxvk":
                for d in ("d3d11.dll", "dxgi.dll"):
                    dst = self.prefix + "/drive_c/windows/system32/" + d
                    os.remove(dst)
                    shutil.copy(os.path.join(os.environ["MINEPAINT_DXVK"], d), dst)
        else:
            os.makedirs(self.home + "/.config")
            self.conf_dir = self.home + "/.config/minepaint"
        self.conf = self.conf_dir + "/session.conf"

    def appdata(self):
        d = [p for p in glob.glob(self.prefix + "/drive_c/users/*/AppData/Roaming") if "/Public/" not in p]
        check(len(d) == 1, "WINEPREFIX'te tek AppData/Roaming bekleniyordu: %s" % d)
        return d[0]

    # --- kayit ---
    def note(self, text):
        self.notes.append(text)

    def fail(self, text):
        self.bad.append(text)

    def record(self, name, kind, value, extra=None):
        k = len(self.rec)
        if self.ref is None:
            if kind == "img":
                path = "%s/%03d.img" % (self.work, k)
                with open(path, "wb") as fh:
                    fh.write(value)
                value = path
            self.rec.append((name, kind, value, extra))
            return None
        self.rec.append((name, kind, None, None))
        check(k < len(self.ref) and self.ref[k][:2] == (name, kind), "kayit sirasi Linux'unkinden farkli: %s" % name)
        return self.ref[k]

    def text(self, name, value):
        """Iki tarafta ayni olmasi gereken deger."""
        r = self.record(name, "text", value)
        if r is not None and r[2] != value:
            self.fail("%s: Linux %r, burada %r" % (name, r[2], value))

    # --- goruntu ---
    def box(self):
        a = self.screen.x.attr(self.win)
        check(a is not None, "pencere yok")
        return a[:4]

    def img(self):
        """Durulan goruntu (karsilastirilmaz)."""
        return self.screen.settle(self.box(), quiet=0.12, limit=20, turns=wine.Turns(self.app.pid))

    def near(self, a, b, w):
        """Ayni sayilir mi. CPU: bit bit. DX: kanal farki esigi asan pikseller yalniz tek tuk olabilir (bkz. DX_KUME)."""
        if a == b:
            return True
        if self.v.esik == 0 or len(a) != len(b):
            return False
        if self.seen != (a, b):         # duran ekran her yoklamada yeniden hesaplanmaz
            u = wine.unlike(a, b, self.v.esik)
            self.seen, self.verdict = (a, b), len(u) <= DX_NOKTA and wine.cluster(u, w) <= DX_KUME
        return self.verdict

    def same(self, name, moved=True):
        """Bu andaki ekran iki tarafta ayni. moved: adim ekrani degistirmis olmali (Linux'ta denetlenir; etkisiz adim hatadir)."""
        box = self.box()
        if self.ref is None:
            prev = self.last
            got = self.screen.settle(box, quiet=0.12, limit=15, need=(lambda g: g != prev) if moved else None, turns=wine.Turns(self.app.pid))
            if moved:
                check(got != prev, "%s: ekran degismedi" % name)
            self.record(name, "img", got, box[2:])
        else:
            r = self.record(name, "img", None)
            if r[3] != box[2:]:
                self.fail("%s: pencere boyu Linux %s, burada %s" % (name, r[3], box[2:]))
                return self.img()
            with open(r[2], "rb") as fh:
                want = fh.read()
            # Ilk farklardan sonra beklemek bosuna: hatali kosu da kisa surer.
            got = self.screen.settle(box, quiet=0.06, limit=8 if len(self.bad) < 2 else 1.5, need=lambda g: self.near(g, want, box[2]))
            n, big, first = wine.diff(got, want)
            over = wine.unlike(got, want, self.v.esik) if n else {}
            lump = wine.cluster(over, box[2])
            self.big, self.count = max(self.big, big), max(self.count, n)
            self.over, self.lump = max(self.over, len(over)), max(self.lump, lump)
            if not self.near(got, want, box[2]):
                self.fail("%s: %d piksel farkli, en buyuk kanal farki %d, ilki (%d, %d)%s" % (
                    name, n, big, first % box[2], first // box[2],
                    "; esigi asan %d, en buyuk kume %d" % (len(over), lump) if self.v.esik else ""))
                wine.png("%s/fark_%02d_burada.png" % (self.work, len(self.rec)), box[2], box[3], got)
                wine.png("%s/fark_%02d_linux.png" % (self.work, len(self.rec)), box[2], box[3], want)
        self.last = got
        return got

    # --- yasam dongusu ---
    def env(self):
        if not self.v.wine:
            e = dict(os.environ, DISPLAY=self.screen.name, HOME=self.home, LIBGL_ALWAYS_SOFTWARE="1")
            e.pop("WAYLAND_DISPLAY", None)
            return e
        e = wine.wine_env(self.prefix, self.screen.name)
        # wine'in Direct3D'si OpenGL ustundedir: Xvfb'de ekran karti yoktur, yazilim cizimi acikca secilir (yoksa Mesa stderr'e yazar).
        e.update(LIBGL_ALWAYS_SOFTWARE="1")
        if self.v.kind == "dxvk":
            e.update(WINEDLLOVERRIDES="mscoree,mshtml=;d3d11,dxgi=n", VK_ICD_FILENAMES=self.v.icd, VK_DRIVER_FILES=self.v.icd,
                     DXVK_LOG_LEVEL="none", DXVK_STATE_CACHE="0",
                     # Xvfb'de DRI3 yoktur: Mesa'nin AMD/Intel surucusu kareyi ancak yazilimla sunar (cizim yine kartta).
                     MESA_VK_WSI_DEBUG="sw")
        if self.stub:
            e.update(WINEDLLOVERRIDES="mscoree,mshtml=;d3d11=n,b")
        return e

    def open(self, w=1000, h=600, dpi=96):
        """Program baslar, pencere (0, 0)'da w x h MANTIKSAL boydadir ve odak ondadir."""
        self.f = dpi / 96.0
        if self.screen is None:
            self.screen = wine.Screen(self.work, SCREEN[0], SCREEN[1], dpi)
            self.screen.x.move(SCREEN[0] - 1, SCREEN[1] - 1)
            if self.v.wine and dpi != 96:
                wine.reg(self.prefix, "HKCU\\Control Panel\\Desktop", "LogPixels", "REG_DWORD", str(dpi))
        self.err = open(self.work + "/stderr%d" % self.n_err, "wb+")
        self.n_err += 1
        argv = [os.environ["MINEPAINT_WINE"], self.stub or self.v.binary] if self.v.wine else [self.v.binary]
        self.app = subprocess.Popen(argv, env=self.env(), stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=self.err, cwd=self.work)
        end = time.monotonic() + (60 if self.v.wine else 10)
        while True:
            self.win = self.screen.x.find(TITLE)
            if self.win is not None:
                break
            check(self.app.poll() is None, "program pencere acmadan cikti: rc=%s, stderr %s" % (self.app.poll(), self.stderr()[:3]))
            check(time.monotonic() < end, "pencere gelmedi")
            time.sleep(0.02)
        self.first = self.box()[2:]
        # Pencere yoneticisinin ilk isi. Bu ozellik yokken wine disaridan gelen boyutu yok sayar (Windows tarafi eski boyda kalir).
        self.screen.x.set_state(self.win, False)
        self.size(w, h)
        self.screen.x.focus(self.win)
        self.last = None
        self.img()

    def wait_box(self, box):
        end = time.monotonic() + 5
        while self.box() != box:
            check(time.monotonic() < end, "pencere %s olmadi: %s" % (box, self.box()))
            time.sleep(0.01)

    def px(self, v):
        return int(v * self.f)

    def size(self, w, h, wait=True):
        self.screen.x.place(self.win, 0, 0, self.px(w), self.px(h))
        if wait:
            self.wait_box((0, 0, self.px(w), self.px(h)))
            self.wait_drawn()

    def wait_drawn(self):
        """Program yeni boyu gormus olmali: buyuyen alan cizilene dek (alt satir ve sag sutun) siyahtir. Beklenmezse yuklu makinede wine
        boyutu tiklamadan SONRA uygular; eski boyun disina dusen tiklama pencereye hic gitmez."""
        x, y, w, h = self.box()
        end = time.monotonic() + 20
        while not (any(self.screen.crop(x, y + h - 1, w, 1)) and any(self.screen.crop(x + w - 1, y, 1, h))):
            check(time.monotonic() < end, "pencerenin yeni boyu cizilmedi")
            time.sleep(0.02)

    def ended(self, rc=0):
        """Program kendisi cikmis olmali."""
        try:
            got = self.app.wait(20)
        except subprocess.TimeoutExpired:
            raise Fail("program 20 sn'de cikmadi")
        if self.v.wine and got == -signal.SIGKILL:
            # Biz oldurmedik (sure asimi yukarida duser): wineserver, programi bitirdikten sonra ~1 sn'de kapanmayan sureci KILL ile
            # kapatir (yuklu makinede; strace ile goruldu). Windows'un cikis kodu o kosuda okunamaz: not edilir, hata sayilmaz.
            self.note("cikis kodu okunamadi: wineserver sureci KILL ile kapatti")
            self.app = None
            return
        check(got == rc, "cikis kodu %s (beklenen %d), stderr %s" % (got, rc, self.stderr()[:3]))
        self.app = None

    def stand_in(self, src, dll):
        """Program, yanindaki vekil DLL ile kosar (wine once programin klasorune bakar)."""
        d = self.work + "/vekil"
        os.makedirs(d)
        wine.build_dll(src, d + "/" + dll)
        self.stub = shutil.copy(self.v.binary, d + "/minepaint.exe")

    def quit(self, log=False):
        """Escape ile kapanis; stderr bos (log: satirlar iki tarafta ayni)."""
        self.key("Escape")
        self.ended()
        self.logs(log)

    def logs(self, any_line=False):
        lines = self.stderr()
        if any_line:
            self.text("stderr", lines)
        else:
            check(not lines, "stderr bos degil: %s" % lines[:4])

    def stderr(self):
        self.err.seek(0)
        return self.err.read().decode(errors="replace").replace("\r", "").splitlines()

    def session(self):
        check(os.path.exists(self.conf), "oturum dosyasi yazilmadi: %s" % self.conf)
        check(sorted(os.listdir(self.conf_dir)) == ["session.conf"], "oturum klasorunde artik: %s" % os.listdir(self.conf_dir))
        with open(self.conf, "rb") as fh:
            return fh.read()

    def write_session(self, data):
        os.makedirs(self.conf_dir, exist_ok=True)
        with open(self.conf, "wb") as fh:
            fh.write(data)

    def close(self):
        if self.app is not None:
            wine.stop(self.app, 1)
        if self.v.wine:
            wine.kill_prefix(self.prefix)
        if self.screen is not None:
            self.screen.close()
        if self.err is not None:
            self.err.close()

    # --- girdi (mantiksal nokta) ---
    def move(self, x, y):
        self.screen.x.move(self.px(x), self.px(y))

    def button(self, b, down):
        self.screen.x.button(b, down)

    def click(self, x, y, b=ButtonLeft):
        def go():
            self.move(x, y)
            self.button(b, True)
            self.button(b, False)
        self.screen.x.together(go)

    def drag(self, b, *pts, gap=0.0):
        self.move(*pts[0])
        self.button(b, True)
        for p in pts[1:]:
            time.sleep(gap)
            self.move(*p)
        time.sleep(gap)
        self.button(b, False)

    def wheel(self, x, y, n):
        self.move(x, y)
        for _ in range(abs(n)):
            b = WheelDown if n > 0 else WheelUp
            self.button(b, True)
            self.button(b, False)

    def key(self, *names):
        """Son tus basilip birakilir, oncekiler degistiricidir."""
        for k in names:
            self.screen.x.key(k, True)
        for k in reversed(names):
            self.screen.x.key(k, False)

    # --- ortak adimlar ---
    def brush(self, which=0):
        """Vurusu zamandan bagimsiz firca (1000 x 900 pencerede; dock sagda) ve YUMUSATMA = 0. Secim olculdu: basma, hareket ve birakma
        arasi 0, 4, 12 ve 22 ms iken goruntu bit bit ayni (oteki fircalarin bir bolumu hiza bakar)."""
        if which == 0:
            self.click(900, 580)        # Deevad
            self.click(850, 700)
        else:
            self.click(845, 580)        # Klasik
            self.click(790, 705)
        self.click(770, 422)
        self.img()

    def line(self, x0, y0, x1, y1, b=ButtonLeft):
        self.screen.x.together(lambda: self.drag(b, (x0, y0), (x1, y1)))


# ------------------------------------------------------------------------------------------------------------ senaryolar
@scene()
def acilis_ve_escape(s):
    s.open()
    s.same("acilis")
    s.text("ilk pencere boyu", s.first)
    s.quit()
    s.text("varsayilan oturum dosyasi", s.session())


@scene()
def kapatma_dugmesi(s):
    s.open(1000, 900)
    s.brush()
    s.line(100, 100, 400, 200)
    s.same("vurus")
    s.screen.x.ask_close(s.win)
    s.ended()
    s.logs()
    s.text("oturum dosyasi", s.session())


@scene()
def cizim_ve_silgi(s):
    s.open(1000, 900)
    a = s.same("bos tuval")
    s.brush(0)
    s.line(150, 150, 600, 400)
    s.same("deevad")
    s.click(943, 65)
    s.line(600, 150, 150, 500)
    s.same("kirmizi")
    s.brush(1)
    s.line(100, 300, 700, 310)
    s.same("klasik")
    s.line(120, 250, 650, 350, ButtonRight)
    s.same("silgi")
    s.line(20, 20, 20, 880)
    s.same("dikey, uc tile")
    s.line(-40, 600, 900, 650)
    b = s.same("pencere kenarindan dock altina")
    check(a != b, "cizim gorunmuyor")
    s.quit()


@scene()
def serbest_vurus(s):
    """Varsayilan firca (yumusatmali): zamanli hareketlerde yalniz ayni kosunun iddialari."""
    s.open()
    s.drag(ButtonLeft, (100, 100), (650, 100), (650, 500), (100, 500), (100, 100), gap=0.05)
    one = s.img()
    check(one != s.last, "vurus gorunmuyor")
    s.drag(ButtonLeft, (150, 300), (300, 200), (450, 400), (600, 300), gap=0.02)
    two = s.img()
    check(two != one, "ikinci vurus gorunmuyor")
    s.key("Control_L", "z")
    check(s.img() == one, "geri al ikinci vurustan oncesini vermedi")
    s.key("Control_L", "Shift_L", "z")
    check(s.img() == two, "yinele ikinci vurusu vermedi")
    s.key("Control_L", "z")
    s.key("Control_L", "z")
    s.same("iki geri al: bos tuval", moved=False)
    s.quit()


@scene()
def geri_al_yinele(s):
    s.open(1000, 900)
    s.brush()
    shots = [s.same("bos")]
    for k in range(4):
        s.line(100 + 40 * k, 100, 300 + 60 * k, 600 - 50 * k, ButtonRight if k == 2 else ButtonLeft)
        shots.append(s.same("vurus %d" % k))
    for k in (3, 2, 1, 0):
        s.key("Control_L", "z")
        check(s.near(s.same("geri al %d" % k), shots[k], 1000), "geri al %d: onceki goruntu degil" % k)
    s.key("Control_L", "z")
    s.same("geri alinacak sey yok", moved=False)
    for k in (1, 2, 3, 4):
        s.key("Control_L", "Shift_L", "z")
        check(s.near(s.same("yinele %d" % k), shots[k], 1000), "yinele %d: sonraki goruntu degil" % k)
    s.key("z")
    s.same("Control'suz z", moved=False)
    s.key("Control_L", "z")
    s.line(400, 700, 100, 650)
    s.same("yeni vurus")
    s.key("Control_L", "Shift_L", "z")
    s.same("yeni vurustan sonra yinele yok", moved=False)
    s.quit()


@scene()
def kaydirma_ve_yakinlastirma(s):
    s.open(1000, 900)
    s.brush()
    s.line(150, 150, 600, 400)
    s.same("vurus")
    s.drag(ButtonMiddle, (300, 300), (420, 180))
    s.same("orta tusla kaydirma")
    s.screen.x.key("space", True)
    s.drag(ButtonLeft, (400, 200), (350, 420))
    s.screen.x.key("space", False)
    s.same("bosluk + sol")
    s.wheel(320, 260, -3)
    s.same("yakinlastirma")
    s.line(100, 700, 600, 500)
    s.same("yakinken vurus")
    s.wheel(500, 500, 7)
    s.same("uzaklastirma")
    s.line(200, 200, 600, 250)
    s.same("uzakken vurus")
    s.key("Control_L", "z")
    s.same("uzakken geri al")
    s.quit()


@scene()
def kenar_cubugu(s):
    s.open(1000, 900)
    s.same("acilis")
    s.click(943, 65)
    s.same("renk ornegi")
    s.click(870, 123)
    s.same("ton")
    s.click(850, 180)
    s.same("renk alani")
    s.drag(ButtonLeft, (860, 286), (930, 286))
    s.same("boyut surgusu")
    s.click(800, 320)
    s.same("opaklik")
    s.click(830, 238)
    s.same("hex alani")
    s.key("1")
    s.same("hex yazma")
    s.key("BackSpace")
    s.same("hex silme")
    s.key("2")
    s.same("hex iki")
    s.key("Return")
    s.same("hex Enter")
    s.click(900, 580)
    s.same("firca grubu")
    s.wheel(870, 750, 2)
    s.same("liste tekerlegi")
    s.click(850, 700)
    s.same("firca secimi")
    s.click(945, 554)
    s.same("sifirla")
    s.click(975, 25)
    s.same("cubuk kapali")
    s.line(800, 200, 960, 500)
    check(s.img() != s.last, "cubuk kapaliyken yerine cizilemiyor")
    s.key("Control_L", "z")
    s.same("geri al", moved=False)
    s.click(975, 25)
    s.same("cubuk acik")
    s.quit()
    s.text("oturum dosyasi", s.session())


@scene()
def ayarlar_penceresi(s):
    s.open(600, 360)
    s.same("kucuk pencere")
    s.click(542, 22)
    s.same("ayarlar")
    s.click(426, 106)
    s.same("dock solda")
    s.click(106, 126)
    s.same("arka plan sayfasi")
    s.click(324, 193)
    s.same("arka plan rengi")
    s.key("Escape")
    s.same("Escape ayarlari kapatir")
    s.quit()
    s.text("oturum dosyasi", s.session())


@scene()
def boyutlandirma(s):
    s.open(1000, 900)
    s.brush()
    s.line(100, 100, 700, 500)
    s.same("vurus")
    for w, h in ((600, 360), (1200, 700), (601, 1001), (1400, 1000), (1000, 601)):
        s.size(w, h)
        s.same("%d x %d" % (w, h))
    for k in range(60):
        s.size(620 + k * 97 % 700, 380 + k * 61 % 600, wait=False)
    s.size(1000, 900)
    s.same("firtinadan sonra")
    s.line(100, 800, 600, 650)
    s.same("boyuttan sonra vurus")
    # Vurus surerken boyut degisir.
    s.move(200, 700)
    s.button(ButtonLeft, True)
    for k in range(10):
        s.size(900 + 10 * k, 800 + 7 * k, wait=False)
    s.button(ButtonLeft, False)
    s.size(1000, 900)
    s.img()
    s.quit()


@scene()
def odak_kaybi(s):
    s.open(1000, 900)
    s.brush()
    s.line(100, 100, 300, 200)
    s.same("vurus")
    # Bosluk basiliyken odak gider, tus baska pencerede birakilir: kaydirma kipi takili kalmamalidir.
    s.screen.x.key("space", True)
    s.screen.x.focus_other((SCREEN[0] - 30, SCREEN[1] - 30))
    s.screen.x.key("space", False)
    s.img()
    s.line(100, 400, 500, 450)
    s.same("tiklayarak donus: vurus cizer")
    s.screen.x.focus(s.win)
    # Vurus surerken odak gider: vurus orada biter; tus hala basiliyken gelen hareket cizmez.
    s.move(300, 600)
    s.button(ButtonLeft, True)
    s.move(420, 650)
    s.img()
    s.screen.x.focus_other((SCREEN[0] - 30, SCREEN[1] - 30))
    a = s.img()
    check(a != s.last, "vurus gorunmuyor")
    s.move(600, 300)
    s.move(150, 350)
    check(s.img() == a, "odak yokken basili hareket ciziyor")
    s.button(ButtonLeft, False)
    s.screen.x.focus(s.win)
    a = s.img()
    s.move(600, 300)
    s.move(200, 800)
    check(s.img() == a, "odak donunce basili olmayan fareyle ciziyor")
    # Control basiliyken odak gider: donuste yalin z geri almaz.
    s.screen.x.key("Control_L", True)
    s.screen.x.focus_other((SCREEN[0] - 30, SCREEN[1] - 30))
    s.screen.x.key("Control_L", False)
    s.screen.x.focus(s.win)
    s.img()
    s.key("z")
    check(s.img() == a, "odak donunce yalin z geri aldi")
    s.key("Control_L", "z")
    check(s.near(s.img(), s.last, 1000), "odak donunce klavye calismiyor")
    s.quit()


@scene()
def simge_durumu(s):
    s.open(1000, 900)
    s.brush()
    s.line(100, 100, 700, 300)
    s.same("vurus")
    s.screen.x.set_state(s.win, True)
    s.screen.settle((0, 0) + SCREEN, need=lambda g: not any(g))
    check(s.app.poll() is None, "simge durumunda program cikti")
    s.screen.x.set_state(s.win, False)
    s.wait_box((0, 0, 1000, 900))
    s.screen.x.focus(s.win)
    s.same("geri geldi", moved=False)
    s.line(100, 500, 700, 450)
    s.same("sonra vurus")
    s.quit()


@scene()
def oturum_kaydet_yukle(s):
    s.open(1000, 900)
    s.click(943, 65)
    s.drag(ButtonLeft, (860, 286), (900, 286))
    s.click(850, 200)
    s.click(790, 580)
    s.click(960, 700)
    s.click(942, 22)
    s.click(625, 376)
    s.key("Escape")
    s.same("ayarlar degisti", moved=False)
    s.quit()
    a = s.session()
    s.text("oturum dosyasi", a)
    s.open(1000, 900)
    s.same("yeniden acildi", moved=False)
    s.quit()
    check(s.session() == a, "ikinci kapanis dosyayi degistirdi")


@scene()
def bozuk_oturum(s):
    """Her ret satiri ve sonuc Linux'unkiyle ayni."""
    s.write_session(b"color 2.0 0.5 0.5\nopaque 50.0\nbu bir oturum satiri degil\nscroll -3\nswatch 99 0.1 0.1 0.1\n"
                    b"swatch 3 2.0 0.1 0.1\nactive_swatch 99\ngroup 99\nbrush -5\ndock 7\nbg 2.0 0.5 0.5\n\xff\xfe\x00\x01\n")
    s.open()
    s.same("varsayilanlar")
    s.quit(log=True)
    s.text("oturum dosyasi", s.session())


@scene()
def cok_uzun_oturum(s):
    """Okunmayan kismi olan dosya cikista degistirilmez. Windows satir sonu (CR LF) iki tarafta ayni yorumlanir."""
    data = b"bozuk\n" * 3 + b"scroll 0\n" * 4200
    s.write_session(data)
    s.open()
    s.quit(log=True)
    s.text("dosya", s.session() == data)
    s.write_session(b"color 0.5 0.25 0.125\r\ndock 0\r\n")
    s.open()
    s.same("CR LF")
    s.quit(log=True)
    s.text("oturum dosyasi", s.session())


@scene()
def salt_okunur_oturum(s):
    s.open()
    s.quit()
    a = s.session()
    os.chmod(s.conf_dir, 0o555)
    try:
        s.open()
        s.click(943, 65)
        s.img()
        s.quit(log=True)
    finally:
        os.chmod(s.conf_dir, 0o755)
    check(s.session() == a, "salt okunur klasordeki dosya degisti")


@scene()
def klasor_yerinde_dosya(s):
    """Ayar klasorunun yerinde bir dosya var: kayit olmaz, tek satir log, program calisir."""
    with open(s.conf_dir, "wb") as fh:
        fh.write(b"x")
    s.open()
    s.same("acilis")
    s.quit(log=True)
    check(os.path.isfile(s.conf_dir), "dosya yerinde degil")


def _scaled(s, dpi):
    s.open(700, 480, dpi)
    s.text("ilk pencere boyu", s.first)
    s.same("acilis")
    s.click(642, 22)
    s.same("ayarlar")
    s.key("Escape")
    s.same("ayarlar kapali")
    s.click(643, 65)
    s.same("renk ornegi")
    s.click(470, 422)
    s.img()
    s.drag(ButtonLeft, (560, 286), (600, 286))
    s.same("surgu")
    s.click(675, 25)
    s.same("cubuk kapali")
    s.quit()
    s.text("oturum dosyasi", s.session())


@scene()
def olcek_yuzde_100(s):
    _scaled(s, 96)


@scene()
def olcek_yuzde_150(s):
    _scaled(s, 144)


@scene()
def olcek_yuzde_200(s):
    _scaled(s, 192)


@scene()
def yogun_girdi(s):
    """Yuzlerce olay: cokme yok, stderr bos, kapanis temiz."""
    s.open(1000, 900)
    for k in range(25):
        x, y = 60 + k * 17 % 500, 60 + k * 29 % 700
        b = (ButtonLeft, ButtonRight, ButtonLeft, ButtonMiddle)[k % 4]
        s.drag(b, *[(x + i * (k % 7 + 3), y + i * (k % 5 - 2)) for i in range(25)])
        if k % 6 == 5:
            s.wheel(300, 300, 2 if k % 12 == 5 else -2)
        if k % 5 == 4:
            s.key("Control_L", "z")
    for k in range(12):
        s.click(780 + k * 23 % 200, 60 + k * 40)
    s.img()
    s.quit()
    s.session()


@scene()
def oturum_sorusu(s):
    """Windows oturumu kapanabilir diye sorar (WM_QUERYENDSESSION, oturum_sor.c) ve vazgecer: ayarlar program surerken yazilir, icerik ayni
    adimlardan sonra kapanan Linux surumununkiyle aynidir; program cizmeye devam eder. Linux'ta boyle bir soru yoktur."""
    s.open(1000, 900)
    s.click(943, 65)
    s.click(850, 200)
    s.line(150, 150, 600, 400)
    s.same("sorudan once")
    early = None
    if s.v.wine:
        check(not os.path.exists(s.conf), "oturum dosyasi sorudan once var")
        wine.build_dll("oturum_sor.c", s.work + "/oturum_sor.exe", exe=True)
        r = subprocess.run([os.environ["MINEPAINT_WINE"], s.work + "/oturum_sor.exe"], env=wine.wine_env(s.prefix, s.screen.name),
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=60)
        check(r.returncode == 0, "oturum sorusunun cevabi: %d" % r.returncode)
        end = time.monotonic() + 10
        while not os.path.exists(s.conf):
            check(time.monotonic() < end, "ayarlar sorudan sonra yazilmadi")
            time.sleep(0.02)
        check(s.app.poll() is None, "program soruyla kapandi")
        early = s.session()
    s.line(150, 500, 600, 700)
    s.same("sorudan sonra cizim surer")
    s.quit()
    last = s.session()
    check(early is None or early == last, "sorudaki kayit ile kapanistaki ayni degil")
    s.text("oturum dosyasi", last)


@scene()
def aygit_kaybi(s):
    """Direct3D: ekran karti aygiti kosarken gider (lost_d3d11.c). Program tek satir loglar, ayarlari kaydeder ve kendisi duzgun
    kapanir; oturum dosyasi, ayni adimlardan sonra Escape ile kapanan Linux surumununkiyle aynidir. Oteki ikililerde aygit yoktur."""
    dx = s.v.kind == "dx"
    if dx:
        s.stand_in("lost_d3d11.c", "d3d11.dll")
    s.open(1000, 900)
    s.click(943, 65)
    s.click(850, 200)
    s.line(150, 150, 600, 400)
    s.same("aygit varken")
    if dx:
        open(s.work + "/aygit_gitti", "w").close()
        s.ended()
        lines = s.stderr()
        check(len(lines) == 1 and '"event":"dx_device"' in lines[0] and '"reason":"device_lost"' in lines[0]
              and '"fallback":"app_closes"' in lines[0], "tek device_lost satiri bekleniyordu: %s" % lines[:4])
    else:
        s.quit()
    s.text("oturum dosyasi", s.session())


# --------------------------------------------------------------------------------------------------------------- surucu
def in_time(sec):
    def late(*_):
        raise Fail("zaman asimi (%d sn)" % sec)
    signal.signal(signal.SIGALRM, late)
    signal.alarm(sec)


def run_side(f, v, work, tmpl, ref):
    """(kayitlar, hatalar, notlar, sure)"""
    t, s = time.monotonic(), None
    try:
        in_time(LIMIT)
        s = Side(v, work, tmpl, ref)
        f(s)
        if ref is not None and len(s.rec) != len(ref):
            s.fail("kayit sayisi Linux %d, burada %d" % (len(ref), len(s.rec)))
    except (Fail, OSError, subprocess.SubprocessError) as e:
        if s is None:
            return [], ["%s: %s" % (type(e).__name__, e)], [], 0
        s.fail(str(e) or type(e).__name__)
        try:
            if s.screen is not None:
                wine.png(work + "/son_ekran.png", SCREEN[0], SCREEN[1], s.screen.crop(0, 0, *SCREEN))
        except (Fail, OSError, ValueError):
            pass
    except Exception:   # surucunun kendi hatasi: senaryo duser, kosu surer
        s.fail(traceback.format_exc())
    finally:
        signal.alarm(0)
        if s is not None:
            s.close()
    if v.esik:
        s.note("en buyuk kanal farki %d, en cok farkli piksel %d, esigi asan %d, en buyuk kume %d" % (s.big, s.count, s.over, s.lump))
    return s.rec, s.bad, s.notes, time.monotonic() - t


def run_scene(name, variants, work, tmpl):
    """Linux, sonra oteki ikililer. Dondurur: [(ikili, hatalar, notlar, sure, kayit sayisi)]"""
    ctypes.CDLL(None).prctl(1, signal.SIGTERM)     # PR_SET_PDEATHSIG: ana betik olurse bu surec de temizlenip cikar
    try:
        return name, run_variants(name, variants, work, tmpl)
    except SystemExit:      # TERM: senaryo kendini temizledi (run_side'in finally'si); havuz siradaki isi almasin
        os._exit(143)


def run_variants(name, variants, work, tmpl):
    f, out, ref = SCENES[name][0], [], None
    for k, v in enumerate(variants):
        if not v.base and ref is None:
            out.append((v.name, ["ornek kosu dustugu icin kosulmadi"], [], 0, 0))
            continue
        rec, bad, notes, sec = run_side(f, v, "%s/%s.%d.%s" % (work, name, k, v.kind), tmpl, None if v.base else ref)
        out.append((v.name, bad, notes, sec, len(rec)))
        if v.base:
            ref = None if bad else rec
    return out


def done_or_stop(jobs):
    """Biten isler. Kosu kesilirse (TERM, Ctrl+C) isciler de kesilir; her biri kendi Xvfb ve wine'ini kapatip cikar."""
    try:
        yield from concurrent.futures.as_completed(jobs)
    except BaseException:
        for p in multiprocessing.active_children():
            p.terminate()
        raise


def dx_esik(asked, icd):
    if asked is not None:
        return asked
    return DX_ESIK if icd is None or os.path.basename(icd).startswith("lvp_") else DX_ESIK_KART


def icd_path(s):
    if os.path.isfile(s):
        return os.path.abspath(s)
    d = sorted(glob.glob("%s/%s*.json" % (ICD_DIR, s)))
    d = [p for p in d if "i686" not in p]
    if not d:
        sys.exit("e2e: Vulkan surucusu yok: %s (%s)" % (s, ", ".join(sorted(os.listdir(ICD_DIR))) if os.path.isdir(ICD_DIR) else ICD_DIR))
    return d[0]


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("exe", nargs="*", metavar="CPU_EXE [DX_EXE]")
    ap.add_argument("--linux", required=True)
    ap.add_argument("--linux-gl", default=None)
    ap.add_argument("--dxvk", action="append", default=[], metavar="ICD")
    ap.add_argument("--dx-esik", type=int, default=None)
    ap.add_argument("--only", default="")
    ap.add_argument("--jobs", type=int, default=5)
    ap.add_argument("--keep", action="store_true")
    a = ap.parse_args(argv)
    if len(a.exe) > 2 or (a.dxvk and len(a.exe) < 2):
        ap.error("CPU_EXE [DX_EXE]; --dxvk DX_EXE ister")
    if a.dx_esik is not None and not 0 <= a.dx_esik <= 255:
        ap.error("--dx-esik 0..255")
    if (len(a.exe) == 2) != (a.linux_gl is not None):
        ap.error("DX_EXE ile --linux-gl birlikte verilir")
    for p in a.exe + [a.linux] + ([a.linux_gl] if a.linux_gl else []):
        if not os.path.isfile(p):
            ap.error("dosya yok: " + p)
    miss = wine.missing(bool(a.exe))
    if a.dxvk and not os.path.isdir(os.environ.get("MINEPAINT_DXVK", "")):
        miss.append("MINEPAINT_DXVK (nix-shell windows.nix)")
    if miss:
        print("windows e2e: ATLANDI: yok: %s" % ", ".join(miss))
        return 0
    exe = [os.path.abspath(p) for p in a.exe]
    lin = os.path.abspath(a.linux)
    variants = [Variant("linux", lin, base=True), Variant("cpu", exe[0]) if exe else Variant("linux", lin)]
    if len(exe) == 2:
        variants += [Variant("linux-gl", os.path.abspath(a.linux_gl), base=True), Variant("dx", exe[1], esik=dx_esik(a.dx_esik, None))]
        variants += [Variant("dxvk", exe[1], p, dx_esik(a.dx_esik, p)) for p in map(icd_path, a.dxvk)]
    names = [n for n in SCENES if re.search(a.only, n)]
    if not names:
        ap.error("--only hicbir senaryoya uymuyor: " + ", ".join(SCENES))
    work = tempfile.mkdtemp(prefix="mp-win.")
    t, total, fail = time.monotonic(), 0, 0
    try:
        tmpl = wine.make_template(work + "/tmpl") if exe else None
        with concurrent.futures.ProcessPoolExecutor(max(1, a.jobs)) as ex:
            jobs = [ex.submit(run_scene, n, variants, work, tmpl) for n in names]
            for j in done_or_stop(jobs):
                name, out = j.result()
                for vname, bad, notes, sec, n in out:
                    total += 1
                    fail += bool(bad)
                    print("%s %-26s %-14s %5.1f sn, %d kayit%s" % ("FAIL" if bad else "ok  ", name, vname, sec, n,
                                                                  "; " + "; ".join(notes) if notes else ""))
                    for b in bad[:6]:
                        print("       " + b)
                sys.stdout.flush()
    except wine.Fail as e:
        print("windows e2e: HATA: %s" % e)
        fail += 1
    finally:
        if a.keep:
            print("calisma dizini: " + work)
        else:
            shutil.rmtree(work, ignore_errors=True)
    print("windows e2e: total=%d fail=%d sure=%d sn" % (total, fail, time.monotonic() - t))
    return 1 if fail else 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except KeyboardInterrupt:
        sys.exit(130)
