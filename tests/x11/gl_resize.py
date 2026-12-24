#!/usr/bin/env python3
"""OpenGL + X11: boyut degisirken dock kopyasi (tests/x11/gl_resize_shim.c). Kendi Xvfb'sinde, yazilim cizimiyle.

Kullanim (nix-shell icinde): python3 tests/x11/gl_resize.py GL_IKILISI
Bir kosuda yuzlerce boyut degisimi vardir; her dock kopyasi surucunun tamponunun icinde olmali ve sonda kenar cubugunun ustu
cizilmis olmali. Kopya sayisi da denetlenir: hic kopya almayan program bu testi bosuna gecemez.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "windows"))
import wine  # noqa: E402

MIN_COPIES = 40


def main(exe):
    if not shutil.which("Xvfb") or not shutil.which("xdotool"):
        print("gl_resize: ATLANDI: Xvfb ya da xdotool yok")
        return 0
    work = tempfile.mkdtemp(prefix="gl-resize.")
    screen = app = None
    try:
        shim = work + "/shim.so"
        subprocess.run(["clang", "-shared", "-fPIC", "-O1", "-Wall", "-Wextra", "-Werror", "-o", shim, HERE + "/gl_resize_shim.c",
                        "-lGL", "-lX11", "-ldl"], check=True)
        screen = wine.Screen(work, 1500, 1100)
        os.makedirs(work + "/home/.config")
        env = dict(os.environ, DISPLAY=screen.name, HOME=work + "/home", LIBGL_ALWAYS_SOFTWARE="1", LD_PRELOAD=shim)
        env.pop("WAYLAND_DISPLAY", None)
        with open(work + "/err", "w+") as err:
            app = subprocess.Popen([os.path.abspath(exe)], env=env, stdout=subprocess.DEVNULL, stderr=err)
            end, out, m = time.monotonic() + 90, "", None
            while m is None and time.monotonic() < end and app.poll() is None:
                time.sleep(0.05)
                err.seek(0)
                out = err.read()
                m = re.search(r"kopya=(\d+) bozuk=(\d+) kalici=(\d+)", out)
        if m is None:
            print("FAIL gl_resize: ozet satiri gelmedi (rc=%s)\n%s" % (app.poll(), out[-800:]))
            return 1
        copies, bad, kept = map(int, m.groups())
        x, y, w, h = screen.x.attr(screen.x.find("MinePaint"))[:4]
        top = screen.crop(x + w - 200, y + 40, 180, 200)
        black = sum(top[i:i + 3] == b"\0\0\0" for i in range(0, len(top), 4))
        ok = bad == 0 and kept == 0 and copies >= MIN_COPIES and black * 4 < len(top) // 4
        if not ok:
            print("\n".join(out.splitlines()[:5]))
        print("%s gl_resize: dock kopyasi=%d, tamponun disina tasan=%d (kalici %d), sonda siyah piksel=%d/%d" % (
            "ok  " if ok else "FAIL", copies, bad, kept, black, len(top) // 4))
        return 0 if ok else 1
    finally:
        if app is not None:
            wine.stop(app, 1)
        if screen is not None:
            screen.close()
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]) if len(sys.argv) == 2 else 2)
