#!/usr/bin/env python3
"""G19 derleyiciden ikinci gorus: `patsopt --jsonize-2` AST'sinde regex kapisinin yasakladigi yapilari arar.

Kullanim (nix-shell icinde; PATSHOME gerekir):
  python3 scripts/check_ast.py              src/ ve tests/ altindaki her .dats/.sats (+ tek basina .hats sarmalayicisi)
  python3 scripts/check_ast.py --strict     rapor kipindeki kurallar da engeller
  python3 scripts/check_ast.py --selftest   tests/ast_fixtures/ fiksturlerinde her dedektorun tetiklendigini kanitlar
  python3 scripts/check_ast.py -j N         paralel patsopt sayisi (varsayilan: cekirdek sayisi)
  python3 scripts/check_ast.py --dump DOSYA bir birimin AST dugum adlarini satir satir yazar (yeni dedektor icin)

Her birim `patsopt --jsonize-2 -IATS src -IATS src/draw_engine -IATS $PATSHOME -IATS $PATSHOME/share -o OUT
-d|-s DOSYA` ile donusturulur (verify.sh ile ayni -IATS). Seviye-2 AST, `#include` ve makro (`macdef`) acilmis,
adlar cozulmus (staload yollari mutlak) haldedir; tip denetimi yapilmaz, bu yuzden tests/negative de islenir.
`.hats` dosyalari verify.sh'deki gibi ortak on ekli bir sarmalayiciyla tek basina da islenir (`// fragment:`
isaretliler haric). tests/ast_fixtures/ ve tests/rule_fixtures/ normal kosuda islenmez (bilerek ihlallidir).

Kurallar (konum yalniz depo icindeki dosyalar icin raporlanir; $PATSHOME prelude'u guvenilen tabandir):
  G01  `staload X = ".../unsafe.sats|dats"` (D2Cstaload) ve `$X.ad` kullanimi; X prelude'un kendi `UNSAFE`
       takma adi dahil, birimde unsafe.sats'a baglanan her takma ad (D2Ecst/D2Evar/D2Esym dugumunun kaynak
       araligi `$X.` ile baslar)
  G02  `castfn` (D2Cdcstdecs DCKcastfn) her yerde; `praxi` (DCKpraxi) her yerde;
       `prfun`/`prfn` bildirimi (DCKprfun/DCKprfn) agacin hicbir biriminde `primplement` (D2Cimpdec knd=-1) yoksa
  G03  `assume X` (seviye-2'de D2Cignored; ad dugumun kaynak araligindan okunur): X check_rules.ASSUME_OWNERS'ta
       ve sahibi o dosya olmali; ayni ad agacta tam bir kez (konum bazinda tekillestirilir)
  G04  D2Esym/D2Ecst adi `g1ofg0*`/`g0ofg1*` (ve sablon basligi D2Etmpid icinde ayni adlar); konumu
       check_rules.G04_ALLOWED'deki dosya (src/sys/airlock.hats: airlock_int'in govdesi) olan bulgu sayilmaz
  G05  `case-` (D2Ecasehead CK_case_neg), duz `case` (CK_case), `val-` (D2Cvaldecs VK_val_neg)
  G06  D2Eextfcall, D2Eextmcall, D2Cexndecs (exception); jsonize'in "ignored" dedigi D2Ewhile, D2Efor,
       D2Etrywith, D2Eraise, D2Eeffmask*, D2Evcopyenv, D2Etempenver
  G06b D2Eextval check_rules.EXT_BOUNDARY disinda
  G19  `#include` edilen dosyanin uzantisi .hats/.dats/.sats degil; depo icinde regex kapisinin kapsami
       (src/**.dats|sats|hats) ya da bu aracin birimleri disinda kalan bir dosya okunuyor (include/staload);
       patsopt birimi donusturemedi
  G11  ayni `fun ... and ...` grubundaki cevrim (oz cagri dahil) ve metriksiz uye (D2Elam_met yok); regex
       R5/G11'in ikinci gorusu. TEK istisna check_rules.NONTERM_ALLOWED'deki adlandirilmis `dosya:fonksiyon`
       (src/window/events.dats:app_drive, kare dongusu surucusu) ve yalniz KENDINI cagiran tek dugum olarak;
       baska her metriksiz ozyineleme (ayni dosyada ikinci bir fonksiyon, baska dosyada ayni ad, `and` grubu) G11/G11x'tir.
  G11x AYRI bildirilmis fonksiyonlar arasi ozyineleme: butun agacin cagri grafinda (dugum = f2undec ya da
       D2Cimpdec, konumla tekil; kenar = govdedeki D2Evar -> ayni birimdeki f2undec, D2Ecst -> agactaki ayni adli
       her implement) tek bir `and` grubuna sigmayan guclu bilesen (ya da kendini cagiran `implement`); metriksiz
       her uye raporlanir. ATS2 `extern fun` / `implement` uzerine metrik yazdirmaz, yani duzeltme cevrimi tek bir
       metrikli `fun ... and ...` grubuna (ya da metrikli yerel `loop`'a) toplamaktir.
  E01  etki annotasyonu (politika: src/sys/EFFECTS.md): check_modules.effect_annotated dosyalarinda (saf: PURE_MODULES +
       PURE_SYS_FILES + canvas `*_pure`/saf veri yuzleri + ui'nin kabuk disi dosyalari; kabuk: canvas'in kalani,
       ui/render_gl.dats, ui/ui.sats, gl/gl_io.sats, gl/gl.dats; sahne: ui/scene.*) her `fun`/`fn`/`fnx` bildirimi (D2Cdcstdecs DCKfun/DCKfn/DCKfnx: .sats, extern, sablon) ve
       tanimi (D2Cfundecs FK_fn/FK_fnx/FK_fun: yerel dahil) check_modules.effect_allowed(dosya)'dan acik bir etki
       tasir (saf: `:<>`, `:<!wrt>`; kabuk ve sahnenin alici gorunumlu (`{v:view}`, `pf: !v |`) basliklari: ek olarak G/C `:<!exn,!ref,!wrt>`; `ntm`
       ve annotasyonsuz hicbir yerde yok); prfun/prfn ve implement disarida. jsonize-2 etki kumesini YAZMAZ (S2Efun ve D2Eann_seff bos):
       konum AST'den, annotasyon o konumdaki baslik metninden okunur. Cagri uyumunu (saf fonksiyon etkili olani
       cagiramaz) patsopt -tc denetler; E01 annotasyonun unutulmadigini (varsayilan = tum etkiler) denetler.

Her bulgu `gate=seen|MISSED` etiketi tasir: regex kapisi (check_rules.py, yalniz src/) ayni dosyanin bulgu
araligindaki bir satirinda karsilik gelen kurali raporladiysa `seen`, raporlamadiysa `MISSED` (tests/ altindaki
ve kapsam disi dosyalardaki her bulgu MISSED'tir, cunku regex kapisi oralari hic taramaz). Her iki etiket de
hatadir; MISSED, regex kapisinin delik verdigini gosterir.

Kip: AST_RULE_MODE ("block" / "report"); src'de bugun ihlali olan yeni kural "report" ile baslar.
Politika tablolari (ASSUME_OWNERS, EXT_BOUNDARY, G06 deseni) check_rules.py'den ice alinir, kopyalanmaz.

Sinirlar (AST'nin goremedikleri; durust liste):
  * jsonize-2 bazi ifadeleri yalniz "ignored" diye yazar (D2Eignored, cocuksuz): D2Earrsub `A[i]`, D2Earrpsz
    `@[T](...)`, D2Earrinit, D2Eptrof, D2Efloat, D2Emac (`&&`, `||`, `andalso`, sabit makrolari), D2Etmpid
    (`f<T>` basligi), D2Econ (kurucu basligi) ve yukaridaki G06 dugumleri. Turu stderr uyarisiyla sira esleserek
    bulunur (sayilar tutmazsa kaynak araligindaki ilk sozcuge dusulur); bu dugumlerin ALTINDAKI ifadeler AST'de
    yoktur. Onlar icin araligin yorumlari maskelenmis metni G01/G04/G06 desenleriyle taranir (`via=opaque`):
    bu, o alt agaclar icin yine metin taramasidir. Ayni sebeple cagri grafi `A[f(x)]` icindeki cagriyi ve
    `f<T>(x)` disindaki sablon basliklarini kacirir (G11x eksik kalabilir, fazla degil).
  * Statik bildirimler seviye-2'ye inmez: `$extype`, `$extkind`, `abstype`, `stadef`, `sortdef`, `praxi`
    imzasinin govdesi, `castvwtp*` (prelude sablonu, ad bazinda G04 gibi aranmaz), `$solver_assert`.
    `assume` yalniz D2Cignored olarak gorunur; ad kaynak metinden okunur.
  * Makro acilimi: `macdef` govdesi AST'de acilmis haliyle durur ama konumu cagri yerine degil tanima isaret
    edebilir; `#define` metin makrolari jsonize'a gelmeden acilir (konum kaybolabilir).
  * Duz `case` / joker kol (G05b, R15) kapsamini AST ayirt etmez; joker kollar regex kapisinda kalir.
  * Cagri grafi ad bazindadir: farkli dosyalarda ayni adla `implement` edilen iki fonksiyon tek dugum kumesine
    baglanir (fazla rapor olabilir). Sablon orneklemesi ve kapanislar (`lam`) uzerinden ozyineleme gorulmez.
  * Metrikli iki ayri grup arasindaki cevrim (ornek: metrikli `fun f` icindeki metrikli yerel `loop`'un `f`'yi
    cagirmasi) raporlanmaz; ATS bu cevrimde azalmayi denetlemez.
  * C kaynaklari (.cats/.h/.c) ve `%{ %}` bloklari kapsam disidir (G16-G18).
"""
import json
import os
import re
import subprocess
import sys
import tempfile
from collections import Counter, defaultdict
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_rules as cr  # noqa: E402
import check_modules as cm  # noqa: E402

ROOT = os.path.realpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
FIXTURES = os.path.join(ROOT, "tests", "ast_fixtures")
# tests/link_fixtures: bilerek ihlalli baglama-reddi fiksturleri (G03 ikinci assume; scripts/negative_tests.sh).
SKIP_DIRS = (os.path.join(ROOT, "tests", "ast_fixtures"), os.path.join(ROOT, "tests", "rule_fixtures"),
             os.path.join(ROOT, "tests", "link_fixtures"))
ATS_INCLUDE_EXT = (".hats", ".dats", ".sats")

AST_RULE_MODE = {
    "G01": "block",
    "G02": "block",
    "G03": "block",
    "G04": "block",
    "G05": "block",
    "G06": "block",
    "G06b": "block",
    "G11": "block",
    "G11x": "block",
    "G19": "block",
    "E01": "block",
}
# AST kurali -> ayni yapiyi yakalayan regex kapisi kurallari (gate=seen karsilastirmasi)
GATE_RULES = {
    "G01": {"G01", "R1"},
    "G02": {"G02", "R1", "R3"},
    "G03": {"G03", "R2"},
    "G04": {"G04"},
    "G05": {"G05", "R6"},
    "G06": {"G06", "R1"},
    "G06b": {"G06b"},
    "G11": {"R5", "G11"},
    "G11x": set(),
    "G19": set(),
    "E01": set(),
}
G06_IGNORED = ("D2Ewhile", "D2Efor", "D2Etrywith", "D2Eraise", "D2Eeffmask", "D2Evcopyenv", "D2Etempenver")
G06_NODES = ("D2Eextfcall", "D2Eextmcall")
G04_RE = re.compile(r"^(g1ofg0|g0ofg1)")
OPAQUE_PATTERNS = (
    ("G01", re.compile(r"\$UN\b|\$UNSAFE\b")),
    ("G04", re.compile(r"\bg1ofg0\w*|\bg0ofg1\w*")),
    ("G06", cr.G06_RE),
)
LOC_RE = re.compile(r"^(.*): (\d+)\(line=(\d+), offs=(\d+)\) -- (\d+)\(line=(\d+), offs=(\d+)\)$")
WARN_RE = re.compile(r"\[jsonize_d2exp\]: ignored: (D2[A-Za-z_0-9]+)(.*)$")

STRICT = False


# --- kaynak metni (yorumlari maskelenmis) ---------------------------------------------------------

_text_cache = {}


def source(path):
    """(ham_satirlar, ciplak_satirlar): ciplak = yorum + dize maskeli (check_rules.mask_source)."""
    if path not in _text_cache:
        try:
            with open(path, encoding="utf-8", errors="replace") as fh:
                text = fh.read()
        except OSError:
            _text_cache[path] = ([], [], [])
            return _text_cache[path]
        code, bare, _ = cr.mask_source(text, True)
        _text_cache[path] = (text.split("\n"), bare.split("\n"), code.split("\n"))
    return _text_cache[path]


def parse_loc(s):
    m = LOC_RE.match(s or "")
    if not m:
        return None
    return (os.path.realpath(m.group(1)), int(m.group(3)), int(m.group(4)), int(m.group(6)), int(m.group(7)))


def span_text(loc, which=1):
    """Dugumun kaynak araligi (which=0 ham, 1 ciplak, 2 yorum-maskeli/dize-acik). Satir/sutun 1 tabanli."""
    path, l1, c1, l2, c2 = loc
    lines = source(path)[which]
    if not lines or l1 > len(lines):
        return ""
    if l1 == l2:
        return lines[l1 - 1][c1 - 1:c2 - 1]
    parts = [lines[l1 - 1][c1 - 1:]] + lines[l1:l2 - 1] + [lines[l2 - 1][:c2 - 1] if l2 - 1 < len(lines) else ""]
    return "\n".join(parts)


def in_repo(path):
    return path.startswith(ROOT + os.sep)


def relp(path):
    return os.path.relpath(path, ROOT)


# --- birimler ve patsopt ---------------------------------------------------------------------------

def units(roots):
    out = []
    for r in roots:
        for d, _, fs in os.walk(r):
            if any(os.path.realpath(d).startswith(s) for s in SKIP_DIRS) and r not in (FIXTURES,):
                continue
            for f in sorted(fs):
                p = os.path.realpath(os.path.join(d, f))
                if f.endswith((".dats", ".sats")):
                    out.append(p)
                elif f.endswith(".hats"):
                    with open(p, encoding="utf-8", errors="replace") as fh:
                        head = "".join(fh.readline() for _ in range(5))
                    if not re.search(r"^// fragment:", head, re.M):
                        out.append(p)
    return sorted(set(out))


def includes():
    home = os.environ.get("PATSHOME")
    if not home:
        print("HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)", file=sys.stderr)
        sys.exit(2)
    return ["-IATS", "src", "-IATS", "src/draw_engine", "-IATS", home, "-IATS", os.path.join(home, "share")]


def jsonize(unit, work):
    """(birim, json_dict | None, stderr_satirlari, hata)"""
    base = re.sub(r"[^\w.]", "_", relp(unit))
    out = os.path.join(work, base + ".json")
    target = unit
    if unit.endswith(".hats"):
        target = os.path.join(work, base + ".wrap.dats")
        with open(target, "w") as fh:
            fh.write('#include "share/atspre_define.hats"\n#include "share/atspre_staload.hats"\n'
                     '#include "draw_engine/minepaint_types.hats"\n#include "sys/airlock.hats"\n'
                     '#include "%s"\n' % unit)
    mode = "-s" if unit.endswith(".sats") else "-d"
    cmd = ["patsopt", "--jsonize-2"] + includes() + ["-o", out, mode, target]
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    err = (r.stderr or "").splitlines()
    if r.returncode != 0 or not os.path.exists(out):
        return unit, None, err, "patsopt --jsonize-2 basarisiz (rc=%d): %s" % (
            r.returncode, " | ".join(l for l in err if "error" in l)[:300])
    try:
        with open(out) as fh:
            data = json.load(fh)
    except ValueError as e:
        return unit, None, err, "JSON okunamadi: %s" % e
    return unit, data, err, None


# --- AST yuruyusu ----------------------------------------------------------------------------------

class Unit:
    def __init__(self, path, data, err):
        self.path = path
        self.cst = {c["d2cst_stamp"]: c["d2cst_sym"] for c in data.get("d2cstmap", [])}
        self.var = {c["d2var_stamp"]: c["d2var_sym"] for c in data.get("d2varmap", [])}
        self.warn = [m.group(1, 2) for m in (WARN_RE.search(l) for l in err) if m]
        self.ignored = []          # (loc, tur): D2Eignored sirasi
        self.unsafe_alias = set()
        self.findings = []         # (kural, loc, aciklama, via)
        self.files = set()         # birimin okudugu depo dosyalari (konum + staload)
        self.staloads = []         # (loc, yol)
        self.includes = []         # loc
        self.prf_decls = []        # (ad, loc)
        self.prf_impls = set()
        self.assumes = []          # (ad, loc)
        self.defs = {}             # anahtar -> dict(ad, tur, grup, metrik, loc)
        self.refs = []             # (kaynak_anahtar, "var"|"cst", deger)
        self.var_def = {}          # d2var damgasi -> tanim anahtari
        self.effdecls = []         # (tur, loc, ad, isim_konumunda_mi): E01 adaylari
        self.data = data


def node_loc(x):
    for k in ("d2ecl_loc", "d2exp_loc", "p2at_loc", "f2undec_loc", "i2mpdec_loc"):
        if k in x:
            return parse_loc(x[k])
    return None


def has_metric(d):
    x = d
    while isinstance(x, dict):
        node = x.get("d2exp_node", {})
        if "D2Elam_met" in node:
            return True
        k = next((k for k in ("D2Elam_sta", "D2Eann_type", "D2Eann_seff", "D2Eann_funclo") if k in node), None)
        if k is None:
            return False
        v = node[k]
        x = v[-1] if k == "D2Elam_sta" else v[0]
    return False


def def_key(loc):
    return (loc[0], loc[1], loc[2])


def walk(u, x, loc, cur):
    if isinstance(x, list):
        for y in x:
            walk(u, y, loc, cur)
        return
    if not isinstance(x, dict):
        return
    l2 = node_loc(x)
    if l2:
        loc = l2
        if in_repo(loc[0]):
            u.files.add(loc[0])
    for k, v in x.items():
        if k == "D2Cfundecs":
            fk, _, decs = v
            gkey = def_key(loc) if loc else None
            for f in decs:
                floc = parse_loc(f.get("f2undec_loc"))
                stamp = f.get("f2undec_var", {}).get("d2var_stamp")
                key = def_key(floc) if floc else None
                if floc and in_repo(floc[0]) and fk in EFFECT_FUN_KINDS:
                    u.effdecls.append((fk, floc, u.var.get(stamp, "?"), True))
                if key and in_repo(floc[0]):
                    u.defs[key] = dict(name=u.var.get(stamp, "?"), kind=fk, group=gkey, metric=has_metric(f.get("f2undec_def")), loc=floc)
                    u.var_def[stamp] = key
                walk(u, f.get("f2undec_def"), floc or loc, key if key in u.defs else cur)
            continue
        if k == "D2Cimpdec":
            knd, imp = v
            iloc = parse_loc(imp.get("i2mpdec_loc"))
            name = u.cst.get(imp.get("i2mpdec_cst", {}).get("d2cst_stamp"), "?")
            key = def_key(iloc) if iloc else None
            if knd == -1:
                u.prf_impls.add(name)
            if key and in_repo(iloc[0]):
                u.defs[key] = dict(name=name, kind="prim" if knd == -1 else "impl", group=None, metric=has_metric(imp.get("i2mpdec_def")), loc=iloc)
            walk(u, imp.get("i2mpdec_def"), iloc or loc, key if key in u.defs else cur)
            continue
        visit_node(u, k, v, loc, cur)
        walk(u, v, loc, cur)


def finding(u, rule, loc, msg, via="ast"):
    if rule == "G04" and loc and relp(loc[0]) in cr.G04_ALLOWED:
        return   # airlock_int'in govdesi (prelude g1ofg0): check_rules.G04_ALLOWED
    if loc and in_repo(loc[0]):
        u.findings.append((rule, loc, msg, via))


def visit_node(u, k, v, loc, cur):
    if not k.startswith("D2"):
        return
    rl = loc and in_repo(loc[0])
    if k == "D2Cstaload":
        aliases, path = v[0], v[1]
        path = os.path.realpath(path)
        if os.path.basename(path) in ("unsafe.sats", "unsafe.dats"):
            u.unsafe_alias.update(a.lstrip("$") for a in aliases)
            finding(u, "G01", loc, "staload %s= %s" % ("".join(a + " " for a in aliases), os.path.basename(path)))
        if in_repo(path):
            u.files.add(path)
            if rl:
                u.staloads.append((loc, path))
    elif k == "D2Cinclude":
        if rl:
            u.includes.append(loc)
    elif k == "D2Cdcstdecs":
        dk = v[1]
        for c in v[2]:
            name = u.cst.get(c.get("d2cst_stamp"), "?")
            if dk == "DCKcastfn":
                finding(u, "G02", loc, "castfn %s" % name)
            elif dk == "DCKpraxi":
                finding(u, "G02", loc, "praxi %s (aksiyom hicbir yerde yok)" % name)
            elif dk in ("DCKprfun", "DCKprfn") and rl:
                u.prf_decls.append((name, loc))
        if dk in EFFECT_DCST_KINDS and rl:
            u.effdecls.append((dk, loc, ",".join(u.cst.get(c.get("d2cst_stamp"), "?") for c in v[2]), False))
    elif k == "D2Cignored" and rl:
        t = span_text(loc).lstrip()
        m = re.match(r"assume\s+(\w+)", t)
        if m:
            u.assumes.append((m.group(1), loc))
    elif k == "D2Cexndecs":
        finding(u, "G06", loc, "exception bildirimi (D2Cexndecs)")
    elif k == "D2Cvaldecs" and v and v[0] == "VK_val_neg":
        finding(u, "G05", loc, "val- (VK_val_neg)")
    elif k == "D2Ecasehead" and v and v[0] in ("CK_case_neg", "CK_case"):
        finding(u, "G05", loc, "%s (%s)" % ("case-" if v[0] == "CK_case_neg" else "duz case", v[0]))
    elif k in G06_NODES:
        finding(u, "G06", loc, k)
    elif k == "D2Eextval":
        if rl and relp(loc[0]) not in cr.EXT_BOUNDARY:
            finding(u, "G06b", loc, "$extval (D2Eextval) EXT_BOUNDARY disinda")
    elif k == "D2Esym":
        sym = v[0].get("d2sym_sym", "")
        if G04_RE.match(sym):
            finding(u, "G04", loc, "D2Esym %s" % sym)
    elif k in ("D2Ecst", "D2Evar"):
        if k == "D2Ecst":
            name = u.cst.get(v[0].get("d2cst_stamp"), "")
            if G04_RE.match(name):
                finding(u, "G04", loc, "D2Ecst %s" % name)
            if cur is not None:
                u.refs.append((cur, "cst", name))
        elif cur is not None:
            u.refs.append((cur, "var", v[0].get("d2var_stamp")))
        if rl and u.unsafe_alias:
            m = re.match(r"\s*\$(\w+)\s*\.", span_text(loc))
            if m and m.group(1) in u.unsafe_alias:
                finding(u, "G01", loc, "$%s.%s kullanimi (unsafe.sats)" % (m.group(1), u.cst.get(v[0].get("d2cst_stamp"), "?") if k == "D2Ecst" else "?"))
    elif k == "D2Eignored":
        u.ignored.append((loc, cur))


def classify_ignored(u):
    """D2Eignored dugumlerini stderr uyarilariyla sira esleyerek turlendirir; tutmazsa kaynak metnine duser."""
    paired = len(u.warn) == len(u.ignored)
    for i, (loc, cur) in enumerate(u.ignored):
        kind, rest = u.warn[i] if paired else (None, "")
        text = span_text(loc) if loc and in_repo(loc[0]) else ""
        if kind is None:
            w = re.match(r"\s*(\$?\w+)", text)
            word = w.group(1) if w else ""
            kind = {"while": "D2Ewhile", "while*": "D2Ewhile", "for": "D2Efor", "try": "D2Etrywith",
                    "$raise": "D2Eraise"}.get(word, "D2Eeffmask" if word.startswith("$effmask") else "D2E?")
        if kind.startswith(G06_IGNORED):
            finding(u, "G06", loc, "%s (jsonize: ignored)" % kind, "ast-ignored")
        if kind == "D2Etmpid":
            m = re.match(r"\(D2E(?:cst|var)\(([\w$]+)\)", rest)
            head = m.group(1) if m else ""
            if G04_RE.match(head):
                finding(u, "G04", loc, "D2Etmpid %s" % head, "ast-ignored")
            if cur is not None and head:
                u.refs.append((cur, "cst", head))
        if text and kind not in ("D2Econ",):
            for rule, rx in OPAQUE_PATTERNS:
                for line_off, ln in enumerate(text.split("\n")):
                    mm = rx.search(ln)
                    if mm:
                        l = (loc[0], loc[1] + line_off, 1, loc[1] + line_off, 1)
                        finding(u, rule, l, "opak aralikta `%s` (%s)" % (mm.group(0), kind), "opaque")
    return paired


# --- E01: etki annotasyonu (src/sys/EFFECTS.md) ------------------------------------------------------
# jsonize-2 etki kumesini yazmaz (S2Efun dugumunde ve D2Eann_seff'te bos): bildirim/tanim KONUMU AST'den alinir (hicbir
# bildirim kacmaz: makro, cok satirli baslik, yerel fn, extern, sablon), annotasyonun kendisi o konumdaki baslik
# metninden (yorum/dize maskeli) okunur: isim, statik argumanlar `{..}`, metrik `.<..>.`, parametre listesi, `:<..>`.

EFFECT_FUN_KINDS = ("FK_fn", "FK_fnx", "FK_fun")
EFFECT_DCST_KINDS = ("DCKfun", "DCKfn", "DCKfnx")
HDR_KW_RE = re.compile(r"\b(?:fun|fn|fnx|and)\b")


def _skip_ws(t, i):
    while i < len(t) and t[i] in " \t\r\n":
        i += 1
    return i


def _balanced(t, i, op, cl):
    d = 0
    while i < len(t):
        if t[i] == op:
            d += 1
        elif t[i] == cl:
            d -= 1
            if d == 0:
                return i + 1
        i += 1
    return -1


def header_effect(t, i):
    """t[i:] isimle baslar. Donus: etki metni ("<>", "<!wrt>", ...), annotasyonsuzsa "", okunamazsa None."""
    while i < len(t) and t[i] == "{":            # fun{} sablon basligi
        i = _skip_ws(t, _balanced(t, i, "{", "}"))
        if i < 0:
            return None
    m = re.match(r"[A-Za-z_][\w$]*", t[i:])
    if not m:
        return None
    i = _skip_ws(t, i + len(m.group(0)))
    while i < len(t):
        if t[i] == "{":
            i = _balanced(t, i, "{", "}")
        elif t.startswith(".<", i):
            j = t.find(">.", i)
            i = -1 if j < 0 else j + 2
        else:
            break
        if i < 0:
            return None
        i = _skip_ws(t, i)
    if i >= len(t) or t[i] != "(":
        return None
    i = _balanced(t, i, "(", ")")
    if i < 0:
        return None
    i = _skip_ws(t, i)
    if not t.startswith(":", i):
        return None
    if not t.startswith(":<", i):
        return ""
    j = t.find(">", i)
    return None if j < 0 else re.sub(r"\s+", "", t[i + 1:j + 1])


def effect_findings(u):
    for kind, loc, name, at_name in u.effdecls:
        r = relp(loc[0])
        if not cm.effect_annotated(r):
            continue
        lines = source(loc[0])[1]
        text = "\n".join(lines[loc[1] - 1:])
        start = loc[2] - 1
        if at_name:
            starts = [start]
        else:      # bildirim grubu: `fun a ... and b ...` her baslik
            span = span_text(loc)
            starts = [start + m.end() for m in HDR_KW_RE.finditer(span)]
            starts = [_skip_ws(text, s) for s in starts]
        allowed = cm.effect_allowed(r)
        emit = cm.effect_class(r) == "emit"
        for s0 in starts:
            eff = header_effect(text, s0)
            ok = allowed
            if emit:      # scene: G/C kumesi yalniz alici gorunumu `v` tasiyan basliklarda ({v:view} sablonu, `pf: !v |`)
                hm = re.search(r"\)\s*:<", text[s0:])
                head = text[s0:s0 + hm.start()] if hm else ""
                if not (re.match(r"\{\s*v\s*:\s*view\s*\}", text[s0:]) or re.search(
                        r"\{\s*v\s*:\s*view\s*\}\s*$", text[max(0, s0 - 40):s0]) or re.search(r"!v\s*\|", head)):
                    ok = cm.EFFECT_ALLOWED
            if eff is None:
                finding(u, "E01", loc, "%s %s: etki annotasyonu okunamadi" % (kind, name))
            elif eff == "":
                finding(u, "E01", loc, "%s %s: etki annotasyonu yok (varsayilan: tum etkiler); izinli: %s" % (
                    kind, name, " ".join(":" + e for e in ok)))
            elif eff not in ok:
                finding(u, "E01", loc, "%s %s: etki :%s izinli degil (izinli: %s)" % (
                    kind, name, eff, " ".join(":" + e for e in ok)))


def analyse(unit, data, err):
    u = Unit(unit, data, err)
    sys.setrecursionlimit(max(sys.getrecursionlimit(), 200000))
    walk(u, data.get("d2eclist", []), None, None)
    effect_findings(u)
    u.paired = classify_ignored(u)
    for loc in u.includes:
        t = span_text(loc, 2)
        m = re.search(r'#include\s+"([^"]+)"', t)
        if m and not m.group(1).endswith(ATS_INCLUDE_EXT):
            finding(u, "G19", loc, "ATS disi uzantili #include \"%s\"" % m.group(1))
    return u


# --- agac capinda denetimler -----------------------------------------------------------------------

def tarjan(nodes, edges):
    index, low, stack, on, out = {}, {}, [], set(), []
    counter = [0]

    def strong(v):
        work = [(v, iter(edges.get(v, ())))]
        index[v] = low[v] = counter[0]
        counter[0] += 1
        stack.append(v)
        on.add(v)
        while work:
            node, it = work[-1]
            advanced = False
            for w in it:
                if w not in index:
                    index[w] = low[w] = counter[0]
                    counter[0] += 1
                    stack.append(w)
                    on.add(w)
                    work.append((w, iter(edges.get(w, ()))))
                    advanced = True
                    break
                elif w in on:
                    low[node] = min(low[node], index[w])
            if advanced:
                continue
            work.pop()
            if work:
                low[work[-1][0]] = min(low[work[-1][0]], low[node])
            if low[node] == index[node]:
                comp = []
                while True:
                    w = stack.pop()
                    on.discard(w)
                    comp.append(w)
                    if w == node:
                        break
                out.append(comp)
    for v in nodes:
        if v not in index:
            strong(v)
    return out


def tree_checks(us, unit_paths):
    out = []   # (kural, loc, aciklama, via)
    # G02: primplement'siz prfun
    proved = set().union(*(u.prf_impls for u in us)) if us else set()
    seen = set()
    for u in us:
        for name, loc in u.prf_decls:
            if name not in proved and (name, loc[:3]) not in seen:
                seen.add((name, loc[:3]))
                out.append(("G02", loc, "prfun/prfn %s icin agacta primplement yok" % name, "ast"))
    # G03: assume sahipleri (konumla tekil)
    assumes = {}
    for u in us:
        for name, loc in u.assumes:
            assumes[loc[:3]] = (name, loc)
    per_name = defaultdict(list)
    for name, loc in assumes.values():
        per_name[name].append(loc)
        owner = cr.ASSUME_OWNERS.get(name)
        if owner is None:
            out.append(("G03", loc, "assume %s ASSUME_OWNERS'ta yok" % name, "ast"))
        elif relp(loc[0]) != owner:
            out.append(("G03", loc, "assume %s yalniz %s icinde" % (name, owner), "ast"))
    for name, locs in per_name.items():
        if len(locs) > 1:
            for loc in locs:
                out.append(("G03", loc, "assume %s agacta %d kez" % (name, len(locs)), "ast"))
    # G19: kapsam disi depo dosyasi okunuyor
    scope = set(unit_paths)
    for u in us:
        for f in u.files:
            r = relp(f)
            in_gate = r.startswith("src" + os.sep) and r.endswith(cr.ATS_EXT)
            if not in_gate and f not in scope:
                out.append(("G19", (u.path, 1, 1, 1, 1), "kapinin taramadigi dosya okunuyor: %s" % r, "ast"))
    # G11 / G11x: cagri grafi
    defs = {}
    by_name = defaultdict(set)
    for u in us:
        for k, d in u.defs.items():
            defs[k] = d
            if d["kind"] in ("impl", "prim"):
                by_name[d["name"]].add(k)
    edges = defaultdict(set)
    for u in us:
        for src_key, kind, val in u.refs:
            if src_key not in defs:
                continue
            if kind == "var":
                t = u.var_def.get(val)
                if t:
                    edges[src_key].add(t)
            else:
                edges[src_key].update(by_name.get(val, ()))
    for comp in tarjan(sorted(defs), edges):
        cyclic = len(comp) > 1 or comp[0] in edges.get(comp[0], ())
        if not cyclic:
            continue
        groups = {defs[k]["group"] for k in comp}
        same_group = len(groups) == 1 and None not in groups
        names = ", ".join(sorted("%s@%s:%d" % (defs[k]["name"], relp(k[0]), k[1]) for k in comp))
        for k in sorted(comp):
            d = defs[k]
            if d["metric"]:
                continue
            if len(comp) == 1 and "%s:%s" % (relp(k[0]), d["name"]) in cr.NONTERM_ALLOWED:
                continue   # tek sonlanmayan fonksiyon (check_rules.NONTERM_ALLOWED): kendini cagiran tek dugum
            if d["kind"] == "prim":
                rule = "G11x"
            else:
                rule = "G11" if same_group else "G11x"
            what = "ozyineleme metriksiz: %s" % d["name"] if len(comp) == 1 and same_group else \
                "%s cevriminde metrik yok: %s (cevrim: %s)" % ("grup ici" if same_group else "ayri bildirimler arasi", d["name"], names)
            out.append((rule, d["loc"], what, "callgraph"))
    return out


# --- kapi karsilastirmasi ve cikti -----------------------------------------------------------------

def gate_index(src_override=None):
    if src_override:
        cr.SRC = src_override
    idx = defaultdict(set)
    for rule, path, line in cr.gate_hits():
        idx[(path, rule)].add(line)
    return idx


def gate_tag(idx, rule, loc):
    r = relp(loc[0])
    lines = set()
    for gr in GATE_RULES.get(rule, ()):
        lines |= idx.get((r, gr), set())
    lo, hi = loc[1], max(loc[1], loc[3]) if len(loc) > 3 else loc[1]
    return "seen" if any(lo <= n <= hi for n in lines) else "MISSED"


def is_blocking(rule):
    return STRICT or AST_RULE_MODE.get(rule, "block") == "block"


def run(roots, jobs, gate_src=None, quiet=False):
    paths = units(roots)
    with tempfile.TemporaryDirectory(prefix="check_ast_", dir=os.environ.get("TMPDIR")) as work:
        with ThreadPoolExecutor(max_workers=jobs) as ex:
            results = list(ex.map(lambda p: jsonize(p, work), paths))
    us = []
    out = []
    unpaired = []
    for unit, data, err, fail in results:
        if fail:
            out.append(("G19", (unit, 1, 1, 1, 1), fail, "patsopt"))
            continue
        u = analyse(unit, data, err)
        if not u.paired:
            unpaired.append(relp(unit))
        us.append(u)
        out.extend(u.findings)
    out.extend(tree_checks(us, paths))
    # tekillestir: (kural, dosya, satir)
    uniq = {}
    for rule, loc, msg, via in out:
        uniq.setdefault((rule, loc[0], loc[1]), (rule, loc, msg, via))
    idx = gate_index(gate_src)
    rows = []
    for (rule, _, _), (_, loc, msg, via) in sorted(uniq.items(), key=lambda kv: (kv[0][1], kv[0][2], kv[0][0])):
        tag = gate_tag(idx, rule, loc)
        raw = source(loc[0])[0]
        line = raw[loc[1] - 1].strip() if 0 < loc[1] <= len(raw) else ""
        rows.append((rule, relp(loc[0]), loc[1], tag, via, msg, line))
    return rows, len(paths), unpaired


def print_rows(rows):
    blocking = rapor = 0
    for rule, path, line, tag, via, msg, src in rows:
        text = "%s %s:%d gate=%s via=%s %s%s" % (rule, path, line, tag, via, msg, (": " + src) if src else "")
        if is_blocking(rule):
            blocking += 1
            print(text)
    for rule, path, line, tag, via, msg, src in rows:
        if not is_blocking(rule):
            rapor += 1
            print("[rapor] %s %s:%d gate=%s via=%s %s%s" % (rule, path, line, tag, via, msg, (": " + src) if src else ""))
    return blocking, rapor


def selftest(jobs):
    """Her fikstur satiri `// beklenen: KURAL[@seen|@MISSED] ...` ile isaretlidir; dedektorler tam bu kumeyi
    vermelidir (eksik ya da fazla bulgu hata). Regex kapisi fikstur dizinine (--src gibi) yoneltilir; boylece
    .dats/.hats icindeki yapilar `seen`, kapsamdaki uzantilar disindaki dosyalardakiler `MISSED` olur."""
    want = {}
    for d, _, fs in os.walk(FIXTURES):
        for f in fs:
            p = os.path.join(d, f)
            for n, l in enumerate(source(p)[0], 1):
                m = re.search(r"//\s*beklenen:\s*(.+)$", l)
                if not m:
                    continue
                for tok in m.group(1).split():
                    rule, _, tag = tok.partition("@")
                    want[(rule, relp(p), n)] = tag or None
    # g11_nonterm.dats: `drive_ok` selftest icin NONTERM_ALLOWED'e (gecici) eklenir ve bulgu vermemeli; ayni dosyadaki
    # `drive_bad` (metriksiz ikinci fonksiyon) G11 verir. G04_ALLOWED icin de ayni: g04_allowed.hats gecici izinli.
    # E01: e01_effect.dats gecici olarak etki annotasyonu zorunlu dosyalara eklenir (diger fiksturler degil).
    saved = (cr.NONTERM_ALLOWED, cr.G04_ALLOWED, cm.PURE_SYS_FILES, cm.SHELL_EFFECT_FILES, cm.EMIT_EFFECT_FILES)
    cr.NONTERM_ALLOWED = saved[0] + ("tests/ast_fixtures/g11_nonterm.dats:drive_ok",)
    cr.G04_ALLOWED = saved[1] + ("tests/ast_fixtures/g04_allowed.dats",)
    cm.PURE_SYS_FILES = saved[2] + ("tests/ast_fixtures/e01_effect.dats",)
    cm.SHELL_EFFECT_FILES = saved[3] + ("tests/ast_fixtures/e01_shell.dats",)
    cm.EMIT_EFFECT_FILES = saved[4] + ("tests/ast_fixtures/e01_emit.dats",)
    try:
        rows, nunits, unpaired = run([FIXTURES], jobs, gate_src=FIXTURES)
    finally:
        cr.NONTERM_ALLOWED, cr.G04_ALLOWED, cm.PURE_SYS_FILES, cm.SHELL_EFFECT_FILES, cm.EMIT_EFFECT_FILES = saved
    got = {(r, p, n): tag for r, p, n, tag, _, _, _ in rows}
    ok = True
    for k in sorted(set(want) - set(got)):
        ok = False
        print("selftest EKSIK  %s %s:%d" % k)
    for k in sorted(set(got) - set(want)):
        ok = False
        row = next(r for r in rows if (r[0], r[1], r[2]) == k)
        print("selftest FAZLA  %s %s:%d %s" % (k + (row[5],)))
    for k in sorted(set(want) & set(got)):
        if want[k] and want[k] != got[k]:
            ok = False
            print("selftest ETIKET %s %s:%d beklenen gate=%s, bulunan gate=%s" % (k + (want[k], got[k])))
    fired = Counter(r for r, _, _ in got)
    print("selftest: %d birim, %d beklenen, %d bulunan; kural basina: %s" % (
        nunits, len(want), len(got), ", ".join("%s=%d" % kv for kv in sorted(fired.items()))))
    for rule in AST_RULE_MODE:
        if not fired.get(rule):
            ok = False
            print("selftest HATA: %s dedektoru hicbir fiksturde tetiklenmedi" % rule)
    if unpaired:
        print("selftest not: uyari/ignored sira eslesmesi tutmayan birimler: %s" % ", ".join(unpaired))
    print("check_ast selftest: %s" % ("GECTI" if ok else "BASARISIZ"))
    return 0 if ok else 1


def dump(path):
    unit, data, err, fail = jsonize(os.path.realpath(path), tempfile.mkdtemp(dir=os.environ.get("TMPDIR")))
    if fail:
        print(fail)
        return 1
    rp = os.path.realpath(path)

    def rec(x, loc):
        if isinstance(x, list):
            for y in x:
                rec(y, loc)
        elif isinstance(x, dict):
            loc = node_loc(x) or loc
            for k, v in x.items():
                if k.startswith(("D2", "P2")) and loc and loc[0] == rp:
                    print("%d:%d %s %s" % (loc[1], loc[2], k, json.dumps(v)[:120] if not isinstance(v, (dict, list)) or k in ("D2Esym", "D2Cstaload", "D2Ecasehead", "D2Cdcstdecs") else ""))
                rec(v, loc)
    rec(data.get("d2eclist", []), None)
    for l in err:
        if "ignored" in l:
            print("stderr: " + l[:200])
    return 0


def main(argv):
    global STRICT
    STRICT = "--strict" in argv
    jobs = min(int(os.environ.get("MP_GATE_JOBS", "4")), os.cpu_count() or 4)
    if "-j" in argv:
        jobs = int(argv[argv.index("-j") + 1])
    if "--dump" in argv:
        return dump(argv[argv.index("--dump") + 1])
    if "--selftest" in argv:
        return selftest(jobs)
    rows, nunits, unpaired = run([os.path.join(ROOT, "src"), os.path.join(ROOT, "tests")], jobs)
    blocking, rapor = print_rows(rows)
    if "--ozet" in argv:
        for rule in AST_RULE_MODE:
            files = Counter(r[1] for r in rows if r[0] == rule)
            print("ozet %-5s %-11s %4d  %s" % (rule, "engelleyici" if is_blocking(rule) else "rapor", sum(files.values()),
                                              ", ".join("%s=%d" % kv for kv in files.most_common(5))))
    if unpaired:
        print("check_ast: not: ignored/uyari sira eslesmesi tutmadi, kaynak metnine dusuldu: %s" % ", ".join(unpaired))
    print("check_ast: %d birim, %d ihlal (engelleyici), %d rapor%s" % (nunits, blocking, rapor, " [--strict]" if STRICT else ""))
    return 1 if blocking else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
