"""scripts/cflags.py: derleme listelerinin okuyucusu (TEK kaynak; scripts/cflags.sh ve CMakeLists.txt ayni dosyalari okur).

Arka uc eksenleri derleme zamaninda secilir ve birbirinden bagimsizdir:
  cizim    MINEPAINT_BACKEND=gl|cpu     (varsayilan gl)   src/gfx_<cizim>
  pencere  MINEPAINT_WINDOW=x11|wl      (varsayilan x11)  src/win_<pencere>; "wayland" adi da kabul edilir
  isletim sistemi  MINEPAINT_OS=posix  (varsayilan ve bugun tek deger)  src/os_<ad>; butun pencere arka uclari POSIX ister
  yuzey    ikisinin birlesimi                             src/surf_<cizim>_<pencere>
Secilmeyen dizinler derlenmez; ortak birimler arka ucun durum tiplerini -IATS ile bulur (gfx_state.sats, win_state.sats,
surf_state.sats). Agacta yuzey dizini olmayan birlesim desteklenmez (combos)."""
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
BACKENDS = ("gl", "cpu")
WINDOWS = ("x11", "wl")
WINDOW_ALIAS = {"wayland": "wl"}
OSES = ("posix",)


def backend():
    b = os.environ.get("MINEPAINT_BACKEND", "gl")
    if b not in BACKENDS:
        raise SystemExit("HATA: MINEPAINT_BACKEND=%s (gl ya da cpu olmali)" % b)
    return b


def window():
    w = os.environ.get("MINEPAINT_WINDOW", "x11")
    w = WINDOW_ALIAS.get(w, w)
    if w not in WINDOWS:
        raise SystemExit("HATA: MINEPAINT_WINDOW=%s (x11 ya da wayland olmali)" % w)
    return w


def os_name():
    o = os.environ.get("MINEPAINT_OS", "posix")
    if o not in OSES:
        raise SystemExit("HATA: MINEPAINT_OS=%s (posix olmali)" % o)
    return o


def combos():
    """Agactaki (cizim, pencere) birlesimleri: yuzey dizini olanlar."""
    return [(b, w) for w in WINDOWS for b in BACKENDS if os.path.isdir(os.path.join(ROOT, "src", "surf_%s_%s" % (b, w)))]


def unit_axes(rel):
    """Dosyanin bagli oldugu (cizim, pencere); bagimsiz eksen None."""
    top = rel.split("/")[1] if rel.startswith(("src/", "tests/")) and rel.count("/") >= 2 else ""
    for b in BACKENDS:
        if top == "gfx_" + b:
            return b, None
        for w in WINDOWS:
            if top == "surf_%s_%s" % (b, w):
                return b, w
    for w in WINDOWS:
        if top == "win_" + w:
            return None, w
    return None, None


def in_build(rel, b, w):
    """rel, (b, w) birlesimiyle (ve secili isletim sistemiyle) derlenen uygulamanin parcasi mi?"""
    if rel.startswith("src/os_") and not rel.startswith("src/os_%s/" % os_name()):
        return False
    ub, uw = unit_axes(rel)
    return ub in (None, b) and uw in (None, w)


def _flags(name):
    with open(os.path.join(ROOT, "cmake", name), encoding="utf-8") as fh:
        return [l.strip() for l in fh if l.strip() and not l.lstrip().startswith("#")]


def sysflags(*pairs):
    """Sistem basligi/ozellik makrosu bayraklari: ['-D_XOPEN_SOURCE=700', ..., '-include', 'math.h', ...]. Arguman yoksa
    secili birlesim; birden cok (cizim, pencere) verilirse birlesim kumesi (butun baglamalari tek birimde sinayan kapi)."""
    names = []
    for b, w in pairs or ((backend(), window()),):
        names += [n for n in ("c_sysflags_%s.txt" % b, "c_sysflags_%s.txt" % w, "c_sysflags_%s_%s.txt" % (b, w)) if n not in names]
    out = _flags("c_sysflags.txt") + _flags("c_sysflags_%s.txt" % os_name())
    for n in names:
        out += _flags(n)
    return out


def ats_include_dirs(b=None, w=None):
    """Depo ici patsopt ice alma dizinleri (cmake/ATSCompile.cmake ile ayni sira)."""
    b, w = b or backend(), w or window()
    return ("src", "src/draw_engine", "src/gfx_" + b, "src/win_" + w, "src/surf_%s_%s" % (b, w))


def ats_flags(b=None, root=None, w=None):
    """patsopt -IATS bayraklari; root verilirse depo ici dizinler mutlak yazilir."""
    home = os.environ.get("PATSHOME")
    if not home:
        raise SystemExit("HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)")
    out = []
    for d in ats_include_dirs(b, w):
        out += ["-IATS", os.path.join(root, d) if root else d]
    return out + ["-IATS", home, "-IATS", os.path.join(home, "share")]
