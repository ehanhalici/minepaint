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
  * elle yazilmis C de ayni cozucudan gecer: src/**/*.c, src/**/*.cats (pats_ccomp.h sonrasi sonda
    birimiyle) ve src/sys/cprelude.h (sonda birimi);
  * kenarlar birimler arasi birlestirilir: `static` islevler (birim, ad), digerleri yalniz ad ile
    anahtarlanir; birimler arasi karsilikli ozyineleme de yakalanir.
Sinir: dolayli cagrilar (islev isaretcisi / ATS kapanislari / ATSfunclo) cizgede kenar degildir; onlar
G12'nin kaynak kapisina (metrik zorunlulugu) birakilir.

Kural:
  T002 birim icin C uretilemedi (patsopt/clang basarisiz); denetlenemeyen birim sessizce gecmez
  T001 C cagri cizgesinde ozyineleme (oz ya da karsilikli) ve BOUNDED_RECURSION'da degil;
       BOUNDED_RECURSION'da olup artik ozyinelemeli olmayan (bayat) satir da T001'dir.

Kullanim: python3 scripts/check_tailcall.py [--selftest] [--ozet] [-j N]   (nix-shell icinde: PATSHOME)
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

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SRC = os.path.join(ROOT, "src")
FIXDIR = os.path.join(ROOT, "tests", "tailcall_fixtures")

# Kanitli sinirli derinlikte bilincli ozyineleme: "dosya:ATS_ad" -> gerekce. Dosya, `src` kokludur
# (ATS birimleri icin .dats yolu; elle yazilmis C icin kendi yolu). ATS adi, uretilen C adindan
# sayisal son ek (`_12`) atilmis halidir. Gerekce: sinirli derinlikli bir veri tipi uzerinde yapisal
# ozyineleme ve tip denetiminden gecen bir metrik. Bayat satir (artik ozyinelemeli degil) hatadir.
BOUNDED_RECURSION = {
}


# patsopt ciktisinin ust bilgisi (calisma zamani basliklari + prelude CATS + kullanici prelude); .cats sondalari bunu onden alir.
CATS_PREAMBLE = (
    '#include "pats_ccomp_config.h"' "\n"
    '#include "pats_ccomp_basics.h"' "\n"
    '#include "pats_ccomp_typedefs.h"' "\n"
    '#include "pats_ccomp_instrset.h"' "\n"
    '#include "pats_ccomp_memalloc.h"' "\n"
    '#include "pats_ccomp_memalloca.h"' "\n"
    '#include "pats_ccomp_exception.h"' "\n"
    '#include "prelude/CATS/basics.cats"' "\n"
    '#include "prelude/CATS/integer.cats"' "\n"
    '#include "prelude/CATS/pointer.cats"' "\n"
    '#include "prelude/CATS/integer_long.cats"' "\n"
    '#include "prelude/CATS/integer_size.cats"' "\n"
    '#include "prelude/CATS/integer_short.cats"' "\n"
    '#include "prelude/CATS/bool.cats"' "\n"
    '#include "prelude/CATS/char.cats"' "\n"
    '#include "prelude/CATS/float.cats"' "\n"
    '#include "prelude/CATS/integer_ptr.cats"' "\n"
    '#include "prelude/CATS/integer_fixed.cats"' "\n"
    '#include "prelude/CATS/memory.cats"' "\n"
    '#include "prelude/CATS/string.cats"' "\n"
    '#include "prelude/CATS/strptr.cats"' "\n"
    '#include "prelude/CATS/fprintf.cats"' "\n"
    '#include "prelude/CATS/filebas.cats"' "\n"
    '#include "prelude/CATS/list.cats"' "\n"
    '#include "prelude/CATS/option.cats"' "\n"
    '#include "prelude/CATS/array.cats"' "\n"
    '#include "prelude/CATS/arrayptr.cats"' "\n"
    '#include "prelude/CATS/arrayref.cats"' "\n"
    '#include "prelude/CATS/matrix.cats"' "\n"
    '#include "prelude/CATS/matrixptr.cats"' "\n"
    '#ifdef _ATS_CCOMP_PRELUDE_USER_' "\n"
    '#include _ATS_CCOMP_PRELUDE_USER_' "\n"
    '#endif' "\n"
)


# ---------------------------------------------------------------- ortam / bayraklar

def patshome():
    ph = os.environ.get("PATSHOME", "")
    if not ph:
        raise SystemExit("check_tailcall: PATSHOME tanimli degil (nix-shell icinde calistirin)")
    return ph


def clang_flags():
    ph = patshome()
    return ["-std=gnu99", "-w", "-I", SRC, "-I", os.path.join(SRC, "draw_engine"),
            "-DGL_GLEXT_PROTOTYPES", "-DATS_MEMALLOC_USER",
            '-D_ATS_CCOMP_PRELUDE_USER_="sys/checked_int.cats"',
            "-include", os.path.join(SRC, "sys", "cprelude.h"),
            "-I", ph, "-I", os.path.join(ph, "ccomp", "runtime")]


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
    """cfile'i clang ile cozer. Dondurur (govdeli_islevler, kenarlar):
    govdeli_islevler: {ad: 'static'|'global'} (yalniz ours_suffix ile biten dosyada tanimli olanlar)
    kenarlar: {ad: set(callee_ad)}"""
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
        if not f.endswith(ours_suffix):
            continue
        name = d["name"]
        defs[name] = "static" if d.get("storageClass") == "static" else "global"
        out = edges.setdefault(name, set())
        stack = [body]
        while stack:
            n = stack.pop()
            if n.get("kind") == "CallExpr" and n.get("inner"):
                cal = n["inner"][0]
                while cal.get("kind") in ("ImplicitCastExpr", "ParenExpr") and cal.get("inner"):
                    cal = cal["inner"][0]
                if cal.get("kind") == "DeclRefExpr":
                    rd = cal.get("referencedDecl", {})
                    if rd.get("kind") == "FunctionDecl":
                        out.add(rd["name"])
            for c in n.get("inner", ()):
                stack.append(c)
    return defs, edges


def work(job):
    """Havuz isi: (kind, rel, tmp) -> (rel, defs, edges, saniye, hata). Birim uretilemezse ya da
    cozulemezse hata metni doner (kapi o birim icin T002 verir, digerlerine devam eder)."""
    try:
        return work1(job)
    except Exception as e:  # noqa: BLE001
        return job[1], {}, {}, 0.0, str(e).splitlines()[-1][:300] if str(e) else repr(e)


def work1(job):
    kind, rel, tmp = job
    t0 = time.time()
    ph = patshome()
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
    elif kind == "c":
        cfile = os.path.join(ROOT, rel) if not os.path.isabs(rel) else rel
        suffix = os.path.basename(cfile)
    elif kind == "cats":
        cfile = os.path.join(tmp, base + "_probe.c")
        with open(cfile, "w") as fh:
            fh.write(CATS_PREAMBLE + '#include "%s"\n' % (rel if os.path.isabs(rel) else os.path.join(ROOT, rel)))
        suffix = os.path.basename(rel)
    else:  # prelude
        cfile = os.path.join(tmp, base + "_probe.c")
        with open(cfile, "w") as fh:
            fh.write("int mp_tailcall_probe;\n")
        suffix = os.path.basename(rel)
    defs, edges = analyze_c(cfile, suffix, rel)
    return rel, defs, edges, time.time() - t0, None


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


def build_and_find(results, allow):
    """results: [(rel, defs, edges)]. Dondurur (ihlaller[(rel, cname, atsname, cevrim)], bayat[str])."""
    def key(rel, defs, name):
        return (rel, name) if defs.get(name) == "static" else (None, name)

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
            elif f.endswith(".c"):
                units.append(("c", p))
            elif f.endswith(".cats"):
                units.append(("cats", p))
            elif f == "cprelude.h":
                units.append(("prelude", p))
    units.sort(key=lambda u: u[1])
    return units


def run_units(units, jobs, allow):
    tmp = tempfile.mkdtemp(prefix="check_tailcall_")
    try:
        results, errors = [], []
        with ProcessPoolExecutor(max_workers=jobs) as ex:
            for rel, defs, edges, dt, err in ex.map(work, [(k, r, tmp) for k, r in units]):
                if err:
                    errors.append((rel, err))
                else:
                    results.append((rel, defs, edges))
        return results, errors
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def relsrc(rel):
    """Rapor/izin anahtari icin dosya: ROOT'a gore goreli (src/... ya da tests/...)."""
    return rel


# ---------------------------------------------------------------- oz-sinama

def selftest(jobs):
    units = [("ats", os.path.join("tests", "tailcall_fixtures", "bad_nontail.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "good_tail.dats")),
             ("c", os.path.join("tests", "tailcall_fixtures", "bad_rec.c")),
             ("c", os.path.join("tests", "tailcall_fixtures", "good_loop.c"))]
    results, errors = run_units(units, jobs, {})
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
    must = {"good_tail.dats": {"fact_acc", "ev_t"}, "good_loop.c": {"c_fact_loop"}}
    for f in ("good_tail.dats", "good_loop.c"):
        g = got.get(f, set())
        miss = must[f] - seen.get(f, set())
        st = "ok" if not g and not miss else "HATA" + (" (islev cozulmedi: %s)" % sorted(miss) if miss else "")
        if g or miss:
            ok = False
        print("selftest %-18s bayrakli=%s beklenen=[] %s" % (f, sorted(g), st))
    print("check_tailcall --selftest: %s" % ("OK" if ok else "BASARISIZ"))
    return 0 if ok else 1


def main(argv):
    jobs = min(12, os.cpu_count() or 2)
    if "-j" in argv:
        jobs = int(argv[argv.index("-j") + 1])
    if "--selftest" in argv:
        return selftest(jobs)
    t0 = time.time()
    units = collect_units()
    results, errors = run_units(units, jobs, BOUNDED_RECURSION)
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
    if "--ozet" in argv:
        nf = sum(len(d) for _, d, _ in results)
        ne = sum(len(o) for _, _, e in results for o in e.values())
        print("ozet: %d islev, %d cagri kenari, %d cevrim (SCC), %.1fs, -j %d" % (nf, ne, ncyc, time.time() - t0, jobs))
    print("check_tailcall: %d birim, %d ihlal" % (len(units), n))
    return 1 if n else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
