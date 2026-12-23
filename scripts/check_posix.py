#!/usr/bin/env python3
"""POSIX kapisi: uygulama libc'den YALNIZ POSIX.1-2008 / C99 islevlerini kullanir; glibc/GNU uzantisi yasaktir
(kullanici karari 2026-12-23; doc/kararlar/tasinabilirlik-ve-gpusuz.md).

Kaynak denetimi (varsayilan; ikili gerekmez):
  P001 src/ altindaki her C baglamasi (`"mac#ad"`; X11/GL/prelude/derleyici yerlesigi disinda) POSIX_API tablosunda
       olmali. Tablo her adin standart bolumunu yazar.
       Windows arka uclari (WIN_DIRS) disaridadir: onlari check_win32.py denetler.
  P002 POSIX_API'de artik baglanmayan (bayat) satir olamaz: tablo kullanilanla TAM esittir.
  P003 ozellik makrosu: cmake/c_sysflags*.txt ve CMakeLists.txt'te tam bir `-D_XOPEN_SOURCE=700` (POSIX.1-2008 + XSI; XSI'yi
       yalniz ATS2 prelude basligi ister: isascii); GNU/BSD yuzunu acan makro (GNU_MACROS) yok. Bu makroyla GNU islevleri basliklarda bildirilmez: kullanim derleme hatasidir ve glibc'nin
       `sscanf` -> `__isoc23_sscanf` yonlendirmesi olmaz.
  P005 isletim sistemi katmani: POSIX'e ozgu islev (tablodaki standardi `ISO C99` ile baslamayan) yalniz arka uc dizinlerinde
       (OS_DIRS: src/os_*, src/win_*, src/surf_*) baglanir. Boylece ortak kod yeni bir isletim sistemine oldugu gibi tasinir.
       Tek istisna P005_EVERYWHERE'dedir (yalniz kuculur).
Ikili denetimi (`--binary YOL`; sanitizer'siz derleme; statik ikilide dinamik sembol yoktur, bos gecer):
  P004 ikilinin disaridan istedigi her sembol POSIX_API, COMPILER_CALLS (derleyicinin/ATS calisma zamaninin urettigi C99
       cagrilari), CRT (C calisma zamani baslangici) ya da X11/GL'dir.
`--selftest`: her kuralin ates ettigini gecici bir agacta sinar.
"""
import os
import re
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_rules  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))

# Baglanan libc islevi -> standart. Yalniz POSIX.1-2008 (XSH) temel kumesi ya da ISO C99.
POSIX_API = {
    "clock_gettime": "POSIX.1-2008 XSH (CLOCK_MONOTONIC: Monotonic Clock secenegi)",
    "nanosleep": "POSIX.1-2008 XSH",
    "fileno": "POSIX.1-2008 XSH",
    "fsync": "POSIX.1-2008 XSH (File Synchronization)",
    "mkdir": "POSIX.1-2008 XSH",
    "unlink": "POSIX.1-2008 XSH",
    "strnlen": "POSIX.1-2008 XSH",
    "getenv": "ISO C99 7.20.4.5",
    "rename": "POSIX.1-2008 XSH (var olanin uzerine atomik yer degistirme; ISO C99 7.19.4.2 bunu soz vermez)",
    "fopen": "ISO C99 7.19.5.3",
    "fclose": "ISO C99 7.19.5.1",
    "fflush": "ISO C99 7.19.5.2",
    "ferror": "ISO C99 7.19.10.3",
    "fgets": "ISO C99 7.19.7.2",
    "fputs": "ISO C99 7.19.7.4",
    "snprintf": "ISO C99 7.19.6.5",
    "sscanf": "ISO C99 7.19.6.7",
    "strncpy": "ISO C99 7.21.2.4",
    "memcpy": "ISO C99 7.21.2.1",
    "calloc": "ISO C99 7.20.3.1",
    # Wayland arka ucu (win_wl/posix.sats)
    "socket": "POSIX.1-2008 XSH", "connect": "POSIX.1-2008 XSH", "close": "POSIX.1-2008 XSH", "poll": "POSIX.1-2008 XSH",
    "sendmsg": "POSIX.1-2008 XSH (MSG_NOSIGNAL, SCM_RIGHTS)", "recvmsg": "POSIX.1-2008 XSH (SCM_RIGHTS)",
    "getpid": "POSIX.1-2008 XSH", "fstat": "POSIX.1-2008 XSH", "mmap": "POSIX.1-2008 XSH", "munmap": "POSIX.1-2008 XSH",
    "shm_open": "POSIX.1-2008 XSH (Shared Memory Objects)", "shm_unlink": "POSIX.1-2008 XSH (Shared Memory Objects)",
    "posix_fallocate": "POSIX.1-2008 XSH (Advisory Information)",
    # Ekran karti dugumu (surf_gl_wl/gbm.sats)
    "open": "POSIX.1-2008 XSH (O_CLOEXEC, O_DIRECTORY)",
}
# Windows arka uclari
WIN_DIRS = re.compile(r"^src/(?:os_win|win_win32|gfx_dx|surf_[a-z]+_win32)/")
# P005
OS_DIRS = re.compile(r"^src/(?:os|win|surf)_\w+/")
P005_EVERYWHERE = {"strnlen": "sys/airlock.sats: POSIX, Windows ve macOS'ta ayni ad ve anlam"}
# ATS calisma zamaninin ince sarmalayicisina baglanan ad -> cagirdigi standart islev (POSIX_API'de olmali).
BIND_NAMES = {"atsruntime_calloc_libc_exn": "calloc"}   # calloc + NULL'da ATS'in hata satiri ve exit(1)
# Kaynakta baglanmayan ama ikilide gorulen C99 cagrilari: derleyicinin urettikleri ve ATS calisma zamani basliklari.
COMPILER_CALLS = {
    "memset": "clang (sifirlama)", "memmove": "clang", "memcmp": "clang", "strlen": "clang (fputs -> fwrite)",
    "fwrite": "clang (sabit dizgeli fputs/fprintf)", "fputc": "clang", "putc": "clang",
    "fprintf": "ATS prelude fprint_string / libc ayiricisi hata satiri", "stderr": "ISO C99 7.19.1",
    "malloc": "ATS libc ayiricisi", "calloc": "ATS libc ayiricisi", "realloc": "ATS libc ayiricisi",
    "free": "ATS libc ayiricisi", "exit": "ATS libc ayiricisi (tahsis hatasi)",
    "longjmp": "ISO C99 7.13.2.1: ATS calisma zamani istisna basligi (yalniz iyilestirmesiz derlemede kalir)",
}
# Standart bir islevin libc basligindaki baglama adi -> standart ad (POSIX_API'de olmali). glibc'de __isoc99_sscanf ISO C99
# sscanf'inin KENDISIDIR; duz `sscanf` sembolu GNU %a uzantisini tasir. __isoc23_* (GLIBC_2.38, yalniz _GNU_SOURCE) yasaktir.
LINK_NAMES = {"__isoc99_sscanf": "sscanf"}
# C calisma zamani baslangici ve arac zinciri: her libc'nin kendi adlari; uygulama kodu bunlari cagirmaz (P001).
CRT = {"__libc_start_main", "__cxa_finalize", "__gmon_start__", "_ITM_deregisterTMCloneTable",
       "_ITM_registerTMCloneTable", "__stack_chk_fail"}
GNU_MACROS = ("_GNU_SOURCE", "_DEFAULT_SOURCE", "_BSD_SOURCE", "_SVID_SOURCE", "_ALL_SOURCE")
WANT_MACRO = "-D_XOPEN_SOURCE=700"
# X11/GL adlari (kendi kutuphaneleri), prelude makrolari ve derleyici yerlesikleri libc degildir.
NOT_LIBC = re.compile(r"^(?:X[A-Z]\w*|XC_\w+|gl[A-Z]\w*|GLX?_\w+|egl[A-Z]\w*|gbm_\w+|Success|atspre_\w+|__builtin_\w+)$")
XGL_SYM = re.compile(r"^(?:X[A-Z]\w*|gl[A-Z]\w*|egl[A-Z]\w*|gbm_\w+)$")

violations = []


def report(rule, where, text):
    violations.append((rule, where, "%s %s: %s" % (rule, where, text)))


def check_source(root):
    check_rules.SRC = os.path.join(root, "src")
    used, shared = set(), set()
    for path, s in sorted(check_rules.load_srcs().items()):
        if not s.ats or WIN_DIRS.match(os.path.relpath(path, root)):
            continue
        for line, _name, kind, cname in check_rules.binding_decls(s):
            if kind != "mac" or NOT_LIBC.match(cname):
                continue
            cname = BIND_NAMES.get(cname, cname)
            used.add(cname)
            rel = os.path.relpath(path, root)
            if cname not in POSIX_API:
                report("P001", "%s:%d" % (rel, line),
                       "libc baglamasi `%s` POSIX_API tablosunda yok (yalniz POSIX.1-2008 / C99)" % cname)
            elif not POSIX_API[cname].startswith("ISO C99") and not OS_DIRS.match(rel):
                shared.add(cname)
                if cname not in P005_EVERYWHERE:
                    report("P005", "%s:%d" % (rel, line),
                           "`%s` ISO C degil: yalniz isletim sistemi arka ucunda (src/os_*, src/win_*, src/surf_*) baglanir" % cname)
    for name in sorted(set(POSIX_API) - used):
        report("P002", "scripts/check_posix.py", "POSIX_API bayat satir: `%s` artik baglanmiyor" % name)
    for name in sorted(set(P005_EVERYWHERE) - shared):
        report("P002", "scripts/check_posix.py", "P005_EVERYWHERE bayat satir: `%s`" % name)


def flag_lines(root):
    d = os.path.join(root, "cmake")
    files = [os.path.join(d, f) for f in sorted(os.listdir(d)) if f.startswith("c_sysflags") and f.endswith(".txt")]
    for p in files + [os.path.join(root, "CMakeLists.txt")]:
        with open(p, encoding="utf-8") as fh:
            for n, l in enumerate(fh, 1):
                if l.strip() and not l.lstrip().startswith("#"):
                    yield "%s:%d" % (os.path.relpath(p, root), n), l.strip()


def check_macros(root):
    want = 0
    for where, l in flag_lines(root):
        want += l == WANT_MACRO
        for m in GNU_MACROS:
            if re.search(r"-D\s*%s\b" % m, l):
                report("P003", where, "ozellik makrosu %s yasak (GNU/BSD yuzunu acar)" % m)
        if ("_POSIX_C_SOURCE" in l or "_XOPEN_SOURCE" in l) and l != WANT_MACRO:
            report("P003", where, "POSIX surumu yalniz `%s` ile secilir" % WANT_MACRO)
    if want != 1:
        report("P003", "cmake/c_sysflags.txt", "`%s` tam bir kez beklenir, bulundu: %d" % (WANT_MACRO, want))


def check_symbols(where, names):
    for n in sorted(names):
        base = n.split("@")[0]
        base = LINK_NAMES.get(base, base)
        if base in POSIX_API or base in COMPILER_CALLS or base in CRT or XGL_SYM.match(base):
            continue
        report("P004", where, "ikili POSIX disi dis sembol istiyor: %s" % n)


def undefined_symbols(binary):
    r = subprocess.run(["nm", "-D", "--undefined-only", binary], capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit("check_posix: nm %s: %s" % (binary, r.stderr.strip()))
    return {l.split()[-1] for l in r.stdout.splitlines() if l.strip()}


def selftest():
    ok = True

    def want(rule, count, label):
        nonlocal ok
        got = sum(1 for r, _, _ in violations if r == rule)
        good = got == count
        ok = ok and good
        print("selftest %s %-46s %d/%d %s" % (rule, label, got, count, "ok" if good else "HATA"))
        violations.clear()

    with tempfile.TemporaryDirectory() as t:
        os.makedirs(os.path.join(t, "src", "sys"))
        os.makedirs(os.path.join(t, "src", "os_posix"))
        os.makedirs(os.path.join(t, "cmake"))
        body = "\n".join('extern fun c_%s(x: int): int = "mac#%s"' % (n, n) for n in POSIX_API)
        good = body + '\nextern fun x(x: int): int = "mac#XFree"\n// strcasestr yorumda sayilmaz: "mac#strcasestr"\n'
        src = os.path.join(t, "src", "os_posix", "a.dats")

        def put(p, s):
            with open(p, "w", encoding="utf-8") as fh:
                fh.write(s)

        core = os.path.join(t, "src", "sys", "b.dats")
        put(core, 'extern fun n(x: ptr): int = "mac#strnlen"\nextern fun g(x: ptr): int = "mac#getenv"\n')
        put(src, good)
        check_source(t)
        want("P005", 0, "arka ucta POSIX, cekirdekte ISO C ve strnlen sessiz")
        put(core, 'extern fun n(x: ptr): int = "mac#strnlen"\nextern fun g(x: ptr): int = "mac#clock_gettime"\n')
        check_source(t)
        want("P005", 1, "cekirdekte POSIX islevi")
        put(core, 'extern fun n(x: ptr): int = "mac#strnlen"\n')
        check_source(t)
        want("P001", 0, "tam tablo + X islevi + yorum sessiz")
        put(src, good + 'extern fun bad(x: ptr): ptr = "mac#strcasestr"\n')
        check_source(t)
        want("P001", 1, "GNU islevi baglamasi")
        put(src, good.replace('"mac#fsync"', '"mac#XSync"'))
        check_source(t)
        want("P002", 1, "bayat tablo satiri")
        flags, cml = os.path.join(t, "cmake", "c_sysflags.txt"), os.path.join(t, "CMakeLists.txt")
        put(cml, "# -D_GNU_SOURCE yorumda\nproject(x C)\n")
        put(flags, WANT_MACRO + "\n")
        check_macros(t)
        want("P003", 0, "dogru makro sessiz")
        put(flags, WANT_MACRO + "\n-D_GNU_SOURCE\n")
        check_macros(t)
        want("P003", 1, "_GNU_SOURCE")
        put(flags, "-D_POSIX_C_SOURCE=202405L\n")
        check_macros(t)
        want("P003", 2, "baska surum + eksik makro")
    check_symbols("ikili", {"fopen@GLIBC_2.2.5", "__isoc99_sscanf@GLIBC_2.7", "XOpenDisplay", "glBegin", "__libc_start_main@GLIBC_2.34"})
    want("P004", 0, "izinli semboller sessiz")
    check_symbols("ikili", {"__isoc23_sscanf@GLIBC_2.38", "strcasestr@GLIBC_2.2.5", "alloca", "epoll_wait"})
    want("P004", 4, "GNU / tablo disi semboller")
    # Gercek ikili: GNU islevi cagiran kucuk bir program derlenir ve sembolu yakalanmalidir.
    with tempfile.TemporaryDirectory() as t:
        c, exe = os.path.join(t, "p.c"), os.path.join(t, "p")
        with open(c, "w", encoding="utf-8") as fh:
            fh.write("extern char *strcasestr(const char *, const char *);\n"
                     "int main(int n, char **v) { return n > 1 && strcasestr(v[1], v[0]) != 0; }\n")
        r = subprocess.run(["clang", "-w", "-O0", "-fno-builtin", "-o", exe, c], capture_output=True, text=True)
        if r.returncode != 0:
            print("selftest P004 derleme: HATA %s" % r.stderr[-300:])
            return 1
        check_symbols(exe, undefined_symbols(exe))
        want("P004", 1, "gercek ikilide GNU sembolu")
    return 0 if ok else 1


def main(argv):
    if "--selftest" in argv:
        return selftest()
    if "--binary" in argv:
        b = argv[argv.index("--binary") + 1]
        names = undefined_symbols(b)
        check_symbols(b, names)
        print("check_posix: %s: %d dis sembol" % (b, len(names)))
    else:
        check_source(ROOT)
        check_macros(ROOT)
    for _, _, text in violations:
        print(text)
    print("check_posix: %d ihlal" % len(violations))
    return 1 if violations else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
