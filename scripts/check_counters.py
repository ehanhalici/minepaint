#!/usr/bin/env python3
"""Sayac tablosu (Faz 9 madde 6): modul basina sekiz sayac; sayac yalniz iner. Taban scripts/counters.toml'dadir.

Kullanim:
  python3 scripts/check_counters.py [--strict]   tabana karsi denetle (C sayaclari icin nix-shell: PATSHOME)
  python3 scripts/check_counters.py --freeze     sayac dustuyse tabani yeni (dusuk) degerlere indir; buyume varsa reddeder
  python3 scripts/check_counters.py --tablo      guncel tablo (taban farkiyla)
  python3 scripts/check_counters.py --selftest   sayaclarin ve karsilastirmanin oz-sinamasi (nix gerekmez)

Modul = src/<dizin> (src/main.dats -> main). Sayaclar:
  etki_cagrisi        kaynak: imzasinda `!<AD>_IO` kanit parametresi olan islevlerin (fun/fn/fnx; .sats ya da .dats)
                      cagri yerleri. Bildirim/implement basligi cagri sayilmaz.
  kanitsiz_aritmetik  uretilen C (patsopt --debug, CMake bayraklari): kaynagi (emit_instr loc0) src/ altinda olan prelude
                      tamsayi aritmetik ilkelleri atspre_g[01](int|uint)_(add|sub|mul|div|mod|nmod|neg|abs|succ|pred)_*
                      (kayan toplama/carpma serbesttir ve sayilmaz; kayan bolme T004).
                      src/sys/bounded_int.hats'in kanitli alti int32 ilkeli (check_tailcall PROVED_INT32) haric. Ayri
                      (kaynak:satir, ilkel) cifti bir sayilir: bir sablon iki birimde orneklense de kaynakta bir yerdir.
                      Kaynagi prelude olan sablon govdeleri (dizi indeks hesabi vb.) sayilmaz: guvenilen prelude'dur.
  cast_airlock        uretilen C: kaynagi src/ olan sayisal donusumler atspre_g[01](int|uint|float)2(int|uint|float)_*
                      (ayni ayrik-yer kurali) + kaynak: calisma zamani daraltma/durma cagri yerleri (check_paranoid
                      PX13 adlari: airlock_nat/below/span/word/cstr_at, anth_die_*, anth_require, nat_try, ix_try).
  olamaz_dali         VEKIL: check_paranoid PX38 sessiz varsayilan dallari (`else 0`, `=> 0`, `else ""`; kapsamli case+
                      kurucu kolu ve bool 0/1 kodlamasi haric). S4: gercek "olamaz" dali grep ile olculemez, modul
                      okumasiyla bulunur ve kanitla silinir; vekil bu dallarin ust sinirini izler.
  bool_bayrak         kaynak: fun/fn/fnx/prfun basliklarindaki `ad: bool` parametreleri (S7). .sats bildirimi ve
                      .dats tanimi ayri yerlerdir; implement basligi tip tasimadigindan sayilmaz.
  yakit               kaynak: adi `fuel`/`yakit` iceren tanimlayici (yorum/dize disinda). Bugun 0; yalniz 0 kalabilir.
  if_derinligi        kaynak: check_paranoid PX46 bulgulari (`if` ic ice derinligi > 2; `else if` zinciri derinlestirmez;
                      girintiye dayali sezgisel). Faz 10: kalanlar libm algoritmalari ve sahne yuruyucusu (sicak yol).
  kopya_pencere       kaynak: COPY_W ardisik normallestirilmis satirlik pencerenin (yorum atilir, bosluk tek, bos ve
                      staload/#include satiri atlanir) src'de birden cok yerde gecmesi; her gecis kendi modulune bir
                      sayilir (moduller arasi kopya iki module de). COPY_SKIP_MODULES sayilmaz: brushes veri tablolari
                      (art_* uretilmis, digerleri ayar tablosu; kopya orada veridir, kod degil).

Hile yok (belge 6. madde): cast saran yardimci, literali makroda gizleme, isi baska dizine tasima, yalniz cozucuye sinir
veren calisma zamani dali sayaci dusurmez. Sayaclar kaynak yerini olcer (sarmalayicinin govdesi de src/ altindadir;
makro govdesi uretilen C'de kaynak satiriyla gelir); dizin tasima baska modulun sayacini buyutur (C001).

Kurallar:
  C001 modul sayaci tabani ASTI (engelleyici; sayac yalniz iner)
  C002 taban bayat: gercek sayi tabandan dusuk (engelleyici; `--freeze` ile indirin, kazanc kilitlenir)
  C003 taban HEAD'e gore buyudu (elle yukseltme; --strict ile engelleyici, yoksa [rapor]; gerekce commit mesajinda)
  C004 C sayaclari uretilemedi (patsopt basarisiz / PATSHOME yok): sayilamayan birim sessizce gecmez
"""
import os
import re
import subprocess
import sys
import tempfile
from collections import defaultdict
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
from check_rules import mask_source  # noqa: E402
import check_paranoid  # noqa: E402

BASE = os.path.join(HERE, "counters.toml")
KEYS = ("etki_cagrisi", "kanitsiz_aritmetik", "cast_airlock", "olamaz_dali", "bool_bayrak", "yakit", "if_derinligi",
        "kopya_pencere")
C_KEYS = ("kanitsiz_aritmetik", "cast_airlock")
BOUNDED_INT_HATS = "src/sys/bounded_int.hats"
PROVED_INT32 = frozenset("atspre_g0int_%s_int32" % o for o in ("add", "sub", "mul", "neg", "div", "nmod"))
# prelude g1uint_{sub,pred,div,mod}: on kosul imzada (i >= j, i > 0, j > 0), sonuc kanitli (check_tailcall T003u ile ayni)
PRELUDE_PROVED_UINT = re.compile(r"atspre_g1uint_(?:sub|pred|div|mod)_\w+$")
# sys/bounded_uint.hats'in kanitli isaretsiz ilkelleri (check_tailcall PROVED_UINT)
PROVED_UINT = frozenset(["atspre_g0uint_%s_uint32" % o for o in ("add", "mul", "succ", "lsl")] +
                        ["atspre_g0uint_%s_uintptr" % o for o in ("add", "mul", "succ")])
EMIT_LOC = re.compile(r"emit_instr: loc0 = (\S+?): \d+\(line=(\d+), offs=(\d+)\)")
ARITH_RE = re.compile(r"\b(atspre_g[01](?:int|uint)_(?:add|sub|mul|div|mod|nmod|neg|abs|succ|pred)_\w+)\(")
CONV_RE = re.compile(r"\b(atspre_g[01](?:int|uint|float)2(?:int|uint|float)_\w+)\(")
# check_paranoid PX13 ile ayni adlar (calisma zamani daraltma/durma)
AIRLOCK_RE = re.compile(r"\b(airlock_nat|airlock_below|airlock_span|airlock_word|airlock_cstr_at|anth_die_\w+|"
                        r"anth_require|nat_try|ix_try)\s*[({<]")
# check_paranoid PX38 ile ayni kalip ve istisnalar
SILENT_RE = re.compile(r"\belse\s+(0|\"\")\s*$|=>\s*(0|\"\")\s*$|\belse\s+(0|\"\")\s*\)")
CTOR_ARM_RE = re.compile(r"^\s*\|\s*[A-Z]\w*\s*(\([^()]*\))?\s*$")
BOOL_CODE_RE = re.compile(r"\bthen\s+1\s+else\s+0\b")
HDR_RE = re.compile(r"^[ \t]*(?:extern[ \t]+)?(fun|fn|fnx|prfun|and)\b[ \t]*(?:\{[^}]*\}[ \t]*)*(\w+)")
DECL_LINE_RE = re.compile(r"^[ \t]*(?:extern[ \t]+)?(?:fun|fn|fnx|prfun|prfn|castfn|and|implement|primplement|val|var|"
                          r"typedef|vtypedef|datatype|datavtype|dataprop|dataview|absvtype|abstype|absprop|absview|"
                          r"assume|staload|#include|#define|macdef|local|in|end|stacst|sortdef)\b")
EFF_PARAM_RE = re.compile(r"!\s*[A-Z][A-Z0-9]*_IO\b")
BOOL_PARAM_RE = re.compile(r"\b\w+\s*:\s*bool\b")   # bool(b) indisli bool da bayraktir
FUEL_RE = re.compile(r"\b\w*(?:fuel|yakit)\w*\b", re.I)
SRC_EXT = (".dats", ".sats", ".hats")
COPY_W = 6
COPY_SKIP_MODULES = frozenset(["brushes"])
COPY_SKIP_LINE_RE = re.compile(r"^(?:staload|dynload|#include)\b")


def module_of(rel):
    parts = rel.split("/")
    if len(parts) < 2 or parts[0] != "src":
        return None
    return parts[1] if len(parts) > 2 else os.path.splitext(parts[1])[0]


def headers(bare_lines):
    """[(satir_indeksi, ad, baslik_metni)]: baslik bir sonraki bildirim satirinda ya da en ust duzey `=`'de biter."""
    out = []
    n = len(bare_lines)
    for i, b in enumerate(bare_lines):
        m = HDR_RE.match(b)
        if not m:
            continue
        parts = [b[m.end():]]
        j = i + 1
        while j < n and j < i + 40 and not DECL_LINE_RE.match(bare_lines[j]):
            parts.append(bare_lines[j])
            j += 1
        text = "\n".join(parts)
        d = 0
        for k, c in enumerate(text):
            if c in "([{":
                d += 1
            elif c in ")]}":
                d -= 1
            elif c == "=" and d == 0 and (k == 0 or text[k - 1] not in "<>=!:") and text[k + 1:k + 2] not in ("=", ">"):
                text = text[:k]
                break
        out.append((i, m.group(2), m.group(0) + text))
    return out


def source_counts(files):
    """files: {rel: metin}. Kaynak sayaclari: {modul: {anahtar: sayi}} (C sayaclarinin airlock kismi dahil)."""
    masked = {}
    eff_names = set()
    for rel, text in files.items():
        code, bare, _ = mask_source(text, True)
        masked[rel] = (code.split("\n"), bare.split("\n"))
        for _, name, hdr in headers(masked[rel][1]):
            if EFF_PARAM_RE.search(hdr):
                eff_names.add(name)
    eff_call = re.compile(r"\b(%s)\s*(?:<[^<>]*>\s*)?\(" % "|".join(sorted(map(re.escape, eff_names)))) if eff_names else None
    res = defaultdict(lambda: dict.fromkeys(KEYS, 0))
    windows = defaultdict(list)
    for rel, (code, _) in sorted(masked.items()):
        mod = module_of(rel)
        if mod is None or mod in COPY_SKIP_MODULES:
            continue
        norm = [n for n in (" ".join(l.split()) for l in code) if n and not COPY_SKIP_LINE_RE.match(n)]
        for k in range(len(norm) - COPY_W + 1):
            windows["\n".join(norm[k:k + COPY_W])].append(mod)
    for mods in windows.values():
        if len(mods) > 1:
            for mod in mods:
                res[mod]["kopya_pencere"] += 1
    for rel, (code, bare) in sorted(masked.items()):
        mod = module_of(rel)
        if mod is None:
            continue
        c = res[mod]
        hdr_lines = {}
        for i, name, hdr in headers(bare):
            hdr_lines[i] = name
            c["bool_bayrak"] += len(BOOL_PARAM_RE.findall(hdr))
        if rel.endswith(".dats"):
            c["if_derinligi"] += len(check_paranoid.rule_if_depth(check_paranoid.Src(rel, files[rel])))
        for i, b in enumerate(bare):
            if eff_call:
                for m in eff_call.finditer(b):
                    if i in hdr_lines and hdr_lines[i] == m.group(1) and b.find(m.group(1)) == m.start():
                        continue   # bildirim/tanim basligi
                    if re.search(r"\b(?:implement|primplement)\s*(?:\{[^}]*\}\s*)*$", b[:m.start()]):
                        continue
                    c["etki_cagrisi"] += 1
            for m in AIRLOCK_RE.finditer(b):
                if re.search(r"\b(?:fun|fn|fnx|prfun|implement|and)\s*(?:\{[^}]*\}\s*)*$", b[:m.start()]):
                    continue
                c["cast_airlock"] += 1
            c["yakit"] += len(FUEL_RE.findall(b))
            l = code[i]
            m = SILENT_RE.search(l)
            if m:
                if "=>" in m.group(0):
                    exempt = bool(CTOR_ARM_RE.match(l[:l.index("=>", m.start())]))
                else:
                    exempt = bool(BOOL_CODE_RE.search(l))
                if not exempt:
                    c["olamaz_dali"] += 1
    return res


def c_sites(ctext, root):
    """Uretilen C metninden (kaynak_rel:satir, ilkel, tur) kumesi; yalniz kaynagi root/src altinda olanlar."""
    out, loc = set(), None
    for line in ctext.split("\n"):
        m = EMIT_LOC.search(line)
        if m:
            loc = (m.group(1), m.group(2))
            continue
        if loc is None:
            continue
        src = os.path.relpath(loc[0], root) if os.path.isabs(loc[0]) else loc[0]
        if not src.startswith("src/"):
            continue
        for op in ARITH_RE.findall(line):
            if (op in PROVED_INT32 and src == BOUNDED_INT_HATS) or (op in PROVED_UINT and src.endswith("bounded_uint.hats")) \
                    or PRELUDE_PROVED_UINT.match(op):
                continue
            out.add(("%s:%s" % (src, loc[1]), op, "kanitsiz_aritmetik"))
        for op in CONV_RE.findall(line):
            out.add(("%s:%s" % (src, loc[1]), op, "cast_airlock"))
    return out


def patsopt_flags():
    ph = os.environ["PATSHOME"]
    f = []
    for d in (os.path.join(ROOT, "src"), os.path.join(ROOT, "src", "draw_engine"), ph, os.path.join(ph, "share")):
        f += ["-IATS", d]
    return f


def c_unit(job):
    rel, tmp = job
    cfile = os.path.join(tmp, re.sub(r"[^A-Za-z0-9]", "_", rel) + ".c")
    p = subprocess.run(["patsopt", "--debug", "--debug2"] + patsopt_flags() + ["-o", cfile, "-d", rel],
                       cwd=ROOT, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
    if p.returncode != 0 or not os.path.exists(cfile):
        return rel, None, p.stderr.decode(errors="replace").strip().splitlines()[-1:] or ["?"]
    with open(cfile, errors="replace") as fh:
        sites = c_sites(fh.read(), ROOT)
    os.unlink(cfile)
    return rel, sites, None


def c_counts(units):
    """{modul: {anahtar: sayi}} ve hata listesi. Ayri yerler tum birimler uzerinden birlestirilir."""
    if not os.environ.get("PATSHOME"):
        return {}, [("C004", "PATSHOME tanimli degil: C sayaclari (kanitsiz_aritmetik, cast_airlock) uretilemedi "
                             "(nix-shell icinde calistirin)")]
    jobs = min(int(os.environ.get("MP_GATE_JOBS", "3")), os.cpu_count() or 2)
    sites, errs = set(), []
    with tempfile.TemporaryDirectory(prefix="check_counters_") as tmp:
        with ProcessPoolExecutor(max_workers=jobs) as ex:
            for rel, s, err in ex.map(c_unit, [(u, tmp) for u in units]):
                if s is None:
                    errs.append(("C004", "%s: patsopt basarisiz: %s" % (rel, err[0][:200])))
                else:
                    sites |= s
    res = defaultdict(lambda: dict.fromkeys(C_KEYS, 0))
    for where, _, key in sites:
        mod = module_of(where.split(":")[0])
        if mod:
            res[mod][key] += 1
    return res, errs


def load_tree():
    files, units = {}, []
    for d, _, fs in os.walk(os.path.join(ROOT, "src")):
        for f in sorted(fs):
            if f.endswith(SRC_EXT):
                p = os.path.join(d, f)
                rel = os.path.relpath(p, ROOT)
                with open(p, encoding="utf-8", errors="replace") as fh:
                    files[rel] = fh.read()
                if f.endswith(".dats"):
                    units.append(rel)
    return files, sorted(units)


def current(files, units, with_c=True):
    res = source_counts(files)
    errs = []
    if with_c:
        cc, errs = c_counts(units)
        for mod, kv in cc.items():
            for k, v in kv.items():
                res[mod][k] += v
    return {m: dict(kv) for m, kv in res.items()}, errs


# ---------------------------------------------------------------- taban dosyasi

HEADER = """\
# scripts/counters.toml: modul sayac tabani (scripts/check_counters.py okur ve yazar; elle BUYUTMEYIN).
# Sayac yalniz iner: gercek > taban -> C001 (engelleyici); gercek < taban -> C002 bayat taban (engelleyici;
# `python3 scripts/check_counters.py --freeze` indirir). Elle yukseltme HEAD'e gore C003 (--strict ile engelleyici).
# Sayaclarin tanimi check_counters.py ust aciklamasindadir.
"""


def load_base(text):
    import tomllib
    data = tomllib.loads(text)
    return {m: {k: int(v) for k, v in kv.items()} for m, kv in data.get("sayac", {}).items()}


def dump_base(base):
    out = [HEADER]
    for m in sorted(base):
        out.append("\n[sayac.%s]\n" % m)
        for k in KEYS:
            out.append("%s = %d\n" % (k, base[m].get(k, 0)))
    return "".join(out)


def head_base():
    try:
        p = subprocess.run(["git", "show", "HEAD:scripts/counters.toml"], cwd=ROOT, capture_output=True, text=True)
    except OSError:
        return None
    return load_base(p.stdout) if p.returncode == 0 else None


def compare(cur, base, keys=KEYS):
    """[(kural, metin)]: C001 buyume, C002 bayat taban."""
    out = []
    for m in sorted(set(cur) | set(base)):
        for k in keys:
            c = cur.get(m, {}).get(k, 0)
            b = base.get(m, {}).get(k, 0)
            if m in base and k not in base[m]:
                if c:   # tabanda henuz olmayan yeni sayac: buyume degil, --freeze ile tabana yazilir
                    out.append(("C002", "%s.%s: yeni sayac tabanda yok (%d; --freeze)" % (m, k, c)))
                continue
            if c > b:
                out.append(("C001", "%s.%s: %d > taban %d (sayac yalniz iner; artisi geri alin)" % (m, k, c, b)))
            elif c < b:
                out.append(("C002", "%s.%s: %d < taban %d (kazanci kilitlemek icin --freeze)" % (m, k, c, b)))
    return out


def growth_vs_head(base, head, keys=KEYS):
    out = []
    if head is None:
        return out
    for m in sorted(base):
        for k in keys:
            if m in head and k not in head[m]:
                continue   # HEAD'de olmayan yeni sayac
            b, h = base[m].get(k, 0), head.get(m, {}).get(k, 0)
            if b > h:
                out.append(("C003", "scripts/counters.toml %s.%s: taban HEAD'e gore buyudu %d -> %d" % (m, k, h, b)))
    return out


def table(cur, base):
    w = max([len(m) for m in cur] + [6])
    lines = ["%-*s %s" % (w, "modul", " ".join("%18s" % k for k in KEYS))]
    for m in sorted(cur):
        cells = []
        for k in KEYS:
            c, b = cur[m].get(k, 0), base.get(m, {}).get(k, 0)
            cells.append("%18s" % (str(c) if c == b else "%d(taban %d)" % (c, b)))
        lines.append("%-*s %s" % (w, m, " ".join(cells)))
    tot = [sum(cur[m].get(k, 0) for m in cur) for k in KEYS]
    lines.append("%-*s %s" % (w, "TOPLAM", " ".join("%18d" % t for t in tot)))
    return lines


# ---------------------------------------------------------------- oz-sinama

def selftest():
    fails = []

    def eq(what, got, want):
        if got != want:
            fails.append("%s: %r != %r" % (what, got, want))
    files = {
        "src/zz/io.sats": "fun zz_draw(gio: !GL_IO | x: int): void\nfun zz_pure(x: int, f: bool): int\n"
                          "fun zz_two(a: bool,\n            b: bool(b)): int\nfun zz_ret(x: int): bool\n",
        "src/zz/use.dats": "implement zz_draw(gio | x) = ()\n"
                           "fn zz_go(gio: !GL_IO | ok: bool): void = (zz_draw(gio | 1); zz_draw(gio | 2))\n"
                           "val a = airlock_below(3)  // airlock_nat( yorumda sayilmaz\n"
                           "val s = \"zz_draw(gio | 3) fuel\"\n"
                           "fn zz_d(x: int): int = if x > 0 then x else 0\n"
                           "fn zz_e(b: bool): int = if b then 1 else 0\n"
                           "fn zz_k(x: k): int = case+ x of\n  | K0() => 0\n  | _ => 0\n"
                           "fn zz_fuel(yakit_n: int): int = yakit_n\n",
        "src/main.dats": "fn main0(): void = ()\n",
        "src/cp/a.dats": "staload \"x.sats\"\n" + "".join("val c%d = %d\n" % (i, i) for i in range(7)),
        "src/cp/b.dats": "// yorum\n" + "".join("val  c%d = %d  // %d\n" % (i, i, i) for i in range(6)),
        "src/brushes/t.dats": "".join("val c%d = %d\n" % (i, i) for i in range(6)),
    }
    cur = source_counts(files)
    eq("etki_cagrisi", cur["zz"]["etki_cagrisi"], 2)
    eq("bool_bayrak", cur["zz"]["bool_bayrak"], 5)   # zz_pure f, zz_two a b, zz_go ok, zz_e b
    eq("cast_airlock (kaynak)", cur["zz"]["cast_airlock"], 1)
    eq("olamaz_dali", cur["zz"]["olamaz_dali"], 2)   # else 0, | _ => 0 (kurucu kolu ve bool kodlamasi haric)
    eq("yakit", cur["zz"]["yakit"], 3)               # zz_fuel, yakit_n x2 (dize/yorum haric)
    eq("main modulu", "main" in cur, True)
    eq("kopya_pencere", cur["cp"]["kopya_pencere"], 2)   # a ve b ayni 6 satir (yorum/bosluk/staload atilir); brushes sayilmaz
    ctext = ("/* emit_instr: loc0 = /r/src/zz/use.dats: 10(line=4, offs=1) */\n"
             "tmp1 = atspre_g0float_add_float(a, b) ; tmp2 = atspre_g0float_add_float(c, d) ;\n"
             "tmp3 = atspre_g0int2float_int_float(n) ;\n"
             "/* emit_instr: loc0 = /r/src/sys/bounded_int.hats: 10(line=9, offs=1) */\n"
             "tmp4 = atspre_g0int_add_int32(a, b) ; tmp5 = atspre_g1int_add_int(a, b) ;\n"
             "/* emit_instr: loc0 = /nix/prelude/DATS/array.dats: 10(line=9, offs=1) */\n"
             "tmp6 = atspre_g0uint_mul_size(a, b) ;\n")
    s = c_sites(ctext, "/r")
    eq("c_sites", sorted((w, k) for w, _, k in s),
       [("src/sys/bounded_int.hats:9", "kanitsiz_aritmetik"), ("src/zz/use.dats:4", "cast_airlock")])
    base = {"zz": {"etki_cagrisi": 2, "bool_bayrak": 6}, "eski": {"yakit": 1}}
    got = sorted(r for r, _ in compare({"zz": {"etki_cagrisi": 3, "bool_bayrak": 6}}, base))
    eq("compare", got, ["C001", "C002"])
    eq("growth_vs_head", [r for r, _ in growth_vs_head({"zz": {"yakit": 1}}, {"zz": {"yakit": 0}})], ["C003"])
    eq("dump/load", load_base(dump_base({"zz": dict.fromkeys(KEYS, 4)})), {"zz": dict.fromkeys(KEYS, 4)})
    for f in fails:
        print("SELFTEST HATA " + f)
    print("check_counters selftest: %s" % ("BASARISIZ" if fails else "GECTI"))
    return 1 if fails else 0


def main(argv):
    if "--selftest" in argv:
        return selftest()
    strict = "--strict" in argv
    files, units = load_tree()
    cur, errs = current(files, units)
    for r, msg in errs:
        print("%s %s" % (r, msg))
    if errs:
        print("check_counters: %d hata (sayilamayan birim)" % len(errs))
        return 1
    base_text = open(BASE).read() if os.path.exists(BASE) else ""
    base = load_base(base_text) if base_text else {}
    if "--tablo" in argv:
        print("\n".join(table(cur, base)))
        return 0
    found = compare(cur, base)
    if "--freeze" in argv:
        grow = [f for f in found if f[0] == "C001"] if base_text else []   # ilk taban: dosya yoksa yazilir
        if grow:
            for r, msg in grow:
                print("%s %s" % (r, msg))
            print("check_counters --freeze: buyume var, taban yukseltilmez")
            return 1
        with open(BASE, "w") as fh:
            fh.write(dump_base(cur))
        print("check_counters --freeze: %s yazildi (%d modul)" % (os.path.relpath(BASE, ROOT), len(cur)))
        return 0
    head = growth_vs_head(base, head_base())
    n = 0
    for r, msg in found:
        print("%s %s" % (r, msg))
        n += 1
    for r, msg in head:
        print("%s%s %s" % ("" if strict else "[rapor] ", r, msg))
        n += 1 if strict else 0
    print("check_counters: %d modul, %d ihlal" % (len(cur), n))
    return 1 if n else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
