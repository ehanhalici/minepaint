"""scripts/cflags.py: derleme listelerinin okuyucusu (TEK kaynak; scripts/cflags.sh ve CMakeLists.txt ayni dosyalari okur).

Arka uc eksenleri derleme zamaninda secilir ve birbirinden bagimsizdir:
  cizim    MINEPAINT_BACKEND=gl|cpu|dx     (varsayilan gl)   src/gfx_<cizim>
  pencere  MINEPAINT_WINDOW=x11|wl|win32   (varsayilan x11)  src/win_<pencere>; "wayland" adi da kabul edilir
  isletim sistemi  MINEPAINT_OS=posix|win  src/os_<ad>; pencere onu belirler (WINDOW_OS), verilirse ayni olmalidir
  yuzey    ikisinin birlesimi                             src/surf_<cizim>_<pencere>
Secilmeyen dizinler derlenmez; ortak birimler arka ucun durum tiplerini -IATS ile bulur (gfx_state.sats, win_state.sats,
surf_state.sats). Agacta yuzey dizini olmayan birlesim desteklenmez (combos). Windows birimlerinin C'si windows.nix
kabugunun baslik yollariyla derlenir (target_flags); tip denetimi her kabukta kosar."""
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
BACKENDS = ("gl", "cpu", "dx")
WINDOWS = ("x11", "wl", "win32")
WINDOW_ALIAS = {"wayland": "wl"}
OSES = ("posix", "win")
WINDOW_OS = {"x11": "posix", "wl": "posix", "win32": "win"}
BACKEND_OS = {"gl": "posix", "dx": "win"}   # cpu her yerde


def backend():
    b = os.environ.get("MINEPAINT_BACKEND", "gl")
    if b not in BACKENDS:
        raise SystemExit("HATA: MINEPAINT_BACKEND=%s (gl, cpu ya da dx olmali)" % b)
    return b


def window():
    w = os.environ.get("MINEPAINT_WINDOW", "x11")
    w = WINDOW_ALIAS.get(w, w)
    if w not in WINDOWS:
        raise SystemExit("HATA: MINEPAINT_WINDOW=%s (x11, wayland ya da win32 olmali)" % w)
    return w


def os_name():
    want = WINDOW_OS[window()]
    o = os.environ.get("MINEPAINT_OS", want)
    if o != want:
        raise SystemExit("HATA: MINEPAINT_OS=%s (MINEPAINT_WINDOW=%s icin %s olmali)" % (o, window(), want))
    return o


def combos(os_=None):
    """Agactaki (cizim, pencere) birlesimleri: yuzey dizini olanlar. os_ verilirse yalniz o isletim sistemininkiler."""
    return [(b, w) for w in WINDOWS for b in BACKENDS
            if os_ in (None, WINDOW_OS[w]) and os.path.isdir(os.path.join(ROOT, "src", "surf_%s_%s" % (b, w)))]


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


def unit_combo(rel):
    """Dosyayi cozmek icin bir birlesim: bagli oldugu eksenler, ortak eksende agactaki ilk birlesim (once gl, x11)."""
    b, w = unit_axes(rel)
    for cb, cw in combos():
        if b in (None, cb) and w in (None, cw):
            return cb, cw
    return b or "cpu", w or ("win32" if BACKEND_OS.get(b) == "win" else "x11")


def os_of(rel):
    """Dosyanin C'sinin derlenebildigi isletim sistemi; her yerde derlenen None."""
    if rel.startswith("src/os_"):
        return rel.split("/")[1][3:]
    b, w = unit_axes(rel)
    return WINDOW_OS[w] if w else BACKEND_OS.get(b)


def in_build(rel, b, w):
    """rel, (b, w) birlesimiyle derlenen uygulamanin parcasi mi?"""
    if rel.startswith("src/os_") and not rel.startswith("src/os_%s/" % WINDOW_OS[w]):
        return False
    ub, uw = unit_axes(rel)
    return ub in (None, b) and uw in (None, w)


def _flags(name):
    with open(os.path.join(ROOT, "cmake", name), encoding="utf-8") as fh:
        return [l.strip() for l in fh if l.strip() and not l.lstrip().startswith("#")]


WIN_ENV = ("MINEPAINT_WINCC", "MINEPAINT_WIN_RESOURCE_DIR", "MINEPAINT_MINGW_INCLUDE", "MINEPAINT_ATS_LLP64")


def toolchain_ready(os_):
    """Bu kabukta os_ hedefinin C'si derlenebilir mi? (Windows: nix-shell windows.nix)"""
    return os_ != "win" or all(os.environ.get(v) for v in WIN_ENV)


def cc():
    """Secili hedefin C derleyicisi."""
    if os_name() != "win":
        return "clang"
    if not toolchain_ready("win"):
        raise SystemExit("HATA: %s tanimli degil (nix-shell windows.nix icinde calistirin)" % ", ".join(WIN_ENV))
    return os.environ["MINEPAINT_WINCC"]


def target_flags():
    """Hedef secimi (cmake/windows.cmake ile ayni); yerel hedefte bos."""
    if os_name() != "win":
        return []
    cc()
    return ["--target=x86_64-w64-mingw32", "-resource-dir", os.environ["MINEPAINT_WIN_RESOURCE_DIR"], "-nostdlibinc",
            "-isystem", os.environ["MINEPAINT_MINGW_INCLUDE"], "-I", os.environ["MINEPAINT_ATS_LLP64"]]


def sysflags(*pairs):
    """Sistem basligi/ozellik makrosu bayraklari: ['-D_XOPEN_SOURCE=700', ..., '-include', 'math.h', ...]. Arguman yoksa
    secili birlesim; birden cok (cizim, pencere) verilirse birlesim kumesi (butun baglamalari tek birimde sinayan kapi)."""
    names = []
    for b, w in pairs or ((backend(), window()),):
        names += [n for n in ("c_sysflags_%s.txt" % b, "c_sysflags_%s.txt" % w, "c_sysflags_%s_%s.txt" % (b, w)) if n not in names]
    out = target_flags() + _flags("c_sysflags.txt") + _flags("c_sysflags_%s.txt" % os_name())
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
