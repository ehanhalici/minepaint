#!/usr/bin/env python3
"""modul siniri kapisi (G24): bir module yalniz acik .sats yuzunden erisilir.

Modul = src/ altindaki bir dizin (app, brushes, canvas, draw_engine, gl, sys, ui, window, x11).
src/main.dats kok kabuktur ve her seyi ice alabilir. Bir modulun acik yuzu dogrudan kendi
dizinindeki .sats dosyalaridir.

Kurallar:
  M001 bir dosya baska modulun .dats dosyasini `staload`/`#include` edemez; baska modulun .hats
       dosyasini yalniz PUBLIC_HATS listesindeyse ice alabilir.
  M002 bir dosya baska modulun .sats dosyasinda bildirilen fonksiyonu `implement` edemez
       (ad kendi modulunun bir .sats'inda da bildirilmisse sayilmaz).
  M003 bir .dats/.hats, baska modulde gerceklenen NAME icin `extern fun NAME` bildiremez
       (`= "mac#..."` C baglamasi tasiyan bildirimler sayilmaz).

Kip: RULE_MODE (hepsi engelleyici); rapor kipindeki kural `[rapor]` onekiyle yazilir, `--strict` hepsini engelleyici yapar.
`--ozet` ayrica moduller arasi ice alinan .hats/.dats dosyalarini listeler.
"""
import os
import re
import sys
from collections import Counter, defaultdict

sys.dont_write_bytecode = True   # scripts/__pycache__ birakma
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_rules import mask_source  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SRC = os.path.join(ROOT, "src")
INCLUDE_DIRS = ("src", "src/draw_engine")   # verify.sh / CMake -IATS ile ayni
ROOT_SHELL = ("src/main.dats",)

# Moduller arasi ice alinabilen .hats dosyalari (tip/makro on ekleri). Liste yalniz kuculur.
PUBLIC_HATS = (
    "src/sys/airlock.hats",              # olumcul cikis ve hava kilidi
    "src/sys/arena.hats",                # Ix(n), ix_try / nat_try
    "src/draw_engine/minepaint_types.hats",
)

RULE_MODE = {"M001": "block", "M002": "block", "M003": "block"}
STRICT = False

IMPORT_RE = re.compile(r'^[ \t]*(?:staload|dynload|#include)\b[^"\n]*"([^"]+)"', re.M)
IMPL_RE = re.compile(r"\bimplement\s*(?:\{[^}]*\}\s*)*(\w+)")
SATS_FUN_RE = re.compile(r"^[ \t]*(?:fun|fn|fnx|prfun|prfn|praxi|castfn)\s+(?:\{[^}]*\}\s*)*(\w+)", re.M)
EXTERN_RE = re.compile(r"\bextern\s+(?:fun|fn|fnx)\s+(?:\{[^}]*\}\s*)*(\w+)")


def rel(p):
    return os.path.relpath(p, ROOT)


def module_of(r):
    parts = r.split("/")
    if len(parts) >= 3 and parts[0] == "src":
        return parts[1]
    return ""   # kok (src/main.dats)


def resolve(from_rel, target):
    cands = [os.path.join(os.path.dirname(from_rel), target)] + [os.path.join(d, target) for d in INCLUDE_DIRS]
    for c in cands:
        c = os.path.normpath(c)
        if os.path.isfile(os.path.join(ROOT, c)):
            return c
    return None


def load():
    out = {}
    for d, _, fs in os.walk(SRC):
        for f in sorted(fs):
            if f.endswith((".dats", ".sats", ".hats")):
                p = os.path.join(d, f)
                with open(p, encoding="utf-8", errors="replace") as fh:
                    text = fh.read()
                code, bare, _ = mask_source(text, True)
                out[rel(p)] = (text.split("\n"), code, bare)
    return out


def main(argv):
    global STRICT
    STRICT = "--strict" in argv
    ozet = "--ozet" in argv
    srcs = load()
    out = []   # (kural, metin)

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
        for m in IMPORT_RE.finditer(code):
            tgt = resolve(r, m.group(1))
            if tgt is None or not tgt.startswith("src/"):
                continue
            tmod = module_of(tgt)
            if tmod == mod or is_root:
                continue
            line = code.count("\n", 0, m.start()) + 1
            if tgt.endswith(".dats"):
                cross[tgt] += 1
                add("M001", r, line, "baska modulun .dats dosyasi ice aliniyor: %s" % tgt)
            elif tgt.endswith(".hats") and tgt not in PUBLIC_HATS:
                cross[tgt] += 1
                add("M001", r, line, "baska modulun ozel .hats dosyasi ice aliniyor: %s" % tgt)
            elif tgt.endswith((".hats", ".cats")):
                cross[tgt] += 1
        if is_root:
            continue
        # M002
        if r.endswith((".dats", ".hats")):
            for m in IMPL_RE.finditer(bare):
                name = m.group(1)
                mods = declared.get(name)
                if mods and mod not in mods:
                    line = bare.count("\n", 0, m.start()) + 1
                    add("M002", r, line, "%s baska modulun .sats yuzunde bildirili (%s)" % (name, ",".join(sorted(mods))))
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
                mods = implemented.get(name, set())
                if mods and mod not in mods:
                    line = bare.count("\n", 0, m.start()) + 1
                    add("M003", r, line, "extern fun %s baska modulde gerceklenir (%s); acik .sats yuzunu ice alin" % (name, ",".join(sorted(mods))))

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
            print("ozet %s %d  %s" % (rule, per.get(rule, 0), ", ".join("%s=%d" % kv for kv in fc.most_common(5))))
        for tgt, c in sorted(cross.items()):
            tag = "acik" if tgt in PUBLIC_HATS else "ozel"
            print("moduller-arasi %s %s x%d" % (tag, tgt, c))
    print("check_modules: %d ihlal (engelleyici), %d rapor%s" % (blocking, rapor, " [--strict]" if STRICT else ""))
    return 1 if blocking else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
