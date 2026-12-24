#!/usr/bin/env python3
"""src/win_win32/msg_pure.sats'taki Win32 sabitleri (WM_*, VK_*, MK_*, SC_*, PT_*, PEN_*, POINTER_*, KF_*) ayni adli C sabitlerine esit mi:
her satir icin bir _Static_assert derlenir. Adi C basliginda OLMAYAN sabit de hatadir; yalniz OWN'daki adlar uygulamanindir.
Kullanim: check_consts.py <derleyici ve bayraklari...>   (son bayraklar windows.h'yi getirir)"""
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OWN = {"NOTE_CLOSE": "WM_APP + 1", "NOTE_BLUR": "WM_APP + 2", "NOTE_EXPOSE": "WM_APP + 3", "NOTE_PEN_LOST": "WM_APP + 4", "NOTE_SAVE": "WM_APP + 5",
       "NOTE_LAST": "WM_APP + 5"}

with open(os.path.join(ROOT, "src/win_win32/msg_pure.sats"), encoding="utf-8") as fh:
    consts = re.findall(r"^#define (\w+) (\d+)\b", fh.read(), re.M)
with tempfile.TemporaryDirectory() as t:
    c = os.path.join(t, "consts.c")
    with open(c, "w", encoding="utf-8") as fh:
        fh.write("#if __has_include(<tpcshrd.h>)\n#include <tpcshrd.h>\n#endif\n")
        for name, val in consts:
            fh.write('_Static_assert((%s) == %s, "%s");\n' % (OWN.get(name, name), val, name))
    r = subprocess.run(sys.argv[1:] + ["-fsyntax-only", "-Wno-pragma-pack", c], capture_output=True, text=True)
print("check_consts: %d sabit, %s" % (len(consts), "ok" if r.returncode == 0 and len(consts) > 40 else "FAIL"))
if r.returncode:
    print("\n".join(x for x in r.stderr.splitlines() if "error" in x))
sys.exit(1 if r.returncode or len(consts) <= 40 else 0)
