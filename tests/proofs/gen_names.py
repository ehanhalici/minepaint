#!/usr/bin/env python3
"""tests/proofs/gen_names.py WORK ROOT UNIT...

patsopt'un urettigi C'deki islev adlarini ispat kosum takimlarina (tests/proofs/*.c) makro olarak verir; uretilen
adlar kaynak agacinin MUTLAK yolunu ve yerel islevlerde patsopt'un sayacini tasir, bu yuzden elle yazilmaz:

  S_<ad>   .sats yuzundeki global islev (adi tum birimlerde tekse);
  L_<birim>__<ad>  birimin yerel (`fn`) islevi `<ad>_<n>` (adi birimde tekse);
  R_<birim>__<ilk>__<son>  birimin kayit tipi `postiats_tyrec_<n>` (ilk ve son alan etiketi; cift birimde tekse).
                   Kayit tipi yalniz parametre olarak gecen kayitlar (or. `&BrushRec`, `Dab`) kosumda bu adla kurulur.

Ayrica sys/nzfloat.sats'taki `datatype FLit` kollarindan literal tablosunu (etiket = bildirim sirasi, statik indeks
(n, d)) $WORK/flit_table.h olarak yazar: ispatlar FLit tipinin degismezini (n/d, d > 0) bu tablodan alir.
Beklenen bir ad bulunamazsa kosum takimi derlenmez (CBMC ayristirma hatasi): sessiz gecis yok."""
import os
import re
import sys


def mangle(path):
    return "".join(c if (c.isalnum() or c == "_") else "_%03o_" % ord(c) for c in path)


def main():
    work, root = sys.argv[1], sys.argv[2]
    units = sys.argv[3:]
    pfx = mangle(os.path.join(root, "src") + "/")
    glob = {}
    loc = []
    found_pfx = False
    for u in units:
        base = u[len("src/"):-len(".dats")].replace("/", "_")
        with open(os.path.join(work, base + "_dats.c"), errors="replace") as fh:
            text = fh.read()
        if pfx in text:
            found_pfx = True
        seen = {}
        for m in re.finditer(r"^(\w+)\((?:atstkind|atstype|atsrefarg|postiats_tyrec|void|\))", text, re.M):
            name = m.group(1)
            g = re.match(re.escape(pfx) + r"(\w+?)_056_sats__(\w+)$", name)
            if g:
                glob.setdefault(g.group(2), set()).add(name)
                # sablon ornekleri: `<ad>__<n>__<k>` (n: bildirim sayaci, k: bu birimdeki k. ornek) -> `<ad>__inst<k>`
                # (sayac kaymasindan bagimsiz; birimde tekse). `__<n>` (k'siz) sablonun kendisidir: C'de #if(0).
                im = re.match(r"(\w+?)__\d+__(\d+)$", g.group(2))
                if im:
                    glob.setdefault("%s__inst%s" % (im.group(1), im.group(2)), set()).add(name)
                continue
            lm = re.match(r"([a-z]\w*?)_(\d+)$", name)
            if lm:
                seen.setdefault(lm.group(1), set()).add(name)
        for k, v in sorted(seen.items()):
            if len(v) == 1:
                loc.append("#define L_%s__%s %s" % (base, k, next(iter(v))))
        recs = {}
        for m in re.finditer(r"^typedef\s*\nATSstruct \{\n(.*?)\n\} (postiats_tyrec_\d+) ;", text, re.M | re.S):
            labs = re.findall(r"\batslab__(\w+) ;", m.group(1))
            if labs:
                recs.setdefault((labs[0], labs[-1]), set()).add(m.group(2))
        for (a, z), v in sorted(recs.items()):
            if len(v) == 1:
                loc.append("#define R_%s__%s__%s %s" % (base, a, z, next(iter(v))))
    if not found_pfx:
        sys.exit("gen_names: uretilen C'de beklenen ad oneki yok (%s); yol ad donusumu degismis" % pfx)
    out = ["/* uretildi: tests/proofs/gen_names.py */"]
    for k, v in sorted(glob.items()):
        if len(v) == 1:
            out.append("#define S_%s %s" % (k, next(iter(v))))
    out += loc
    with open(os.path.join(work, "mp_names.h"), "w") as fh:
        fh.write("\n".join(out) + "\n")

    with open(os.path.join(root, "src", "sys", "nzfloat.sats")) as fh:
        sats = fh.read()
    m = re.search(r"datatype FLit\(int,\s*int\)\s*=(.*?)\n\n", sats, re.S)
    if not m:
        sys.exit("gen_names: nzfloat.sats'ta datatype FLit bulunamadi")
    rows = re.findall(r"\|\s*(FL_\w+)\(\s*(~?\d+)\s*,\s*(\d+)\s*\)\s*of\s*\(\)", m.group(1))
    if not rows:
        sys.exit("gen_names: FLit kolu bulunamadi")
    t = ["/* uretildi: tests/proofs/gen_names.py, kaynak src/sys/nzfloat.sats datatype FLit (etiket = sira) */",
         "#define FLIT_COUNT %d" % len(rows)]
    t.append("static const long long FLIT_NUM[FLIT_COUNT] = {%s};" % ", ".join(n.replace("~", "-") for _, n, _ in rows))
    t.append("static const long long FLIT_DEN[FLIT_COUNT] = {%s};" % ", ".join(d for _, _, d in rows))
    for i, (c, _, _) in enumerate(rows):
        t.append("#define TAG_%s %d" % (c, i))
    with open(os.path.join(work, "flit_table.h"), "w") as fh:
        fh.write("\n".join(t) + "\n")


if __name__ == "__main__":
    main()
