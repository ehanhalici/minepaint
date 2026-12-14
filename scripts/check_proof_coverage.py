#!/usr/bin/env python3
"""Tip/ispat koprusu kapsam kapisi (sinifli float: NzF/PosF/UnitF/NnF donduren her kurucu, src/sys/{nzfloat,fmath}.sats).
Sinif kosumlari imzadan URETILIR (scripts/gen_class_harness.py: tests/proofs/gen_class_<kok>.c ve proofs.list'in
`# >>> uretildi` blogundaki `cls.<ad>` satirlari); elle yazilmis kosumlar yalniz ek ozellik tasir.
  K001 kurucunun tests/proofs/proofs.list'te sinif kosumu yok (giris sutunu `g_<ad>`).
  K002 kosumun govdesi (harness dosyasinda `void g_<ad>(void) {` .. `}`) donus sinifinin degismezini o islevin sonucu
       uzerinde iddia etmiyor: bir MP_CHECK satirinda `inv_<sinif>(S_<ad>(...))` ya da `v = S_<ad>(...)` atanan v icin
       `inv_<sinif>(v)` (demette sinifli bilesen `v.atslab__k`). Sinif -> degismez (tests/proofs/proof.h): NzF(0) inv_nz,
       NzF(1)/PosF inv_pos, NzF(2) inv_geone, UnitF/NzF(~1) inv_unit, NnF/NzF(~2) inv_nn. Daha guclu sinif da kabul
       (STRONGER: geone -> pos -> nz, pos -> nn, unit -> nn). Yanlis sinif iddiasi ve hic iddia olmamasi ayni kimlik.
  K003 istisna tablosu (EXCEPTIONS: kurucu -> gerekce; yalniz kuculur) bayat: kurucu yok ya da kosum artik eslesiyor.
  K004 uretilmis dosya bayat: gen_class_<kok>.c ya da proofs.list uretilmis blogu yeniden uretimle (.sats'in bugunku
       imzalari) bayt bayt ayni degil (.sats degisti ama yeniden uretilmedi, ya da uretilmis metin elle duzenlendi) ya da
       uretici imzayi cevirmeyi reddetti (desteklenmeyen bicim).
K001/K002 kendi (ureticiden bagimsiz) donus sinifi ayristiricisiyla uretilmis kosumu capraz denetler: uretici hatasi
(yanlis sinif yazan) K004'te gorunmez, K002'de gorunur.
Bayat proofs.list satiri burada denetlenmez: kosumu olmayan satiri tests/proofs/run.sh zaten reddeder.
Tarama: `fun` bildirimleri; donus tipi son `:<...>` etiketinden sonraki kisimdir. Metin duzeyindedir: iddianin dogrulugu
CBMC'nindir, bu kapi iddianin VAR ve dogru sinifta oldugunu zorlar.
Kullanim: python3 scripts/check_proof_coverage.py [--selftest]  (--selftest gen_class_harness fiksturlerini de kosar)
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_class_harness  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SATS = ("src/sys/nzfloat.sats", "src/sys/fmath.sats")
LIST = "tests/proofs/proofs.list"
CLASS = re.compile(r"\b(NzF|PosF|UnitF|NnF)\b")
CLASS_ARG = re.compile(r"\b(?:NzF\((~?\d+)\)|(PosF|UnitF|NnF)\b)")
INV = {"0": "inv_nz", "1": "inv_pos", "2": "inv_geone", "~1": "inv_unit", "~2": "inv_nn",
       "PosF": "inv_pos", "UnitF": "inv_unit", "NnF": "inv_nn"}
STRONGER = {"inv_nz": {"inv_pos", "inv_geone"}, "inv_pos": {"inv_geone"}, "inv_geone": set(),
            "inv_nn": {"inv_pos", "inv_geone", "inv_unit"}, "inv_unit": set()}
# K002 istisnalari: kurucu -> gerekce (yalniz kuculur; bayat satir K003). Bugun bos.
EXCEPTIONS = {}


def classed_ctors(text, with_class=False):
    """Bildirimleri (`fun ad ... :<e> DONUS`) ayirir; DONUS sinifli float iceren adlar. with_class: (ad, degismez,
    demet bileseni ya da None)."""
    code = re.sub(r"//[^\n]*", "", text)
    out = []
    parts = re.split(r"(?m)^(?=fun\s)", code)
    for p in parts:
        m = re.match(r"fun\s+(\w+)", p)
        if not m:
            continue
        decl = re.split(r"\n\s*\n|\n(?=[a-z#])", p, maxsplit=1)[0] if "\n" in p else p
        tags = list(re.finditer(r":<[^>]*>", decl))
        if not tags:
            continue
        ret = re.split(r"(?<![<>=!])=(?!=)", decl[tags[-1].end():], maxsplit=1)[0]
        if CLASS.search(ret):
            out.append((m.group(1),) + ret_class(ret) if with_class else m.group(1))
    return out


def ret_class(ret):
    """Donus tipinin degismezi ve (demetse) sinifli bilesenin indeksi."""
    ret = ret.strip()
    comp = None
    if ret.startswith("@("):
        parts = [x.strip() for x in ret[2:ret.rindex(")")].split(",")]
        comp = next(i for i, x in enumerate(parts) if CLASS.search(x))
        ret = parts[comp]
    m = CLASS_ARG.search(ret)
    return (INV.get(m.group(1) or m.group(2)), comp)


def list_entries(text):
    """giris -> harness dosyasi"""
    ents = {}
    for line in text.splitlines():
        if line.startswith("#") or "|" not in line:
            continue
        cols = line.split("|")
        if len(cols) > 2:
            ents.setdefault(cols[2].strip(), cols[1].strip())
    return ents


def harness_body(text, entry):
    """(govde, govdenin ilk satir no) ya da None"""
    m = re.search(r"(?m)^void %s\(void\) \{" % re.escape(entry), text)
    if not m:
        return None
    end = text.find("\n}\n", m.end())
    return text[m.start():end if end >= 0 else len(text)], text.count("\n", 0, m.start()) + 1


def claims(body, fn, comp):
    """govdede S_<fn> sonucuna MP_CHECK ile verilen degismez adlari"""
    vars_ = set(re.findall(r"\b(\w+)\s*=\s*S_%s\(" % re.escape(fn), body))
    sel = "" if comp is None else r"\.atslab__%d\b" % comp
    alts = [r"S_%s\(" % re.escape(fn)] if comp is None else []
    alts += [r"%s%s" % (re.escape(v), sel) + (r"\s*\)" if comp is None else "") for v in vars_]
    got = set()
    for line in body.splitlines():
        if "MP_CHECK" not in line or not alts:
            continue
        for m in re.finditer(r"\b(inv_\w+)\(\s*(?:%s)" % "|".join(alts), line):
            got.add(m.group(1))
    return got


def check(ctors, entries, read=None, exceptions=None):
    """ctors: [(ad, degismez, bilesen)]; entries: giris -> harness; read(harness) -> metin."""
    exceptions = EXCEPTIONS if exceptions is None else exceptions
    errs, matched = [], set()
    for fn, inv, comp in ctors:
        ent = "g_" + fn
        if ent not in entries:
            errs.append("K001 %s: %s sinifli float donduruyor, %s'te %s kosumu yok" % (LIST, fn, LIST, ent))
            continue
        path = "tests/proofs/" + entries[ent]
        hb = harness_body(read(path), ent) if read else None
        if hb is None:
            errs.append("K002 %s: %s govdesi bulunamadi (%s)" % (path, ent, fn))
            continue
        got = claims(hb[0], fn, comp)
        if inv in got or got & STRONGER[inv]:
            matched.add(fn)
            continue
        if fn in exceptions:
            continue
        what = "hic sinif iddiasi yok" if not got else "yanlis sinif iddiasi (%s)" % ", ".join(sorted(got))
        errs.append("K002 %s:%d %s: %s sonucu icin %s bekleniyor, %s" % (
            path, hb[1], ent, fn, inv + ("" if comp is None else " (bilesen %d)" % comp), what))
    names = {c[0] for c in ctors}
    for fn in sorted(exceptions):
        if fn not in names or fn in matched:
            errs.append("K003 scripts/check_proof_coverage.py: EXCEPTIONS bayat satir %s (%s)" % (
                fn, "kurucu yok" if fn not in names else "kosum artik eslesiyor"))
    return errs


def stale(read):
    """K004: uretilmis dosyalar yeniden uretimle ayni mi (read: kok-goreli yol -> metin)"""
    try:
        bad = gen_class_harness.stale(read)
    except gen_class_harness.GenError as e:
        return ["K004 scripts/gen_class_harness.py: imza cevrilemedi: %s" % e]
    return ["K004 %s:%d: uretilmis dosya %s; python3 scripts/gen_class_harness.py ile yeniden uretin" % (
        p, ln, "yok" if ln == 0 else "bayat (yeniden uretimden farkli; ilk fark bu satirda)") for p, ln in bad]


def selftest():
    sats = ("fun a_pos(x: float):<> NzF(1)\n// fun yorum(): NzF(1)\nfun b_plain(x: float):<> float\n"
            "fun c_pair(x: float):<> @(bool, UnitF)\nfun d_arg(x: NzF(1)):<> float\n"
            "fun e_wrong(x: float):<> UnitF\nfun f_none(x: float):<> NnF\nfun g_geone(x: float):<> NzF(2)\n")
    got = classed_ctors(sats, True)
    ok = [g[0] for g in got] == ["a_pos", "c_pair", "e_wrong", "f_none", "g_geone"]
    ok = ok and got[1] == ("c_pair", "inv_unit", 1) and got[4] == ("g_geone", "inv_geone", None)
    h = ("void g_a_pos(void) {\n  float r = S_a_pos(x);\n  MP_CHECK(inv_geone(r) && 1, \"daha guclu\");\n}\n"
         "void g_e_wrong(void) {\n  MP_CHECK(inv_pos(S_e_wrong(x)), \"yanlis sinif\");\n}\n"
         "void g_f_none(void) {\n  float r = S_f_none(x);\n  MP_ASSUME_TYPE(inv_nn(r));\n  MP_CHECK(r == r, \"sinifsiz\");\n}\n"
         "void g_g_geone(void) {\n  MP_CHECK(inv_geone(S_g_geone(x)), \"dogru\");\n}\n")
    ents = {"g_a_pos": "h.c", "g_e_wrong": "h.c", "g_f_none": "h.c", "g_g_geone": "h.c"}
    e = check(got, ents, lambda p: h, {"g_geone": "gerekce", "yok_boyle": "gerekce"})
    want = [("K001", "c_pair"), ("K002", "e_wrong", "yanlis sinif"), ("K002", "f_none", "hic sinif"),
            ("K003", "g_geone"), ("K003", "yok_boyle")]
    ok = ok and len(e) == len(want) and all(e[i].startswith(w[0]) and all(x in e[i] for x in w[1:])
                                            for i, w in enumerate(want))
    # demet: yanlis bilesen kabul edilmez
    e2 = check([("c_pair", "inv_unit", 1)], {"g_c_pair": "h.c"}, lambda p: (
        "void g_c_pair(void) {\n  t r = S_c_pair(x);\n  MP_CHECK(inv_unit(r.atslab__0), \"\");\n}\n"), {})
    ok = ok and len(e2) == 1 and e2[0].startswith("K002")
    # K004: fikstur .sats'tan uretilen dosyalar; biri bayat (elle zayiflatilmis), biri yok, liste blogu guncel
    sats = {gen_class_harness.SATS[0]: "fun a_pos{n,d:pos}(l: FLit(n, d)):<> NzF(1)\n",
            gen_class_harness.SATS[1]: "fun q(b: UnitF):<> UnitF\n"}
    want = gen_class_harness.expected(lambda p: sats[p] if p in sats else "# liste\n")
    gc = "tests/proofs/gen_class_nzfloat.c"
    disk = dict(sats, **{LIST: want[LIST], gc: want[gc].replace("inv_pos(r)", "inv_nz(r)")})

    def rd(p):
        if p not in disk:
            raise OSError(p)
        return disk[p]
    e3 = stale(rd)
    ok = ok and len(e3) == 2 and e3[0].startswith("K004 tests/proofs/gen_class_fmath.c") \
        and e3[1].startswith("K004 " + gc)
    disk[gc], disk["tests/proofs/gen_class_fmath.c"] = want[gc], want["tests/proofs/gen_class_fmath.c"]
    ok = ok and stale(rd) == []
    disk[gen_class_harness.SATS[1]] = "fun q(b: NnF):<> UnitF\n"  # .sats degisti, yeniden uretilmedi
    e4 = stale(rd)
    ok = ok and len(e4) == 2 and {x.split()[1].split(":")[0] for x in e4} == {"tests/proofs/gen_class_fmath.c", LIST}
    disk[gen_class_harness.SATS[1]] = "fun q(b: ptr):<> UnitF\n"  # cevrilemeyen imza: sessiz gecis yok
    e5 = stale(rd)
    ok = ok and len(e5) == 1 and e5[0].startswith("K004 scripts/gen_class_harness.py: imza cevrilemedi")
    print("check_proof_coverage selftest: %s" % ("GECTI" if ok else "BASARISIZ %s %s %s %s %s" % (e, e2, e3, e4, e5)))
    return 0 if ok and gen_class_harness.selftest() == 0 else 1


def main(argv):
    if "--selftest" in argv:
        return selftest()
    ctors = []
    for s in SATS:
        with open(os.path.join(ROOT, s)) as fh:
            ctors += classed_ctors(fh.read(), True)
    with open(os.path.join(ROOT, LIST)) as fh:
        entries = list_entries(fh.read())

    def read(path):
        with open(os.path.join(ROOT, path)) as fh:
            return fh.read()
    errs = check(ctors, entries, read) + stale(read)
    for e in errs:
        print(e)
    print("ispat kapsami: %d sinifli kurucu, %d ihlal (uretilmis kosum + sinif iddiasi + tazelik)" % (len(ctors), len(errs)))
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
