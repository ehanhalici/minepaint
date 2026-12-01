#!/usr/bin/env python3
"""modul siniri kapisi (G24, G21): bir module yalniz acik .sats yuzunden erisilir.

Modul = src/ altindaki bir dizin (app, brushes, canvas, draw_engine, gl, sys, ui, window, x11, ...).
src/main.dats kok kabuktur ve her seyi ice alabilir. Bir modulun acik yuzu dogrudan kendi
dizinindeki .sats dosyalaridir. Kabuk modulleri (SHELL_MODULES: src/main.dats, src/app, src/window) dis
dunya yuzlerini ve etki kokunu ice alabilen tek yerlerdir (G21).

Kurallar:
  M001 bir dosya baska modulun .dats dosyasini `staload`/`#include` edemez; baska modulun .hats
       dosyasini yalniz PUBLIC_HATS listesindeyse ice alabilir.
  M002 bir dosya baska modulun .sats dosyasinda bildirilen fonksiyonu `implement` edemez
       (ad kendi modulunun bir .sats'inda da bildirilmisse sayilmaz).
  M003 bir .dats/.hats, baska modulde gerceklenen NAME icin `extern fun NAME` bildiremez
       (`= "mac#..."` C baglamasi tasiyan bildirimler sayilmaz).
  M004 test alani: tests/ altindaki her test sinadigi modulu bildirir ve yalniz O modulun ozel dosyalarini
       (.dats, PUBLIC_HATS disindaki .hats, `private/`, `*_internal.*`) ice alabilir; diger modullerden yalniz
       acik .sats ve PUBLIC_HATS. Modul bildirimi: ilk 10 satirda `// modul: <ad>` (ad = src/<ad>/ dizini) ya
       da dosya tests/<ad>/ altindadir ve <ad> bir src modulu ise dizin adi (ya da TEST_AREAS: alan -> modul). Bildirimsiz test, var olmayan
       modul adi ve baska modulun ozel dosyasi hatadir. tests/*fixtures/ dizinleri (check_ast.py / check_rules.py
       kural girdileri; kasitli ihlal tasir, ornegin tests/ast_fixtures, tests/rule_fixtures) taranmaz.
  M005 ham dis dunya yuzleri (RAW_FACES: dosya sistemi/ortam, X11 sunucusu, XEvent alanlari, XI2 ham verisi,
       saat, GLX) yalniz yuzun sahip modulu ve kabuk modulleri tarafindan ice alinir. Bugun baska modullerde
       kalan ice almalar RAW_FACE_IMPORTERS tablosundadir ve tablo YALNIZ KUCULUR: tabloda olmayan yeni
       (dosya, yuz) cifti hatadir; tabloda olup artik ice almayan satir da hatadir (tablo dusurulmeli).
       `--freeze` tabloyu bugunku ice almalardan yeniden yazar (yalniz kucultmek icin kullanin; buyuyen
       tablo inceleme ister, check_paranoid.py PX42 bu dosyadaki degisikligi listeler).
       gl/gl_io.sats listede DEGILDIR: cizim etkisidir (her cagri `!GL_IO` kaniti ister ve kanit yalniz
       glctx_create'te dogar), dis dunyadan deger okumaz; canvas/draw_engine/ui gibi cizen moduller onun
       mesru kullanicilaridir ve listeye almak tabloyu kod tabaninin yarisi yapardi. sys/log_io.sats de yalniz
       cikti etkisidir (`!LOG_IO`), listede degildir.
  M006 etki koku (sys/effect_root.sats: env_open/env_close surec boyu LOG/CLOCK/FS kanitlarini basar) yalniz
       kabuk modullerinden (ve kendi gerceklemesi sys/effect_root.dats'tan) ice alinir. "Tek acilis"
       (G21/ATS023 karsiligi): src icinde `env_open(` cagrisi tam bir kez; `display_open(` ve `glctx_create(`
       (X_IO / GL_IO kanitini doguran yerler) yalniz src/window/window.dats icinde.
       tests/ M005/M006 disindadir (testler kanit ve yuz ice alabilir; M004 yalniz ozel dosyayi sinirlar).
  M007 saf cekirdek (Bolum 0 madde 4, G21/G22): PURE_MODULES (src/draw_engine, src/brushes, src/effect) altindaki
       dosyalar kabuk/etki modullerinin (SHELL_FACE_MODULES: gl, x11, window, canvas, ui, app) HICBIR dosyasini ve
       etki yuzlerini (EFFECT_FACES: sys/fs_io, sys/clock_io, sys/log_io, sys/effect_root, gl/gl_io, x11/x_io)
       `staload`/`#include` edemez ve kodda (yorum/dize disinda) hicbir `*_IO` etki kaniti adi gecemez. Motor
       ihtiyacini veri olarak dondurur (firca: draw_engine/brush_view.sats adim arayuzu; dab'i canvas/dab_driver.dats
       cizer); ret/log gerekiyorsa ret veri olarak kabuga doner ve kabuk loglar. Istisna tablosu yoktur.
       `--selftest` gecici bir agacta dedektorun ates ettigini ve yorumda/kabukta ates etmedigini sinar.

Kip: RULE_MODE (hepsi engelleyici); rapor kipindeki kural `[rapor]` onekiyle yazilir, `--strict` hepsini engelleyici yapar.
`--ozet` kural basina sayi, moduller arasi ice alinan .hats/.dats dosyalarini ve M005 tablosunu listeler.
`--root DIR` baska bir agaci (DIR/src, DIR/tests) tarar (kural testleri icin).
"""
import os
import re
import sys
from collections import Counter, defaultdict

sys.dont_write_bytecode = True   # scripts/__pycache__ birakma
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_rules import mask_source  # noqa: E402

SELF = os.path.abspath(__file__)
ROOT = os.path.abspath(os.path.join(os.path.dirname(SELF), ".."))
INCLUDE_DIRS = ("src", "src/draw_engine")   # verify.sh / CMake -IATS ile ayni
ROOT_SHELL = ("src/main.dats",)
SHELL_MODULES = ("app", "window")           # kok kabuk (src/main.dats) ayrica ROOT_SHELL'de
TEST_SKIP_DIRS = ("tests/ast_fixtures",)
# M004: modul adi olmayan test alani dizini -> sinadigi modul (dosya basligi yoksa kullanilir).
TEST_AREAS = {
    "alloc": "sys",     # G25 ayirici testleri (sys/memalloc.c, heap_new/heap_free)
}

# Moduller arasi ice alinabilen .hats dosyalari (tip/makro on ekleri). Liste yalniz kuculur.
PUBLIC_HATS = (
    "src/sys/airlock.hats",              # olumcul cikis ve hava kilidi
    "src/sys/arena.hats",                # Ix(n), ix_try / nat_try
    "src/draw_engine/minepaint_types.hats",
)

# M005: ham dis dunya yuzu -> sahip modul. Yuz yalniz sahip modulden ve kabuktan ice alinir.
RAW_FACES = {
    "src/sys/fs_io.sats": "sys",         # fopen/fgets/rename/mkdir/getenv (FS_IO)
    "src/sys/clock_io.sats": "sys",      # saat okuma, uyuma (CLOCK_IO)
    "src/x11/x_io.sats": "x11",          # X sunucusu cagrilari (X_IO)
    "src/x11/event.sats": "x11",         # XEvent C yapisinin ham alan okuyuculari (dis veri)
    "src/x11/raw_box.sats": "x11",       # XI2 ham cerez verisi (MpRaw = ptr, RAW_LIVE)
    "src/gl/glx.sats": "gl",             # glX* (ekran/baglam yasam dongusu)
}

# M006: etki koku ve onu gerceklemesine izinli tek dosya.
EFFECT_ROOT_FACE = "src/sys/effect_root.sats"
EFFECT_ROOT_OWNER = "src/sys/effect_root.dats"
SINGLE_OPEN = "env_open"                                   # src icinde tam bir cagri
OPENERS_ONLY_IN = {"display_open": "src/window/window.dats", "glctx_create": "src/window/window.dats"}

# M007: saf cekirdek modulleri, ice alamayacaklari moduller ve etki yuzleri, yasak kanit adi kalibi.
PURE_MODULES = ("draw_engine", "brushes", "effect")
SHELL_FACE_MODULES = ("gl", "x11", "window", "canvas", "ui", "app")
EFFECT_FACES = ("src/sys/fs_io.sats", "src/sys/clock_io.sats", "src/sys/log_io.sats", "src/sys/effect_root.sats",
                "src/gl/gl_io.sats", "src/x11/x_io.sats")
EFFECT_PROOF_RE = re.compile(r"\b[A-Z][A-Z0-9]*_IO\b")

# --- M005 tablosu (--freeze uretir; yalniz kuculur) ---
RAW_FACE_IMPORTERS = {
}
# --- M005 tablosu sonu ---

RULE_MODE = {"M001": "block", "M002": "block", "M003": "block", "M004": "block", "M005": "block", "M006": "block",
             "M007": "block"}
STRICT = False

IMPORT_RE = re.compile(r'^[ \t]*(?:staload|dynload|#include)\b[^"\n]*"([^"]+)"', re.M)
IMPL_RE = re.compile(r"\bimplement\s*(?:\{[^}]*\}\s*)*(\w+)")
SATS_FUN_RE = re.compile(r"^[ \t]*(?:fun|fn|fnx|prfun|prfn|praxi|castfn)\s+(?:\{[^}]*\}\s*)*(\w+)", re.M)
EXTERN_RE = re.compile(r"\bextern\s+(?:fun|fn|fnx)\s+(?:\{[^}]*\}\s*)*(\w+)")
TEST_MODULE_RE = re.compile(r"^//\s*modul:\s*(\S+)\s*$")


def rel(p):
    return os.path.relpath(p, ROOT)


def module_of(r):
    parts = r.split("/")
    if len(parts) >= 3 and parts[0] == "src":
        return parts[1]
    return ""   # kok (src/main.dats)


def is_shell(r):
    return r in ROOT_SHELL or module_of(r) in SHELL_MODULES


def is_private(tgt):
    """Baska modulden ice alinamayan dosya: .dats, PUBLIC_HATS disi .hats, private/ ya da *_internal.*."""
    if "/private/" in tgt or "_internal." in tgt:
        return True
    if tgt.endswith(".dats"):
        return True
    return tgt.endswith(".hats") and tgt not in PUBLIC_HATS


def resolve(from_rel, target):
    cands = [os.path.join(os.path.dirname(from_rel), target)] + [os.path.join(d, target) for d in INCLUDE_DIRS]
    for c in cands:
        c = os.path.normpath(c)
        if os.path.isfile(os.path.join(ROOT, c)):
            return c
    return None


def load(top):
    out = {}
    base = os.path.join(ROOT, top)
    for d, _, fs in os.walk(base):
        if any(rel(d) == s or rel(d).startswith(s + "/") for s in TEST_SKIP_DIRS) or re.match(r"^tests/\w*fixtures(/|$)", rel(d)):
            continue
        for f in sorted(fs):
            p = os.path.join(d, f)
            if f.endswith((".dats", ".sats", ".hats")) and os.path.isfile(p):
                with open(p, encoding="utf-8", errors="replace") as fh:
                    text = fh.read()
                code, bare, _ = mask_source(text, True)
                out[rel(p)] = (text.split("\n"), code, bare)
    return out


def imports(r, code):
    """(satir, cozulmus_hedef) dizisi; cozulemeyen ya da src disi hedefler atlanir."""
    for m in IMPORT_RE.finditer(code):
        tgt = resolve(r, m.group(1))
        if tgt is None or not tgt.startswith("src/"):
            continue
        yield code.count("\n", 0, m.start()) + 1, tgt


def src_modules():
    base = os.path.join(ROOT, "src")
    return {d for d in os.listdir(base) if os.path.isdir(os.path.join(base, d))} if os.path.isdir(base) else set()


def test_module(r, raw, mods):
    """(modul, hata_metni): bildirilen modul ya da tests/<alan>/ dizin adi."""
    for l in raw[:10]:
        m = TEST_MODULE_RE.match(l.strip())
        if m:
            name = m.group(1)
            if name not in mods:
                return None, "`// modul: %s` var olmayan modul (src/%s/ yok)" % (name, name)
            return name, None
    parts = r.split("/")
    if len(parts) >= 3 and parts[1] in mods:
        return parts[1], None
    if len(parts) >= 3 and TEST_AREAS.get(parts[1]) in mods:
        return TEST_AREAS[parts[1]], None
    return None, "test sinadigi modulu bildirmiyor (`// modul: <ad>` basligi ya da tests/<modul>/ dizini)"


def raw_face_pairs(srcs):
    """M005: sahip ve kabuk disindan ham yuz ice alan (dosya, yuz) -> satir."""
    pairs = {}
    for r, (_, code, _) in srcs.items():
        if is_shell(r):
            continue
        for line, tgt in imports(r, code):
            owner = RAW_FACES.get(tgt)
            if owner is not None and module_of(r) != owner:
                pairs.setdefault((r, tgt), line)
    return pairs


def freeze(pairs):
    table = defaultdict(list)
    for (r, tgt) in sorted(pairs):
        table[r].append(tgt)
    body = "RAW_FACE_IMPORTERS = {\n" + "".join(
        '    "%s": (%s),\n' % (r, " ".join('"%s",' % t for t in ts)) for r, ts in sorted(table.items())) + "}\n"
    with open(SELF, encoding="utf-8") as fh:
        text = fh.read()
    a = text.index("# --- M005 tablosu (--freeze")
    a = text.index("\n", a) + 1
    b = text.index("# --- M005 tablosu sonu ---")
    new = text[:a] + body + text[b:]
    if new != text:
        with open(SELF, "w", encoding="utf-8") as fh:
            fh.write(new)
    print(body, end="")
    print("check_modules --freeze: M005 tablosu %d dosya, %d cift%s" % (
        len(table), len(pairs), "" if new != text else " (degisiklik yok)"))


def main(argv):
    global STRICT, ROOT
    STRICT = "--strict" in argv
    ozet = "--ozet" in argv
    if "--root" in argv:
        ROOT = os.path.abspath(argv[argv.index("--root") + 1])
    srcs = load("src")
    tests = load("tests")
    mods = src_modules()
    out = []   # (kural, dosya, metin)

    def add(rule, r, line, msg):
        out.append((rule, r, "%s %s:%d %s" % (rule, r, line, msg)))

    # sats bildirimleri: ad -> moduller
    declared = defaultdict(set)
    for r, (_, _, bare) in srcs.items():
        if r.endswith(".sats"):
            for m in SATS_FUN_RE.finditer(bare):
                declared[m.group(1)].add(module_of(r))
    # ATS gerceklemeleri: ad -> moduller
    implemented = defaultdict(set)
    for r, (_, _, bare) in srcs.items():
        if r.endswith((".dats", ".hats")):
            for m in IMPL_RE.finditer(bare):
                implemented[m.group(1)].add(module_of(r))

    cross = Counter()
    for r, (raw, code, bare) in srcs.items():
        mod = module_of(r)
        is_root = r in ROOT_SHELL
        # M001
        for line, tgt in imports(r, code):
            tmod = module_of(tgt)
            if tmod == mod or is_root:
                continue
            if tgt.endswith(".dats"):
                cross[tgt] += 1
                add("M001", r, line, "baska modulun .dats dosyasi ice aliniyor: %s" % tgt)
            elif tgt.endswith(".hats") and tgt not in PUBLIC_HATS:
                cross[tgt] += 1
                add("M001", r, line, "baska modulun ozel .hats dosyasi ice aliniyor: %s" % tgt)
            elif tgt.endswith((".hats", ".cats")):
                cross[tgt] += 1
        # M006 etki koku yuzu
        for line, tgt in imports(r, code):
            if tgt == EFFECT_ROOT_FACE and not is_shell(r) and r != EFFECT_ROOT_OWNER:
                add("M006", r, line, "etki koku %s yalniz kabuktan (src/main.dats, src/app, src/window) ice alinir" % tgt)
        # M007 saf cekirdek: kabuk/etki yuzu ice alma ve etki kaniti adi yok
        if mod in PURE_MODULES:
            for line, tgt in imports(r, code):
                if module_of(tgt) in SHELL_FACE_MODULES or tgt in EFFECT_FACES:
                    add("M007", r, line, "saf cekirdek modulu (%s) kabuk/etki yuzunu ice aliyor: %s; ihtiyac veri olarak kabuga donmeli" % (mod, tgt))
            for m in EFFECT_PROOF_RE.finditer(bare):
                line = bare.count("\n", 0, m.start()) + 1
                add("M007", r, line, "saf cekirdek modulunde etki kaniti adi: %s (etki yalniz kabukta)" % m.group(0))
        if is_root:
            continue
        # M002
        if r.endswith((".dats", ".hats")):
            for m in IMPL_RE.finditer(bare):
                name = m.group(1)
                mods_d = declared.get(name)
                if mods_d and mod not in mods_d:
                    line = bare.count("\n", 0, m.start()) + 1
                    add("M002", r, line, "%s baska modulun .sats yuzunde bildirili (%s)" % (name, ",".join(sorted(mods_d))))
        # M003
        if r.endswith((".dats", ".hats")):
            for m in EXTERN_RE.finditer(bare):
                name = m.group(1)
                # bildirimin sonuna kadar (sonraki bos satir ya da sutun-0 satiri) mac# aranir
                end = code.find("\n\n", m.end())
                seg = code[m.start(): end if end > 0 else len(code)]
                nxt = re.search(r"\n(?=[^ \t)\n|])", seg)
                if nxt:
                    seg = seg[: nxt.start()]
                if '"mac#' in seg:
                    continue
                mods_i = implemented.get(name, set())
                if mods_i and mod not in mods_i:
                    line = bare.count("\n", 0, m.start()) + 1
                    add("M003", r, line, "extern fun %s baska modulde gerceklenir (%s); acik .sats yuzunu ice alin" % (name, ",".join(sorted(mods_i))))

    # M006 tek acilis: env_open tam bir cagri; display_open/glctx_create yalniz window.dats
    opens = []
    for r, (_, _, bare) in srcs.items():
        for m in re.finditer(r"\b(\w+)\s*\(", bare):
            name = m.group(1)
            if name != SINGLE_OPEN and name not in OPENERS_ONLY_IN:
                continue
            before = bare[max(0, m.start() - 40): m.start()]
            if re.search(r"\b(fun|fn|fnx|implement|and)\s+(\{[^}]*\}\s*)*$", before):
                continue   # bildirim/gercekleme, cagri degil
            line = bare.count("\n", 0, m.start()) + 1
            if name == SINGLE_OPEN:
                opens.append((r, line))
            elif r != OPENERS_ONLY_IN[name]:
                add("M006", r, line, "%s( (kanit doguran acilis) yalniz %s icinde cagrilir" % (name, OPENERS_ONLY_IN[name]))
    if len(opens) != 1:
        where = ", ".join("%s:%d" % o for o in opens) or "hic"
        site = opens[1] if len(opens) > 1 else (EFFECT_ROOT_FACE, 1)
        add("M006", site[0], site[1],
            "%s( src icinde tam bir kez cagrilmali, bulundu %d (%s)" % (SINGLE_OPEN, len(opens), where))
    for r, line in opens:
        if not is_shell(r):
            add("M006", r, line, "%s( yalniz kabuk modulunde cagrilir" % SINGLE_OPEN)

    # M005 ham yuzler (yalniz kuculen tablo)
    pairs = raw_face_pairs(srcs)
    if "--freeze" in argv:
        freeze(pairs)
        return 0
    allowed = {(r, t) for r, ts in RAW_FACE_IMPORTERS.items() for t in ts}
    for (r, tgt), line in sorted(pairs.items()):
        if (r, tgt) not in allowed:
            add("M005", r, line, "ham dis dunya yuzu %s sahip modul (%s) ve kabuk disindan ice aliniyor; yeni ice alma yasak (RAW_FACE_IMPORTERS yalniz kuculur)" % (tgt, RAW_FACES[tgt]))
    for r, t in sorted(allowed - set(pairs)):
        add("M005", r, 1, "RAW_FACE_IMPORTERS satiri bayat: %s artik %s ice almiyor; tabloyu kucultun (--freeze)" % (r, t))

    # M004 test alani
    for r, (raw, code, _) in sorted(tests.items()):
        tmod, err = test_module(r, raw, mods)
        if err:
            add("M004", r, 1, err)
            continue
        for line, tgt in imports(r, code):
            if is_private(tgt) and module_of(tgt) != tmod:
                add("M004", r, line, "test (modul %s) baska modulun ozel dosyasini ice aliyor: %s" % (tmod, tgt))

    blocking = 0
    rapor = 0
    for rule, _, text in out:
        if STRICT or RULE_MODE.get(rule) == "block":
            blocking += 1
            print(text)
    for rule, _, text in out:
        if not (STRICT or RULE_MODE.get(rule) == "block"):
            rapor += 1
            print("[rapor] " + text)
    if ozet:
        per = Counter(r for r, _, _ in out)
        for rule in sorted(RULE_MODE):
            fc = Counter(f for r, f, _ in out if r == rule)
            mode = "engelleyici" if (STRICT or RULE_MODE[rule] == "block") else "rapor"
            print("ozet %s %-11s %d  %s" % (rule, mode, per.get(rule, 0), ", ".join("%s=%d" % kv for kv in fc.most_common(5))))
        for tgt, c in sorted(cross.items()):
            tag = "acik" if tgt in PUBLIC_HATS else "ozel"
            print("moduller-arasi %s %s x%d" % (tag, tgt, c))
        for (r, t), line in sorted(pairs.items()):
            print("ham-yuz %s:%d -> %s%s" % (r, line, t, "" if (r, t) in allowed else " (TABLODA YOK)"))
    print("check_modules: %d ihlal (engelleyici), %d rapor%s" % (blocking, rapor, " [--strict]" if STRICT else ""))
    return 1 if blocking else 0


def selftest():
    """M007 dedektoru gecici bir agacta: yasak ice alma ve kanit adi ates etmeli; yorum/dizedeki ad, kabuk modulu
    ve izinli sys yuzu ates etmemeli. Yalniz M007 satirlari karsilastirilir (gecici agacta M006 da ates eder)."""
    import contextlib
    import io
    import shutil
    import tempfile
    global ROOT
    saved = ROOT
    tmp = tempfile.mkdtemp(prefix="check_modules_selftest.")
    files = {
        "src/gl/gl_io.sats": "absview GL_IO\n",
        "src/sys/log_io.sats": "absview LOG_IO\n",
        "src/sys/libc.sats": "fun expf(x: float): float\n",
        "src/canvas/layer_view.sats": "absvtype LayerArena = ptr\n",
        "src/ui/color.sats": "fun hsv(h: float): float\n",
        # ates etmeli: 1 gl/gl_io, 2 canvas yuzu, 3 GL_IO adi
        "src/draw_engine/bad.dats": 'staload "gl/gl_io.sats"\nstaload "canvas/layer_view.sats"\n'
                                    "fun f(gio: !GL_IO | x: int): int = x\n",
        # ates etmeli: 1 sys/log_io, 2 ui yuzu, 3 LOG_IO adi
        "src/brushes/bad.dats": 'staload "sys/log_io.sats"\n#include "ui/color.sats"\nfun g(l: !LOG_IO | ): void = ()\n',
        # ates etmemeli: izinli sys yuzu, yorum ve dizede kanit adi
        "src/effect/ok.dats": 'staload "sys/libc.sats"\n// GL_IO yalniz kabukta\nval s = "X_IO"\n',
        # ates etmemeli: kabuk modulu
        "src/canvas/shell.dats": 'staload "gl/gl_io.sats"\nfun h(gio: !GL_IO | ): void = ()\n',
    }
    want = {
        ("src/draw_engine/bad.dats", 1), ("src/draw_engine/bad.dats", 2), ("src/draw_engine/bad.dats", 3),
        ("src/brushes/bad.dats", 1), ("src/brushes/bad.dats", 2), ("src/brushes/bad.dats", 3),
    }
    try:
        for r, text in files.items():
            os.makedirs(os.path.join(tmp, os.path.dirname(r)), exist_ok=True)
            with open(os.path.join(tmp, r), "w", encoding="utf-8") as fh:
                fh.write(text)
        os.makedirs(os.path.join(tmp, "tests"), exist_ok=True)
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            main(["--root", tmp])
        got = set()
        for l in buf.getvalue().splitlines():
            m = re.match(r"^M007 (\S+):(\d+) ", l)
            if m:
                got.add((m.group(1), int(m.group(2))))
    finally:
        ROOT = saved
        shutil.rmtree(tmp, ignore_errors=True)
    ok = got == want
    for miss in sorted(want - got):
        print("selftest FAIL M007 ates etmedi: %s:%d" % miss)
    for extra in sorted(got - want):
        print("selftest FAIL M007 yanlis alarm: %s:%d" % extra)
    print("check_modules --selftest: %s (M007 %d/%d)" % ("ok" if ok else "FAIL", len(got & want), len(want)))
    return 0 if ok else 1


if __name__ == "__main__":
    if "--selftest" in sys.argv[1:]:
        sys.exit(selftest())
    sys.exit(main(sys.argv[1:]))
