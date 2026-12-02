#!/usr/bin/env python3
"""Uretilen C'de kuyruk-ozyineleme kapisi (G12'nin C tarafi, T001).

G12 kaynak/AST duzeyinde "ozyineleme kuyruk ozyinelemesi ya da kanitli sinirli derinlik" der; bu kapi
patsopt'un URETTIGI C'de gercekten donguye donusup donusmedigini kanitlar. patsopt kuyruk cagrilarini
(oz ve `fnx` karsilikli) ATStailcal_beg/ATSINSmove_tlcal/ATSINSfgoto ile goto'ya cevirir; C'de kalan her
gercek CallExpr kenari yigin tuketir. Cagri cizgesinde dongu (oz kenar ya da birden cok dugumlu SCC)
varsa bu T001 ihlalidir.

Yontem:
  * her src/**/*.dats icin patsopt'u CMake (cmake/ATSCompile.cmake) ile ayni bayraklarla koşturur
    (`--debug --debug2`, ayni -IATS yollari, kok dizinden goreli yol); C ciktisi $TMPDIR altindaki gecici
    dizine yazilir, derleme dizinlerine dokunulmaz;
  * uretilen C'yi CMake ile ayni -I/-D/-include bayraklariyla `clang -fsyntax-only -Xclang
    -ast-dump=json` ile cozer (scripts/check_c_bindings.py yaklasimi); govdeli FunctionDecl ->
    CallExpr (dogrudan FunctionDecl'e giden) kenarlarindan cagri cizgesi kurar; Tarjan SCC;
  * src/ altinda elle yazilmis C yoktur (check_rules.py G17: her .c/.cats/.h ihlaldir); yalniz .dats birimleri
    cozulur. (tests/tailcall_fixtures/*.c oz-sinama fiksturleri ayni cozucudan gecer.)
  * kenarlar birimler arasi birlestirilir: `static` islevler (birim, ad), digerleri yalniz ad ile
    anahtarlanir; birimler arasi karsilikli ozyineleme de yakalanir.
Sinir: dolayli cagrilar (islev isaretcisi / ATS kapanislari / ATSfunclo) cizgede kenar degildir; onlar
G12'nin kaynak kapisina (metrik zorunlulugu) birakilir.

Kural:
  T002 birim icin C uretilemedi (patsopt/clang basarisiz); denetlenemeyen birim sessizce gecmez
  T001 C cagri cizgesinde ozyineleme (oz ya da karsilikli) ve BOUNDED_RECURSION'da degil;
       BOUNDED_RECURSION'da olup artik ozyinelemeli olmayan (bayat) satir da T001'dir.
  T003 src/ altindaki HER ATS biriminin (INT_PREFIXES: cekirdek, canvas/ui, kabuk, sys) C'sinde prelude isaretli
       tamsayi islemi (`+ - * / mod nmod neg abs succ pred`; int, sint, lint, llint, int8/16/32/64, ssize, intptr;
       `atspre_g0int_*` ve `atspre_g1int_*` adlari) yoktur. Tamsayi aritmetigi yalniz BOUNDED_INT_HATS islemleriyle
       yapilir: onlar sonucun [INT_MIN, INT_MAX] icinde oldugunu tipte ister (cozucu her cagri yerinde kanitlar) ve
       prelude'un int32 C islevlerine DOGRUDAN baglanir (`mac#atspre_g0int_{add,sub,mul,neg,div,nmod}_int32`; int32_t
       LP64'te `int`'tir: scripts/check_c_bindings.py sizeof(int) == 4'u derleme zamaninda denetler). Baglama kapisi
       (eski checked_int.cats'in tanimsiz simgeleri) YOKTUR: bu tarama tek kapidir. Muafiyet YALNIZ bu alti `_int32`
       adin, uretilen C'de KAYNAGI (patsopt'un `emit_instr: loc0 = <dosya>` yorumu, `--debug`) BOUNDED_INT_HATS olan
       cagrilaridir; baska yerde (ornegin elle yazilmis bir `mac#atspre_g0int_add_int32` baglamasi ya da
       indekssiz g0 aritmetigi) ayni ad da bayraklanir. Yer yoksa ("?") muaf sayilmaz.
  T004 kayan bolme (float/double/ldouble `/`, `g0float_div`) yalniz FLOAT_DIV_OWNER biriminin (src/sys/nzfloat.dats)
       C'sinde bulunur: bolenin sifir olmadigi NzF(s) tipinde ya da sahibin kendi karsilastirmasinda kurulur.
       Kaynak metinde float `/` (indekssiz, asiri yuklenmis) regex'le ayirt edilemez; uretilen C'de her kayan bolme
       `atspre_g0float_div_<tur>` cagrisidir. Sahip bu islevlere `mac#` ile dogrudan baglanir (baglama kapisi yoktur);
       baska birimde ayni cagri T004'tur (tests/tailcall_fixtures/intop_fdiv_*.dats, intop_unproved_float_div.dats).
  T005 G03'un arac zinciri ikizi: patsopt her `assume X`'i uretilen C'de `ATSassume(<sats yolu>__X)` yazar ve
       pats_ccomp_basics.h onu ilklendirilmis global tanima acar; ayni tipin ikinci assume'u ayni birimde derleme
       (redefinition), baska birimde baglama (multiple definition) hatasidir. Kural: src/ birimlerinin C'sindeki her
       ATSassume simgesi tam BIR birimde ve o birim check_rules.ASSUME_OWNERS'taki sahiptir; simge sayisi
       ASSUME_OWNERS boyuyla aynidir; denetimi kapatan _ATS_CCOMP_ASSUME_CHECK_NONE_ derleme duzeninde (CMakeLists.txt,
       cmake/, scripts/, tests/*/run.sh, src/) tanimlanmaz. Negatif testler: tests/link_fixtures/assume_*.dats.

  T006 "baslangictan sonra tahsis yok" kaniti (eski MINEPAINT_MEMCHECK=3 sayac testinin yerini tutar): NOALLOC_ROOTS
       tablosundaki her kokten (kare adimi `app_step`, oturum yukleme/kaydetme `session_load`/`session_save`) uretilen C
       cagri cizgesinde TAHSIS EDEN bir cagriya (ALLOC_SINKS: ATS_MALLOC/CALLOC/REALLOC'un acildigi
       atsruntime_*_libc_exn, prelude tahsisleri, malloc/calloc/realloc/strdup/asprintf ...) giden YOL yoktur. Cizge,
       T001'in kurdugu cizgenin ustune BASLIK islevlerinin (pats_ccomp_*.h, prelude CATS, sistem basliklari: govdeli
       static inline) kenarlariyla genisletilir; boylece `atspre_array_ptr_alloc` gibi sarmalayicilar adlari sayilmadan
       da bulunur (govdelerindeki malloc cagrisi yoldur). Ihlal satiri yolu yazar: kok -> ... -> tahsis eden. Kok adi
       tablodaki `dosya:islev` ile eslesir (uretilen C adinin ATS adi, `..._056_dats__<ad>` ya da `ext#` adi);
       artik bulunmayan kok da ihlaldir (kapi sessizce bos kalmaz). --ozet satiri kokten erisilen islev sayisini ve
       DOLAYLI cagri sayisini yazar.
       SINIRLAR: (1) islev isaretcisi / kapanis (ATSfunclo) cagrilari cizgede kenar DEGILDIR (ozet satirindaki
       "dolayli" sayisi kokten erisilen islevlerdeki bu cagrilarin sayisidir; sifir degilse kanit o kadar eksiktir);
       (2) Xlib/GL/libc ve Mesa'nin kendi tahsisleri iddianin disindadir (yalniz bu cagri cizgesindeki ada gore
       bakilir; ornegin fopen icinde malloc vardir ve burada sayilmaz); (3) bu BIR ADA DAYALI cagri cizgesi
       kanitidir, calisma zamani olcumu degildir.

Kullanim: python3 scripts/check_tailcall.py [--selftest] [--ozet] [--tahsis-ozet] [-j N]   (nix-shell icinde: PATSHOME)
Cikis kodu: ihlal varsa 1.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ProcessPoolExecutor

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cflags import sysflags  # noqa: E402  (cmake/c_sysflags.txt: tek bayrak listesi)

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SRC = os.path.join(ROOT, "src")
FIXDIR = os.path.join(ROOT, "tests", "tailcall_fixtures")

# Kanitli sinirli derinlikte bilincli ozyineleme: "dosya:ATS_ad" -> gerekce. Dosya, `src` kokludur
# (ATS birimleri icin .dats yolu; elle yazilmis C icin kendi yolu). ATS adi, uretilen C adindan
# sayisal son ek (`_12`) atilmis halidir. Gerekce: sinirli derinlikli bir veri tipi uzerinde yapisal
# ozyineleme ve tip denetiminden gecen bir metrik. Bayat satir (artik ozyinelemeli degil) hatadir.
BOUNDED_RECURSION = {
}

# T003: tasmasi tipte kanitlanan tamsayi aritmetigi kapisi (bkz. ust aciklama).
INT_PREFIXES = ("src/",)
BOUNDED_INT_HATS = "src/sys/bounded_int.hats"
INT_OP = re.compile(r"atspre_g[01]int_(?:add|sub|mul|div|mod|nmod|neg|abs|succ|pred)_"
                    r"(?:int|sint|lint|llint|int8|int16|int32|int64|ssize|intptr)\(")
# T003 muafiyeti: yalniz kaynagi BOUNDED_INT_HATS olan bu alti kanitli int32 ilkeli.
PROVED_INT32 = frozenset("atspre_g0int_%s_int32" % o for o in ("add", "sub", "mul", "neg", "div", "nmod"))
# Eski baglama-reddi testlerinin (tests/runtime/int_*_unproved, float_div_unproved) T003/T004 fiksturleri:
# fikstur -> bayraklanmasi gereken tam kume. "unproved bir islem reddedilir" ozelligi artik tarama ile sinanir.
UNPROVED_FIXTURES = {
    # (kaynaktaki `+ - * ~` ve literal islemleri g1int_* olarak cikar; her fiksturun asil islemi ilk siradadir)
    "intop_unproved_add.dats": {"atspre_g1int_add_int"},
    "intop_unproved_sub.dats": {"atspre_g1int_sub_int", "atspre_g1int_neg_int"},
    "intop_unproved_mul.dats": {"atspre_g1int_mul_int", "atspre_g1int_add_int"},
    "intop_unproved_neg.dats": {"atspre_g1int_neg_int", "atspre_g1int_sub_int"},
    "intop_unproved_div_zero.dats": {"atspre_g0int_div_int", "atspre_g1int_sub_int"},
    "intop_unproved_div_min.dats": {"atspre_g0int_div_int", "atspre_g1int_neg_int", "atspre_g1int_sub_int"},
    "intop_unproved_abs.dats": {"atspre_g1int_abs_int", "atspre_g1int_neg_int", "atspre_g1int_sub_int"},
    "intop_unproved_float_div.dats": {"T004:atspre_g0float_div_float"},
}
# T004: kayan bolme yalniz sahipte (bkz. ust aciklama).
FLOAT_DIV_OWNER = "src/sys/nzfloat.dats"
FLOAT_DIV_OP = re.compile(r"atspre_g[01]float_div_(?:float|double|ldouble)\(")
# T005: assume <-> ATSassume (bkz. ust aciklama).
ATSASSUME_RE = re.compile(r"^ATSassume\((\w+)\)", re.M)
ASSUME_GUARD = "_ATS_CCOMP_ASSUME_CHECK_NONE_"
# T006: tahsis yok kokleri ("dosya:islev"; dosya ROOT'a gore, islev ATS adidir) ve tahsis eden cagrilar.
NOALLOC_ROOTS = (
    "src/window/events.dats:app_step",        # kare adimi (app_drive donguye cevrilir: tek adim yeterli)
    "src/window/effects.dats:session_load",   # oturum yukleme (cagiran sahipli tamponlar: SessionBufs)
    "src/window/effects.dats:session_save",   # oturum kaydetme (ayni tamponlar)
)
# Tahsis eden son dugumler (ad regex'i, tam eslesme). Uretilen C'de gercekten gorulen adlar (--tahsis-ozet):
#   ATS_MALLOC/ATS_CALLOC/ATS_REALLOC makrolari -DATS_MEMALLOC_LIBC ile atsruntime_{malloc,calloc,realloc}_libc_exn
#   (pats_ccomp_memalloc_libc.h; govdeleri atsruntime_*_libc -> malloc/calloc/realloc), prelude CATS sarmalayicilari
#   (atspre_array_ptr_alloc, atspre_arrayptr_make_*, atspre_malloc_gc ...) ve libc.
ALLOC_SINKS = re.compile(
    r"(?:malloc|calloc|realloc|reallocarray|strdup|strndup|asprintf|vasprintf|posix_memalign|aligned_alloc|memalign|"
    r"valloc|pvalloc|__builtin_malloc|__builtin_calloc|__builtin_realloc|__builtin_strdup|"
    r"ATS_MALLOC|ATS_CALLOC|ATS_REALLOC|"
    r"atsruntime_(?:malloc|calloc|realloc)_\w+|"
    r"atspre_malloc_gc|atspre_malloc_libc|atspre_calloc_gc|atspre_array_ptr_alloc|atspre_arrayptr_alloc|"
    r"atspre_matrix_ptr_alloc)")
EMIT_LOC = re.compile(r"emit_instr: loc0 = (\S+?): \d+\(line=(\d+), offs=(\d+)\)")


def is_core(rel):
    return rel.startswith(INT_PREFIXES) or os.path.basename(rel).startswith("intop_")


def scan_intops(cfile, pattern=INT_OP):
    """Uretilen C'de prelude isaretli int islemleri: [(kaynak:satir, islem)]. Kaynagi BOUNDED_INT_HATS olan alti
    kanitli int32 ilkeli (PROVED_INT32) harictir; baska her prelude int islemi (ve baska yerdeki ayni adlar) doner.
    pattern=FLOAT_DIV_OP ile T004 kayan bolmeleri (muafiyetsiz)."""
    out, loc = [], None
    with open(cfile, errors="replace") as fh:
        for line in fh:
            m = EMIT_LOC.search(line)
            if m:
                loc = (m.group(1), m.group(2))
            for op in pattern.findall(line):
                src = loc[0] if loc else "?"
                if pattern is INT_OP and op.rstrip("(") in PROVED_INT32 and loc and \
                        os.path.relpath(src, ROOT) == BOUNDED_INT_HATS:
                    continue
                where = "%s:%s" % (os.path.relpath(src, ROOT) if os.path.isabs(src) else src, loc[1] if loc else "?")
                out.append((where, op.rstrip("(")))
    return sorted(set(out))


# ---------------------------------------------------------------- ortam / bayraklar

def patshome():
    ph = os.environ.get("PATSHOME", "")
    if not ph:
        raise SystemExit("check_tailcall: PATSHOME tanimli degil (nix-shell icinde calistirin)")
    return ph


def clang_flags():
    ph = patshome()
    return (["-std=gnu99", "-w", "-I", SRC, "-I", os.path.join(SRC, "draw_engine")] + sysflags() +
            ["-I", ph, "-I", os.path.join(ph, "ccomp", "runtime")])


def patsopt_flags():
    ph = patshome()
    f = []
    for d in (SRC, os.path.join(SRC, "draw_engine"), ph, os.path.join(ph, "share")):
        f += ["-IATS", d]
    return f


def ats_name(cname):
    """Uretilen C adindan ATS kaynak adi: ATSLIB_056_prelude__gte_g1int_int__3__1 -> prelude:gte_g1int_int,
    ix_try_2 -> ix_try."""
    m = re.match(r"ATSLIB_056_(\w+?)__(\w+?)(?:__\d+)+$", cname)
    if m:
        return "%s:%s" % (m.group(1), m.group(2))
    return re.sub(r"_\d+$", "", cname)


# ---------------------------------------------------------------- tek birim: C -> kenarlar

def analyze_c(cfile, ours_suffix, label):
    """cfile'i clang ile cozer. Dondurur (govdeli_islevler, kenarlar, ekstra):
    govdeli_islevler: {ad: 'static'|'global'} (yalniz ours_suffix ile biten dosyada tanimli olanlar)
    kenarlar: {ad: set(callee_ad)}
    ekstra: {"ind": {ad: dolayli cagri sayisi} (bizim islevler), "hdr": {ad: (set(callee_ad), dolayli sayi)}
             (baska dosyalarda: baslik/prelude/sistem; govdeli static inline)} -- T006 icin"""
    p = subprocess.run(["clang"] + clang_flags() + ["-fsyntax-only", "-Xclang", "-ast-dump=json", cfile],
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if p.returncode != 0:
        sys.stderr.write(p.stderr.decode(errors="replace")[-3000:])
        raise RuntimeError("clang %s cozemedi" % label)
    cur = [None]

    def hook(pairs):
        d = dict(pairs)
        if "offset" in d:           # yaprak konum; clang `file`i yalniz degisince yazar
            if "file" in d:
                cur[0] = d["file"]
            d["_f"] = cur[0]
        return d

    tu = json.loads(p.stdout, object_pairs_hook=hook)
    del p
    defs = {}
    edges = {}
    ind = {}
    hdr = {}
    for d in tu.get("inner", []):
        if d.get("kind") != "FunctionDecl" or "name" not in d:
            continue
        body = None
        for c in d.get("inner", ()):
            if c.get("kind") == "CompoundStmt":
                body = c
        if body is None:
            continue
        loc = d.get("loc", {})
        loc = loc.get("expansionLoc", loc)
        f = loc.get("_f") or ""
        name = d["name"]
        ours = f.endswith(ours_suffix)
        if ours:
            defs[name] = "static" if d.get("storageClass") == "static" else "global"
            out = edges.setdefault(name, set())
        else:
            out = set()
        nind = 0
        stack = [body]
        while stack:
            n = stack.pop()
            if n.get("kind") == "CallExpr" and n.get("inner"):
                cal = n["inner"][0]
                while cal.get("kind") in ("ImplicitCastExpr", "ParenExpr") and cal.get("inner"):
                    cal = cal["inner"][0]
                rd = cal.get("referencedDecl", {}) if cal.get("kind") == "DeclRefExpr" else {}
                if rd.get("kind") == "FunctionDecl":
                    out.add(rd["name"])
                else:
                    nind += 1       # islev isaretcisi / kapanis / ifade: kenar degil (T006 siniri)
            for c in n.get("inner", ()):
                stack.append(c)
        if ours:
            ind[name] = nind
        else:
            h = hdr.setdefault(name, [set(), 0])
            h[0] |= out
            h[1] = max(h[1], nind)
    return defs, edges, {"ind": ind, "hdr": {k: (v[0], v[1]) for k, v in hdr.items()}}


def work(job):
    """Havuz isi: (kind, rel, tmp) -> (rel, defs, edges, saniye, hata). Birim uretilemezse ya da
    cozulemezse hata metni doner (kapi o birim icin T002 verir, digerlerine devam eder)."""
    try:
        return work1(job)
    except Exception as e:  # noqa: BLE001
        return job[1], {}, {}, 0.0, str(e).splitlines()[-1][:300] if str(e) else repr(e), [], {}


def work1(job):
    kind, rel, tmp = job
    t0 = time.time()
    intops = []
    base = re.sub(r"[^A-Za-z0-9]", "_", rel)
    if kind == "ats":
        cfile = os.path.join(tmp, base + ".c")
        src = rel if not os.path.isabs(rel) else rel
        p = subprocess.run(["patsopt", "--debug", "--debug2"] + patsopt_flags() + ["-o", cfile, "-d", src],
                           cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        if p.returncode != 0 or not os.path.exists(cfile):
            sys.stderr.write((p.stdout + p.stderr).decode(errors="replace")[-3000:])
            raise RuntimeError("patsopt %s basarisiz" % rel)
        suffix = cfile
        intops = scan_intops(cfile) if is_core(rel) else []
        if is_core(rel) and rel != FLOAT_DIV_OWNER:
            intops += [(w, "T004:" + op) for w, op in scan_intops(cfile, FLOAT_DIV_OP)]
        if rel.startswith("src/"):
            with open(cfile, errors="replace") as fh:
                intops += [(rel, "T005:" + m) for m in ATSASSUME_RE.findall(fh.read())]
    else:  # "c": yalniz tests/tailcall_fixtures/*.c oz-sinama fiksturleri
        cfile = os.path.join(ROOT, rel) if not os.path.isabs(rel) else rel
        suffix = os.path.basename(cfile)
    defs, edges, extra = analyze_c(cfile, suffix, rel)
    return rel, defs, edges, time.time() - t0, None, intops, extra


# ---------------------------------------------------------------- cizge + SCC

def tarjan(nodes, succ):
    index, low, onst, st, res, idx = {}, {}, set(), [], [], [0]
    for root in nodes:
        if root in index:
            continue
        work_stack = [(root, iter(succ.get(root, ())))]
        index[root] = low[root] = idx[0]
        idx[0] += 1
        st.append(root)
        onst.add(root)
        while work_stack:
            v, it = work_stack[-1]
            adv = False
            for w in it:
                if w not in index:
                    index[w] = low[w] = idx[0]
                    idx[0] += 1
                    st.append(w)
                    onst.add(w)
                    work_stack.append((w, iter(succ.get(w, ()))))
                    adv = True
                    break
                elif w in onst:
                    low[v] = min(low[v], index[w])
            if adv:
                continue
            work_stack.pop()
            if work_stack:
                u = work_stack[-1][0]
                low[u] = min(low[u], low[v])
            if low[v] == index[v]:
                comp = []
                while True:
                    w = st.pop()
                    onst.discard(w)
                    comp.append(w)
                    if w == v:
                        break
                res.append(comp)
    return res


def key_of(rel, defs, name):
    """Cizge dugum anahtari: birim-ici static -> (birim, ad); baska her sey (global, baslik, libc) -> (None, ad)."""
    return (rel, name) if defs.get(name) == "static" else (None, name)


def build_and_find(results, allow):
    """results: [(rel, defs, edges)]. Dondurur (ihlaller[(rel, cname, atsname, cevrim)], bayat[str])."""
    key = key_of

    succ = {}
    for rel, defs, edges in results:
        for f, outs in edges.items():
            k = key(rel, defs, f)
            s = succ.setdefault(k, set())
            for c in outs:
                s.add(key(rel, defs, c) if c in defs else (None, c))
    comps = tarjan(list(succ), succ)
    cyc = []
    for comp in comps:
        if len(comp) > 1 or comp[0] in succ.get(comp[0], ()):
            cyc.append(comp)
    viol, used = [], set()
    # birim yolu: statik -> kendi birimi; global -> tanimlandigi ilk birim
    owner = {}
    for rel, defs, _ in results:
        for n, kind in defs.items():
            if kind == "global":
                owner.setdefault(n, rel)
    for comp in cyc:
        names = sorted(n for _, n in comp)
        for (r, n) in sorted(comp, key=lambda x: (str(x[0]), x[1])):
            rel = r if r is not None else owner.get(n, "?")
            a = ats_name(n)
            ak = "%s:%s" % (rel, a)
            if ak in allow:
                used.add(ak)
                continue
            viol.append((rel, n, a, names))
    stale = ["%s" % k for k in allow if k not in used]
    return viol, stale, len(cyc)


def collect_units():
    units = []
    for d, _, fs in os.walk(SRC):
        for f in sorted(fs):
            p = os.path.relpath(os.path.join(d, f), ROOT)
            if f.endswith(".dats"):
                units.append(("ats", p))
    units.sort(key=lambda u: u[1])
    return units


def run_units(units, jobs, allow):
    tmp = tempfile.mkdtemp(prefix="check_tailcall_")
    try:
        results, errors, intops, extras = [], [], [], {}
        with ProcessPoolExecutor(max_workers=jobs) as ex:
            for rel, defs, edges, dt, err, ops, extra in ex.map(work, [(k, r, tmp) for k, r in units]):
                if err:
                    errors.append((rel, err))
                else:
                    results.append((rel, defs, edges))
                    extras[rel] = extra
                intops += [(rel, w, op) for w, op in ops]
        return results, errors, intops, extras
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def relsrc(rel):
    """Rapor/izin anahtari icin dosya: ROOT'a gore goreli (src/... ya da tests/...)."""
    return rel



# ---------------------------------------------------------------- T006: baslangictan sonra tahsis yok

def short_name(cname):
    """Rapor icin kisa ad: `_057_home_..._056_dats__app_step` -> app_step; ATSLIB_056_prelude__x__3__1 -> prelude:x."""
    m = re.search(r"_056_dats__(\w+)$", cname)
    if m:
        return m.group(1)
    return ats_name(cname)


def root_matches(cname, fn):
    """NOALLOC_ROOTS islev adi uretilen C adiyla eslesir: `ext#` adi, sayisal son eki atilmis ATS adi ya da patsopt'un
    yol-bozulmus `<yol>_056_dats__<ad>` adi."""
    return fn in (cname, ats_name(cname), short_name(cname))


def build_full_graph(results, extras):
    """T006 cizgesi: bizim islevler + baslik/prelude/sistem basliklarindaki govdeli islevler.
    Dondurur (succ {anahtar: set(anahtar)}, ind {anahtar: dolayli cagri sayisi}, ours {anahtar})."""
    succ, ind, ours = {}, {}, set()
    for rel, defs, edges in results:
        for f, outs in edges.items():
            k = key_of(rel, defs, f)
            ours.add(k)
            succ.setdefault(k, set()).update(key_of(rel, defs, c) for c in outs)
            ind[k] = max(ind.get(k, 0), extras[rel]["ind"].get(f, 0))
    for rel, defs, edges in results:
        for name, (outs, n) in extras[rel]["hdr"].items():
            k = (None, name)
            if k in ours:
                continue
            succ.setdefault(k, set()).update(key_of(rel, defs, c) for c in outs)
            ind[k] = max(ind.get(k, 0), n)
    return succ, ind, ours


def check_noalloc(results, extras, roots):
    """roots: ("dosya:islev", ...). Dondurur (ihlaller[(kok, yol[ad...] )], hatalar[str], istatistik{kok: (erisilen, dolayli_bizim, dolayli_baslik)})."""
    succ, ind, ours = build_full_graph(results, extras)
    viol, errs, stats = [], [], {}
    unit_defs = {rel: defs for rel, defs, _ in results}
    for root in roots:
        rel, _, fn = root.rpartition(":")
        defs = unit_defs.get(rel)
        starts = [key_of(rel, defs, n) for n in (defs or {}) if root_matches(n, fn)]
        if not starts:
            errs.append("%s: kok bulunamadi (birim %s, islev %s); NOALLOC_ROOTS bayat ya da birim uretilemedi" %
                        (root, rel, fn))
            continue
        parent = {k: None for k in starts}
        queue = list(starts)
        sinks = []
        qi = 0
        while qi < len(queue):
            u = queue[qi]
            qi += 1
            if ALLOC_SINKS.fullmatch(u[1]):
                sinks.append(u)
                continue
            for v in sorted(succ.get(u, ()), key=lambda x: (str(x[0]), x[1])):
                if v not in parent:
                    parent[v] = u
                    queue.append(v)
        for sk in sinks:
            path, u = [], sk
            while u is not None:
                path.append(short_name(u[1]))
                u = parent[u]
            viol.append((root, list(reversed(path))))
        stats[root] = (len(parent), sum(ind.get(k, 0) for k in parent if k in ours),
                       sum(ind.get(k, 0) for k in parent if k not in ours))
    return viol, errs, stats


def alloc_survey(results, extras):
    """--tahsis-ozet: bizim islevlerin dogrudan cagirdigi, (baslik islevleri uzerinden) bir TAHSIS EDEN cagriya ulasan
    her ad ve onu iceren islevler. Dondurur {callee: [(birim, islev)]}."""
    succ, _, ours = build_full_graph(results, extras)
    rev = {}
    for u, vs in succ.items():
        if u in ours:
            continue
        for v in vs:
            rev.setdefault(v, set()).add(u)
    nodes = set(succ) | {v for vs in succ.values() for v in vs}
    alloc = {n for n in nodes if ALLOC_SINKS.fullmatch(n[1])}
    queue = list(alloc)
    while queue:
        v = queue.pop()
        for u in rev.get(v, ()):
            if u not in alloc:
                alloc.add(u)
                queue.append(u)
    found = {}
    for rel, defs, edges in results:
        for f, outs in edges.items():
            for c in outs:
                if key_of(rel, defs, c) in alloc:
                    found.setdefault(c, []).append((rel, short_name(f)))
    return found

# ---------------------------------------------------------------- oz-sinama

def selftest(jobs):
    units = [("ats", os.path.join("tests", "tailcall_fixtures", "bad_nontail.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "good_tail.dats")),
             ("c", os.path.join("tests", "tailcall_fixtures", "bad_rec.c")),
             ("c", os.path.join("tests", "tailcall_fixtures", "good_loop.c")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "intop_bad.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "intop_good.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "intop_fdiv_bad.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "intop_fdiv_good.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "intop_wide_bad.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "noalloc_bad.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "noalloc_good.dats")),
             ("c", os.path.join("tests", "tailcall_fixtures", "noalloc_indirect.c"))]
    # eski tests/runtime/*_unproved baglama-reddi testlerinin T003/T004 karsiliklari (UNPROVED_FIXTURES)
    units += [("ats", os.path.join("tests", "tailcall_fixtures", f)) for f in sorted(UNPROVED_FIXTURES)]
    # Sonlanmayan ama kuyruk konumunda ozyineleme (src/window/events.dats app_drive kalibi) uretilen C'de goto'dur:
    # cagri cizgesinde cevrim ve T001 yoktur.
    # (tests/ast_fixtures/g11_nonterm.dats: drive_ok / drive_bad, check_ast.py selftest ile ortak fikstur)
    units += [("ats", os.path.join("tests", "ast_fixtures", "g11_nonterm.dats"))]
    results, errors, intops, extras = run_units(units, jobs, {})
    if errors:
        print('selftest: fikstur uretilemedi: %s' % errors)
        return 1
    viol, _, _ = build_and_find(results, {})
    got = {}
    for rel, n, a, _ in viol:
        got.setdefault(os.path.basename(rel), set()).add(a)
    want = {"bad_nontail.dats": {"fact_nt", "ev_nt", "od_nt"},
            "bad_rec.c": {"c_fact", "c_even", "c_odd"}}
    ok = True
    for f, w in want.items():
        g = got.get(f, set())
        st = "ok" if g == w else "HATA"
        if g != w:
            ok = False
        print("selftest %-18s bayrakli=%s beklenen=%s %s" % (f, sorted(g), sorted(w), st))
    # temiz fiksturler bos gecmemeli: beklenen islevler gercekten cozulup grafa girmis olmali
    seen = {}
    for rel, defs, _ in results:
        seen[os.path.basename(rel)] = {ats_name(n) for n in defs}
    must = {"good_tail.dats": {"fact_acc", "ev_t"}, "good_loop.c": {"c_fact_loop"}, "g11_nonterm.dats": {"drive_ok", "drive_bad"}}
    for f in ("good_tail.dats", "good_loop.c", "g11_nonterm.dats"):
        g = got.get(f, set())
        miss = must[f] - seen.get(f, set())
        st = "ok" if not g and not miss else "HATA" + (" (islev cozulmedi: %s)" % sorted(miss) if miss else "")
        if g or miss:
            ok = False
        print("selftest %-18s bayrakli=%s beklenen=[] %s" % (f, sorted(g), st))
    # T003: kotu fikstur iki kanitsiz islem (g0 toplama, dogrudan g1int_sub) bayraklanmali; iyi fikstur hic.
    gi = {}
    for rel, w, op in intops:
        gi.setdefault(os.path.basename(rel), set()).add(op)
    for f, w in (("intop_bad.dats", {"atspre_g0int_add_int", "atspre_g1int_sub_int"}), ("intop_good.dats", set()),
                 ("intop_fdiv_bad.dats", {"T004:atspre_g0float_div_float", "T004:atspre_g0float_div_double"}),
                 ("intop_fdiv_good.dats", set()),
                 ("intop_wide_bad.dats", {"atspre_g0int_add_int32", "atspre_g0int_add_lint", "atspre_g0int_mul_llint",
                                          "atspre_g0int_sub_ssize", "atspre_g0int_succ_int", "atspre_g0int_pred_int"})
                 ) + tuple(UNPROVED_FIXTURES.items()):
        g = gi.get(f, set())
        st = "ok" if g == w else "HATA"
        if g != w:
            ok = False
        print("selftest %-20s T003/T004=%s beklenen=%s %s" % (f, sorted(g), sorted(w), st))
    # T005: dogru sahip kumesi sessiz; ikinci birimdeki ATSassume ve sahip disi birim ates eder.
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import check_rules as cr
    good = [(owner, "x_057_sats__" + name) for name, owner in cr.ASSUME_OWNERS.items()]
    g0 = check_assumes(good)
    g1 = check_assumes(good + [("src/ui/layout.dats", "x_057_sats__NzF")])
    st = "ok" if (g0, g1) == (0, 1) else "HATA"
    if st != "ok":
        ok = False
    print("selftest T005 dogru=%d ikinci_assume=%d beklenen=(0, 1) %s" % (g0, g1, st))
    # T006: kok iki cagri seviyesi asagida tahsis eden bir islev cagirir -> yolla bayraklanmali; temiz kok sessiz;
    # olmayan kok hata.
    fx = "tests/tailcall_fixtures/"
    bad_root, good_root = fx + "noalloc_bad.dats:na_root_bad", fx + "noalloc_good.dats:na_root_good"
    viol6, errs6, st6 = check_noalloc(results, extras, (bad_root, good_root, fx + "noalloc_bad.dats:na_yok"))
    by_root = {}
    for r, path in viol6:
        by_root.setdefault(r, []).append(path)
    bp = by_root.get(bad_root, [])
    bad_ok = bool(bp) and all(p[:3] == ["na_root_bad", "na_mid_bad", "na_leaf_bad"] for p in bp) and \
        all(ALLOC_SINKS.fullmatch(p[-1]) or any(ALLOC_SINKS.fullmatch(x) for x in p) for p in bp)
    good_ok = good_root not in by_root and st6.get(good_root, (0,))[0] >= 3
    missing_ok = len(errs6) == 1 and "na_yok" in errs6[0]
    for lbl, good in (("noalloc_bad (kok -> mid -> leaf -> tahsis)", bad_ok), ("noalloc_good (temiz)", good_ok),
                      ("olmayan kok (hata)", missing_ok)):
        if not good:
            ok = False
        print("selftest T006 %-44s %s" % (lbl, "ok" if good else "HATA"))
    ind_fx = extras.get(fx + "noalloc_indirect.c", {}).get("ind", {})
    ind_ok = ind_fx.get("ind_call") == 1 and ind_fx.get("ind_direct") == 0
    if not ind_ok:
        ok = False
    print("selftest T006 %-44s %s" % ("dolayli cagri sayaci (ind_call=1, ind_direct=0)", "ok" if ind_ok else "HATA %s" % ind_fx))
    if bp:
        print("selftest T006 ornek yol: %s" % " -> ".join(bp[0]))
    print("check_tailcall --selftest: %s" % ("OK" if ok else "BASARISIZ"))
    return 0 if ok else 1


def check_assumes(found):
    """T005: found = [(birim, ATSassume simgesi)]. Ihlal sayisini dondurur (satirlari yazar)."""
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import check_rules as cr
    n = 0
    by_sym = {}
    for rel, sym in found:
        by_sym.setdefault(sym, set()).add(rel)
    for sym, rels in sorted(by_sym.items()):
        name = sym.rsplit("__", 1)[-1]
        owner = cr.ASSUME_OWNERS.get(name)
        if len(rels) != 1 or owner not in rels:
            n += 1
            print("T005 %s: ATSassume %s birimlerde %s (beklenen tek sahip %s)" % (name, sym[-60:], sorted(rels), owner))
    if len(by_sym) != len(cr.ASSUME_OWNERS):
        n += 1
        print("T005 ATSassume simge sayisi %d, ASSUME_OWNERS %d (uretilen C'de eksik/fazla assume)" % (
            len(by_sym), len(cr.ASSUME_OWNERS)))
    scan = [os.path.join(ROOT, "CMakeLists.txt")]
    for d in ("cmake", "scripts", "src", "tests"):
        for dp, _, fs in os.walk(os.path.join(ROOT, d)):
            scan += [os.path.join(dp, f) for f in fs if f.endswith((".cmake", ".sh", ".txt", ".h", ".c", ".cats"))]
    for p in scan:
        try:
            with open(p, errors="replace") as fh:
                if ASSUME_GUARD in fh.read():
                    n += 1
                    print("T005 %s: %s assume denetimini kapatir" % (os.path.relpath(p, ROOT), ASSUME_GUARD))
        except OSError:
            pass
    return n


def main(argv):
    # Bellek: her isci birim basina ~114 MB clang JSON AST'sini butun olarak ayristirir (isci basina GB'lar).
    jobs = min(int(os.environ.get("MP_GATE_JOBS", "3")), os.cpu_count() or 2)
    if "-j" in argv:
        jobs = int(argv[argv.index("-j") + 1])
    if "--selftest" in argv:
        return selftest(jobs)
    t0 = time.time()
    units = collect_units()
    results, errors, intops, extras = run_units(units, jobs, BOUNDED_RECURSION)
    viol, stale, ncyc = build_and_find(results, BOUNDED_RECURSION)
    n = 0
    for rel, err in errors:
        n += 1
        print("T002 %s: C uretilemedi/cozulemedi, ozyineleme denetlenemedi (%s)" % (rel, err))
    for rel, cname, a, comp in viol:
        n += 1
        others = [x for x in comp if x != cname]
        how = "oz" if not others else "karsilikli: " + ", ".join(others[:6])
        print("T001 %s:%s (ATS: %s) [%s]" % (rel, cname, a, how))
    for s in stale:
        n += 1
        print("T001 BOUNDED_RECURSION bayat satir: %s artik ozyinelemeli degil" % s)
    n += check_assumes([(rel, op[5:]) for rel, _, op in intops if op.startswith("T005:")])
    for rel, where, op in intops:
        if op.startswith("T005:"):
            continue
        n += 1
        if op.startswith("T004:"):
            print("T004 %s: %s (%s) kayan bolme %s disinda; bolen NzF(s) ile sys/nzfloat.sats nzf_div / posf_* "
                  "kurucularindan gecmeli" % (rel, where, op[5:], FLOAT_DIV_OWNER))
            continue
        print("T003 %s: %s (%s) tasmasi tipte kanitlanmamis int islemi; %s islemlerini kullanin" % (rel, where, op, BOUNDED_INT_HATS))
    viol6, errs6, stats6 = check_noalloc(results, extras, NOALLOC_ROOTS)
    for e in errs6:
        n += 1
        print("T006 %s" % e)
    for root, path in viol6:
        n += 1
        print("T006 %s: kok tahsis eden bir cagriya ulasiyor: %s" % (root, " -> ".join(path)))
    if "--tahsis-ozet" in argv:
        for c, who in sorted(alloc_survey(results, extras).items()):
            cs = sorted({"%s:%s" % (r, f) for r, f in who})
            print("tahsis eden cagri %s: %d yerde; dogrudan iceren islevler: %s" % (short_name(c), len(who), ", ".join(cs)))
    if "--ozet" in argv:
        for root, (nr, ni, nh) in sorted(stats6.items()):
            print("T006 ozet %s: erisilen islev %d, dolayli cagri (bizim) %d, dolayli cagri (baslik) %d" % (root, nr, ni, nh))
    if "--ozet" in argv:
        nf = sum(len(d) for _, d, _ in results)
        ne = sum(len(o) for _, _, e in results for o in e.values())
        print("ozet: %d islev, %d cagri kenari, %d cevrim (SCC), %.1fs, -j %d" % (nf, ne, ncyc, time.time() - t0, jobs))
    print("check_tailcall: %d birim, %d ihlal" % (len(units), n))
    return 1 if n else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
