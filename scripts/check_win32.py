#!/usr/bin/env python3
"""Windows kapisi: Windows arka uclari (WIN_DIRS) yalniz tablodaki, belgelenmis Windows 10 islevlerini baglar (check_posix.py'nin
Windows karsiligi; doc/kararlar/tasinabilirlik-ve-gpusuz.md TB-16).

Kaynak denetimi (varsayilan; ikili ya da Windows araci gerekmez):
  N001 WIN_DIRS'teki her C baglamasi (`"mac#ad"`; prelude ve ISO C disinda) WIN32_API tablosunda ya da belgelenmis bir COM
       yontemi (COM_RE) olmali. Ortak dizinlerde Windows islevi baglanamaz (orasini check_posix.py P001/P005 denetler).
  N002 WIN32_API'de artik baglanmayan (bayat) satir olamaz.
Ikili denetimi (`--binary YOL`):
  N003 .exe yalniz DLLS'teki sistem DLL'lerini ice alir; kernel32/user32/gdi32/ntdll'den alinan her ad WIN32_API ya da
       RUNTIME (C calisma zamani baslangici) tablosundadir.
`--selftest`: her kuralin ates ettigini gecici bir agacta sinar.
"""
import os
import re
import struct
import sys
import tempfile

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_posix  # noqa: E402
import check_rules  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
WIN_DIRS = check_posix.WIN_DIRS

# Baglanan Windows islevi -> bulundugu DLL ve belge notu (en az surum, sozlesme).
WIN32_API = {
    # --- os_win: saat, uyku ---
    "QueryPerformanceCounter": "kernel32: tekduze sayac; Windows XP'den beri basarisiz olmaz",
    "QueryPerformanceFrequency": "kernel32: saniyedeki adim, acilista sabit, sifir olmaz",
    "CreateWaitableTimerExW": "kernel32: NULL = basarisiz; CREATE_WAITABLE_TIMER_HIGH_RESOLUTION Windows 10 1803+ (eskisinde NULL)",
    "SetWaitableTimer": "kernel32: BOOL; negatif vade goreli, 100 ns adim; vadeden once isaretlenmez",
    "WaitForSingleObject": "kernel32: WAIT_OBJECT_0 (0) = isaretlendi",
    "CloseHandle": "kernel32: BOOL; tutamaci birakir",
    "Sleep": "kernel32: milisaniye; en cok bir saat adimi erken donebilir (os_win_pure wait_ms payi)",
    # --- os_win: gunluk ---
    "GetStdHandle": "kernel32: NULL = tutamac yok, INVALID_HANDLE_VALUE = hata",
    "GetFileType": "kernel32: FILE_TYPE_UNKNOWN (0) = gecersiz tutamac",
    "WriteFile": "kernel32: BOOL; yazilan bayt sayisi istenenden az olabilir, cok olamaz",
    "OutputDebugStringA": "kernel32: hata ayiklayici yoksa etkisiz",
    # --- os_win: dosyalar ---
    "MultiByteToWideChar": "kernel32: 0 = basarisiz; cb = -1 iken sonlandirici dahil yazilan birim sayisi, sinirdan cok degil",
    "GetEnvironmentVariableW": "kernel32: 0 = yok ya da bos; < nSize: sonlandirici haric uzunluk; >= nSize: sigmadi",
    "CreateDirectoryW": "kernel32: BOOL; var olan dizinde basarisiz",
    "DeleteFileW": "kernel32: BOOL; salt okunur dosyada basarisiz",
    "MoveFileExW": "kernel32: BOOL; MOVEFILE_REPLACE_EXISTING var olanin yerine koyar, basarisizsa eskisi kalir",
    "_wfopen": "ucrt: fopen'in genis karakterli yolu; NULL = basarisiz; \"b\" kipi satir sonu cevirmez",
    "_fileno": "ucrt: acik FILE'in taniticisi",
    "_commit": "ucrt: 0 = FlushFileBuffers basarili",
}
# COM yontemleri (d3d11.h, dxgi*.h, d3dcommon.h satir ici C sarmalayicilari).
COM_RE = re.compile(r"^(?:ID3D11\w*|IDXGI\w*|ID3D10Blob)_[A-Z]\w*$")
NOT_WIN = re.compile(r"^(?:atspre_\w+|__builtin_\w+)$")
CORE_DLLS = ("kernel32.dll", "user32.dll", "gdi32.dll", "ntdll.dll")
DLLS = CORE_DLLS + ("d3d11.dll", "dxgi.dll", "d3dcompiler_47.dll")
CRT_DLL = re.compile(r"^api-ms-win-crt-[a-z]+-l1-1-0\.dll$")
# MinGW baslangic kodunun ve clang'in kendi cagrilari; uygulama bunlari baglamaz.
RUNTIME = {
    "__chkstk": "cmake/windows_chkstk.def",
    "DeleteCriticalSection": "MinGW tlsmcrt/tlssup", "EnterCriticalSection": "MinGW tlssup", "InitializeCriticalSection": "MinGW tlssup",
    "LeaveCriticalSection": "MinGW tlssup", "GetLastError": "MinGW", "SetUnhandledExceptionFilter": "MinGW crtexe",
    "Sleep": "MinGW crtexe (baslangic kilidi)", "TlsGetValue": "MinGW tlssup", "VirtualProtect": "MinGW pseudo-reloc",
    "VirtualQuery": "MinGW pseudo-reloc", "GetStartupInfoA": "MinGW crtexe",
}

violations = []


def report(rule, where, text):
    violations.append((rule, where, "%s %s: %s" % (rule, where, text)))


def check_source(root):
    check_rules.SRC = os.path.join(root, "src")
    used = set()
    for path, s in sorted(check_rules.load_srcs().items()):
        rel = os.path.relpath(path, root)
        if not s.ats or not WIN_DIRS.match(rel):
            continue
        for line, _name, kind, cname in check_rules.binding_decls(s):
            if kind != "mac" or NOT_WIN.match(cname) or COM_RE.match(cname):
                continue
            used.add(cname)
            iso = check_posix.POSIX_API.get(cname, "").startswith("ISO C99")
            if cname not in WIN32_API and not iso:
                report("N001", "%s:%d" % (rel, line), "baglama `%s` WIN32_API tablosunda yok" % cname)
    for name in sorted(set(WIN32_API) - used):
        report("N002", "scripts/check_win32.py", "WIN32_API bayat satir: `%s` artik baglanmiyor" % name)


def pe_imports(path):
    """PE32+ ice alma tablosu: {dll (kucuk harf): {ad}} (ada gore; sira numarasiyla alinan '#N')."""
    with open(path, "rb") as fh:
        d = fh.read()
    if d[:2] != b"MZ":
        sys.exit("check_win32: %s PE degil" % path)
    pe = struct.unpack_from("<I", d, 0x3C)[0]
    nsec, optsz = struct.unpack_from("<H", d, pe + 6)[0], struct.unpack_from("<H", d, pe + 20)[0]
    opt = pe + 24
    if struct.unpack_from("<H", d, opt)[0] != 0x20B:
        sys.exit("check_win32: %s 64 bit PE32+ degil" % path)
    secs = [struct.unpack_from("<IIII", d, opt + optsz + 40 * i + 8) for i in range(nsec)]

    def off(rva):
        for vsz, va, rsz, raw in secs:
            if va <= rva < va + max(vsz, rsz):
                return raw + rva - va
        raise ValueError("rva %x" % rva)

    def cstr(o):
        return d[o:d.index(b"\0", o)].decode("ascii")

    out = {}
    p = off(struct.unpack_from("<I", d, opt + 112 + 8)[0])
    while True:
        ilt, _t, _f, name, iat = struct.unpack_from("<IIIII", d, p)
        if name == 0:
            return out
        names = out.setdefault(cstr(off(name)).lower(), set())
        q = off(ilt or iat)
        while True:
            v = struct.unpack_from("<Q", d, q)[0]
            if v == 0:
                break
            names.add("#%d" % (v & 0xFFFF) if v >> 63 else cstr(off(v & 0x7FFFFFFF) + 2))
            q += 8
        p += 20


def check_imports(where, imports):
    for dll in sorted(imports):
        if CRT_DLL.match(dll):
            continue
        if dll not in DLLS:
            report("N003", where, "izinli olmayan DLL: %s" % dll)
        elif dll in CORE_DLLS:
            for n in sorted(imports[dll]):
                if n not in WIN32_API and n not in RUNTIME:
                    report("N003", where, "tabloda olmayan ice alma: %s!%s" % (dll, n))


def selftest():
    ok = True

    def want(rule, count, label):
        nonlocal ok
        got = sum(1 for r, _, _ in violations if r == rule)
        good = got == count
        ok = ok and good
        print("selftest %s %-46s %d/%d %s" % (rule, label, got, count, "ok" if good else "HATA"))
        violations.clear()

    WIN32_API.setdefault("GetMessageTime", "user32 (oz-sinama)")
    with tempfile.TemporaryDirectory() as t:
        os.makedirs(os.path.join(t, "src", "win_win32"))
        src = os.path.join(t, "src", "win_win32", "a.sats")
        body = "\n".join('fun c_%s(x: int): int = "mac#%s"' % (n, n) for n in WIN32_API)
        body += '\nfun r(x: ptr): int = "mac#ID3D11Device_Release"\nfun g(x: ptr): int = "mac#getenv"\n'

        def put(s):
            with open(src, "w", encoding="utf-8") as fh:
                fh.write(s)
            check_source(t)

        put(body)
        want("N001", 0, "tablo, COM ve ISO C sessiz")
        put(body + 'fun b(x: int): int = "mac#NtDelayExecution"\n')
        want("N001", 1, "belgesiz islev")
        put(body.replace('"mac#GetMessageTime"', '"mac#getenv"'))
        want("N002", 1, "bayat tablo satiri")
    check_imports("ikili", {"kernel32.dll": {"Sleep"}, "api-ms-win-crt-heap-l1-1-0.dll": {"free"}, "d3d11.dll": {"D3D11CreateDevice"}})
    want("N003", 0, "sistem DLL'leri sessiz")
    check_imports("ikili", {"kernel32.dll": {"WinExec"}, "libgcc_s_seh-1.dll": {"x"}})
    want("N003", 2, "tablo disi islev ve yabanci DLL")
    return 0 if ok else 1


def main(argv):
    if "--selftest" in argv:
        return selftest()
    if "--binary" in argv:
        b = argv[argv.index("--binary") + 1]
        imp = pe_imports(b)
        check_imports(b, imp)
        print("check_win32: %s: %d DLL, %d ice alma" % (b, len(imp), sum(len(v) for v in imp.values())))
    else:
        check_source(ROOT)
    for _, _, text in violations:
        print(text)
    print("check_win32: %d ihlal" % len(violations))
    return 1 if violations else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
