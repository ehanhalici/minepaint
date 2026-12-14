#!/usr/bin/env python3
"""Tip/ispat koprusu adim 2: sinifli float (NzF/PosF/UnitF/NnF) donduren her kurucunun CBMC sinif kosumunu .sats
IMZASINDAN uretir; tip iddiasi ile ispat iddiasi elle kopyalanmaz, ayrisamaz.

Kaynak: src/sys/nzfloat.sats ve src/sys/fmath.sats (`fun` bildirimleri; donus tipi son `:<...>` etiketinden sonrasi).
Cikti (elle DUZENLENMEZ; scripts/check_proof_coverage.py K004 yeniden uretimle karsilastirir):
  tests/proofs/gen_class_<kok>.c   .sats basina bir dosya: `#include "sys_<kok>_dats.c"` (uretilen C; ayna yok) ve
                                   kurucu basina `void g_<ad>(void)` kosumu.
  tests/proofs/proofs.list         `# >>> uretildi` .. `# <<< uretildi` blogu: kurucu basina `cls.<ad>` satiri (ek
                                   birim: diger .sats'in .dats'i; ek bayrak yok, varsayilan denetimlerin hepsi acik).
Ceviri (imza -> kosum):
  arguman  float/double           -> nondet_float()/nondet_double(), varsayim yok (her bit deseni)
           int(n)                 -> nondet_int(); n'nin statik kisitlari varsayilir
           FLit(n, d)             -> tablo etiketi i < FLIT_COUNT, cagriya TAG(i); n -> FLIT_NUM[i], d -> FLIT_DEN[i]
           NzF(k) / PosF / UnitF / NnF -> MP_ASSUME_TYPE(inv_*(x))
           NzF(s), s statik       -> s'nin kendi kisitlarinin izin verdigi siniflarin birlesimi (s in [-10, 10] uzerinde
                                     degerlendirilir; s < ~2 izinliyse sinif tanimsiz: HATA); daha guclu sinif birlesimde
                                     duser (geone < pos < nz; pos, geone, unit < nn)
  statik   {a,b:int|nat|pos | g1; g2} -> nat: >= 0, pos: > 0; her g MP_ASSUME_TYPE((__int128) ...) (ATS `~k` -> -k,
           `=` -> ==, `<>` -> !=)
  sonuc    sinifli tip            -> MP_CHECK(inv_*(r), ...); demette (`@(..)`) sinifli bilesen k: r.atslab__k
Desteklenmeyen bicim (baska arguman tipi, varolussal donus, sinif degiskeniyle karisik kisit, bilinmeyen sort ya da
belirtec) HATA verir: sessizce zayif kosum uretilmez.
Kullanim: python3 scripts/gen_class_harness.py [--check] [--selftest]
  (bos)      dosyalari yazar;  --check  yalniz karsilastirir (fark varsa cikis 1);  --selftest  fikstur denetimi.
"""
import hashlib
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SATS = ("src/sys/nzfloat.sats", "src/sys/fmath.sats")
LIST = "tests/proofs/proofs.list"
BEGIN = "# >>> uretildi: scripts/gen_class_harness.py"
END = "# <<< uretildi: scripts/gen_class_harness.py"
CLASS = re.compile(r"\b(NzF|PosF|UnitF|NnF)\b")
NAMED = {"PosF": "inv_pos", "UnitF": "inv_unit", "NnF": "inv_nn"}
SHOW = {"inv_nz": "NzF(0)", "inv_pos": "NzF(1)", "inv_geone": "NzF(2)", "inv_unit": "UnitF", "inv_nn": "NnF"}
# a -> a'dan GUCLU (alt kume) degismezler
STRONGER = {"inv_nz": {"inv_pos", "inv_geone"}, "inv_pos": {"inv_geone"}, "inv_geone": set(),
            "inv_nn": {"inv_pos", "inv_geone", "inv_unit"}, "inv_unit": set()}
ORDER = ["inv_nz", "inv_pos", "inv_geone", "inv_unit", "inv_nn"]


class GenError(Exception):
    pass


def inv_of_index(s):
    """NzF(s) degismezi (src/sys/nzfloat.sats basligi)"""
    if s >= 2:
        return "inv_geone"
    if s < -2:
        raise GenError("NzF(%d): sinif tanimsiz (s >= ~2 olmali)" % s)
    return {1: "inv_pos", 0: "inv_nz", -1: "inv_unit", -2: "inv_nn"}[s]


def weakest(invs):
    """birlesim: baska bir uyeden guclu olan uyeler duser"""
    invs = set(invs)
    keep = {i for i in invs if not any(i in STRONGER[j] for j in invs if j != i)}
    return [i for i in ORDER if i in keep]


# ---------------------------------------------------------------- statik ifade
TOK = re.compile(r"\s*(?:(\d+)|([A-Za-z_]\w*)|(<=|>=|==|<>|!=|&&|\|\||[-+*()<>=~]))")


def tokens(expr):
    pos, out = 0, []
    expr = expr.strip()
    while pos < len(expr):
        m = TOK.match(expr, pos)
        if not m or m.end() == pos:
            raise GenError("statik ifade ayristirilamadi: %r" % expr)
        out.append(m.group(1) or m.group(2) or m.group(3))
        pos = m.end()
    return out


def translate(expr, bind, lang):
    """ATS statik ifadesi -> C (lang 'c') ya da Python (lang 'py'); bind: degisken -> metin."""
    out = []
    for t in tokens(expr):
        if t[0].isdigit():
            out.append("((__int128)%s)" % t if lang == "c" else t)
        elif t[0].isalpha() or t[0] == "_":
            if t not in bind:
                raise GenError("statik ifadede bilinmeyen ad %r: %r" % (t, expr))
            out.append(bind[t])
        else:
            out.append({"~": "-", "=": "==", "<>": "!=", "&&": "&&" if lang == "c" else " and ",
                        "||": "||" if lang == "c" else " or "}.get(t, t))
    return " ".join(out)


def names_in(expr):
    return {t for t in tokens(expr) if t[0].isalpha() or t[0] == "_"}


# ---------------------------------------------------------------- bildirim
def balanced(s, i, open_, close):
    """s[i] == open_; eslesen kapanisin indeksi"""
    depth = 0
    for j in range(i, len(s)):
        if s[j] == open_:
            depth += 1
        elif s[j] == close:
            depth -= 1
            if depth == 0:
                return j
    raise GenError("dengesiz %s%s: %r" % (open_, close, s[i:i + 60]))


def split_top(s, sep):
    """parantez disindaki sep'lerden boler"""
    parts, depth, cur = [], 0, ""
    for ch in s:
        if ch in "({":
            depth += 1
        elif ch in ")}":
            depth -= 1
        if ch == sep and depth == 0:
            parts.append(cur)
            cur = ""
        else:
            cur += ch
    parts.append(cur)
    return [p.strip() for p in parts if p.strip()]


def declarations(text):
    """[(ad, quants, args, ret, imza_metni)] (yalniz sinifli donuslu)"""
    code = re.sub(r"//[^\n]*", "", text)
    out = []
    for p in re.split(r"(?m)^(?=fun\s)", code):
        m = re.match(r"fun\s+(\w+)", p)
        if not m:
            continue
        decl = re.split(r"\n\s*\n|\n(?=[a-z#])", p, maxsplit=1)[0]
        tags = list(re.finditer(r":<[^>]*>", decl))
        if not tags:
            continue
        ret = re.split(r"(?<![<>=!])=(?!=)", decl[tags[-1].end():], maxsplit=1)[0].strip()
        if not CLASS.search(ret):
            continue
        i, quants = m.end(), []
        head = decl[:tags[-1].start()]
        while i < len(head) and head[i] in " \t\n{":
            if head[i] == "{":
                j = balanced(head, i, "{", "}")
                quants.append(head[i + 1:j])
                i = j + 1
            else:
                i += 1
        if i >= len(head) or head[i] != "(":
            raise GenError("%s: arguman listesi bulunamadi" % m.group(1))
        j = balanced(head, i, "(", ")")
        args = []
        for a in split_top(head[i + 1:j], ","):
            am = re.match(r"(\w+)\s*:\s*(.+)$", a, re.S)
            if not am:
                raise GenError("%s: arguman ayristirilamadi: %r" % (m.group(1), a))
            args.append((am.group(1), " ".join(am.group(2).split())))
        sig = " ".join(decl.split()).replace("( ", "(").replace(" )", ")")
        out.append((m.group(1), quants, args, " ".join(ret.split()), sig))
    return out


def parse_quants(quants):
    """-> (degisken -> sort, [kisit])"""
    sorts, guards = {}, []
    for q in quants:
        parts = re.split(r"(?<!\|)\|(?!\|)", q, maxsplit=1)
        for grp in parts[0].split(";"):
            if not grp.strip():
                continue
            gm = re.match(r"\s*([\w\s,]+):\s*(\w+)\s*$", grp)
            if not gm:
                raise GenError("statik niceleyici ayristirilamadi: {%s}" % q)
            if gm.group(2) not in ("int", "nat", "pos"):
                raise GenError("desteklenmeyen sort %s: {%s}" % (gm.group(2), q))
            for v in gm.group(1).split(","):
                sorts[v.strip()] = gm.group(2)
        if len(parts) > 1:
            guards += [g.strip() for g in parts[1].split(";") if g.strip()]
    sortg = ["%s %s 0" % (v, ">=" if srt == "nat" else ">") for v, srt in sorts.items() if srt != "int"]
    return sorts, sortg + guards


def class_set(var, guards):
    """var (NzF indeksi) icin izinli degismezler; kisitlar yalniz var'i icermeli"""
    mine = [g for g in guards if var in names_in(g)]
    for g in mine:
        if names_in(g) != {var}:
            raise GenError("sinif degiskeni %s baska statikle karisik kisitta: %r" % (var, g))
    allowed = [s for s in range(-10, 11)
               if all(eval(translate(g, {var: str(s)}, "py"), {}, {}) for g in mine)]  # noqa: S307 (kendi ceviri)
    if not allowed:
        raise GenError("sinif degiskeni %s icin izinli deger yok" % var)
    return weakest(inv_of_index(s) for s in allowed), mine


def type_inv(ty, classvars):
    """sinifli float tipi -> [degismez] (birlesim) ya da None"""
    m = re.fullmatch(r"NzF\((~?\d+|\w+)\)", ty)
    if m:
        k = m.group(1)
        if re.fullmatch(r"~?\d+", k):
            return [inv_of_index(int(k.replace("~", "-")))]
        if k not in classvars:
            raise GenError("NzF(%s): sinif indeksi niceleyicide yok" % k)
        return classvars[k]
    if ty in NAMED:
        return [NAMED[ty]]
    if CLASS.search(ty):
        raise GenError("desteklenmeyen sinifli tip %r" % ty)
    return None


def disj(invs, x):
    return " || ".join("%s(%s)" % (i, x) for i in invs)


def harness(fn, quants, args, ret, sig):
    """-> (C govdesi, ozet)"""
    sorts, guards = parse_quants(quants)
    classvars, used = {}, set()
    for _, ty in args:
        m = re.fullmatch(r"NzF\((\w+)\)", ty)
        if m and m.group(1) in sorts:
            classvars[m.group(1)], mine = class_set(m.group(1), guards)
            used |= set(mine)
    bind, decls, call, assume, argdesc, kept = {}, [], [], [], {}, []
    for name, ty in args:
        c = "a_" + name
        inv = type_inv(ty, classvars)
        fm = re.fullmatch(r"FLit\((\w+),\s*(\w+)\)", ty)
        im = re.fullmatch(r"int\((\w+)\)", ty)
        if inv is not None:
            decls.append("  float %s = nondet_float();" % c)
            assume.append("  MP_ASSUME_TYPE(%s); /* %s: %s */" % (disj(inv, c), name, ty))
            argdesc[name] = "%s: %s" % (name, " ya da ".join(SHOW[i] for i in inv)) if ty != SHOW.get(inv[0]) else None
            call.append(c)
        elif ty in ("float", "double"):
            decls.append("  %s %s = nondet_%s();" % (ty, c, ty))
            call.append(c)
        elif fm:
            decls.append("  unsigned %s = nondet_uint();" % c)
            assume.append("  MP_ASSUME_TYPE(%s < FLIT_COUNT); /* %s: %s */" % (c, name, ty))
            for v, col in ((fm.group(1), "FLIT_NUM"), (fm.group(2), "FLIT_DEN")):
                if v in bind:
                    raise GenError("%s: statik %s iki argumanda" % (fn, v))
                bind[v] = "((__int128)%s[%s])" % (col, c)
            call.append("TAG(%s)" % c)
        elif im:
            if im.group(1) in bind:
                raise GenError("%s: statik %s iki argumanda" % (fn, im.group(1)))
            decls.append("  int %s = nondet_int();" % c)
            bind[im.group(1)] = "((__int128)%s)" % c
            call.append(c)
        else:
            raise GenError("%s: desteklenmeyen arguman tipi %s: %s" % (fn, name, ty))
    for g in guards:
        if g in used:
            continue
        missing = names_in(g) - set(bind)
        if missing:
            raise GenError("%s: kisit %r arguman disi statik iceriyor (%s)" % (fn, g, ", ".join(sorted(missing))))
        assume.append("  MP_ASSUME_TYPE(%s); /* %s */" % (translate(g, bind, "c"), g))
        kept.append(g)
    if ret.startswith("@("):
        comps = split_top(ret[2:ret.rindex(")")], ",")
    else:
        comps = [ret]
    checks, shown = [], []
    for k, ty in enumerate(comps):
        if ty.startswith("["):
            raise GenError("%s: varolussal donus desteklenmiyor: %s" % (fn, ty))
        inv = type_inv(ty, classvars)
        if inv is None:
            continue
        r = "r" if len(comps) == 1 else "r.atslab__%d" % k
        what = "sonuc" if len(comps) == 1 else "bilesen %d" % k
        checks.append('  MP_CHECK(%s, "%s: %s %s (imzadan)");' % (disj(inv, r), fn, what, ty))
        shown.append(("" if len(comps) == 1 else "bilesen %d " % k) + ty)
    if not checks:
        raise GenError("%s: sinifli donus bileseni yok" % fn)
    call_s = "S_%s(%s)" % (fn, ", ".join(call))
    body = ["/* %s */" % sig.replace("*/", "* /"), "void g_%s(void) {" % fn] + decls + assume
    body += ["  __typeof__(%s) r = %s;" % (call_s, call_s)] + checks + ["  MP_END();", "}"]
    argsum = ", ".join(argdesc.get(n) or "%s: %s" % (n, t) for n, t in args)
    if kept:
        argsum += "; " + ", ".join(kept)
    if "|" in argsum + "".join(shown):
        raise GenError("%s: proofs.list sutun ayiricisi `|` ozette" % fn)
    return "\n".join(body) + "\n", "%s(%s): %s" % (fn, argsum, ", ".join(shown))


def stem(sats):
    return os.path.basename(sats)[:-len(".sats")]


def generate(texts):
    """texts: sats yolu -> metin. -> ({yol: icerik} harness dosyalari, [proofs.list satiri], [ad])"""
    files, rows, names = {}, [], []
    for sats in SATS:
        text = texts[sats]
        st = stem(sats)
        dats = sats[:-len(".sats")] + ".dats"
        units = ",".join(s[:-len(".sats")] + ".dats" for s in SATS if s != sats)
        out = ["/* tests/proofs/gen_class_%s.c -- URETILDI, ELLE DUZENLEMEYIN." % st,
               "   Uretici: scripts/gen_class_harness.py; kaynak %s sha256 %s." % (
                   sats, hashlib.sha256(text.encode()).hexdigest()),
               "   Sinifli float donduren her kurucu icin: argumanlar yalniz imzadaki tip degismeziyle (MP_ASSUME_TYPE)",
               "   kisitli belirlenimsiz degerler, sonuc imzadaki donus sinifinin degismezini saglar (MP_CHECK). Ek",
               "   ozellikler elle yazilmis kosumlardadir (nzfloat.c, fmath_exact.c). Yeniden uret:",
               "   python3 scripts/gen_class_harness.py (scripts/check_proof_coverage.py K004 bayatligi reddeder). */",
               '#include "proof.h"', '#include "%s_dats.c"' % dats[len("src/"):-len(".dats")].replace("/", "_"), ""]
        for fn, quants, args, ret, sig in declarations(text):
            try:
                body, summary = harness(fn, quants, args, ret, sig)
            except GenError as e:
                raise GenError("%s: %s" % (sats, e))
            out.append(body)
            rows.append("cls.%s|gen_class_%s.c|g_%s|%s|| %s [imzadan uretildi; varsayim yalniz arguman tiplerinin "
                        "degismezi; varsayilan UB denetimleri (sifira bolme, donusum, tasma) acik]"
                        % (fn, st, fn, units, summary))
            names.append(fn)
        files["tests/proofs/gen_class_%s.c" % st] = "\n".join(out).rstrip("\n") + "\n"
    return files, rows, names


def splice(list_text, rows, texts):
    """proofs.list metnine uretilmis blogu yerlestirir (varsa degistirir; yoksa ilk `# ---` satirindan once)."""
    head = BEGIN + " (ELLE DUZENLEMEYIN; kaynak " + ", ".join(
        "%s sha256 %s" % (s, hashlib.sha256(texts[s].encode()).hexdigest()[:16]) for s in SATS) + ")"
    block = [head, "# sinifli float kurucularinin sinif ispatlari: tests/proofs/gen_class_*.c"] + rows + [END]
    lines = list_text.splitlines()
    b = [i for i, l in enumerate(lines) if l.startswith(BEGIN)]
    e = [i for i, l in enumerate(lines) if l.startswith(END)]
    if b and e and len(b) == 1 and len(e) == 1 and b[0] < e[0]:
        lines[b[0]:e[0] + 1] = block
    elif b or e:
        raise GenError("%s: uretilmis blok isaretleri bozuk" % LIST)
    else:
        at = next((i for i, l in enumerate(lines) if l.startswith("# ---")), len(lines))
        lines[at:at] = block
    return "\n".join(lines) + "\n"


def expected(read):
    """read(yol) -> metin. -> {yol: beklenen icerik} (harness dosyalari ve proofs.list)"""
    texts = {s: read(s) for s in SATS}
    files, rows, _ = generate(texts)
    files[LIST] = splice(read(LIST), rows, texts)
    return files


def stale(read):
    """bayat (yeniden uretimden farkli) dosyalar: [(yol, ilk farkli satir no; dosya yoksa 0)]"""
    out = []
    for path, want in sorted(expected(read).items()):
        try:
            have = read(path)
        except OSError:
            out.append((path, 0))
            continue
        if have != want:
            hl, wl = have.splitlines(), want.splitlines()
            out.append((path, next((i + 1 for i, (x, y) in enumerate(zip(hl, wl)) if x != y),
                               min(len(hl), len(wl)) + 1)))
    return out


def _read(path):
    with open(os.path.join(ROOT, path)) as fh:
        return fh.read()


def selftest():
    """fikstur: niceleyici ceviri, sinif birlesimi, demet, hata kollari, blok yerlestirme"""
    ok = True

    def gen(src):
        d = declarations(src)
        if len(d) != 1:
            raise AssertionError("fikstur bildirimi okunamadi: %s" % src.strip())
        return harness(*d[0])[0]

    h = gen("fun a{s1,s2:int | s1 >= 1 || s1 == ~2; s2 >= 2}(x: NzF(s1), y: NzF(s2)):<> NzF(1)\n")
    ok &= "MP_ASSUME_TYPE(inv_pos(a_x) || inv_nn(a_x))" not in h and "MP_ASSUME_TYPE(inv_nn(a_x))" in h
    ok &= "MP_ASSUME_TYPE(inv_geone(a_y))" in h and 'MP_CHECK(inv_pos(r), "a: sonuc NzF(1)' in h
    h = gen("fun b{n1,n2:int}{d1,d2:pos | n1 * d2 < n2 * d1}(lo: FLit(n1, d1), hi: FLit(n2, d2)):<> UnitF\n")
    ok &= ("MP_ASSUME_TYPE(((__int128)FLIT_NUM[a_lo]) * ((__int128)FLIT_DEN[a_hi]) < "
           "((__int128)FLIT_NUM[a_hi]) * ((__int128)FLIT_DEN[a_lo]));") in h
    ok &= "MP_ASSUME_TYPE(((__int128)FLIT_DEN[a_lo]) > ((__int128)0));" in h and "FLIT_NUM[a_lo]) >" not in h
    h = gen("fun c{n:pos | n <= 16777216}(n: int(n)):<> @(bool, NzF(0), NnF)\n")
    ok &= "MP_ASSUME_TYPE(((__int128)a_n) <= ((__int128)16777216));" in h and "((__int128)a_n) > ((__int128)0)" in h
    ok &= "MP_CHECK(inv_nz(r.atslab__1)" in h and "MP_CHECK(inv_nn(r.atslab__2)" in h
    h = gen("fun d{s:nat}(x: NzF(s), u: UnitF):<> NzF(~1)\n")
    ok &= "MP_ASSUME_TYPE(inv_nz(a_x))" in h and "MP_ASSUME_TYPE(inv_unit(a_u))" in h and "inv_unit(r)" in h
    h = gen("fun e{s:int | s >= ~1; s <= 0}(x: NzF(s)):<> NzF(s)\n")
    ok &= "MP_ASSUME_TYPE(inv_nz(a_x) || inv_unit(a_x))" in h and "MP_CHECK(inv_nz(r) || inv_unit(r)" in h
    ok &= not declarations("fun f(x: NzF(1)):<> float\n// fun g(): NzF(1)\n")
    for bad in ("fun h{s:int | s <= 1}(x: NzF(s)):<> NzF(1)\n",          # s < ~2 izinli
                "fun h(x: float):<> [s:int | s >= 1] NzF(s)\n",           # varolussal (sinif tanimsiz)
                "fun h{s,n:int | s >= n}(x: NzF(s), k: int(n)):<> PosF\n",  # karisik kisit
                "fun h(p: ptr):<> PosF\n",                                # arguman tipi
                "fun h{b:bool}(x: float):<> PosF\n",                      # sort
                "fun h{n:int | n >= 1}(x: float):<> PosF\n"):             # arguman disi statik
        try:
            gen(bad)
            ok = False
            print("gen_class_harness selftest: hata bekleniyordu: %s" % bad.strip())
        except GenError:
            pass
    sats = {SATS[0]: "fun p{n,d:pos}(l: FLit(n, d)):<> NzF(1)\n", SATS[1]: "fun q(b: UnitF):<> UnitF\n"}
    files, rows, names = generate(sats)
    ok &= names == ["p", "q"] and rows[0].startswith("cls.p|gen_class_nzfloat.c|g_p|src/sys/fmath.dats||")
    ok &= rows[1].startswith("cls.q|gen_class_fmath.c|g_q|src/sys/nzfloat.dats||")
    ok &= '#include "sys_fmath_dats.c"' in files["tests/proofs/gen_class_fmath.c"]
    lst = splice("# baslik\nx|y|z|||\n# --- bolum\na|b|c|||\n", rows, sats)
    ok &= lst.splitlines()[2].startswith(BEGIN) and lst.splitlines()[-3] == END and splice(lst, rows, sats) == lst
    print("gen_class_harness selftest: %s" % ("GECTI" if ok else "BASARISIZ"))
    return 0 if ok else 1


def main(argv):
    if "--selftest" in argv:
        return selftest()
    try:
        want = expected(_read)
    except GenError as e:
        print("gen_class_harness: HATA %s" % e)
        return 1
    if "--check" in argv:
        bad = stale(_read)
        for p, ln in bad:
            print("bayat: %s:%d (python3 scripts/gen_class_harness.py ile yeniden uretin)" % (p, ln))
        return 1 if bad else 0
    for path, text in sorted(want.items()):
        with open(os.path.join(ROOT, path), "w") as fh:
            fh.write(text)
        print("yazildi: %s" % path)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
