#!/usr/bin/env python3
"""Tip/ispat koprusu kapsam kapisi: sinifli float (NzF/PosF/UnitF/NnF) donduren her kurucunun tests/proofs/proofs.list'te
kosumu vardir (satirin giris sutunu `p_<ad>`). Bayat satir burada denetlenmez: kosumu olmayan satiri tests/proofs/run.sh
zaten reddeder.

Tarama: src/sys/nzfloat.sats ve src/sys/fmath.sats `fun` bildirimleri; donus tipi son `:<...>` etiketinden sonraki
kisimdir. Tipteki sinif iddiasi ile CBMC iddiasi hala elle yazilir (koprunun 2. adimi acik); bu kapi yalniz "sinifli
kurucunun kanitsiz kalmamasini" zorlar.
Kullanim: python3 scripts/check_proof_coverage.py [--selftest]
"""
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SATS = ("src/sys/nzfloat.sats", "src/sys/fmath.sats")
LIST = "tests/proofs/proofs.list"
CLASS = re.compile(r"\b(NzF|PosF|UnitF|NnF)\b")


def classed_ctors(text):
    """Bildirimleri (`fun ad ... :<e> DONUS`) ayirir; DONUS sinifli float iceren adlar."""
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
        ret = decl[tags[-1].end():].split("=", 1)[0]
        if CLASS.search(ret):
            out.append(m.group(1))
    return out


def list_entries(text):
    ents = set()
    for line in text.splitlines():
        if line.startswith("#") or "|" not in line:
            continue
        cols = line.split("|")
        if len(cols) > 2:
            ents.add(cols[2].strip())
    return ents


def check(ctors, entries):
    errs = ["%s: sinifli float donduruyor, %s'te p_%s kosumu yok" % (c, LIST, c) for c in ctors if "p_" + c not in entries]
    return errs


def selftest():
    sats = ("fun a_pos(x: float):<> NzF(1)\n// fun yorum(): NzF(1)\nfun b_plain(x: float):<> float\n"
            "fun c_pair(x: float):<> @(bool, UnitF)\nfun d_arg(x: NzF(1)):<> float\n")
    got = classed_ctors(sats)
    ok = got == ["a_pos", "c_pair"]
    e = check(got, {"p_a_pos"})
    ok = ok and len(e) == 1 and "c_pair" in e[0]
    print("check_proof_coverage selftest: %s %s" % ("GECTI" if ok else "BASARISIZ", got))
    return 0 if ok else 1


def main(argv):
    if "--selftest" in argv:
        return selftest()
    ctors = []
    for s in SATS:
        with open(os.path.join(ROOT, s)) as fh:
            ctors += classed_ctors(fh.read())
    with open(os.path.join(ROOT, LIST)) as fh:
        errs = check(ctors, list_entries(fh.read()))
    for e in errs:
        print("FAIL ispat kapsami: " + e)
    print("ispat kapsami: %d sinifli kurucu, %d eksik" % (len(ctors), len(errs)))
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
