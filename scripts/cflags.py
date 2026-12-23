"""scripts/cflags.py: derleme listelerinin okuyucusu (TEK kaynak; scripts/cflags.sh ve CMakeLists.txt ayni dosyalari okur).

Cizim arka ucu derleme zamaninda secilir (MINEPAINT_BACKEND=gl|cpu, varsayilan gl): src/gfx_<arka uc> disindaki arka uc
dizini derlenmez; ortak birimler arka ucun durum tipini `-IATS src/gfx_<arka uc>` ile bulur."""
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
BACKENDS = ("gl", "cpu")


def backend():
    b = os.environ.get("MINEPAINT_BACKEND", "gl")
    if b not in BACKENDS:
        raise SystemExit("HATA: MINEPAINT_BACKEND=%s (gl ya da cpu olmali)" % b)
    return b


def unit_backend(rel):
    """src/gfx_<b>/... ve tests/gfx_<b>/... -> b; ortak dosya -> None."""
    for b in BACKENDS:
        if rel.startswith(("src/gfx_%s/" % b, "tests/gfx_%s/" % b)):
            return b
    return None


def in_backend(rel, b):
    """rel, b arka ucuyla derlenen uygulamanin parcasi mi?"""
    return unit_backend(rel) in (None, b)


def _flags(name):
    with open(os.path.join(ROOT, "cmake", name), encoding="utf-8") as fh:
        return [l.strip() for l in fh if l.strip() and not l.lstrip().startswith("#")]


def sysflags(*backends):
    """Sistem basligi/ozellik makrosu bayraklari: ['-D_XOPEN_SOURCE=700', ..., '-include', 'math.h', ...]. Arguman yoksa
    secili arka uc; birden cok arka uc verilirse birlesim (butun baglamalari tek birimde sinayan kapi icin)."""
    out = _flags("c_sysflags.txt")
    for b in backends or (backend(),):
        out += _flags("c_sysflags_%s.txt" % b)
    return out


def ats_include_dirs(b=None):
    """Depo ici patsopt ice alma dizinleri (cmake/ATSCompile.cmake ile ayni sira)."""
    return ("src", "src/draw_engine", "src/gfx_" + (b or backend()))


def ats_flags(b=None, root=None):
    """patsopt -IATS bayraklari; root verilirse depo ici dizinler mutlak yazilir."""
    home = os.environ.get("PATSHOME")
    if not home:
        raise SystemExit("HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)")
    out = []
    for d in ats_include_dirs(b):
        out += ["-IATS", os.path.join(root, d) if root else d]
    return out + ["-IATS", home, "-IATS", os.path.join(home, "share")]
