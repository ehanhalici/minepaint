"""scripts/cflags.py: cmake/c_sysflags.txt okuyucusu (TEK liste; scripts/cflags.sh ve CMakeLists.txt ayni dosyayi okur)."""
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SYSFLAGS_FILE = os.path.join(ROOT, "cmake", "c_sysflags.txt")


def sysflags():
    """Sistem basligi/ozellik makrosu bayraklari: ['-D_XOPEN_SOURCE=700', ..., '-include', 'math.h', ...]."""
    with open(SYSFLAGS_FILE, encoding="utf-8") as fh:
        return [l.strip() for l in fh if l.strip() and not l.lstrip().startswith("#")]
